--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local RobotCatalog = require(Shared:WaitForChild("RobotCatalog"))

export type SpawnedRobot = {
	model: Model,
	chassis: BasePart,
	weaponPart: BasePart?,
	weaponMotor: Motor6D?,
	weaponBaseC0: CFrame?,
	secondaryWeaponMotor: Motor6D?,
	secondaryWeaponBaseC0: CFrame?,
	flameEmitter: ParticleEmitter?,
	flameLight: PointLight?,
	dashEmitter: ParticleEmitter?,
	wheels: { BasePart },
	detachableParts: { BasePart },
	smokeEmitter: ParticleEmitter?,
	sparkEmitter: ParticleEmitter?,
	hpBarFill: Frame?,
	statusLabel: TextLabel?,
	slot: Types.SlotId,
	spec: Types.RobotSpec,
}

type WeaponBuildResult = {
	weaponPart: BasePart,
	weaponMotor: Motor6D,
	weaponBaseC0: CFrame,
	secondaryWeaponMotor: Motor6D?,
	secondaryWeaponBaseC0: CFrame?,
	flameEmitter: ParticleEmitter?,
	flameLight: PointLight?,
	dashEmitter: ParticleEmitter?,
}

local CONTAINER_NAME = "BattleBotsRobots"
local DEBRIS_FOLDER_NAME = "Debris"

local RobotSpawner = {}

local function getRobotsContainer(): (Folder, Folder)
	local existing = Workspace:FindFirstChild(CONTAINER_NAME)
	local container: Folder
	if existing and existing:IsA("Folder") then
		container = existing
	else
		local f = Instance.new("Folder")
		f.Name = CONTAINER_NAME
		f.Parent = Workspace
		container = f
	end

	local existingDebris = container:FindFirstChild(DEBRIS_FOLDER_NAME)
	local debris: Folder
	if existingDebris and existingDebris:IsA("Folder") then
		debris = existingDebris
	else
		local d = Instance.new("Folder")
		d.Name = DEBRIS_FOLDER_NAME
		d.Parent = container
		debris = d
	end

	return container, debris
end

local function createWeld(part0: BasePart, part1: BasePart, name: string?): WeldConstraint
	local weld = Instance.new("WeldConstraint")
	weld.Name = name or "PartWeld"
	weld.Part0 = part0
	weld.Part1 = part1
	weld.Parent = part1
	return weld
end

local function makePart(
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	parent: Instance,
	shape: Enum.PartType?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = false
	if shape then
		part.Shape = shape
	end
	part.Parent = parent
	return part
end

local function attachEmitters(chassis: BasePart): (ParticleEmitter, ParticleEmitter)
	local attachment = Instance.new("Attachment")
	attachment.Name = "FxAttachment"
	attachment.Position = Vector3.new(0, chassis.Size.Y * 0.4, 0)
	attachment.Parent = chassis

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "SmokeEmitter"
	smoke.Enabled = false
	smoke.Rate = 18
	smoke.Lifetime = NumberRange.new(0.8, 1.5)
	smoke.Speed = NumberRange.new(2, 5)
	smoke.SpreadAngle = Vector2.new(25, 25)
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 2.2),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Color = ColorSequence.new(Color3.fromRGB(60, 64, 72), Color3.fromRGB(25, 27, 32))
	smoke.Parent = attachment

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "SparkEmitter"
	sparks.Enabled = false
	sparks.Rate = 0
	sparks.Lifetime = NumberRange.new(0.2, 0.45)
	sparks.Speed = NumberRange.new(12, 26)
	sparks.SpreadAngle = Vector2.new(65, 65)
	sparks.Acceleration = Vector3.new(0, -30, 0)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 0.02),
	})
	sparks.LightEmission = 1
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 235, 130), Color3.fromRGB(255, 110, 20))
	sparks.Parent = attachment

	return smoke, sparks
end

local function attachHudBillboard(chassis: BasePart, spec: Types.RobotSpec, slotColor: Color3): (Frame, TextLabel)
	local gui = Instance.new("BillboardGui")
	gui.Name = "RobotOverheadHud"
	gui.Adornee = chassis
	gui.Size = UDim2.fromOffset(144, 42)
	gui.StudsOffset = Vector3.new(0, chassis.Size.Y * 0.5 + 1.9, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 120
	gui.Parent = chassis

	local bg = Instance.new("Frame")
	bg.Name = "Card"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	bg.BackgroundTransparency = 0.25
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = slotColor
	stroke.Thickness = 1.5
	stroke.Parent = bg

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, -8, 0, 18)
	title.Position = UDim2.fromOffset(4, 2)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextSize = 12
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = spec.name
	title.Parent = bg

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Name = "Status"
	statusLabel.Size = UDim2.new(1, -8, 0, 14)
	statusLabel.Position = UDim2.fromOffset(4, 15)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.Code
	statusLabel.TextSize = 10
	statusLabel.TextColor3 = Color3.fromRGB(203, 213, 225)
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Text = `{spec.maxHp}/{spec.maxHp} HP`
	statusLabel.Parent = bg

	local barBg = Instance.new("Frame")
	barBg.Name = "BarBg"
	barBg.Size = UDim2.new(1, -8, 0, 6)
	barBg.Position = UDim2.fromOffset(4, 32)
	barBg.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	barBg.BorderSizePixel = 0
	barBg.Parent = bg

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = slotColor
	fill.BorderSizePixel = 0
	fill.Parent = barBg

	return fill, statusLabel
end

