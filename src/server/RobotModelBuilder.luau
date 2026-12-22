--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))

export type BuiltModelResult = {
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
	boostEmitter: ParticleEmitter?,
	weaponGlowLight: PointLight?,
	weaponTrail: Trail?,
	wheels: { BasePart },
	detachableParts: { BasePart },
	smokeEmitter: ParticleEmitter?,
	sparkEmitter: ParticleEmitter?,
	hpBarFill: Frame?,
	heatBarFill: Frame?,
	statusLabel: TextLabel?,
	slot: Types.SlotId,
	spec: Types.RobotSpec,
}

type WeaponBuildResult = {
	weaponPart: BasePart,
	sawDisc: BasePart?,
	weaponMotor: Motor6D,
	weaponBaseC0: CFrame,
	secondaryWeaponMotor: Motor6D?,
	secondaryWeaponBaseC0: CFrame?,
	flameEmitter: ParticleEmitter?,
	flameLight: PointLight?,
	dashEmitter: ParticleEmitter?,
}

local RobotModelBuilder = {}

-- Colors
local GUNMETAL = Color3.fromRGB(36, 41, 50)
local DARK_STEEL = Color3.fromRGB(24, 28, 34)
local MID_STEEL = Color3.fromRGB(64, 72, 86)
local BRUSHED_STEEL = Color3.fromRGB(186, 196, 212)
local HARDENED_TIP = Color3.fromRGB(224, 232, 242)
local TITANIUM = Color3.fromRGB(110, 120, 134)
local RUBBER = Color3.fromRGB(18, 20, 24)
local BRASS = Color3.fromRGB(185, 148, 72)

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

-- Unrotated WedgePart slopes DOWN toward -Z (robot forward) and vertical face is at +Z.
local function makeWedge(
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): WedgePart
	local wedge = Instance.new("WedgePart")
	wedge.Name = name
	wedge.Size = size
	wedge.Color = color
	wedge.Material = material
	wedge.TopSurface = Enum.SurfaceType.Smooth
	wedge.BottomSurface = Enum.SurfaceType.Smooth
	wedge.Anchored = false
	wedge.Parent = parent
	return wedge
end

local function weldDecor(chassis: BasePart, part: BasePart, relCFrame: CFrame, weldName: string?): BasePart
	part.CanCollide = false
	part.Massless = true
	part.CFrame = chassis.CFrame * relCFrame
	createWeld(chassis, part, weldName or "DecorWeld")
	return part
end

-- In Roblox, a Cylinder's symmetry axis is ALWAYS local X (length = Size.X, diameter = Size.Y = Size.Z).
local function makeCylinderX(
	name: string,
	length: number,
	diameter: number,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): Part
	return makePart(name, Vector3.new(length, diameter, diameter), color, material, parent, Enum.PartType.Cylinder)
end

local function makeCylinderY(
	name: string,
	height: number,
	diameter: number,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): Part
	return makePart(name, Vector3.new(height, diameter, diameter), color, material, parent, Enum.PartType.Cylinder)
end

local function makeCylinderZ(
	name: string,
	length: number,
	diameter: number,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): Part
	return makePart(name, Vector3.new(length, diameter, diameter), color, material, parent, Enum.PartType.Cylinder)
end

local CYL_Y_ROT = CFrame.Angles(0, 0, math.pi / 2)
local CYL_Z_ROT = CFrame.Angles(0, math.pi / 2, 0)

-- Creates a Motor6D whose pivot is at the true mechanical hinge point.
local function createHingedMotor(
	name: string,
	part0: BasePart,
	part1: BasePart,
	hingeWorldCF: CFrame
): (Motor6D, CFrame)
	local c0 = part0.CFrame:ToObjectSpace(hingeWorldCF)
	local c1 = part1.CFrame:ToObjectSpace(hingeWorldCF)
	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = part0
	motor.Part1 = part1
	motor.C0 = c0
	motor.C1 = c1
	motor.Parent = part0
	return motor, c0
end

local function attachEmitters(chassis: BasePart): (ParticleEmitter, ParticleEmitter, ParticleEmitter)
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

	local boostAtt = Instance.new("Attachment")
	boostAtt.Name = "BoostAttachment"
	boostAtt.Position = Vector3.new(0, 0.12, chassis.Size.Z * 0.54)
	boostAtt.Parent = chassis

	local boostEmitter = Instance.new("ParticleEmitter")
	boostEmitter.Name = "BoostEmitter"
	boostEmitter.Enabled = false
	boostEmitter.EmissionDirection = Enum.NormalId.Back
	boostEmitter.Rate = 48
	boostEmitter.Lifetime = NumberRange.new(0.14, 0.28)
	boostEmitter.Speed = NumberRange.new(16, 26)
	boostEmitter.SpreadAngle = Vector2.new(16, 16)
	boostEmitter.LightEmission = 1
	boostEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(1, 0.04),
	})
	boostEmitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(165, 243, 252)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(56, 189, 248)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(249, 115, 22)),
	})
	boostEmitter.Parent = boostAtt

	return smoke, sparks, boostEmitter
end

local function attachWeaponGlowLight(weaponPart: BasePart?, accentColor: Color3): PointLight?
	if not weaponPart then
		return nil
	end
	local existing = weaponPart:FindFirstChild("WeaponGlowLight")
	if existing and existing:IsA("PointLight") then
		return existing
	end
	local light = Instance.new("PointLight")
	light.Name = "WeaponGlowLight"
	light.Color = accentColor
	light.Brightness = 0
	light.Range = 8
	light.Enabled = false
	light.Parent = weaponPart
	return light
end

local function attachWeaponTrail(
	targetPart: BasePart?,
	accentColor: Color3,
	weaponType: Types.WeaponType?
): Trail?
	if not targetPart then
		return nil
	end
	local existing = targetPart:FindFirstChild("WeaponTrail")
	if existing and existing:IsA("Trail") then
		return existing
	end

	local s = targetPart.Size
	local att0Pos: Vector3
	local att1Pos: Vector3
	if
		weaponType == "vert_spinner"
		or weaponType == "punch_drum"
		or weaponType == "hammersaw"
		or weaponType == "lifter_spinner"
	then
		local r = math.max(s.Y, s.Z) * 0.5
		if r < 0.35 then
			r = 0.44
		end
		att0Pos = Vector3.new(0, r * 0.98, 0)
		att1Pos = Vector3.new(0, r * 0.52, 0)
	elseif weaponType == "horiz_spinner" then
		if s.X >= s.Y and s.X >= s.Z then
			local r = s.X * 0.5
			att0Pos = Vector3.new(r * 0.98, 0, 0)
			att1Pos = Vector3.new(r * 0.52, 0, 0)
		else
			local r = math.max(s.Y, s.Z) * 0.5
			att0Pos = Vector3.new(0, r * 0.98, 0)
			att1Pos = Vector3.new(0, r * 0.72, 0)
		end
	else
		local offsetVec: Vector3
		if s.X >= s.Y and s.X >= s.Z then
			offsetVec = Vector3.new(s.X * 0.48, 0, 0)
		elseif s.Y >= s.Z then
			offsetVec = Vector3.new(0, s.Y * 0.48, 0)
		else
			offsetVec = Vector3.new(0, 0, s.Z * 0.48)
		end
		att0Pos = offsetVec
		att1Pos = -offsetVec
	end

	local att0 = Instance.new("Attachment")
	att0.Name = "TrailAtt0"
	att0.Position = att0Pos
	att0.Parent = targetPart

	local att1 = Instance.new("Attachment")
	att1.Name = "TrailAtt1"
	att1.Position = att1Pos
	att1.Parent = targetPart

	local trail = Instance.new("Trail")
	trail.Name = "WeaponTrail"
	trail.Attachment0 = att0
	trail.Attachment1 = att1
	trail.FaceCamera = true
	trail.LightEmission = 1
	trail.Lifetime = 0.16
	trail.MinLength = 0.08
	trail.Enabled = false
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.45, accentColor),
		ColorSequenceKeypoint.new(1, accentColor),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Parent = targetPart
	return trail
