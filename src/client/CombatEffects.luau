--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

local CombatEffects = {}

local FX_FOLDER_NAME = "BattleBotsClientVfx"
local IMPACT_POOL_SIZE = 10
local RING_POOL_SIZE = 8

type ImpactNode = {
	part: Part,
	light: PointLight,
	sparks: ParticleEmitter,
	smoke: ParticleEmitter,
	token: number,
}

local started = false
local shakeAmount = 0
local fovBoost = 0
local lastCalloutAt = 0

local impactPool: { ImpactNode } = {}
local impactCursor = 0
local ringPool: { Part } = {}
local ringTweens: { [Part]: Tween } = {}
local ringCursor = 0
local vfxFolder: Folder? = nil
local watchedRobots: { [Model]: boolean } = {}

local function getVfxFolder(): Folder
	if vfxFolder and vfxFolder.Parent then
		return vfxFolder
	end
	local existing = Workspace:FindFirstChild(FX_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		vfxFolder = existing
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = FX_FOLDER_NAME
	f.Parent = Workspace
	vfxFolder = f
	return f
end

local function findPlayerRobotModel(): Model?
	local folder = Workspace:FindFirstChild("BattleBotsRobots")
	if not folder then
		return nil
	end
	local localPlayer = Players.LocalPlayer
	local fallbackRed: Model? = nil
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			if localPlayer and child:GetAttribute("OwnerUserId") == localPlayer.UserId then
				return child
			end
			if child:GetAttribute("Slot") == "red" then
				fallbackRed = child
			end
		end
	end
	return fallbackRed
end

local function spawnShockwave(pos: Vector3, startDiam: number, endDiam: number, color: Color3, duration: number): ()
	if #ringPool == 0 then
		return
	end
	ringCursor = (ringCursor % #ringPool) + 1
	local ring = ringPool[ringCursor]
	local prevTween = ringTweens[ring]
	if prevTween then
		prevTween:Cancel()
	end
	ring.Color = color
	ring.Size = Vector3.new(0.14, startDiam, startDiam)
	ring.CFrame = CFrame.new(pos.X, math.max(0.18, pos.Y), pos.Z) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Transparency = 0.18

	local tw = TweenService:Create(
		ring,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = Vector3.new(0.05, endDiam, endDiam),
			Transparency = 1,
		}
	)
	ringTweens[ring] = tw
	tw:Play()
end

local function spawnFloatingText(pos: Vector3, labelText: string, color: Color3, textSize: number): ()
	local folder = getVfxFolder()
	local anchor = Instance.new("Part")
	anchor.Name = "Callout"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.Transparency = 1
	anchor.Position = pos + Vector3.new((math.random() - 0.5) * 1.4, 2.2, (math.random() - 0.5) * 1.4)
	anchor.Parent = folder

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(180, 36)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Adornee = anchor
	bb.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextSize = textSize
	label.TextColor3 = color
	label.Text = labelText
	label.Parent = bb

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(10, 12, 18)
	stroke.Thickness = 2.2
	stroke.Transparency = 0.15
	stroke.Parent = label

	TweenService:Create(
		anchor,
		TweenInfo.new(0.75, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Position = anchor.Position + Vector3.new(0, 3.2, 0) }
	):Play()

	TweenService:Create(
		label,
		TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ TextTransparency = 1 }
	):Play()

	TweenService:Create(
		stroke,
		TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Transparency = 1 }
	):Play()

	task.delay(0.8, function()
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

local function emitImpactBurst(pos: Vector3, energyJ: number): ()
	if #impactPool == 0 then
		return
	end
	local ratio = math.clamp(energyJ / 16000, 0.15, 1.6)
	local isMega = energyJ >= 10000

	impactCursor = (impactCursor % #impactPool) + 1
	local node = impactPool[impactCursor]
	node.token += 1
	local token = node.token

	node.part.Position = pos
	node.light.Brightness = if isMega then 10 else (2.5 + ratio * 5.5)
	node.light.Range = 9 + ratio * 12
	node.light.Color = if isMega
		then Color3.fromRGB(255, 245, 195)
		else Color3.fromRGB(255, 185, 80)
	node.light.Enabled = true

	node.sparks.Speed = NumberRange.new(12 + ratio * 12, 22 + ratio * 26)
	node.sparks:Emit(math.clamp(math.round(10 + ratio * 34), 10, 56))
	if ratio >= 0.45 then
		node.smoke:Emit(math.clamp(math.round(3 + ratio * 6), 3, 12))
	end

	-- Shockwave rings (double ring on mega hits!)
	if energyJ >= 2000 then
		spawnShockwave(pos, 1.2, 5.5 + ratio * 6.5, Color3.fromRGB(255, 200, 90), 0.28)
	end
	if isMega then
		spawnShockwave(pos + Vector3.new(0, 0.12, 0), 1.8, 12.5 + ratio * 4.0, Color3.fromRGB(255, 95, 45), 0.36)
	end

	-- Camera shake & FOV kick scaled by proximity
	local playerModel = findPlayerRobotModel()
	local proximity = 0.65
	if playerModel and playerModel.PrimaryPart then
		local dist = (playerModel.PrimaryPart.Position - pos).Magnitude
		proximity = math.clamp(1 - dist / 48, 0.18, 1.0)
	end
	shakeAmount = math.min(2.1, math.max(shakeAmount, (if isMega then 1.25 else ratio * 0.85) * proximity))
	if isMega then
		fovBoost = math.min(9.5, math.max(fovBoost, (5.5 + ratio * 2.2) * proximity))
	elseif energyJ >= 4500 then
		fovBoost = math.min(9.5, math.max(fovBoost, 2.8 * proximity))
	end

	-- Floating combat callout (rate limited to avoid clutter during DoT/flamethrower ticks)
	local now = os.clock()
	if isMega or (now - lastCalloutAt >= 0.18 and energyJ >= 800) then
		lastCalloutAt = now
		local kJ = string.format("%.1f", energyJ / 1000)
		if isMega then
			spawnFloatingText(pos, `МЕГА-УДАР! {kJ} кДж`, Color3.fromRGB(255, 215, 70), 21)
		elseif energyJ >= 2500 then
			spawnFloatingText(pos, `{kJ} кДж!`, Color3.fromRGB(255, 145, 55), 17)
		else
			spawnFloatingText(pos, `УДАР!`, Color3.fromRGB(241, 245, 249), 14)
		end
	end

	task.delay(if isMega then 0.18 else (0.10 + ratio * 0.05), function()
		if node.token == token then
			node.light.Enabled = false
		end
	end)
end

local function triggerKoExplosion(pos: Vector3): ()
	if #impactPool > 0 then
		impactCursor = (impactCursor % #impactPool) + 1
		local node = impactPool[impactCursor]
		node.token += 1
		local token = node.token
		node.part.Position = pos
		node.light.Color = Color3.fromRGB(255, 120, 45)
		node.light.Brightness = 14
		node.light.Range = 24
		node.light.Enabled = true
		node.sparks.Speed = NumberRange.new(18, 44)
		node.sparks:Emit(65)
		node.smoke:Emit(18)
		task.delay(0.28, function()
			if node.token == token then
				node.light.Enabled = false
			end
		end)
	end

	spawnShockwave(pos, 1.5, 18, Color3.fromRGB(239, 68, 68), 0.42)
	spawnShockwave(pos + Vector3.new(0, 0.25, 0), 2.2, 22, Color3.fromRGB(253, 224, 71), 0.50)
	spawnFloatingText(pos + Vector3.new(0, 1.0, 0), "K.O.!", Color3.fromRGB(255, 72, 72), 30)
	shakeAmount = math.min(2.4, math.max(shakeAmount, 1.6))
	fovBoost = math.min(10.5, math.max(fovBoost, 7.0))
end

local function watchRobotModel(model: Instance): ()
	if not model:IsA("Model") or watchedRobots[model] then
		return
	end
	watchedRobots[model] = true
	local lastHp = tonumber(model:GetAttribute("HP")) or 100
	local koFired = lastHp <= 0

	model:GetAttributeChangedSignal("HP"):Connect(function()
		local hp = tonumber(model:GetAttribute("HP")) or 0
		if hp <= 0 and lastHp > 0 and not koFired then
			koFired = true
			local pp = model.PrimaryPart
			if pp then
				triggerKoExplosion(pp.Position)
			end
		end
		lastHp = hp
	end)

	model.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			watchedRobots[model] = nil
		end
	end)
end

function CombatEffects.start(): ()
	if started then
		return
	end
	started = true

	local folder = getVfxFolder()

	for i = 1, IMPACT_POOL_SIZE do
		local p = Instance.new("Part")
		p.Name = `ImpactNode{i}`
		p.Size = Vector3.new(0.4, 0.4, 0.4)
		p.Anchored = true
		p.CanCollide = false
		p.Transparency = 1
		p.Parent = folder

		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 190, 90)
		light.Brightness = 3
		light.Range = 12
		light.Enabled = false
		light.Parent = p

		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "Sparks"
		sparks.Enabled = false
		sparks.Rate = 0
		sparks.Lifetime = NumberRange.new(0.18, 0.42)
		sparks.Speed = NumberRange.new(12, 28)
		sparks.SpreadAngle = Vector2.new(85, 85)
		sparks.Acceleration = Vector3.new(0, -38, 0)
		sparks.LightEmission = 1
		sparks.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 252, 210)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 190, 70)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(249, 75, 20)),
		})
		sparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.30),
			NumberSequenceKeypoint.new(1, 0.02),
		})
		sparks.Parent = p

		local smoke = Instance.new("ParticleEmitter")
		smoke.Name = "SmokePuff"
		smoke.Enabled = false
		smoke.Rate = 0
		smoke.Lifetime = NumberRange.new(0.45, 0.85)
		smoke.Speed = NumberRange.new(3, 8)
		smoke.SpreadAngle = Vector2.new(55, 55)
		smoke.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55),
			NumberSequenceKeypoint.new(1, 2.2),
		})
		smoke.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
		smoke.Color = ColorSequence.new(Color3.fromRGB(95, 100, 112), Color3.fromRGB(32, 36, 44))
		smoke.Parent = p

		table.insert(impactPool, { part = p, light = light, sparks = sparks, smoke = smoke, token = 0 })
	end

	for i = 1, RING_POOL_SIZE do
		local ring = Instance.new("Part")
		ring.Name = `ShockRing{i}`
		ring.Shape = Enum.PartType.Cylinder
		ring.Material = Enum.Material.Neon
		ring.Anchored = true
		ring.CanCollide = false
		ring.CastShadow = false
		ring.Transparency = 1
		ring.Size = Vector3.new(0.14, 1, 1)
		ring.Parent = folder
		table.insert(ringPool, ring)
	end

	local impactRemote = Remotes.getEvent("ImpactFX")
	impactRemote.OnClientEvent:Connect(function(ev: any)
		if typeof(ev) ~= "table" or typeof(ev.position) ~= "Vector3" then
			return
		end
		local energyJ = if typeof(ev.energyJ) == "number" then ev.energyJ else 1000
		emitImpactBurst(ev.position, energyJ)
	end)

	local function bindRobotsFolder(robotsFolder: Instance): ()
		for _, child in robotsFolder:GetChildren() do
			watchRobotModel(child)
		end
		robotsFolder.ChildAdded:Connect(watchRobotModel)
	end

	local existingFolder = Workspace:FindFirstChild("BattleBotsRobots")
	if existingFolder then
		bindRobotsFolder(existingFolder)
	end
	Workspace.ChildAdded:Connect(function(child)
		if child.Name == "BattleBotsRobots" then
			bindRobotsFolder(child)
		end
	end)
end

function CombatEffects.getCameraShakeOffset(dt: number): Vector3
	if shakeAmount > 0.01 then
		local offset = Vector3.new(
			(math.random() - 0.5) * shakeAmount,
			(math.random() - 0.5) * shakeAmount,
			(math.random() - 0.5) * shakeAmount
		)
		shakeAmount = math.max(0, shakeAmount - dt * 4.2)
		return offset
	end
	shakeAmount = 0
	return Vector3.zero
end

function CombatEffects.getFovBoost(dt: number): number
	local current = fovBoost
	if fovBoost > 0.05 then
		fovBoost = math.max(0, fovBoost - dt * 16.0)
	else
		fovBoost = 0
	end
	return current
end

return table.freeze(CombatEffects)