local function buildWeapon(
	model: Model,
	chassis: BasePart,
	spec: Types.RobotSpec,
	w: number,
	h: number,
	l: number
): WeaponBuildResult
	local accent = spec.accentColor
	local steelColor = Color3.fromRGB(185, 195, 210)
	local darkSteel = Color3.fromRGB(65, 72, 85)

	local weaponPart: Part
	local baseC0: CFrame
	local secondaryWeaponMotor: Motor6D? = nil
	local secondaryWeaponBaseC0: CFrame? = nil
	local flameEmitter: ParticleEmitter? = nil
	local flameLight: PointLight? = nil
	local dashEmitter: ParticleEmitter? = nil

	if spec.weaponType == "vert_spinner" then
		if spec.id == "shakal_s" then
			-- Tall saw disc at front (-Z)
			local discRadius = math.max(0.75, h * 0.95)
			weaponPart = makePart(
				"Weapon",
				Vector3.new(0.24, discRadius * 2, discRadius * 2),
				steelColor,
				Enum.Material.Metal,
				model,
				Enum.PartType.Cylinder
			)
			baseC0 = CFrame.new(0, h * 0.35, -l * 0.52)
			weaponPart.CFrame = chassis.CFrame * baseC0
			local tooth = makePart("SawTooth", Vector3.new(0.28, discRadius * 2.15, 0.28), accent, Enum.Material.Neon, model)
			tooth.CanCollide = false
			tooth.Massless = true
			tooth.CFrame = weaponPart.CFrame
			createWeld(weaponPart, tooth, "WeaponChildWeld")
		elseif spec.id == "sokol_ts" then
			-- Twin vertical spinner discs on a shared front axle
			local discD = math.max(0.68, h * 0.98)
			weaponPart = makePart(
				"Weapon",
				Vector3.new(w * 0.72, 0.20, 0.20),
				darkSteel,
				Enum.Material.Metal,
				model
			)
			baseC0 = CFrame.new(0, h * 0.14, -l * 0.50)
			weaponPart.CFrame = chassis.CFrame * baseC0
			for _, side in { -1, 1 } do
				local disc = makePart(
					`TwinDisc{side}`,
					Vector3.new(0.20, discD, discD),
					steelColor,
					Enum.Material.Metal,
					model,
					Enum.PartType.Cylinder
				)
				disc.CanCollide = false
				disc.Massless = true
				disc.CFrame = weaponPart.CFrame * CFrame.new(side * (w * 0.28), 0, 0)
				createWeld(weaponPart, disc, "WeaponChildWeld")

				local tooth = makePart(
					`TwinTooth{side}`,
					Vector3.new(0.24, discD * 1.18, 0.18),
					accent,
					Enum.Material.Neon,
					model
				)
				tooth.CanCollide = false
				tooth.Massless = true
				tooth.CFrame = disc.CFrame
				createWeld(weaponPart, tooth, "WeaponChildWeld")
			end
		elseif spec.id == "bite_force" then
			-- 4WD vertical bar spinner + 4 front wedgelets
			for _, fx in { -w * 0.36, -w * 0.20, w * 0.20, w * 0.36 } do
				local fork = makePart("BiteFork", Vector3.new(0.16, 0.12, l * 0.28), darkSteel, Enum.Material.Metal, model)
				fork.CanCollide = false
				fork.Massless = true
				fork.CFrame = chassis.CFrame * CFrame.new(fx, -h * 0.34, -l * 0.58) * CFrame.Angles(math.rad(-10), 0, 0)
				createWeld(chassis, fork, "PartWeld")
			end
			local barH = math.max(1.2, h * 1.45)
			weaponPart = makePart("Weapon", Vector3.new(0.24, barH, 0.34), steelColor, Enum.Material.Metal, model)
			baseC0 = CFrame.new(0, h * 0.18, -l * 0.50)
			weaponPart.CFrame = chassis.CFrame * baseC0
			for _, side in { -1, 1 } do
				local tip = makePart(`BiteTip{side}`, Vector3.new(0.28, 0.26, 0.42), accent, Enum.Material.Neon, model)
				tip.CanCollide = false
				tip.Massless = true
				tip.CFrame = weaponPart.CFrame * CFrame.new(0, side * (barH * 0.42), 0)
				createWeld(weaponPart, tip, "WeaponChildWeld")
			end
		elseif spec.id == "huge" then
			-- Tall vertical blade mounted in central narrow chassis slot
			for _, ex in { -w * 0.08, w * 0.08 } do
				local eye = makePart("HugeEye", Vector3.new(0.22, 0.22, 0.12), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, model, Enum.PartType.Cylinder)
				eye.CanCollide = false
				eye.Massless = true
				eye.CFrame = chassis.CFrame * CFrame.new(ex, h * 0.34, -l * 0.48) * CFrame.Angles(0, math.pi / 2, 0)
				createWeld(chassis, eye, "PartWeld")
			end
			local bladeH = math.max(1.8, h * 1.45)
			weaponPart = makePart("Weapon", Vector3.new(0.16, bladeH, 0.36), steelColor, Enum.Material.Metal, model)
			baseC0 = CFrame.new(0, -h * 0.08, -l * 0.52)
			weaponPart.CFrame = chassis.CFrame * baseC0
			for _, side in { -1, 1 } do
				local tip = makePart(`HugeTip{side}`, Vector3.new(0.20, 0.28, 0.44), accent, Enum.Material.Neon, model)
				tip.CanCollide = false
				tip.Massless = true
				tip.CFrame = weaponPart.CFrame * CFrame.new(0, side * (bladeH * 0.44), 0)
				createWeld(weaponPart, tip, "WeaponChildWeld")
			end
		elseif spec.id == "ala_too_e" then
			-- Fast eggbeater twin-bar frame
			weaponPart = makePart(
				"Weapon",
				Vector3.new(w * 0.62, h * 0.65, h * 0.65),
				accent,
				Enum.Material.Metal,
				model
			)
			baseC0 = CFrame.new(0, h * 0.12, -l * 0.52)
			weaponPart.CFrame = chassis.CFrame * baseC0
			local bar = makePart("EggbeaterTooth", Vector3.new(w * 0.68, h * 0.95, 0.24), steelColor, Enum.Material.Metal, model)
			bar.CanCollide = false
			bar.Massless = true
			bar.CFrame = weaponPart.CFrame
			createWeld(weaponPart, bar, "WeaponChildWeld")
		else
			-- Vertical drum spinner (bars_v)
			local drumD = math.max(0.7, h * 0.85)
			weaponPart = makePart(
				"Weapon",
				Vector3.new(w * 0.66, drumD, drumD),
				accent,
				Enum.Material.Metal,
				model,
				Enum.PartType.Cylinder
			)
			baseC0 = CFrame.new(0, h * 0.08, -l * 0.50)
			weaponPart.CFrame = chassis.CFrame * baseC0
			local toothBar = makePart("DrumTooth", Vector3.new(w * 0.70, drumD * 1.18, 0.22), steelColor, Enum.Material.Metal, model)
			toothBar.CanCollide = false
			toothBar.Massless = true
			toothBar.CFrame = weaponPart.CFrame
			createWeld(weaponPart, toothBar, "WeaponChildWeld")
		end
	elseif spec.weaponType == "horiz_spinner" then
		if spec.fullBody360 then
			-- Full-body 360 shell / ring spinner (taifun_fs / vihr_rs)
			local isLightRing = spec.id == "vihr_rs"
			local shellRadius = math.max(w, l) * (if isLightRing then 0.56 else 0.55)
			local shellHeight = h * (if isLightRing then 0.38 else 0.52)
			local shellColor = if isLightRing then Color3.fromRGB(45, 28, 74) else Color3.fromRGB(58, 34, 92)
			weaponPart = makePart(
				"Weapon",
				Vector3.new(shellHeight, shellRadius * 2, shellRadius * 2),
				shellColor,
				Enum.Material.Metal,
				model,
				Enum.PartType.Cylinder
			)
			baseC0 = CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.pi / 2)
			weaponPart.CFrame = chassis.CFrame * baseC0
			for i = 0, 3 do
				local ang = (i * math.pi) / 2
				local tooth = makePart("ShellTooth", Vector3.new(0.32, 0.36, 0.36), accent, Enum.Material.Neon, model)
				tooth.CanCollide = false
				tooth.Massless = true
				tooth.CFrame = chassis.CFrame * CFrame.new(math.cos(ang) * shellRadius, 0.05, math.sin(ang) * shellRadius)
				createWeld(weaponPart, tooth, "WeaponChildWeld")
			end
		elseif spec.id == "grom_oh" or spec.id == "tombstone" then
			local isTomb = spec.id == "tombstone"
			local turretHub = makePart(
				if isTomb then "TombMount" else "OverheadHub",
				Vector3.new(0.65, h * 0.45, 0.65),
				darkSteel,
				Enum.Material.Metal,
				model,
				Enum.PartType.Cylinder
			)
			turretHub.CanCollide = false
			turretHub.Massless = true
			local hubZ = if isTomb then -l * 0.52 else -l * 0.12
			local hubY = if isTomb then h * 0.06 else h * 0.44
			turretHub.CFrame = chassis.CFrame * CFrame.new(0, hubY, hubZ) * CFrame.Angles(0, 0, math.pi / 2)
			createWeld(chassis, turretHub, "PartWeld")

			local barLen = w * (if isTomb then 1.14 else 1.38)
			weaponPart = makePart(
				"Weapon",
				Vector3.new(barLen, 0.20, 0.44),
				steelColor,
				Enum.Material.Metal,
				model
			)
			baseC0 = CFrame.new(0, if isTomb then h * 0.08 else h * 0.62, hubZ)
			weaponPart.CFrame = chassis.CFrame * baseC0
			for _, side in { -1, 1 } do
				local tip = makePart("OverheadTip", Vector3.new(0.38, 0.26, 0.54), accent, Enum.Material.Neon, model)
				tip.CanCollide = false
				tip.Massless = true
				tip.CFrame = weaponPart.CFrame * CFrame.new(side * (barLen * 0.46), 0, 0)
				createWeld(weaponPart, tip, "WeaponChildWeld")
			end
		else
			-- Horizontal undercutter bar (tulpar_h)
			local barLen = w * 1.12
			weaponPart = makePart(
				"Weapon",
				Vector3.new(barLen, 0.16, 0.34),
				steelColor,
				Enum.Material.Metal,
				model
			)
			baseC0 = CFrame.new(0, -h * 0.22, -l * 0.54)
			weaponPart.CFrame = chassis.CFrame * baseC0
			for _, side in { -1, 1 } do
				local tip = makePart("BarTip", Vector3.new(0.28, 0.2, 0.42), accent, Enum.Material.Neon, model)
				tip.CanCollide = false
				tip.Massless = true
				tip.CFrame = weaponPart.CFrame * CFrame.new(side * (barLen * 0.46), 0, 0)
				createWeld(weaponPart, tip, "WeaponChildWeld")
			end
		end
	elseif spec.weaponType == "flipper" then
		-- Hinged flipper arm pivoted near top-front
		weaponPart = makePart(
			"Weapon",
			Vector3.new(w * 0.72, 0.16, l * 0.65),
			accent,
			Enum.Material.Metal,
			model
		)
		baseC0 = CFrame.new(0, h * 0.18, -l * 0.28)
		weaponPart.CFrame = chassis.CFrame * baseC0
		local scoop = makePart("FlipperLip", Vector3.new(w * 0.78, 0.12, 0.45), steelColor, Enum.Material.Metal, model)
		scoop.CanCollide = false
		scoop.Massless = true
		scoop.CFrame = weaponPart.CFrame * CFrame.new(0, -0.05, -l * 0.32)
		createWeld(weaponPart, scoop, "WeaponChildWeld")
	elseif spec.weaponType == "wedge" then
		-- Heavy angled wedge plate at front
		weaponPart = makePart(
			"Weapon",
			Vector3.new(w * 1.04, 0.18, l * 0.46),
			steelColor,
			Enum.Material.DiamondPlate,
			model
		)
		baseC0 = CFrame.new(0, -h * 0.22, -l * 0.48) * CFrame.Angles(math.rad(-22), 0, 0)
		weaponPart.CFrame = chassis.CFrame * baseC0
		local edge = makePart("WedgeEdge", Vector3.new(w * 1.06, 0.10, 0.24), accent, Enum.Material.Neon, model)
		edge.CanCollide = false
		edge.Massless = true
		edge.CFrame = weaponPart.CFrame * CFrame.new(0, 0, -l * 0.20)
		createWeld(weaponPart, edge, "WeaponChildWeld")
	elseif spec.weaponType == "hammersaw" then
		if spec.id == "sawblaze" then
			for _, fx in { -w * 0.30, 0, w * 0.30 } do
				local fork = makePart("SawFork", Vector3.new(0.18, 0.10, l * 0.32), darkSteel, Enum.Material.Metal, model)
				fork.CanCollide = false
				fork.Massless = true
				fork.CFrame = chassis.CFrame * CFrame.new(fx, -h * 0.36, -l * 0.58) * CFrame.Angles(math.rad(-8), 0, 0)
				createWeld(chassis, fork, "PartWeld")
			end
		end
		-- Articulated overhead arm with spinning circular saw disc at the tip
		weaponPart = makePart(
			"Weapon",
			Vector3.new(0.24, h * 0.85, 0.28),
			darkSteel,
			Enum.Material.Metal,
			model
		)
		baseC0 = CFrame.new(0, h * 0.55, l * 0.10)
		weaponPart.CFrame = chassis.CFrame * baseC0

		local forearm = makePart("HammersawForearm", Vector3.new(0.22, 0.22, l * 0.52), steelColor, Enum.Material.Metal, model)
		forearm.CanCollide = false
		forearm.Massless = true
		forearm.CFrame = weaponPart.CFrame * CFrame.new(0, h * 0.40, -l * 0.22)
		createWeld(weaponPart, forearm, "WeaponChildWeld")

		local sawRadius = math.max(0.55, h * 0.72)
		local sawDisc = makePart(
			"SawDisc",
			Vector3.new(0.18, sawRadius * 2, sawRadius * 2),
			steelColor,
			Enum.Material.Metal,
			model,
			Enum.PartType.Cylinder
		)
		sawDisc.CanCollide = false
		sawDisc.Massless = true
		local secC0 = CFrame.new(0, h * 0.42, -l * 0.46)
		sawDisc.CFrame = weaponPart.CFrame * secC0

		local sawTooth = makePart("HammersawTooth", Vector3.new(0.22, sawRadius * 2.15, 0.22), accent, Enum.Material.Neon, model)
		sawTooth.CanCollide = false
		sawTooth.Massless = true
		sawTooth.CFrame = sawDisc.CFrame
		createWeld(sawDisc, sawTooth, "WeaponChildWeld")

		local secMotor = Instance.new("Motor6D")
		secMotor.Name = "SecondaryWeaponMotor"
		secMotor.Part0 = weaponPart
		secMotor.Part1 = sawDisc
		secMotor.C0 = secC0
		secMotor.C1 = CFrame.new()
		secMotor.Parent = weaponPart

		secondaryWeaponMotor = secMotor
		secondaryWeaponBaseC0 = secC0
	elseif spec.weaponType == "lifter_spinner" then
		-- Whiplash: long rear-hinged lifting arm + front vertical spinner disc
		for _, fx in { -w * 0.28, w * 0.28 } do
			local fork = makePart("WhipFork", Vector3.new(0.16, 0.10, l * 0.24), darkSteel, Enum.Material.Metal, model)
			fork.CanCollide = false
			fork.Massless = true
			fork.CFrame = chassis.CFrame * CFrame.new(fx, -h * 0.34, -l * 0.56) * CFrame.Angles(math.rad(-8), 0, 0)
			createWeld(chassis, fork, "PartWeld")
		end

		weaponPart = makePart("Weapon", Vector3.new(0.34, 0.20, l * 0.78), accent, Enum.Material.Metal, model)
		baseC0 = CFrame.new(0, h * 0.44, l * 0.20)
		weaponPart.CFrame = chassis.CFrame * baseC0

		local armBridge = makePart("WhipArmFront", Vector3.new(0.42, 0.16, l * 0.74), darkSteel, Enum.Material.Metal, model)
		armBridge.CanCollide = false
		armBridge.Massless = true
		armBridge.CFrame = weaponPart.CFrame * CFrame.new(0, 0, -l * 0.34)
		createWeld(weaponPart, armBridge, "WeaponChildWeld")

		local discRadius = math.max(0.48, h * 0.56)
		local whipDisc = makePart(
			"SawDisc",
			Vector3.new(0.14, discRadius * 2, discRadius * 2),
			steelColor,
			Enum.Material.Metal,
			model,
			Enum.PartType.Cylinder
		)
		whipDisc.CanCollide = false
		whipDisc.Massless = true
		local secC0 = CFrame.new(0, 0.04, -l * 0.72)
		whipDisc.CFrame = weaponPart.CFrame * secC0

		local whipTooth = makePart("WhipDiscTooth", Vector3.new(0.18, discRadius * 2.15, 0.18), accent, Enum.Material.Neon, model)
		whipTooth.CanCollide = false
		whipTooth.Massless = true
		whipTooth.CFrame = whipDisc.CFrame
		createWeld(whipDisc, whipTooth, "WeaponChildWeld")

		local secMotor = Instance.new("Motor6D")
		secMotor.Name = "SecondaryWeaponMotor"
		secMotor.Part0 = weaponPart
		secMotor.Part1 = whipDisc
		secMotor.C0 = secC0
		secMotor.C1 = CFrame.new()
		secMotor.Parent = weaponPart

		secondaryWeaponMotor = secMotor
		secondaryWeaponBaseC0 = secC0
	elseif spec.weaponType == "punch_drum" then
		-- Tantrum: center guide rails + retractable punching drum spinner
		for _, side in { -1, 1 } do
			local rail = makePart(`PunchRail{side}`, Vector3.new(0.12, 0.14, l * 0.62), darkSteel, Enum.Material.Metal, model)
			rail.CanCollide = false
			rail.Massless = true
			rail.CFrame = chassis.CFrame * CFrame.new(side * (w * 0.14), h * 0.25, -l * 0.12)
			createWeld(chassis, rail, "PartWeld")
		end

		local drumD = math.max(0.68, h * 0.85)
		weaponPart = makePart(
			"Weapon",
			Vector3.new(w * 0.24, drumD, drumD),
			steelColor,
			Enum.Material.Metal,
			model,
			Enum.PartType.Cylinder
		)
		baseC0 = CFrame.new(0, h * 0.22, -l * 0.16)
		weaponPart.CFrame = chassis.CFrame * baseC0

		local toothBar = makePart("PunchDrumTooth", Vector3.new(w * 0.28, drumD * 1.18, 0.20), accent, Enum.Material.Neon, model)
		toothBar.CanCollide = false
		toothBar.Massless = true
		toothBar.CFrame = weaponPart.CFrame
		createWeld(weaponPart, toothBar, "WeaponChildWeld")
	elseif spec.weaponType == "crusher" then
		-- Fixed lower catching prongs + hinged upper hydraulic crushing jaw
		for _, side in { -1, 1 } do
			local lowerProng = makePart(
				`LowerFork{side}`,
				Vector3.new(0.26, 0.16, l * 0.56),
				steelColor,
				Enum.Material.DiamondPlate,
				model
			)
			lowerProng.CanCollide = false
			lowerProng.Massless = true
			lowerProng.CFrame = chassis.CFrame * CFrame.new(side * (w * 0.26), -h * 0.28, -l * 0.56)
			createWeld(chassis, lowerProng, "PartWeld")
		end

		weaponPart = makePart(
			"Weapon",
			Vector3.new(0.32, 0.24, l * 0.68),
			darkSteel,
			Enum.Material.Metal,
			model
		)
		baseC0 = CFrame.new(0, h * 0.52, -l * 0.16) * CFrame.Angles(math.rad(28), 0, 0)
		weaponPart.CFrame = chassis.CFrame * baseC0

		local jawTip = makePart("CrusherBeak", Vector3.new(0.26, h * 0.72, 0.26), accent, Enum.Material.Metal, model)
		jawTip.CanCollide = false
		jawTip.Massless = true
		jawTip.CFrame = weaponPart.CFrame * CFrame.new(0, -h * 0.28, -l * 0.34)
		createWeld(weaponPart, jawTip, "WeaponChildWeld")
	elseif spec.weaponType == "lifter" then
		-- Wide twin-prong lifting fork pivoted low at front
		weaponPart = makePart(
			"Weapon",
			Vector3.new(w * 0.86, 0.18, 0.24),
			darkSteel,
			Enum.Material.Metal,
			model
		)
		baseC0 = CFrame.new(0, -h * 0.05, -l * 0.22)
		weaponPart.CFrame = chassis.CFrame * baseC0
		for _, side in { -1, 1 } do
			local prong = makePart(
				`LifterProng{side}`,
				Vector3.new(0.24, 0.14, l * 0.68),
				steelColor,
				Enum.Material.Metal,
				model
			)
			prong.CanCollide = false
			prong.Massless = true
			prong.CFrame = weaponPart.CFrame * CFrame.new(side * (w * 0.34), -0.06, -l * 0.32)
			createWeld(weaponPart, prong, "WeaponChildWeld")

			local tip = makePart(`LifterTip{side}`, Vector3.new(0.26, 0.12, 0.22), accent, Enum.Material.Neon, model)
			tip.CanCollide = false
			tip.Massless = true
			tip.CFrame = weaponPart.CFrame * CFrame.new(side * (w * 0.34), -0.06, -l * 0.64)
			createWeld(weaponPart, tip, "WeaponChildWeld")
		end
	elseif spec.weaponType == "flamethrower" then
		-- Front wedge + dual flame nozzles + FlameEmitter
		weaponPart = makePart(
			"Weapon",
			Vector3.new(w * 0.96, 0.16, l * 0.38),
			steelColor,
			Enum.Material.Metal,
			model
		)
		baseC0 = CFrame.new(0, -h * 0.20, -l * 0.46) * CFrame.Angles(math.rad(-20), 0, 0)
		weaponPart.CFrame = chassis.CFrame * baseC0

		for _, side in { -1, 1 } do
			local nozzle = makePart(
				`FlameNozzle{side}`,
				Vector3.new(0.18, 0.18, 0.42),
				darkSteel,
				Enum.Material.Metal,
				model,
				Enum.PartType.Cylinder
			)
			nozzle.CanCollide = false
			nozzle.Massless = true
			nozzle.CFrame = chassis.CFrame * CFrame.new(side * (w * 0.18), h * 0.24, -l * 0.50) * CFrame.Angles(0, math.pi / 2, 0)
			createWeld(chassis, nozzle, "PartWeld")
		end

		local flameAtt = Instance.new("Attachment")
		flameAtt.Name = "FlameAttachment"
		flameAtt.Position = Vector3.new(0, h * 0.24, -l * 0.56)
		flameAtt.Parent = chassis

		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "FlameEmitter"
		emitter.Enabled = false
		emitter.EmissionDirection = Enum.NormalId.Front
		emitter.Rate = 75
		emitter.Lifetime = NumberRange.new(0.22, 0.42)
		emitter.Speed = NumberRange.new(18, 28)
		emitter.SpreadAngle = Vector2.new(14, 14)
		emitter.LightEmission = 1
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.5, 0.85),
			NumberSequenceKeypoint.new(1, 1.3),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(0.7, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 245, 160)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 130, 20)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(185, 35, 10)),
		})
		emitter.Parent = flameAtt

		local fLight = Instance.new("PointLight")
		fLight.Name = "FlameLight"
		fLight.Color = Color3.fromRGB(255, 145, 40)
		fLight.Brightness = 3.5
		fLight.Range = 14
		fLight.Enabled = false
		fLight.Parent = flameAtt

		flameEmitter = emitter
		flameLight = fLight
	elseif spec.weaponType == "dash_ram" then
		-- Aerodynamic front spear / battering lance + rear boost thruster emitter
		weaponPart = makePart(
			"Weapon",
			Vector3.new(0.28, 0.22, l * 0.45),
			steelColor,
			Enum.Material.Metal,
			model
		)
		baseC0 = CFrame.new(0, 0, -l * 0.52)
		weaponPart.CFrame = chassis.CFrame * baseC0

		local spearTip = makePart("RamSpearTip", Vector3.new(0.36, 0.28, 0.38), accent, Enum.Material.Neon, model)
		spearTip.CanCollide = false
		spearTip.Massless = true
		spearTip.CFrame = weaponPart.CFrame * CFrame.new(0, 0, -l * 0.24)
		createWeld(weaponPart, spearTip, "WeaponChildWeld")

		local dashAtt = Instance.new("Attachment")
		dashAtt.Name = "DashAttachment"
		dashAtt.Position = Vector3.new(0, 0, l * 0.54)
		dashAtt.Parent = chassis

		local dEmitter = Instance.new("ParticleEmitter")
		dEmitter.Name = "DashEmitter"
		dEmitter.Enabled = false
		dEmitter.EmissionDirection = Enum.NormalId.Back
		dEmitter.Rate = 0
		dEmitter.Lifetime = NumberRange.new(0.18, 0.32)
		dEmitter.Speed = NumberRange.new(14, 24)
		dEmitter.SpreadAngle = Vector2.new(18, 18)
		dEmitter.LightEmission = 1
		dEmitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55),
			NumberSequenceKeypoint.new(1, 0.05),
		})
		dEmitter.Color = ColorSequence.new(Color3.fromRGB(255, 245, 130), accent)
		dEmitter.Parent = dashAtt

		dashEmitter = dEmitter
	else
		-- Hammer / axe overhead arm (molot_h)
		weaponPart = makePart(
			"Weapon",
			Vector3.new(0.22, h * 0.95, 0.22),
			steelColor,
			Enum.Material.Metal,
			model
		)
		baseC0 = CFrame.new(0, h * 0.65, 0)
		weaponPart.CFrame = chassis.CFrame * baseC0
		local head = makePart("HammerHead", Vector3.new(0.45, 0.45, 0.85), accent, Enum.Material.Metal, model)
		head.CanCollide = false
		head.Massless = true
		head.CFrame = weaponPart.CFrame * CFrame.new(0, h * 0.48, -0.25)
		createWeld(weaponPart, head, "WeaponChildWeld")
	end

	weaponPart.CanCollide = false
	weaponPart.Massless = true

	local motor = Instance.new("Motor6D")
	motor.Name = "WeaponMotor"
	motor.Part0 = chassis
	motor.Part1 = weaponPart
	motor.C0 = baseC0
	motor.C1 = CFrame.new()
	motor.Parent = chassis

	return {
		weaponPart = weaponPart,
		weaponMotor = motor,
		weaponBaseC0 = baseC0,
		secondaryWeaponMotor = secondaryWeaponMotor,
		secondaryWeaponBaseC0 = secondaryWeaponBaseC0,
		flameEmitter = flameEmitter,
		flameLight = flameLight,
		dashEmitter = dashEmitter,
	}