end

local function attachHudBillboard(chassis: BasePart, spec: Types.RobotSpec, slotColor: Color3): (Frame, TextLabel, Frame)
	local gui = Instance.new("BillboardGui")
	gui.Name = "RobotOverheadHud"
	gui.Adornee = chassis
	gui.Size = UDim2.fromOffset(158, 48)
	gui.StudsOffset = Vector3.new(0, chassis.Size.Y * 0.5 + 2.1, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 130
	gui.Parent = chassis

	local bg = Instance.new("Frame")
	bg.Name = "Card"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(12, 18, 32)
	bg.BackgroundTransparency = 0.16
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 7)
	corner.Parent = bg

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.fromRGB(28, 38, 60), Color3.fromRGB(10, 14, 24))
	grad.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = slotColor
	stroke.Thickness = 1.6
	stroke.Transparency = 0.15
	stroke.Parent = bg

	local leftAccent = Instance.new("Frame")
	leftAccent.Name = "TeamAccent"
	leftAccent.Size = UDim2.new(0, 3, 1, -10)
	leftAccent.Position = UDim2.fromOffset(4, 5)
	leftAccent.BackgroundColor3 = slotColor
	leftAccent.BorderSizePixel = 0
	leftAccent.Parent = bg
	local accCorner = Instance.new("UICorner")
	accCorner.CornerRadius = UDim.new(1, 0)
	accCorner.Parent = leftAccent

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, -16, 0, 16)
	title.Position = UDim2.fromOffset(11, 3)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 12
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = spec.name
	title.Parent = bg

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Name = "Status"
	statusLabel.Size = UDim2.new(1, -16, 0, 13)
	statusLabel.Position = UDim2.fromOffset(11, 17)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.Code
	statusLabel.TextSize = 10
	statusLabel.TextColor3 = Color3.fromRGB(203, 213, 225)
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Text = `{spec.maxHp}/{spec.maxHp} HP`
	statusLabel.Parent = bg

	local barBg = Instance.new("Frame")
	barBg.Name = "BarBg"
	barBg.Size = UDim2.new(1, -16, 0, 7)
	barBg.Position = UDim2.fromOffset(11, 32)
	barBg.BackgroundColor3 = Color3.fromRGB(25, 34, 50)
	barBg.BorderSizePixel = 0
	barBg.Parent = bg
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(1, 0)
	barCorner.Parent = barBg

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = slotColor
	fill.BorderSizePixel = 0
	fill.Parent = barBg
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = fill

	local heatBg = Instance.new("Frame")
	heatBg.Name = "HeatBg"
	heatBg.Size = UDim2.new(1, -16, 0, 3)
	heatBg.Position = UDim2.fromOffset(11, 41)
	heatBg.BackgroundColor3 = Color3.fromRGB(20, 26, 40)
	heatBg.BorderSizePixel = 0
	heatBg.Parent = bg

	local heatFill = Instance.new("Frame")
	heatFill.Name = "HeatFill"
	heatFill.Size = UDim2.fromScale(0, 1)
	heatFill.BackgroundColor3 = Color3.fromRGB(56, 189, 248)
	heatFill.BorderSizePixel = 0
	heatFill.Parent = heatBg

	return fill, statusLabel, heatFill
end

-- Adds multi-tooth carbide teeth around a vertical circular disc spinning around local X.
local function buildSawDiscWithTeeth(
	model: Model,
	discName: string,
	radius: number,
	thickness: number,
	toothCount: number,
	accent: Color3,
	worldCF: CFrame,
	weldTo: BasePart?
): Part
	local disc = makeCylinderX(discName, thickness, radius * 2, BRUSHED_STEEL, Enum.Material.Metal, model)
	disc.CanCollide = false
	disc.Massless = true
	disc.CFrame = worldCF
	if weldTo then
		createWeld(weldTo, disc, "WeaponChildWeld")
	end

	-- Inner lightening ring / dark steel hub
	local hub = makeCylinderX(`{discName}Hub`, thickness + 0.06, radius * 0.62, DARK_STEEL, Enum.Material.Metal, model)
	hub.CanCollide = false
	hub.Massless = true
	hub.CFrame = worldCF
	createWeld(disc, hub, "WeaponChildWeld")

	-- Center bolt nut
	local bolt = makeCylinderX(`{discName}Bolt`, thickness + 0.14, radius * 0.24, BRASS, Enum.Material.Metal, model)
	bolt.CanCollide = false
	bolt.Massless = true
	bolt.CFrame = worldCF
	createWeld(disc, bolt, "WeaponChildWeld")

	-- Angled radial saw teeth around YZ rim
	for i = 0, toothCount - 1 do
		local ang = (i * math.pi * 2) / toothCount
		local r = radius * 0.96
		local toothLen = radius * 0.34
		local tooth = makeWedge(
			`{discName}Tooth{i + 1}`,
			Vector3.new(thickness + 0.03, toothLen, toothLen * 0.85),
			if i % 2 == 0 then accent else HARDENED_TIP,
			if i % 2 == 0 then Enum.Material.Neon else Enum.Material.Metal,
			model
		)
		tooth.CanCollide = false
		tooth.Massless = true
		tooth.CFrame = worldCF
			* CFrame.new(0, math.cos(ang) * r, math.sin(ang) * r)
			* CFrame.Angles(ang, 0, 0)
		createWeld(disc, tooth, "WeaponChildWeld")
	end

	return disc
end

-- Adds realistic multi-part wheel (rubber tire + alloy rim + hubcap + spokes/omni rollers).
local function buildDetailedWheel(
	model: Model,
	chassis: BasePart,
	name: string,
	width: number,
	radius: number,
	offset: Vector3,
	accent: Color3,
	isOmni: boolean
): Part
	local wheel = makeCylinderX(name, width, radius * 2, RUBBER, Enum.Material.Rubber, model)
	wheel.CanCollide = false
	wheel.Massless = true
	wheel:SetAttribute("WheelSide", if offset.X < 0 then "Left" else "Right")
	wheel.CFrame = chassis.CFrame * CFrame.new(offset)
	createWeld(chassis, wheel, "WheelWeld")

	local rim = makeCylinderX(`{name}_Rim`, width + 0.03, radius * 1.18, TITANIUM, Enum.Material.Metal, wheel)
	rim.CanCollide = false
	rim.Massless = true
	rim.CFrame = wheel.CFrame
	createWeld(wheel, rim, "WheelChildWeld")

	local hub = makeCylinderX(`{name}_Hub`, width + 0.08, radius * 0.42, DARK_STEEL, Enum.Material.Metal, wheel)
	hub.CanCollide = false
	hub.Massless = true
	hub.CFrame = wheel.CFrame
	createWeld(wheel, hub, "WheelChildWeld")

	if isOmni then
		for i = 0, 5 do
			local ang = (i * math.pi * 2) / 6
			local roller = makeCylinderZ(
				`{name}_Roller{i + 1}`,
				width * 1.12,
				radius * 0.34,
				accent,
				Enum.Material.Metal,
				wheel
			)
			roller.CanCollide = false
			roller.Massless = true
			roller.CFrame = wheel.CFrame
				* CFrame.new(0, math.cos(ang) * radius * 0.86, math.sin(ang) * radius * 0.86)
				* CFrame.Angles(ang, 0, math.rad(35))
				* CYL_Z_ROT
			createWeld(wheel, roller, "WheelChildWeld")
		end
	else
		-- 2 cross-spokes for realistic wheel depth
		for _, rotX in { 0, math.pi / 2 } do
			local spoke = makePart(`{name}_Spoke`, Vector3.new(width + 0.05, radius * 1.14, radius * 0.18), accent, Enum.Material.Metal, wheel)
			spoke.CanCollide = false
			spoke.Massless = true
			spoke.CFrame = wheel.CFrame * CFrame.Angles(rotX, 0, 0)
			createWeld(wheel, spoke, "WheelChildWeld")
		end
	end

	return wheel
