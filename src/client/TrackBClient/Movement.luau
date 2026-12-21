--!strict
-- Movement (Трек Б): перемещение по карте на клиенте (персонаж принадлежит клиенту):
-- катапульты (полёт по дуге после разрешения сервера), джамп-пады, плазменные каналы (+скорость),
-- ледяные ускорители, неоновые зиплайны, отбрасывание от взрыва бочки.

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TrackB = Shared:WaitForChild("TrackB")
local MapConfig = require(TrackB:WaitForChild("MapConfig"))
local Net = require(TrackB:WaitForChild("Net"))

local Shake = require(script.Parent.Shake)

local Movement = {}

local player = Players.LocalPlayer
local busy = false -- летим или едем по зиплайну
local onPlasma = false
local lastPad = 0
local lastIce = 0
local lastLaunchAsk = 0

local surfaces: { BasePart } = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local function refreshSurfaces()
	table.clear(surfaces)
	for _, tag in { "JumpPad", "PlasmaChannel", "IceBoost" } do
		for _, p in CollectionService:GetTagged(tag) do
			if p:IsA("BasePart") then
				table.insert(surfaces, p)
			end
		end
	end
	rayParams.FilterDescendantsInstances = surfaces
end

local function charParts(): (Model?, Humanoid?, BasePart?)
	local char = player.Character
	if not char then
		return nil, nil, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if hum and root and root:IsA("BasePart") and hum.Health > 0 then
		return char, hum, root
	end
	return char, nil, nil
end

local function setPlasma(hum: Humanoid, on: boolean)
	if on == onPlasma then
		return
	end
	onPlasma = on
	hum.WalkSpeed += if on then MapConfig.PlasmaSpeedBonus else -MapConfig.PlasmaSpeedBonus
end

local function fovKick(to: number, time: number)
	local cam = Workspace.CurrentCamera
	TweenService:Create(cam, TweenInfo.new(time, Enum.EasingStyle.Sine), { FieldOfView = to }):Play()
end

local function addTrail(root: BasePart, color: Color3): Trail
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 1, 0)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -1, 0)
	a1.Parent = root
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	tr.LightEmission = 1
	tr.Lifetime = 0.45
	tr.Transparency = NumberSequence.new(0.1, 1)
	tr.Parent = root
	return tr
end

local function removeTrail(tr: Trail)
	local a0, a1 = tr.Attachment0, tr.Attachment1
	tr:Destroy()
	if a0 then
		a0:Destroy()
	end
	if a1 then
		a1:Destroy()
	end
end

-- полёт по квадратичной кривой Безье: старт → вершина дуги → точка высадки
local function fly(from: Vector3, to: Vector3, duration: number, color: Color3)
	local _, hum, root = charParts()
	if not hum or not root or busy then
		return
	end
	busy = true
	local landing = to + Vector3.new(0, hum.HipHeight + root.Size.Y / 2, 0)
	local peak = (from + landing) / 2 + Vector3.new(0, MapConfig.CatapultArcHeight, 0)
	local trail = addTrail(root, color)
	hum.PlatformStand = true
	fovKick(86, 0.4)
	Shake.add(0.35)
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		local a = math.clamp((os.clock() - t0) / duration, 0, 1)
		local u = 1 - a
		local pos = from * u * u + peak * 2 * u * a + landing * a * a
		local tangent = (peak - from) * 2 * u + (landing - peak) * 2 * a
		local flatDir = Vector3.new(tangent.X, 0, tangent.Z)
		local look = if flatDir.Magnitude > 0.1 then pos + flatDir else pos + root.CFrame.LookVector
		root.CFrame = CFrame.lookAt(pos, look)
		root.AssemblyLinearVelocity = tangent / duration
		if a >= 1 then
			conn:Disconnect()
			hum.PlatformStand = false
			root.AssemblyLinearVelocity = Vector3.new(0, -30, 0)
			hum:ChangeState(Enum.HumanoidStateType.Landed)
			fovKick(70, 0.5)
			task.delay(0.5, removeTrail, trail)
			busy = false
		end
	end)
end