end

local function buildProceduralRobot(
	model: Model,
	slot: Types.SlotId,
	spec: Types.RobotSpec
): SpawnedRobot
	local scale = Config.MetersToStuds
	local w = spec.dimensions.width * scale
	local h = spec.dimensions.height * scale
	local l = spec.dimensions.length * scale
	local slotColor = Types.SLOT_COLORS[slot]

	local chassisW = if spec.highClearance then w * 0.28 else w
	local chassisH = if spec.highClearance then h * 0.50 else h

	local chassis = makePart(
		"Chassis",
		Vector3.new(chassisW, chassisH, l),
		Color3.fromRGB(36, 42, 52),
		Enum.Material.Metal,
		model
	)
	chassis.CustomPhysicalProperties = PhysicalProperties.new(3.5, 0.02, 0.18, 100, 0.5)
	model.PrimaryPart = chassis

	-- Bright front marker & top stripe so orientation is unmistakable
	local frontStripe = makePart(
		"FrontMarker",
		Vector3.new(chassisW * 0.86, 0.12, 0.32),
		slotColor,
		Enum.Material.Neon,
		model
	)
	frontStripe.CanCollide = false
	frontStripe.Massless = true
	frontStripe.CFrame = chassis.CFrame * CFrame.new(0, chassisH * 0.5 + 0.04, -l * 0.40)
	createWeld(chassis, frontStripe, "TrimWeld")

	local topTrim = makePart(
		"AccentTrim",
		Vector3.new(chassisW * 0.32, 0.08, l * 0.60),
		spec.accentColor,
		Enum.Material.SmoothPlastic,
		model
	)
	topTrim.CanCollide = false
	topTrim.Massless = true
	topTrim.CFrame = chassis.CFrame * CFrame.new(0, chassisH * 0.5 + 0.03, 0)
	createWeld(chassis, topTrim, "TrimWeld")

	local wheels: { BasePart } = {}
	local detachableParts: { BasePart } = {}

	local armorThickness = if spec.weightClass == "heavy"
		then 0.24
		elseif spec.weightClass == "light" then 0.11
		else 0.16

	if spec.highClearance then
		-- HUGE: long cross-axle, rear anti-wheelie tail & 2 giant detachable spoked wheels
		local mainAxle = makePart("HugeAxle", Vector3.new(w * 0.96, 0.24, 0.24), Color3.fromRGB(55, 65, 81), Enum.Material.Metal, model)
		mainAxle.CanCollide = false
		mainAxle.Massless = true
		mainAxle.CFrame = chassis.CFrame * CFrame.new(0, 0.15, 0)
		createWeld(chassis, mainAxle, "PartWeld")

		local tail = makePart("HugeTail", Vector3.new(0.45, 0.16, l * 0.45), Color3.fromRGB(55, 65, 81), Enum.Material.Metal, model)
		tail.CanCollide = true
		tail.Massless = true
		tail.CFrame = chassis.CFrame * CFrame.new(0, -chassisH * 0.45, l * 0.55) * CFrame.Angles(math.rad(28), 0, 0)
		createWeld(chassis, tail, "PartWeld")

		local giantRadius = 1.60
		for _, sideSpec in { { name = "Detach_WheelL", sx = -w * 0.48 }, { name = "Detach_WheelR", sx = w * 0.48 } } do
			local gWheel = makePart(
				sideSpec.name,
				Vector3.new(0.22, giantRadius * 2, giantRadius * 2),
				Color3.fromRGB(230, 236, 245),
				Enum.Material.SmoothPlastic,
				model,
				Enum.PartType.Cylinder
			)
			gWheel.CanCollide = true
			gWheel.Massless = true
			gWheel:SetAttribute("Detachable", true)
			gWheel.CFrame = chassis.CFrame * CFrame.new(sideSpec.sx, 0.15, 0)
			createWeld(chassis, gWheel, "ArmorWeld")
			table.insert(wheels, gWheel)
			table.insert(detachableParts, gWheel)
		end

		local hugeArmor = {
			{
				name = "Detach_RearBumper",
				size = Vector3.new(chassisW * 0.88, chassisH * 0.62, armorThickness + 0.02),
				offset = Vector3.new(0, 0, l * 0.52),
				color = slotColor,
			},
			{
				name = "Detach_TopArmor",
				size = Vector3.new(chassisW * 0.78, armorThickness * 0.75, l * 0.54),
				offset = Vector3.new(0, chassisH * 0.5 + 0.08, 0),
				color = spec.accentColor,
			},
		}
		for _, aSpec in hugeArmor do
			local plate = makePart(aSpec.name, aSpec.size, aSpec.color, Enum.Material.Metal, model)
			plate.CanCollide = true
			plate.Massless = true
			plate:SetAttribute("Detachable", true)
			plate.CFrame = chassis.CFrame * CFrame.new(aSpec.offset)
			createWeld(chassis, plate, "ArmorWeld")
			table.insert(detachableParts, plate)
		end
	else
		-- Standard wheels (2 big rear wheels for Tombstone, 4 wheels for others)
		local wheelRadius = if spec.id == "tombstone" then math.max(0.45, h * 0.54) else math.max(0.28, h * 0.42)
		local wheelOffsets = if spec.id == "tombstone"
			then {
				Vector3.new(-w * 0.54, -h * 0.05, l * 0.28),
				Vector3.new(w * 0.54, -h * 0.05, l * 0.28),
			}
			else {
				Vector3.new(-w * 0.52, -h * 0.22, -l * 0.32),
				Vector3.new(w * 0.52, -h * 0.22, -l * 0.32),
				Vector3.new(-w * 0.52, -h * 0.22, l * 0.32),
				Vector3.new(w * 0.52, -h * 0.22, l * 0.32),
			}
		for idx, offset in wheelOffsets do
			local wheel = makePart(
				`Wheel{idx}`,
				Vector3.new(if spec.id == "tombstone" then 0.40 else 0.26, wheelRadius * 2, wheelRadius * 2),
				Color3.fromRGB(18, 20, 24),
				Enum.Material.Rubber,
				model,
				Enum.PartType.Cylinder
			)
			wheel.CanCollide = false
			wheel.Massless = true
			wheel.CFrame = chassis.CFrame * CFrame.new(offset)
			createWeld(chassis, wheel, "WheelWeld")
			table.insert(wheels, wheel)

			if spec.omniDrive then
				local rollerRing = makePart(
					`OmniRim{idx}`,
					Vector3.new(0.28, wheelRadius * 2.12, 0.14),
					spec.accentColor,
					Enum.Material.Metal,
					model
				)
				rollerRing.CanCollide = false
				rollerRing.Massless = true
				rollerRing.CFrame = wheel.CFrame * CFrame.Angles(math.rad(35), 0, 0)
				createWeld(wheel, rollerRing, "WheelChildWeld")
			end
		end

		local armorSpecs: { { name: string, size: Vector3, offset: Vector3, color: Color3 } } = {
			{
				name = "LeftArmor",
				size = Vector3.new(armorThickness, h * 0.72, l * 0.62),
				offset = Vector3.new(-w * 0.52, 0.05, 0),
				color = spec.accentColor,
			},
			{
				name = "RightArmor",
				size = Vector3.new(armorThickness, h * 0.72, l * 0.62),
				offset = Vector3.new(w * 0.52, 0.05, 0),
				color = spec.accentColor,
			},
			{
				name = "RearBumper",
				size = Vector3.new(w * 0.88, h * 0.62, armorThickness + 0.02),
				offset = Vector3.new(0, 0, l * 0.52),
				color = slotColor,
			},
			{
				name = "TopArmor",
				size = Vector3.new(w * 0.74, armorThickness * 0.75, l * 0.56),
				offset = Vector3.new(0, h * 0.5 + 0.08, l * 0.06),
				color = Color3.fromRGB(71, 85, 105),
			},
		}
		for _, aSpec in armorSpecs do
			local plate = makePart(aSpec.name, aSpec.size, aSpec.color, Enum.Material.Metal, model)
			plate.CanCollide = true
			plate.Massless = true
			plate:SetAttribute("Detachable", true)
			plate.CFrame = chassis.CFrame * CFrame.new(aSpec.offset)
			createWeld(chassis, plate, "ArmorWeld")
			table.insert(detachableParts, plate)
		end
	end

	local weaponResult = buildWeapon(model, chassis, spec, chassisW, chassisH, l)
	local smokeEmitter, sparkEmitter = attachEmitters(chassis)
	local hpBarFill, statusLabel = attachHudBillboard(chassis, spec, slotColor)

	return {
		model = model,
		chassis = chassis,
		weaponPart = weaponResult.weaponPart,
		weaponMotor = weaponResult.weaponMotor,
		weaponBaseC0 = weaponResult.weaponBaseC0,
		secondaryWeaponMotor = weaponResult.secondaryWeaponMotor,
		secondaryWeaponBaseC0 = weaponResult.secondaryWeaponBaseC0,
		flameEmitter = weaponResult.flameEmitter,
		flameLight = weaponResult.flameLight,
		dashEmitter = weaponResult.dashEmitter,
		wheels = wheels,
		detachableParts = detachableParts,
		smokeEmitter = smokeEmitter,
		sparkEmitter = sparkEmitter,
		hpBarFill = hpBarFill,
		statusLabel = statusLabel,
		slot = slot,
		spec = spec,
	}