end

-- Sculpted chassis detailing so robots look like real combat machines rather than plain boxes.
local function detailChassis(
	model: Model,
	chassis: BasePart,
	spec: Types.RobotSpec,
	slotColor: Color3,
	w: number,
	h: number,
	l: number
): ()
	local accent = spec.accentColor
	local bodyMat = if spec.weightClass == "heavy" then Enum.Material.DiamondPlate else Enum.Material.Metal
	local plateTint = if spec.weightClass == "heavy"
		then Color3.fromRGB(48, 54, 66)
		elseif spec.weightClass == "light" then Color3.fromRGB(42, 48, 60)
		else Color3.fromRGB(40, 46, 56)

	-- Sloped front armored cowling (unless fullBody360 covers perimeter)
	if not spec.fullBody360 and not spec.highClearance then
		local noseSlope = makeWedge("FrontCowling", Vector3.new(w * 0.94, h * 0.56, l * 0.24), plateTint, bodyMat, model)
		weldDecor(chassis, noseSlope, CFrame.new(0, h * 0.16, -l * 0.44))

		-- Twin angled side armor skirts
		for _, side in { -1, 1 } do
			local skirt = makeWedge(`SideSkirt{side}`, Vector3.new(l * 0.72, h * 0.54, 0.20), plateTint, bodyMat, model)
			local rotY = if side == -1 then math.pi / 2 else -math.pi / 2
			weldDecor(chassis, skirt, CFrame.new(side * (w * 0.5 + 0.08), -h * 0.12, 0) * CFrame.Angles(0, rotY, 0))

			-- Upper beveled shoulder rail
			local rail = makePart(`SideRail{side}`, Vector3.new(0.14, 0.10, l * 0.78), accent, Enum.Material.Metal, model)
			weldDecor(chassis, rail, CFrame.new(side * (w * 0.44), h * 0.52, 0))
		end
	end

	-- Recessed top deck / cooling louver ribs
	local deckPlate = makePart("TopDeck", Vector3.new(w * 0.76, 0.06, l * 0.64), DARK_STEEL, Enum.Material.Metal, model)
	weldDecor(chassis, deckPlate, CFrame.new(0, h * 0.5 + 0.02, l * 0.04))

	local ribCount = if spec.weightClass == "heavy" then 5 else 3
	for i = 1, ribCount do
		local t = (i - (ribCount + 1) * 0.5) / math.max(1, ribCount)
		local rib = makePart(`CoolingRib{i}`, Vector3.new(w * 0.52, 0.07, 0.10), MID_STEEL, Enum.Material.Metal, model)
		weldDecor(chassis, rib, CFrame.new(0, h * 0.5 + 0.05, l * 0.06 + t * l * 0.46))
	end

	-- Bright front slot LED bar (unmistakable forward -Z indicator)
	local frontLed = makePart("FrontMarker", Vector3.new(w * 0.78, 0.10, 0.18), slotColor, Enum.Material.Neon, model)
	weldDecor(chassis, frontLed, CFrame.new(0, h * 0.5 + 0.06, -l * 0.36))

	-- Accent chevron trim on hood
	local hoodTrim = makePart("AccentTrim", Vector3.new(w * 0.24, 0.08, l * 0.52), accent, Enum.Material.SmoothPlastic, model)
	weldDecor(chassis, hoodTrim, CFrame.new(0, h * 0.5 + 0.06, l * 0.04))

	-- Rear armored bulkhead & dual heat-sink exhausts
	local rearBulk = makeWedge("RearSlope", Vector3.new(w * 0.88, h * 0.48, l * 0.16), plateTint, bodyMat, model)
	weldDecor(chassis, rearBulk, CFrame.new(0, h * 0.20, l * 0.46) * CFrame.Angles(0, math.pi, 0))

	for _, side in { -1, 1 } do
		local exhaust = makeCylinderZ(`RearExhaust{side}`, 0.22, 0.22, DARK_STEEL, Enum.Material.Metal, model)
		weldDecor(chassis, exhaust, CFrame.new(side * (w * 0.24), h * 0.18, l * 0.54) * CYL_Z_ROT)

		local nozzleGlow = makeCylinderZ(`ExhaustGlow{side}`, 0.06, 0.16, Color3.fromRGB(56, 189, 248), Enum.Material.Neon, model)
		weldDecor(chassis, nozzleGlow, CFrame.new(side * (w * 0.24), h * 0.18, l * 0.64) * CYL_Z_ROT)

		local statusLed = makePart(`RearLed{side}`, Vector3.new(0.24, 0.08, 0.08), slotColor, Enum.Material.Neon, model)
		weldDecor(chassis, statusLed, CFrame.new(side * (w * 0.34), h * 0.44, l * 0.48))

		-- Twin bright front headlights (skip on 360° shells and HUGE angry face)
		if not spec.fullBody360 and not spec.highClearance then
			local headlight = makePart(`Headlight{side}`, Vector3.new(0.22, 0.09, 0.08), Color3.fromRGB(224, 242, 254), Enum.Material.Neon, model)
			weldDecor(chassis, headlight, CFrame.new(side * (w * 0.30), h * 0.22, -l * 0.49))
		end
	end

	-- 4 brass deck bolts for mechanical realism
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local bolt = makeCylinderY(`DeckBolt{sx}_{sz}`, 0.08, 0.10, BRASS, Enum.Material.Metal, model)
			weldDecor(chassis, bolt, CFrame.new(sx * (w * 0.33), h * 0.5 + 0.05, sz * (l * 0.25)) * CYL_Y_ROT)
		end
	end

	-- Neon belly underglow strip & ground bounce light
	local underStrip = makePart("UnderglowStrip", Vector3.new(w * 0.72, 0.06, l * 0.66), slotColor, Enum.Material.Neon, model)
	weldDecor(chassis, underStrip, CFrame.new(0, -h * 0.48, 0))

	local underLight = Instance.new("PointLight")
	underLight.Name = "UnderglowLight"
	underLight.Color = slotColor
	underLight.Brightness = 1.65
	underLight.Range = 11
	underLight.Parent = underStrip

	-- Protective roll-bar arch on low-profile non-overhead bots
	if
		not spec.fullBody360
		and not spec.highClearance
		and spec.weaponType ~= "hammer"
		and spec.weaponType ~= "hammersaw"
		and spec.weaponType ~= "crusher"
		and spec.weaponType ~= "lifter_spinner"
		and spec.weaponType ~= "flipper"
		and spec.id ~= "grom_oh"
	then
		for _, side in { -1, 1 } do
			local post = makePart(`RollPost{side}`, Vector3.new(0.10, 0.34, 0.12), TITANIUM, Enum.Material.Metal, model)
			weldDecor(chassis, post, CFrame.new(side * (w * 0.30), h * 0.5 + 0.18, l * 0.24))
		end
		local cross = makePart("RollBar", Vector3.new(w * 0.66, 0.10, 0.12), accent, Enum.Material.Metal, model)
		weldDecor(chassis, cross, CFrame.new(0, h * 0.5 + 0.34, l * 0.24))
	end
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
	local weaponPart: BasePart
	local sawDiscOut: BasePart? = nil
	local weaponMotor: Motor6D
	local baseC0: CFrame
	local secondaryWeaponMotor: Motor6D? = nil
	local secondaryWeaponBaseC0: CFrame? = nil
	local flameEmitter: ParticleEmitter? = nil
	local flameLight: PointLight? = nil
	local dashEmitter: ParticleEmitter? = nil

	if spec.weaponType == "vert_spinner" then
		-- Helper for twin side weapon stanchions + tapered front wedgelets
		local function addSpinnerStanchions(spanX: number, centerY: number, centerZ: number, towerH: number): ()
			for _, side in { -1, 1 } do
				local stanchion = makePart(
					`WeaponStanchion{side}`,
					Vector3.new(0.16, towerH, l * 0.30),
					MID_STEEL,
					Enum.Material.Metal,
					model
				)
				weldDecor(chassis, stanchion, CFrame.new(side * spanX, centerY, centerZ + l * 0.08))

				local bearingCap = makeCylinderX(`BearingCap{side}`, 0.22, 0.30, BRASS, Enum.Material.Metal, model)
				weldDecor(chassis, bearingCap, CFrame.new(side * (spanX + 0.04), centerY, centerZ))

				local frontFork = makeWedge(
					`SpinnerFork{side}`,
					Vector3.new(0.18, h * 0.30, l * 0.32),
					TITANIUM,
					Enum.Material.Metal,
					model
				)
				weldDecor(chassis, frontFork, CFrame.new(side * (spanX + 0.16), -h * 0.36, -l * 0.54))
			end
		end

		if spec.id == "shakal_s" then
			local discRadius = math.max(0.82, h * 1.0)
			local centerCF = chassis.CFrame * CFrame.new(0, h * 0.34, -l * 0.50)
			addSpinnerStanchions(0.24, h * 0.24, -l * 0.50, discRadius * 1.15)
			weaponPart = buildSawDiscWithTeeth(model, "Weapon", discRadius, 0.22, 8, accent, centerCF, nil)
			weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, centerCF)
		elseif spec.id == "sokol_ts" then
			local discRadius = math.max(0.38, h * 0.52)
			local centerCF = chassis.CFrame * CFrame.new(0, h * 0.14, -l * 0.52)
			weaponPart = makeCylinderX("Weapon", w * 0.78, 0.22, DARK_STEEL, Enum.Material.Metal, model)
			weaponPart.CFrame = centerCF
			for _, side in { -1, 1 } do
				buildSawDiscWithTeeth(
					model,
					`TwinDisc{side}`,
					discRadius,
					0.18,
					6,
					accent,
					centerCF * CFrame.new(side * (w * 0.28), 0, 0),
					weaponPart
				)
			end
			local noseWedge = makeWedge("CenterNose", Vector3.new(w * 0.28, h * 0.42, l * 0.28), MID_STEEL, Enum.Material.Metal, model)
			weldDecor(chassis, noseWedge, CFrame.new(0, -h * 0.28, -l * 0.52))
			weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, centerCF)
		elseif spec.id == "bite_force" then
			-- 4 tapered ground-scraping wedgelets + heavy vertical kinetic bar
			for _, fx in { -w * 0.38, -w * 0.22, w * 0.22, w * 0.38 } do
				local fork = makeWedge("BiteFork", Vector3.new(0.16, h * 0.24, l * 0.36), TITANIUM, Enum.Material.Metal, model)
				weldDecor(chassis, fork, CFrame.new(fx, -h * 0.38, -l * 0.62))
			end
			local centerCF = chassis.CFrame * CFrame.new(0, h * 0.20, -l * 0.50)
			addSpinnerStanchions(0.28, h * 0.18, -l * 0.50, h * 0.92)
			local barH = math.max(1.25, h * 1.48)
			weaponPart = makePart("Weapon", Vector3.new(0.24, barH, 0.36), BRUSHED_STEEL, Enum.Material.Metal, model)
			weaponPart.CFrame = centerCF
			local hub = makeCylinderX("BarHub", 0.32, 0.44, DARK_STEEL, Enum.Material.Metal, model)
			hub.CanCollide = false
			hub.Massless = true
			hub.CFrame = centerCF
			createWeld(weaponPart, hub, "WeaponChildWeld")
			for _, side in { -1, 1 } do
				local tip = makeWedge(`BiteTip{side}`, Vector3.new(0.28, 0.30, 0.42), accent, Enum.Material.Neon, model)
				tip.CanCollide = false
				tip.Massless = true
				local rotX = if side == 1 then 0 else math.pi
				tip.CFrame = centerCF * CFrame.new(0, side * (barH * 0.44), 0) * CFrame.Angles(rotX, 0, 0)
				createWeld(weaponPart, tip, "WeaponChildWeld")
			end
			weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, centerCF)
		elseif spec.id == "huge" then
			-- Iconic angry eyes on forward -Z face + long counterbalanced vertical blade
			for _, ex in { -w * 0.24, w * 0.24 } do
				local eye = makeCylinderZ("HugeEye", 0.14, 0.28, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, model)
				weldDecor(chassis, eye, CFrame.new(ex, h * 0.30, -l * 0.50) * CYL_Z_ROT)

				local pupil = makeCylinderZ("HugePupil", 0.16, 0.11, Color3.fromRGB(15, 18, 24), Enum.Material.SmoothPlastic, model)
				weldDecor(chassis, pupil, CFrame.new(ex, h * 0.28, -l * 0.51) * CYL_Z_ROT)

				local brow = makePart("HugeBrow", Vector3.new(0.32, 0.08, 0.10), Color3.fromRGB(15, 18, 24), Enum.Material.SmoothPlastic, model)
				local browAngle = if ex < 0 then math.rad(-22) else math.rad(22)
				weldDecor(chassis, brow, CFrame.new(ex, h * 0.42, -l * 0.52) * CFrame.Angles(0, 0, browAngle))
			end
			local bladeH = math.max(1.9, h * 1.6)
			local centerCF = chassis.CFrame * CFrame.new(0, -h * 0.04, -l * 0.54)
			weaponPart = makePart("Weapon", Vector3.new(0.18, bladeH, 0.36), BRUSHED_STEEL, Enum.Material.Metal, model)
			weaponPart.CFrame = centerCF
			local hub = makeCylinderX("HugeHub", 0.30, 0.42, DARK_STEEL, Enum.Material.Metal, model)
			hub.CanCollide = false
			hub.Massless = true
			hub.CFrame = centerCF
			createWeld(weaponPart, hub, "WeaponChildWeld")
			for _, side in { -1, 1 } do
				local tip = makeWedge(`HugeTip{side}`, Vector3.new(0.22, 0.34, 0.48), accent, Enum.Material.Neon, model)
				tip.CanCollide = false
				tip.Massless = true
				tip.CFrame = centerCF * CFrame.new(0, side * (bladeH * 0.46), 0) * CFrame.Angles(if side == 1 then 0 else math.pi, 0, 0)
				createWeld(weaponPart, tip, "WeaponChildWeld")
			end
			weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, centerCF)
		elseif spec.id == "ala_too_e" then
			-- Skeletal eggbeater twin-bar cage between side rings
			local drumW = w * 0.58
			local drumD = math.max(0.72, h * 0.90)
			local centerCF = chassis.CFrame * CFrame.new(0, h * 0.14, -l * 0.52)
			addSpinnerStanchions(drumW * 0.5 + 0.10, h * 0.14, -l * 0.52, h * 0.78)
			weaponPart = makeCylinderX("Weapon", drumW, 0.24, DARK_STEEL, Enum.Material.Metal, model)
			weaponPart.CFrame = centerCF
			for _, side in { -1, 1 } do
				local ring = makeCylinderX(`EggRing{side}`, 0.12, drumD, accent, Enum.Material.Metal, model)
				ring.CanCollide = false
				ring.Massless = true
				ring.CFrame = centerCF * CFrame.new(side * (drumW * 0.46), 0, 0)
				createWeld(weaponPart, ring, "WeaponChildWeld")

				local beater = makePart(`EggBeater{side}`, Vector3.new(drumW * 0.94, 0.16, 0.22), HARDENED_TIP, Enum.Material.Metal, model)
				beater.CanCollide = false
				beater.Massless = true
				beater.CFrame = centerCF * CFrame.new(0, side * (drumD * 0.44), 0)
				createWeld(weaponPart, beater, "WeaponChildWeld")
			end
			weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, centerCF)
		else
			-- Heavy grooved drum spinner (bars_v, minotaur)
			local drumW = w * 0.62
			local drumD = math.max(0.76, h * 0.92)
			local centerCF = chassis.CFrame * CFrame.new(0, h * 0.12, -l * 0.50)
			addSpinnerStanchions(drumW * 0.5 + 0.10, h * 0.12, -l * 0.50, h * 0.80)
			weaponPart = makeCylinderX("Weapon", drumW, drumD, accent, Enum.Material.Metal, model)
			weaponPart.CFrame = centerCF
			for _, side in { -1, 1 } do
				local tooth = makeWedge(`DrumTooth{side}`, Vector3.new(drumW * 0.88, 0.24, 0.28), HARDENED_TIP, Enum.Material.Metal, model)
				tooth.CanCollide = false
				tooth.Massless = true
				tooth.CFrame = centerCF * CFrame.new(0, side * (drumD * 0.48), 0) * CFrame.Angles(if side == 1 then 0 else math.pi, 0, 0)
				createWeld(weaponPart, tooth, "WeaponChildWeld")
			end
			local beltPulley = makeCylinderX("BeltPulley", 0.12, drumD * 0.55, DARK_STEEL, Enum.Material.Rubber, model)
			beltPulley.CanCollide = false
			beltPulley.Massless = true
			beltPulley.CFrame = centerCF * CFrame.new(drumW * 0.52, 0, 0)
			createWeld(weaponPart, beltPulley, "WeaponChildWeld")
			weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, centerCF)
		end
	elseif spec.weaponType == "horiz_spinner" then
		if spec.fullBody360 then
			-- Beveled 360° full-body shell / ring spinner (taifun_fs, vihr_rs)
			local isLightRing = spec.id == "vihr_rs"
			local shellRadius = math.max(w, l) * (if isLightRing then 0.56 else 0.55)
			local shellHeight = h * (if isLightRing then 0.36 else 0.54)
			local shellColor = if isLightRing then Color3.fromRGB(48, 30, 78) else Color3.fromRGB(60, 36, 94)
			local centerCF = chassis.CFrame * CFrame.new(0, 0.04, 0) * CYL_Y_ROT
			weaponPart = makeCylinderY("Weapon", shellHeight, shellRadius * 2, shellColor, Enum.Material.Metal, model)
			weaponPart.CFrame = centerCF

			local cap = makeCylinderY("ShellCap", 0.12, shellRadius * 1.48, DARK_STEEL, Enum.Material.DiamondPlate, model)
			cap.CanCollide = false
			cap.Massless = true
			cap.CFrame = chassis.CFrame * CFrame.new(0, shellHeight * 0.5 + 0.05, 0) * CYL_Y_ROT
			createWeld(weaponPart, cap, "WeaponChildWeld")

			-- 6 radial armor ribs + outer hardened impact teeth
			for i = 0, 5 do
				local ang = (i * math.pi * 2) / 6
				local rx = math.cos(ang) * shellRadius * 0.96
				local rz = math.sin(ang) * shellRadius * 0.96
				local tooth = makeWedge("ShellTooth", Vector3.new(0.28, shellHeight * 0.92, 0.40), accent, Enum.Material.Neon, model)
				tooth.CanCollide = false
				tooth.Massless = true
				tooth.CFrame = chassis.CFrame * CFrame.new(rx, 0.04, rz) * CFrame.Angles(0, -ang, 0)
				createWeld(weaponPart, tooth, "WeaponChildWeld")

				local rib = makePart("ShellRib", Vector3.new(shellRadius * 0.85, 0.08, 0.14), MID_STEEL, Enum.Material.Metal, model)
				rib.CanCollide = false
				rib.Massless = true
				rib.CFrame = chassis.CFrame * CFrame.new(rx * 0.5, shellHeight * 0.5 + 0.09, rz * 0.5) * CFrame.Angles(0, -ang, 0)
				createWeld(weaponPart, rib, "WeaponChildWeld")
			end

			-- Top self-righting fin
			local srimech = makeWedge("SrimechFin", Vector3.new(0.18, h * 0.55, shellRadius * 0.72), accent, Enum.Material.Metal, model)
			srimech.CanCollide = false
			srimech.Massless = true
			srimech.CFrame = chassis.CFrame * CFrame.new(0, shellHeight * 0.5 + h * 0.28, 0)
			createWeld(weaponPart, srimech, "WeaponChildWeld")

			weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, centerCF)
		elseif spec.id == "grom_oh" or spec.id == "tombstone" then
			local isTomb = spec.id == "tombstone"
			local hubZ = if isTomb then -l * 0.52 else -l * 0.08
			local hubY = if isTomb then h * 0.06 else h * 0.58

			if isTomb then
				-- Tubular front A-frame mounting rails
				for _, side in { -1, 1 } do
					local rail = makePart(`TombRail{side}`, Vector3.new(0.18, 0.18, l * 0.44), MID_STEEL, Enum.Material.Metal, model)
					weldDecor(chassis, rail, CFrame.new(side * 0.42, 0.08, -l * 0.42) * CFrame.Angles(0, side * math.rad(16), 0))
				end
			end

			local hub = makeCylinderY(if isTomb then "TombHub" else "OverheadHub", if isTomb then h * 0.52 else h * 0.42, 0.72, DARK_STEEL, Enum.Material.Metal, model)
			weldDecor(chassis, hub, CFrame.new(0, if isTomb then 0.05 else h * 0.42, hubZ) * CYL_Y_ROT)

			local barLen = w * (if isTomb then 1.18 else 1.42)
			local centerCF = chassis.CFrame * CFrame.new(0, hubY, hubZ)
			weaponPart = makePart("Weapon", Vector3.new(barLen, 0.22, 0.46), BRUSHED_STEEL, Enum.Material.Metal, model)
			weaponPart.CFrame = centerCF

			local collar = makeCylinderY("BarCollar", 0.34, 0.62, BRASS, Enum.Material.Metal, model)
			collar.CanCollide = false
			collar.Massless = true
			collar.CFrame = centerCF * CYL_Y_ROT
			createWeld(weaponPart, collar, "WeaponChildWeld")

			for _, side in { -1, 1 } do
				local tip = makeWedge("BarTooth", Vector3.new(0.42, 0.26, 0.58), accent, Enum.Material.Neon, model)
				tip.CanCollide = false
				tip.Massless = true
				local rotY = if side == 1 then 0 else math.pi
				tip.CFrame = centerCF * CFrame.new(side * (barLen * 0.46), 0, 0) * CFrame.Angles(0, rotY, 0)
				createWeld(weaponPart, tip, "WeaponChildWeld")
			end

			weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, centerCF)
		else
			-- Low undercutter horizontal spinner (tulpar_h)
			local hub = makeCylinderY("UndercutterHub", h * 0.52, 0.58, DARK_STEEL, Enum.Material.Metal, model)
			weldDecor(chassis, hub, CFrame.new(0, -h * 0.14, -l * 0.52) * CYL_Y_ROT)

			local barLen = w * 1.16
			local centerCF = chassis.CFrame * CFrame.new(0, -h * 0.24, -l * 0.54)
			weaponPart = makePart("Weapon", Vector3.new(barLen, 0.16, 0.36), BRUSHED_STEEL, Enum.Material.Metal, model)
			weaponPart.CFrame = centerCF

			for _, side in { -1, 1 } do
				local tip = makeWedge("BarTip", Vector3.new(0.32, 0.20, 0.44), accent, Enum.Material.Neon, model)
				tip.CanCollide = false
				tip.Massless = true
				tip.CFrame = centerCF * CFrame.new(side * (barLen * 0.46), 0, 0) * CFrame.Angles(0, if side == 1 then 0 else math.pi, 0)
				createWeld(weaponPart, tip, "WeaponChildWeld")
			end

			weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, centerCF)
		end
	elseif spec.weaponType == "flipper" then
		-- Rear-hinged sloped flipper lid (berkut_f, hydra)
		local lidLen = l * 0.78
		local lidW = w * 0.74
		local hingeWorldCF = chassis.CFrame * CFrame.new(0, h * 0.36, l * 0.18)

		local piston = makeCylinderY("HydraulicPiston", h * 0.56, 0.22, BRUSHED_STEEL, Enum.Material.Metal, model)
		weldDecor(chassis, piston, CFrame.new(0, 0, -l * 0.18) * CFrame.Angles(math.rad(-25), 0, 0) * CYL_Y_ROT)

		weaponPart = makeWedge("Weapon", Vector3.new(lidW, h * 0.34, lidLen), accent, Enum.Material.Metal, model)
		weaponPart.CFrame = hingeWorldCF * CFrame.new(0, -h * 0.08, -lidLen * 0.5)

		local scoop = makeWedge("FlipperLip", Vector3.new(lidW * 1.06, 0.14, 0.48), HARDENED_TIP, Enum.Material.Metal, model)
		scoop.CanCollide = false
		scoop.Massless = true
		scoop.CFrame = weaponPart.CFrame * CFrame.new(0, -h * 0.10, -lidLen * 0.50 - 0.16)
		createWeld(weaponPart, scoop, "WeaponChildWeld")

		weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, hingeWorldCF)
	elseif spec.weaponType == "wedge" then
		-- Heavy AR500 sloped plow wedge with bolted impact ribs (titan_w)
		local hingeWorldCF = chassis.CFrame * CFrame.new(0, -h * 0.10, -l * 0.22)
		weaponPart = makeWedge("Weapon", Vector3.new(w * 1.08, h * 0.78, l * 0.58), TITANIUM, Enum.Material.DiamondPlate, model)
		weaponPart.CFrame = hingeWorldCF * CFrame.new(0, -0.02, -l * 0.28)

		local edge = makePart("WedgeEdge", Vector3.new(w * 1.10, 0.10, 0.22), accent, Enum.Material.Neon, model)
		edge.CanCollide = false
		edge.Massless = true
		edge.CFrame = weaponPart.CFrame * CFrame.new(0, -h * 0.35, -l * 0.30)
		createWeld(weaponPart, edge, "WeaponChildWeld")

		for _, rx in { -w * 0.32, 0, w * 0.32 } do
			local rib = makeWedge("WedgeRib", Vector3.new(0.14, h * 0.76, l * 0.56), DARK_STEEL, Enum.Material.Metal, model)
			rib.CanCollide = false
			rib.Massless = true
			rib.CFrame = weaponPart.CFrame * CFrame.new(rx, 0.04, 0)
			createWeld(weaponPart, rib, "WeaponChildWeld")
		end

		weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, hingeWorldCF)
	elseif spec.weaponType == "hammersaw" then
		-- Articulated rear-pivoted boom arm + dustpan forks + 8-tooth circular saw on SecondaryWeaponMotor
		if spec.id == "sawblaze" then
			for _, fx in { -w * 0.32, 0, w * 0.32 } do
				local fork = makeWedge("SawFork", Vector3.new(0.22, h * 0.26, l * 0.44), TITANIUM, Enum.Material.Metal, model)
				weldDecor(chassis, fork, CFrame.new(fx, -h * 0.36, -l * 0.64))
			end
		end

		local hingeWorldCF = chassis.CFrame * CFrame.new(0, h * 0.44, l * 0.20)
		local cradle = makeCylinderX("ArmCradle", 0.52, 0.42, DARK_STEEL, Enum.Material.Metal, model)
		weldDecor(chassis, cradle, CFrame.new(0, h * 0.44, l * 0.20))

		local armH = h * 0.96
		weaponPart = makePart("Weapon", Vector3.new(0.24, armH, 0.28), MID_STEEL, Enum.Material.Metal, model)
		weaponPart.CFrame = hingeWorldCF * CFrame.new(0, armH * 0.5, 0)

		local forearm = makePart("HammersawForearm", Vector3.new(0.22, 0.22, l * 0.56), DARK_STEEL, Enum.Material.Metal, model)
		forearm.CanCollide = false
		forearm.Massless = true
		forearm.CFrame = hingeWorldCF * CFrame.new(0, armH * 0.92, -l * 0.26)
		createWeld(weaponPart, forearm, "WeaponChildWeld")

		local sawRadius = math.max(0.58, h * 0.74)
		local sawWorldCF = hingeWorldCF * CFrame.new(0, armH * 0.92, -l * 0.54)
		local sawDisc = buildSawDiscWithTeeth(model, "SawDisc", sawRadius, 0.18, 8, accent, sawWorldCF, nil)
		sawDiscOut = sawDisc

		weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, hingeWorldCF)
		secondaryWeaponMotor, secondaryWeaponBaseC0 = createHingedMotor("SecondaryWeaponMotor", weaponPart, sawDisc, sawWorldCF)
	elseif spec.weaponType == "lifter_spinner" then
		-- Whiplash: front wedgelets + rear-pivoted long truss arm + 6-tooth front spinner disc
		for _, fx in { -w * 0.28, w * 0.28 } do
			local fork = makeWedge("WhipFork", Vector3.new(0.18, h * 0.24, l * 0.34), TITANIUM, Enum.Material.Metal, model)
			weldDecor(chassis, fork, CFrame.new(fx, -h * 0.36, -l * 0.60))
		end

		local hingeWorldCF = chassis.CFrame * CFrame.new(0, h * 0.38, l * 0.26)
		local armLen = l * 0.90
		weaponPart = makePart("Weapon", Vector3.new(0.32, 0.18, armLen), accent, Enum.Material.Metal, model)
		weaponPart.CFrame = hingeWorldCF * CFrame.new(0, 0.04, -armLen * 0.5)

		for _, side in { -1, 1 } do
			local truss = makePart(`WhipTruss{side}`, Vector3.new(0.10, 0.14, armLen * 0.92), MID_STEEL, Enum.Material.Metal, model)
			truss.CanCollide = false
			truss.Massless = true
			truss.CFrame = hingeWorldCF * CFrame.new(side * 0.20, 0.04, -armLen * 0.48)
			createWeld(weaponPart, truss, "WeaponChildWeld")
		end

		local discRadius = math.max(0.50, h * 0.58)
		local discWorldCF = hingeWorldCF * CFrame.new(0, 0.06, -armLen - 0.12)
		local whipDisc = buildSawDiscWithTeeth(model, "SawDisc", discRadius, 0.14, 6, accent, discWorldCF, nil)
		sawDiscOut = whipDisc

		weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, hingeWorldCF)
		secondaryWeaponMotor, secondaryWeaponBaseC0 = createHingedMotor("SecondaryWeaponMotor", weaponPart, whipDisc, discWorldCF)
	elseif spec.weaponType == "punch_drum" then
		-- Tantrum: armored front cheek wedges + twin guide rails + sliding spinning drum
		for _, side in { -1, 1 } do
			local cheek = makeWedge(`PunchCheek{side}`, Vector3.new(w * 0.28, h * 0.66, l * 0.34), accent, Enum.Material.Metal, model)
			weldDecor(chassis, cheek, CFrame.new(side * (w * 0.32), -h * 0.08, -l * 0.48))

			local rail = makePart(`PunchRail{side}`, Vector3.new(0.10, 0.14, l * 0.64), MID_STEEL, Enum.Material.Metal, model)
			weldDecor(chassis, rail, CFrame.new(side * (w * 0.16), h * 0.24, -l * 0.10))
		end

		local drumD = math.max(0.70, h * 0.88)
		local centerCF = chassis.CFrame * CFrame.new(0, h * 0.22, -l * 0.16)
		weaponPart = makeCylinderX("Weapon", w * 0.26, drumD, BRUSHED_STEEL, Enum.Material.Metal, model)
		weaponPart.CFrame = centerCF
		for _, side in { -1, 1 } do
			local tooth = makeWedge(`PunchTooth{side}`, Vector3.new(w * 0.28, 0.22, 0.24), accent, Enum.Material.Neon, model)
			tooth.CanCollide = false
			tooth.Massless = true
			tooth.CFrame = centerCF * CFrame.new(0, side * (drumD * 0.48), 0) * CFrame.Angles(if side == 1 then 0 else math.pi, 0, 0)
			createWeld(weaponPart, tooth, "WeaponChildWeld")
		end
		weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, centerCF)
	elseif spec.weaponType == "crusher" then
		-- Quantum / Mamont: tapered lower catching forks + rear-hinged hydraulic upper fang jaw
		for _, side in { -1, 1 } do
			local lowerFork = makeWedge(`LowerFork{side}`, Vector3.new(0.28, h * 0.28, l * 0.56), TITANIUM, Enum.Material.DiamondPlate, model)
			weldDecor(chassis, lowerFork, CFrame.new(side * (w * 0.28), -h * 0.30, -l * 0.58))
		end

		local hingeWorldCF = chassis.CFrame * CFrame.new(0, h * 0.42, l * 0.22)
		local armLen = l * 0.86
		weaponPart = makePart("Weapon", Vector3.new(0.34, 0.24, armLen), DARK_STEEL, Enum.Material.Metal, model)
		weaponPart.CFrame = hingeWorldCF * CFrame.new(0, 0.22, -armLen * 0.48) * CFrame.Angles(math.rad(16), 0, 0)

		local fang = makeWedge("CrusherBeak", Vector3.new(0.28, h * 0.84, 0.40), accent, Enum.Material.Metal, model)
		fang.CanCollide = false
		fang.Massless = true
		fang.CFrame = weaponPart.CFrame * CFrame.new(0, -h * 0.42, -armLen * 0.44) * CFrame.Angles(math.rad(180), 0, 0)
		createWeld(weaponPart, fang, "WeaponChildWeld")

		local hydCyl = makeCylinderZ("HydraulicCyl", l * 0.40, 0.24, BRUSHED_STEEL, Enum.Material.Metal, model)
		weldDecor(chassis, hydCyl, CFrame.new(0, h * 0.46, l * 0.04) * CYL_Z_ROT)

		weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, hingeWorldCF)
	elseif spec.weaponType == "lifter" then
		-- Heavy twin-prong rear-hinged lifting fork (bastion_lf)
		local hingeWorldCF = chassis.CFrame * CFrame.new(0, h * 0.16, l * 0.10)
		weaponPart = makePart("Weapon", Vector3.new(w * 0.86, 0.20, 0.26), DARK_STEEL, Enum.Material.Metal, model)
		weaponPart.CFrame = hingeWorldCF * CFrame.new(0, -0.04, -l * 0.22)

		for _, side in { -1, 1 } do
			local arm = makePart(`LifterArm{side}`, Vector3.new(0.20, 0.18, l * 0.62), MID_STEEL, Enum.Material.Metal, model)
			arm.CanCollide = false
			arm.Massless = true
			arm.CFrame = hingeWorldCF * CFrame.new(side * (w * 0.36), -0.06, -l * 0.30)
			createWeld(weaponPart, arm, "WeaponChildWeld")

			local prong = makeWedge(`LifterProng{side}`, Vector3.new(0.26, h * 0.26, l * 0.46), HARDENED_TIP, Enum.Material.Metal, model)
			prong.CanCollide = false
			prong.Massless = true
			prong.CFrame = hingeWorldCF * CFrame.new(side * (w * 0.36), -h * 0.30, -l * 0.72)
			createWeld(weaponPart, prong, "WeaponChildWeld")
		end

		weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, hingeWorldCF)
	elseif spec.weaponType == "flamethrower" then
		-- Sloped front plow + properly Z-oriented twin burner barrels + fuel tanks + FlameEmitter
		local hingeWorldCF = chassis.CFrame * CFrame.new(0, -h * 0.10, -l * 0.26)
		weaponPart = makeWedge("Weapon", Vector3.new(w * 1.02, h * 0.62, l * 0.44), TITANIUM, Enum.Material.Metal, model)
		weaponPart.CFrame = hingeWorldCF * CFrame.new(0, -0.04, -l * 0.22)

		for _, side in { -1, 1 } do
			local nozzle = makeCylinderZ(`FlameNozzle{side}`, 0.56, 0.20, DARK_STEEL, Enum.Material.Metal, model)
			weldDecor(chassis, nozzle, CFrame.new(side * (w * 0.18), h * 0.24, -l * 0.52) * CYL_Z_ROT)

			local tipGlow = makeCylinderZ(`FlameTip{side}`, 0.10, 0.23, accent, Enum.Material.Neon, model)
			weldDecor(chassis, tipGlow, CFrame.new(side * (w * 0.18), h * 0.24, -l * 0.59) * CYL_Z_ROT)

			local tank = makeCylinderZ(`FuelTank{side}`, l * 0.42, 0.30, Color3.fromRGB(185, 72, 22), Enum.Material.Metal, model)
			weldDecor(chassis, tank, CFrame.new(side * (w * 0.26), h * 0.56, l * 0.16) * CYL_Z_ROT)
		end

		local flameAtt = Instance.new("Attachment")
		flameAtt.Name = "FlameAttachment"
		flameAtt.Position = Vector3.new(0, h * 0.24, -l * 0.62)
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
		weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, hingeWorldCF)
	elseif spec.weaponType == "dash_ram" then
		-- Aerodynamic lance battering ram + twin rear jet thrusters
		local centerCF = chassis.CFrame * CFrame.new(0, 0, -l * 0.50)
		weaponPart = makeCylinderZ("Weapon", l * 0.48, 0.28, BRUSHED_STEEL, Enum.Material.Metal, model)
		weaponPart.CFrame = centerCF * CYL_Z_ROT

		local spearHead = makeWedge("RamSpearTip", Vector3.new(0.44, 0.32, 0.62), accent, Enum.Material.Neon, model)
		spearHead.CanCollide = false
		spearHead.Massless = true
		spearHead.CFrame = centerCF * CFrame.new(0, 0, -l * 0.28)
		createWeld(weaponPart, spearHead, "WeaponChildWeld")

		for _, side in { -1, 1 } do
			local thruster = makeCylinderZ(`DashThruster{side}`, 0.44, 0.30, DARK_STEEL, Enum.Material.Metal, model)
			weldDecor(chassis, thruster, CFrame.new(side * (w * 0.24), h * 0.14, l * 0.54) * CYL_Z_ROT)
		end

		local dashAtt = Instance.new("Attachment")
		dashAtt.Name = "DashAttachment"
		dashAtt.Position = Vector3.new(0, 0.10, l * 0.60)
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
		weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, centerCF)
	else
		-- Base-pivoted overhead battleaxe / sledgehammer (molot_h, shatter)
		local hingeWorldCF = chassis.CFrame * CFrame.new(0, h * 0.46, l * 0.10)
		local cradle = makeCylinderX("HammerCradle", 0.50, 0.44, DARK_STEEL, Enum.Material.Metal, model)
		weldDecor(chassis, cradle, CFrame.new(0, h * 0.46, l * 0.10))

		local shaftH = h * 1.15
		weaponPart = makePart("Weapon", Vector3.new(0.22, shaftH, 0.24), MID_STEEL, Enum.Material.Metal, model)
		weaponPart.CFrame = hingeWorldCF * CFrame.new(0, shaftH * 0.5, 0)

		local hammerBlock = makePart("HammerHead", Vector3.new(0.44, 0.42, 0.66), DARK_STEEL, Enum.Material.Metal, model)
		hammerBlock.CanCollide = false
		hammerBlock.Massless = true
		hammerBlock.CFrame = hingeWorldCF * CFrame.new(0, shaftH, -0.10)
		createWeld(weaponPart, hammerBlock, "WeaponChildWeld")

		local axeBlade = makeWedge("HammerBlade", Vector3.new(0.24, 0.62, 0.58), accent, Enum.Material.Metal, model)
		axeBlade.CanCollide = false
		axeBlade.Massless = true
		axeBlade.CFrame = hingeWorldCF * CFrame.new(0, shaftH, -0.52) * CFrame.Angles(math.rad(180), 0, 0)
		createWeld(weaponPart, axeBlade, "WeaponChildWeld")

		local rearSpike = makeWedge("HammerSpike", Vector3.new(0.26, 0.34, 0.42), HARDENED_TIP, Enum.Material.Metal, model)
		rearSpike.CanCollide = false
		rearSpike.Massless = true
		rearSpike.CFrame = hingeWorldCF * CFrame.new(0, shaftH, 0.38) * CFrame.Angles(0, math.pi, 0)
		createWeld(weaponPart, rearSpike, "WeaponChildWeld")

		weaponMotor, baseC0 = createHingedMotor("WeaponMotor", chassis, weaponPart, hingeWorldCF)
	end

	weaponPart.CanCollide = false
	weaponPart.Massless = true

	return {
		weaponPart = weaponPart,
		sawDisc = sawDiscOut,
		weaponMotor = weaponMotor,
		weaponBaseC0 = baseC0,
		secondaryWeaponMotor = secondaryWeaponMotor,
		secondaryWeaponBaseC0 = secondaryWeaponBaseC0,
		flameEmitter = flameEmitter,
		flameLight = flameLight,
		dashEmitter = dashEmitter,
	}
