--!strict
-- Travel (Трек Б): катапульты высадки Хаб → арена, щит при приземлении, «🏠 В ХАБ» (вне боя, 3 сек),
-- портал возврата и страховка от падения за карту. Сервер проверяет дистанцию и кулдаун,
-- клиент только плавно ведёт своего персонажа по дуге.

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TrackB = Shared:WaitForChild("TrackB")
local MapConfig = require(TrackB:WaitForChild("MapConfig"))
local Net = require(TrackB:WaitForChild("Net"))

local Travel = {}

local flying: { [Player]: boolean } = {}
local returning: { [Player]: number } = {} -- токен отсчёта возврата

local function rootOf(player: Player): BasePart?
	local char = player.Character
	if not char then
		return nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function catapultById(id: string): MapConfig.CatapultDef?
	for _, c in MapConfig.Catapults do
		if c.id == id then
			return c
		end
	end
	return nil
end

-- щит неуязвимости после высадки (боевая система снимает его при первом выстреле игрока)
local function giveLandingShield(player: Player)
	local char = player.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("LandingShield")
	if old then
		old:Destroy()
	end
	local ff = Instance.new("ForceField")
	ff.Name = "LandingShield"
	ff.Visible = true
	ff.Parent = char
	char:SetAttribute("ShieldUntil", Workspace:GetServerTimeNow() + MapConfig.LandingShieldSeconds)
	task.delay(MapConfig.LandingShieldSeconds, function()
		if ff.Parent then
			ff:Destroy()
		end
	end)
end

Travel.isInHub = MapConfig.isInHub

function Travel.isFlying(player: Player): boolean
	return flying[player] ~= nil
end

function Travel.teleportToHub(player: Player)
	local root = rootOf(player)
	if not root then
		return
	end
	local char = player.Character :: Model
	local offset = Vector3.new(math.random(-5, 5), 3.5, math.random(-4, 4))
	char:PivotTo(CFrame.lookAt(MapConfig.HubSpawn + offset, MapConfig.HubSpawnFacing + offset * Vector3.new(1, 0, 0)))
	root.AssemblyLinearVelocity = Vector3.zero
end

local function launch(player: Player, catapultId: any)
	if typeof(catapultId) ~= "string" or flying[player] then
		return
	end
	if not Net.allow(player, "launch", MapConfig.CatapultCooldown) then
		return
	end
	local root = rootOf(player)
	if not root then
		return
	end
	local def: MapConfig.CatapultDef?
	if catapultId == "Auto" then
		-- кнопка «⚔ В БОЙ!»: работает из любой точки Хаба, сектор — случайный
		if not Travel.isInHub(root.Position) then
			return
		end
		def = MapConfig.Catapults[math.random(1, #MapConfig.Catapults)]
	else
		def = catapultById(catapultId)
		if not def then
			return
		end
		-- игрок должен реально стоять в катапульте
		local flat = Vector3.new(root.Position.X - def.pad.X, 0, root.Position.Z - def.pad.Z)
		if flat.Magnitude > 9 or math.abs(root.Position.Y - def.pad.Y) > 9 then
			return
		end
	end
	if not def then
		return
	end
	flying[player] = true
	returning[player] = nil
	local target = def.target + Vector3.new(math.random(-6, 6), 0, math.random(-6, 6))
	Net.event("LaunchApproved"):FireClient(player, root.Position, target, MapConfig.CatapultFlightTime, def.color)
	task.delay(MapConfig.CatapultFlightTime, function()
		flying[player] = nil
		if player.Parent then
			Net.event("HeroLanding"):FireAllClients(target, def.color)
			giveLandingShield(player)
		end
	end)
end

-- «🏠 В ХАБ»: только вне боя (атрибут LastCombatAt ставит боевая система) и если стоишь 3 сек
local function requestHub(player: Player)
	if not Net.allow(player, "hub", 1) then
		return
	end
	local root = rootOf(player)
	if not root or flying[player] then
		return
	end
	if Travel.isInHub(root.Position) then
		Net.event("Notify"):FireClient(player, "Ты уже в Хабе", "info")
		return
	end
	if player:GetAttribute("InDuel") == true then
		Net.event("Notify"):FireClient(player, "Дуэль нельзя покинуть — сражайся!", "warn")
		return
	end
	local lastCombat = (player:GetAttribute("LastCombatAt") :: number?) or 0
	if Workspace:GetServerTimeNow() - lastCombat < 6 then
		Net.event("Notify"):FireClient(player, "Нельзя в Хаб во время боя!", "warn")
		return
	end
	local token = os.clock()
	returning[player] = token
	local start = root.Position
	Net.event("HubReturnState"):FireClient(player, MapConfig.HubReturnDelay)
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < MapConfig.HubReturnDelay do
			task.wait(0.1)
			if returning[player] ~= token then
				return
			end
			local r = rootOf(player)
			if not r or (r.Position - start).Magnitude > 5 then
				returning[player] = nil
				Net.event("HubReturnState"):FireClient(player, -1)
				return
			end
		end
		returning[player] = nil
		Travel.teleportToHub(player)
		Net.event("HubReturnState"):FireClient(player, 0)
	end)
end

function Travel.start()
	Net.event("RequestLaunch").OnServerEvent:Connect(launch)
	Net.event("RequestHub").OnServerEvent:Connect(requestHub)

	-- портал возврата на арене
	local touchedAt: { [Player]: number } = {}
	local function hookPortal(part: Instance)
		if not part:IsA("BasePart") then
			return
		end
		part.Touched:Connect(function(hit: BasePart)
			local char = hit.Parent
			local player = char and Players:GetPlayerFromCharacter(char)
			if not player then
				return
			end
			local now = os.clock()
			if touchedAt[player] and now - touchedAt[player] < 2 then
				return
			end
			touchedAt[player] = now
			Travel.teleportToHub(player)
		end)
	end
	for _, p in CollectionService:GetTagged("HubPortal") do
		hookPortal(p)
	end
	CollectionService:GetInstanceAddedSignal("HubPortal"):Connect(hookPortal)

	-- страховка: упал за карту — обратно в Хаб
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local root = rootOf(player)
				if root and root.Position.Y < MapConfig.KillY then
					Travel.teleportToHub(player)
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		flying[player] = nil
		returning[player] = nil
		touchedAt[player] = nil
		Net.forget(player)
	end)
end

return Travel