end

local function buildFromImportedModel(
	template: Model,
	slot: Types.SlotId,
	spec: Types.RobotSpec
): SpawnedRobot?
	local clone = template:Clone()
	clone.Name = `Robot_{slot}_{spec.id}`

	local chassis: BasePart? = clone.PrimaryPart
	if not chassis then
		local namedChassis = clone:FindFirstChild("Chassis")
		if namedChassis and namedChassis:IsA("BasePart") then
			chassis = namedChassis
		end
	end
	if not chassis then
		for _, desc in clone:GetDescendants() do
			if desc:IsA("BasePart") then
				chassis = desc
				break
			end
		end
	end
	if not chassis then
		clone:Destroy()
		return nil
	end
	clone.PrimaryPart = chassis
	if not chassis.CustomPhysicalProperties then
		chassis.CustomPhysicalProperties = PhysicalProperties.new(3.5, 0.02, 0.18, 100, 0.5)
	end

	local weaponObj = clone:FindFirstChild("Weapon", true)
	local weaponPart: BasePart? = if weaponObj and weaponObj:IsA("BasePart") then weaponObj else nil
	local motorObj = clone:FindFirstChild("WeaponMotor", true)
	local weaponMotor: Motor6D? = if motorObj and motorObj:IsA("Motor6D") then motorObj else nil
	local weaponBaseC0: CFrame? = if weaponMotor then weaponMotor.C0 else nil

	local secMotorObj = clone:FindFirstChild("SecondaryWeaponMotor", true)
	local secondaryWeaponMotor: Motor6D? = if secMotorObj and secMotorObj:IsA("Motor6D") then secMotorObj else nil
	local secondaryWeaponBaseC0: CFrame? = if secondaryWeaponMotor then secondaryWeaponMotor.C0 else nil

	local flameEmObj = clone:FindFirstChild("FlameEmitter", true)
	local flameEmitter: ParticleEmitter? = if flameEmObj and flameEmObj:IsA("ParticleEmitter") then flameEmObj else nil

	local flameLtObj = clone:FindFirstChild("FlameLight", true)
	local flameLight: PointLight? = if flameLtObj and flameLtObj:IsA("PointLight") then flameLtObj else nil

	local dashEmObj = clone:FindFirstChild("DashEmitter", true)
	local dashEmitter: ParticleEmitter? = if dashEmObj and dashEmObj:IsA("ParticleEmitter") then dashEmObj else nil

	local detachableParts: { BasePart } = {}
	for _, desc in clone:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = false
			if desc ~= chassis then
				desc.Massless = true
			end
			if desc == weaponPart then
				desc.CanCollide = false
			end
			local isDetach = desc:GetAttribute("Detachable") == true or string.sub(desc.Name, 1, 7) == "Detach_"
			if isDetach then
				desc:SetAttribute("Detachable", true)
				desc.CanCollide = true
				table.insert(detachableParts, desc)
			end
			if desc ~= chassis and desc ~= weaponPart then
				local hasJoint = false
				for _, child in desc:GetChildren() do
					if child:IsA("WeldConstraint") or child:IsA("Motor6D") then
						hasJoint = true
						break
					end
				end
				if not hasJoint then
					local weldName = if isDetach then "ArmorWeld" else "PartWeld"
					createWeld(chassis, desc, weldName)
				end
			end
		end
	end

	local smokeEmitter, sparkEmitter = attachEmitters(chassis)
	local hpBarFill, statusLabel = attachHudBillboard(chassis, spec, Types.SLOT_COLORS[slot])

	return {
		model = clone,
		chassis = chassis,
		weaponPart = weaponPart,
		weaponMotor = weaponMotor,
		weaponBaseC0 = weaponBaseC0,
		secondaryWeaponMotor = secondaryWeaponMotor,
		secondaryWeaponBaseC0 = secondaryWeaponBaseC0,
		flameEmitter = flameEmitter,
		flameLight = flameLight,
		dashEmitter = dashEmitter,
		wheels = {},
		detachableParts = detachableParts,
		smokeEmitter = smokeEmitter,
		sparkEmitter = sparkEmitter,
		hpBarFill = hpBarFill,
		statusLabel = statusLabel,
		slot = slot,
		spec = spec,
	}
