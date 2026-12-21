--!strict
-- Barrels (Трек Б): взрывные энерго-бочки Плазменного Полигона.
-- Контракт: любая боевая система уменьшает атрибут Health у модели с тегом "ExplosiveBarrel".
-- При Health <= 0 сервер взрывает бочку: AOE-урон игрокам и ботам (атрибут Health у "BattleBot"),
-- отбрасывание, событие VFX всем клиентам, возрождение через RespawnSeconds.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TrackB = Shared:WaitForChild("TrackB")
local MapConfig = require(TrackB:WaitForChild("MapConfig"))
local Net = require(TrackB:WaitForChild("Net"))

local Barrels = {}

local cfg = MapConfig.Barrel
local busy: { [Model]: boolean } = {}
local respawnSeconds = cfg.RespawnSeconds -- событие «Энерго-шторм» временно ускоряет возрождение

local function setVisible(model: Model, visible: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local base = d:GetAttribute("BaseTransparency")
			if base == nil then
				d:SetAttribute("BaseTransparency", d.Transparency)
				base = d.Transparency
			end
			d.Transparency = if visible then base :: number else 1
			d.CanCollide = visible and d.Name == "Body"
			d.CanQuery = visible
		end
	end
end

local function explode(model: Model)
	if busy[model] then
		return
	end
	busy[model] = true
	local pos = model:GetPivot().Position
	setVisible(model, false)

	-- отбрасывание делает клиент своему персонажу по событию BarrelBlast (персонаж принадлежит клиенту)
	-- урон игрокам (ForceField-щит защищает) и ботам по контракту атрибута Health
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum and root and hum.Health > 0 then
			local d = (root.Position - pos).Magnitude
			if d <= cfg.Radius then
				local k = 1 - d / cfg.Radius * 0.6
				hum:TakeDamage(cfg.Damage * k)
				player:SetAttribute("LastCombatAt", Workspace:GetServerTimeNow())
				Net.event("Notify"):FireClient(player, "💥 Энерго-бочка!", "warn")
			end
		end
	end
	for _, bot in CollectionService:GetTagged("BattleBot") do
		if bot:IsA("Model") then
			local hp = bot:GetAttribute("Health")
			if typeof(hp) == "number" and (bot:GetPivot().Position - pos).Magnitude <= cfg.Radius then
				bot:SetAttribute("Health", math.max(0, hp - cfg.Damage))
			end
		end
	end
	-- цепная реакция соседних бочек
	for _, other in CollectionService:GetTagged("ExplosiveBarrel") do
		if other ~= model and other:IsA("Model") and not busy[other] and (other:GetPivot().Position - pos).Magnitude <= cfg.Radius * 0.6 then
			task.delay(0.25, function()
				other:SetAttribute("Health", 0)
			end)
		end
	end
	Net.event("BarrelBlast"):FireAllClients(pos)

	local blownAt = os.clock()
	task.spawn(function()
		-- ждём текущее время возрождения (оно может смениться во время ожидания)
		while os.clock() - blownAt < respawnSeconds do
			task.wait(0.5)
		end
		if model.Parent then
			model:SetAttribute("Health", cfg.MaxHealth)
			setVisible(model, true)
			busy[model] = nil
		end
	end)
end

function Barrels.setRespawnSeconds(seconds: number)
	respawnSeconds = math.max(1, seconds)
end

local function watch(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	local model = inst :: Model
	model:GetAttributeChangedSignal("Health"):Connect(function()
		local hp = model:GetAttribute("Health")
		if typeof(hp) == "number" and hp <= 0 then
			explode(model)
		end
	end)
end

function Barrels.start()
	for _, b in CollectionService:GetTagged("ExplosiveBarrel") do
		watch(b)
	end
	CollectionService:GetInstanceAddedSignal("ExplosiveBarrel"):Connect(watch)
end

return Barrels