end

function RobotModelBuilder.buildProcedural(
	model: Model,
	slot: Types.SlotId,
	spec: Types.RobotSpec
): BuiltModelResult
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
		GUNMETAL,
		if spec.weightClass == "heavy" then Enum.Material.DiamondPlate else Enum.Material.Metal,
		model
	)
	chassis.CustomPhysicalProperties = PhysicalProperties.new(3.5, 0.02, 0.18, 100, 0.5)
	model.PrimaryPart = chassis

	detailChassis(model, chassis, spec, slotColor, chassisW, chassisH, l)

	local wheels: { BasePart } = {}
	local detachableParts: { BasePart } = {}

	local armorThickness = if spec.weightClass == "heavy"
		then 0.24
		elseif spec.weightClass == "light" then 0.11
		else 0.16

	if spec.highClearance then
		local mainAxle = makeCylinderX("HugeAxle", w * 0.96, 0.26, MID_STEEL, Enum.Material.Metal, model)
		weldDecor(chassis, mainAxle, CFrame.new(0, 0.15, 0))

		-- Ground-angled rear anti-wheelie tail (positive X pitch angles +Z DOWN toward floor)
		local tail = makePart("HugeTail", Vector3.new(0.42, 0.16, l * 0.48), MID_STEEL, Enum.Material.Metal, model)
		tail.CanCollide = true
		tail.Massless = true
		tail.CFrame = chassis.CFrame * CFrame.new(0, -chassisH * 0.45, l * 0.56) * CFrame.Angles(math.rad(26), 0, 0)
		createWeld(chassis, tail, "PartWeld")

		local giantRadius = 1.60
		for _, sideSpec in { { name = "Detach_WheelL", sx = -w * 0.48 }, { name = "Detach_WheelR", sx = w * 0.48 } } do
			local gWheel = makeCylinderX(
				sideSpec.name,
				0.24,
				giantRadius * 2,
				Color3.fromRGB(228, 234, 244),
				Enum.Material.SmoothPlastic,
				model
			)
			gWheel.CanCollide = true
			gWheel.Massless = true
			gWheel:SetAttribute("Detachable", true)
			gWheel:SetAttribute("WheelSide", if sideSpec.sx < 0 then "Left" else "Right")
			gWheel.CFrame = chassis.CFrame * CFrame.new(sideSpec.sx, 0.15, 0)
			createWeld(chassis, gWheel, "ArmorWeld")

			-- 6 radial spokes welded to giant wheel
			for i = 0, 2 do
				local spoke = makePart(`{sideSpec.name}_Spoke{i + 1}`, Vector3.new(0.28, giantRadius * 1.9, 0.20), spec.accentColor, Enum.Material.Metal, gWheel)
				spoke.CanCollide = false
				spoke.Massless = true
				spoke.CFrame = gWheel.CFrame * CFrame.Angles((i * math.pi) / 3, 0, 0)
				createWeld(gWheel, spoke, "WheelChildWeld")
			end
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
		local wheelRadius = if spec.id == "tombstone" then math.max(0.48, h * 0.56) else math.max(0.30, h * 0.44)
		local wheelW = if spec.id == "tombstone" then 0.42 else 0.28
		local wheelOffsets = if spec.id == "tombstone"
			then {
				Vector3.new(-w * 0.54, -h * 0.05, l * 0.28),
				Vector3.new(w * 0.54, -h * 0.05, l * 0.28),
			}
			else {
				Vector3.new(-w * 0.52, -h * 0.22, -l * 0.30),
				Vector3.new(w * 0.52, -h * 0.22, -l * 0.30),
				Vector3.new(-w * 0.52, -h * 0.22, l * 0.30),
				Vector3.new(w * 0.52, -h * 0.22, l * 0.30),
			}
		for idx, offset in wheelOffsets do
			local wheel = buildDetailedWheel(
				model,
				chassis,
				`Wheel{idx}`,
				wheelW,
				wheelRadius,
				offset,
				spec.accentColor,
				spec.omniDrive == true
			)
			table.insert(wheels, wheel)
		end

		local armorSpecs: { { name: string, size: Vector3, offset: Vector3, color: Color3 } } = {
			{
				name = "LeftArmor",
				size = Vector3.new(armorThickness, h * 0.68, l * 0.56),
				offset = Vector3.new(-w * 0.52 - armorThickness * 0.3, 0.05, 0),
				color = spec.accentColor,
			},
			{
				name = "RightArmor",
				size = Vector3.new(armorThickness, h * 0.68, l * 0.56),
				offset = Vector3.new(w * 0.52 + armorThickness * 0.3, 0.05, 0),
				color = spec.accentColor,
			},
			{
				name = "RearBumper",
				size = Vector3.new(w * 0.88, h * 0.58, armorThickness + 0.04),
				offset = Vector3.new(0, 0, l * 0.53),
				color = slotColor,
			},
			{
				name = "TopArmor",
				size = Vector3.new(w * 0.72, armorThickness * 0.7, l * 0.48),
				offset = Vector3.new(0, h * 0.5 + 0.09, l * 0.08),
				color = Color3.fromRGB(68, 78, 94),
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
	local smokeEmitter, sparkEmitter, boostEmitter = attachEmitters(chassis)
	local glowTarget = weaponResult.sawDisc or weaponResult.weaponPart
	local weaponGlowLight = attachWeaponGlowLight(glowTarget, spec.accentColor)
	local weaponTrail = attachWeaponTrail(glowTarget, spec.accentColor, spec.weaponType)
	local hpBarFill, statusLabel, heatBarFill = attachHudBillboard(chassis, spec, slotColor)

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
		boostEmitter = boostEmitter,
		weaponGlowLight = weaponGlowLight,
		weaponTrail = weaponTrail,
		wheels = wheels,
		detachableParts = detachableParts,
		smokeEmitter = smokeEmitter,
		sparkEmitter = sparkEmitter,
		hpBarFill = hpBarFill,
		heatBarFill = heatBarFill,
		statusLabel = statusLabel,
		slot = slot,
		spec = spec,
	}
end

RobotModelBuilder.createWeld = createWeld
RobotModelBuilder.attachEmitters = attachEmitters
RobotModelBuilder.attachWeaponGlowLight = attachWeaponGlowLight
RobotModelBuilder.attachWeaponTrail = attachWeaponTrail
RobotModelBuilder.attachHudBillboard = attachHudBillboard

return table.freeze(RobotModelBuilder)