end

function RobotSpawner.spawn(
	slot: Types.SlotId,
	robotId: string,
	positionStuds: Vector3,
	yawRad: number,
	parent: Instance?
): SpawnedRobot
	local spec = RobotCatalog.getRobotSpecById(robotId)
	local container, _ = getRobotsContainer()

	local spawned: SpawnedRobot? = nil
	local modelsFolder = ReplicatedStorage:FindFirstChild("RobotModels")
	if modelsFolder then
		local template = modelsFolder:FindFirstChild(spec.modelName)
		if template and template:IsA("Model") then
			spawned = buildFromImportedModel(template, slot, spec)
		end
	end

	if not spawned then
		local model = Instance.new("Model")
		model.Name = `Robot_{slot}_{spec.id}`
		spawned = buildProceduralRobot(model, slot, spec)
	end

	local result = spawned :: SpawnedRobot
	local model = result.model
	model:SetAttribute("Slot", slot)
	model:SetAttribute("RobotId", spec.id)
	model:SetAttribute("RobotName", spec.name)
	model:SetAttribute("HP", spec.maxHp)
	model:SetAttribute("MaxHP", spec.maxHp)
	model:SetAttribute("WeaponRpm", 0)
	model:SetAttribute("WeaponEnergyJ", 0)
	model:SetAttribute("Inverted", false)
	model:SetAttribute("Failsafe", false)

	local hStuds = spec.dimensions.height * Config.MetersToStuds
	local yOffset = if spec.highClearance then 1.80 else hStuds * 0.5 + 0.35
	local spawnCFrame = CFrame.new(positionStuds.X, positionStuds.Y + yOffset, positionStuds.Z)
		* CFrame.Angles(0, yawRad + math.pi, 0)

	model.Parent = parent or container
	model:PivotTo(spawnCFrame)

	pcall(function()
		result.chassis:SetNetworkOwner(nil)
	end)

	return result