-- зиплайн: висим под тросом и едем к противоположному концу
local function ride(cable: BasePart, fromEnd: number)
	local _, hum, root = charParts()
	if not hum or not root or busy then
		return
	end
	local a = cable:GetAttribute("A")
	local b = cable:GetAttribute("B")
	if typeof(a) ~= "Vector3" or typeof(b) ~= "Vector3" then
		return
	end
	local startP: Vector3 = if fromEnd == 1 then a else b
	local endP: Vector3 = if fromEnd == 1 then b else a
	-- игрок должен быть у своего конца троса
	if (root.Position - startP).Magnitude > 16 then
		return
	end
	busy = true
	hum.PlatformStand = true
	local hang = Vector3.new(0, -3.4, 0)
	local length = (endP - startP).Magnitude
	local duration = length / MapConfig.ZiplineSpeed
	local dir = (endP - startP).Unit
	local flat = Vector3.new(dir.X, 0, dir.Z)
	local t0 = os.clock()
	local trail = addTrail(root, cable.Color)
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		local k = math.clamp((os.clock() - t0) / duration, 0, 1)
		local pos = startP:Lerp(endP, k) + hang
		root.CFrame = CFrame.lookAt(pos, pos + flat)
		root.AssemblyLinearVelocity = dir * MapConfig.ZiplineSpeed
		if k >= 1 or hum.Health <= 0 then
			conn:Disconnect()
			hum.PlatformStand = false
			root.CFrame = CFrame.lookAt(endP + hang + flat.Unit * 4, endP + hang + flat.Unit * 8)
			root.AssemblyLinearVelocity = flat.Unit * 30 + Vector3.new(0, 20, 0)
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
			task.delay(0.4, removeTrail, trail)
			busy = false
		end
	end)
end

local function onSurfaces()
	local _, hum, root = charParts()
	if not hum or not root or busy then
		return
	end
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -(hum.HipHeight + root.Size.Y / 2 + 1.5), 0), rayParams)
	local part = hit and hit.Instance
	local now = os.clock()
	local plasma = part ~= nil and CollectionService:HasTag(part, "PlasmaChannel")
	setPlasma(hum, plasma)
	if not part then
		return
	end
	if CollectionService:HasTag(part, "JumpPad") and now - lastPad > 0.6 then
		lastPad = now
		local power = part:GetAttribute("Power")
		local fwd = part:GetAttribute("Forward")
		local v = root.AssemblyLinearVelocity
		local push = if typeof(fwd) == "Vector3" then fwd else Vector3.zero
		root.AssemblyLinearVelocity = Vector3.new(v.X * 0.5, if typeof(power) == "number" then power else MapConfig.JumpPadPower, v.Z * 0.5) + push
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
		Shake.add(0.15)
	elseif CollectionService:HasTag(part, "IceBoost") and now - lastIce > 0.8 then
		lastIce = now
		local d = part:GetAttribute("Direction")
		local dir = if typeof(d) == "Vector3" then d.Unit else root.CFrame.LookVector
		root.AssemblyLinearVelocity = dir * MapConfig.IceBoostSpeed + Vector3.new(0, 18, 0)
	end
end

local function hookCatapult(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	inst.Touched:Connect(function(hit: BasePart)
		local char = player.Character
		if busy or not char or not hit:IsDescendantOf(char) then
			return
		end
		local now = os.clock()
		if now - lastLaunchAsk < 1 then
			return
		end
		lastLaunchAsk = now
		local id = inst:GetAttribute("CatapultId")
		if typeof(id) == "string" then
			Net.event("RequestLaunch"):FireServer(id)
		end
	end)
end

function Movement.requestBattle()
	if busy then
		return
	end
	Net.event("RequestLaunch"):FireServer("Auto")
end

function Movement.isBusy(): boolean
	return busy
end

function Movement.start()
	refreshSurfaces()
	for _, tag in { "JumpPad", "PlasmaChannel", "IceBoost" } do
		CollectionService:GetInstanceAddedSignal(tag):Connect(refreshSurfaces)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(refreshSurfaces)
	end
	for _, s in CollectionService:GetTagged("CatapultSensor") do
		hookCatapult(s)
	end
	CollectionService:GetInstanceAddedSignal("CatapultSensor"):Connect(hookCatapult)

	RunService.Heartbeat:Connect(onSurfaces)

	Net.event("LaunchApproved").OnClientEvent:Connect(function(from: Vector3, to: Vector3, duration: number, color: Color3)
		fly(from, to, duration, color)
	end)

	Net.event("BarrelBlast").OnClientEvent:Connect(function(pos: Vector3)
		local _, hum, root = charParts()
		if not hum or not root then
			return
		end
		local off = root.Position - pos
		local d = off.Magnitude
		if d <= MapConfig.Barrel.Radius then
			local flat = Vector3.new(off.X, 0, off.Z)
			local away = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(0, 0, 1)
			local k = 1 - d / MapConfig.Barrel.Radius * 0.5
			root.AssemblyLinearVelocity = away * MapConfig.Barrel.Knockback * k + Vector3.new(0, 45 * k, 0)
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
		end
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		if prompt:GetAttribute("Zipline") then
			local model = prompt.Parent and prompt.Parent.Parent
			local cable = model and model:FindFirstChild("Cable")
			local fromEnd = prompt:GetAttribute("FromEnd")
			if cable and cable:IsA("BasePart") and typeof(fromEnd) == "number" then
				ride(cable, fromEnd)
			end
		end
	end)

	player.CharacterAdded:Connect(function()
		busy = false
		onPlasma = false
	end)
end

return Movement