end

function RobotSpawner.detachPart(spawned: SpawnedRobot, impulseDir: Vector3, preferredPrefix: string?): BasePart?
	local count = #spawned.detachableParts
	if count == 0 then
		return nil
	end

	local idx = math.random(1, count)
	if preferredPrefix then
		local prefixLen = #preferredPrefix
		local matches: { number } = {}
		for i, p in spawned.detachableParts do
			if string.sub(p.Name, 1, prefixLen) == preferredPrefix then
				table.insert(matches, i)
			end
		end
		if #matches > 0 then
			idx = matches[math.random(1, #matches)]
		end
	end
	local part = table.remove(spawned.detachableParts, idx)
	if not part or not part.Parent then
		return nil
	end

	for _, child in part:GetChildren() do
		if child:IsA("WeldConstraint") or child:IsA("Weld") then
			child:Destroy()
		end
	end

	local _, debrisFolder = getRobotsContainer()
	part.Massless = false
	part.CanCollide = true
	part.Parent = debrisFolder

	local dir = if impulseDir.Magnitude > 0.01 then impulseDir.Unit else Vector3.new(1, 0.5, 0).Unit
	part.AssemblyLinearVelocity = Vector3.new(dir.X * 18, math.max(12, math.abs(dir.Y) * 14 + 14), dir.Z * 18)
	part.AssemblyAngularVelocity = Vector3.new(
		(math.random() - 0.5) * 22,
		(math.random() - 0.5) * 22,
		(math.random() - 0.5) * 22
	)

	return part
end

function RobotSpawner.clearDebris(): ()
	local _, debrisFolder = getRobotsContainer()
	for _, child in debrisFolder:GetChildren() do
		child:Destroy()
	end
end

return table.freeze(RobotSpawner)
