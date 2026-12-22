--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local RobotCatalog = require(Shared:WaitForChild("RobotCatalog"))

local RobotModelBuilder = require(script.Parent.RobotModelBuilder)

export type SpawnedRobot = RobotModelBuilder.BuiltModelResult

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

local function isImportedBackwards(
	clone: Model,
	chassis: BasePart,
	weaponPart: BasePart?,
	sawDisc: BasePart?,
	spec: Types.RobotSpec
): boolean
	-- Primary check: rear bumper MUST be at +Z in chassis space (front is -Z)
	local rearPartObj = clone:FindFirstChild("Detach_RearBumper", true) or clone:FindFirstChild("RearBumper", true)
	if rearPartObj and rearPartObj:IsA("BasePart") then
		local rearLocal = chassis.CFrame:PointToObjectSpace(rearPartObj.Position)
		if rearLocal.Z < -0.1 then
			return true
		end
		if rearLocal.Z > 0.1 then
			return false
		end
	end

	-- Fallback check: front-mounted weapons MUST be at -Z
	if spec.fullBody360 == true then
		return false
	end

	local probePart: BasePart? = sawDisc or weaponPart
	if probePart then
		local wType = spec.weaponType
		if
			wType == "vert_spinner"
			or wType == "horiz_spinner"
			or wType == "wedge"
			or wType == "flamethrower"
			or wType == "dash_ram"
			or wType == "punch_drum"
			or wType == "lifter"
			or wType == "lifter_spinner"
			or wType == "hammersaw"
			or wType == "crusher"
		then
			local weaponLocal = chassis.CFrame:PointToObjectSpace(probePart.Position)
			if weaponLocal.Z > 0.25 then
				return true
			end
		end
	end

	return false
end

local function buildFromImportedModel(
	template: Model,
	slot: Types.SlotId,
	spec: Types.RobotSpec
): SpawnedRobot?
	local clone = template:Clone()
	clone.Name = `Robot_{slot}_{spec.id}`

	local importedChassis: BasePart? = clone.PrimaryPart
	if not importedChassis then
		local namedChassis = clone:FindFirstChild("Chassis")
		if namedChassis and namedChassis:IsA("BasePart") then
			importedChassis = namedChassis
		end
	end
	if not importedChassis then
		for _, desc in clone:GetDescendants() do
			if desc:IsA("BasePart") then
				importedChassis = desc
				break
			end
		end
	end
	if not importedChassis then
		clone:Destroy()
		return nil
	end

	local weaponObj = clone:FindFirstChild("Weapon", true)
	local weaponPart: BasePart? = if weaponObj and weaponObj:IsA("BasePart") then weaponObj else nil
	local sawDiscObj = clone:FindFirstChild("SawDisc", true)
	local sawDisc: BasePart? = if sawDiscObj and sawDiscObj:IsA("BasePart") then sawDiscObj else nil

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

	-- Auto-fix backwards imported .glb models so LookVector (-Z) ALWAYS faces the weapon
	local physicsChassis: BasePart = importedChassis
	if isImportedBackwards(clone, importedChassis, weaponPart, sawDisc, spec) then
		local root = Instance.new("Part")
		root.Name = "ChassisRoot"
		root.Size = importedChassis.Size
		root.Transparency = 1
		root.CanCollide = true
		root.Massless = false
		root.Anchored = false
		root.CustomPhysicalProperties = PhysicalProperties.new(3.5, 0.02, 0.18, 100, 0.5)
		root.CFrame = importedChassis.CFrame * CFrame.Angles(0, math.pi, 0)
		root.Parent = clone

		importedChassis.Massless = true
		importedChassis.CanCollide = false
		RobotModelBuilder.createWeld(root, importedChassis, "PartWeld")

		local hingeWorldPos = if weaponMotor and weaponMotor.Part0
			then (weaponMotor.Part0.CFrame * weaponMotor.C0).Position
			elseif weaponPart then weaponPart.Position
			else root.Position
		if weaponMotor then
			weaponMotor:Destroy()
			weaponMotor = nil
		end
		if weaponPart then
			local hingeWorldCF = CFrame.new(hingeWorldPos) * (root.CFrame - root.CFrame.Position)
			local newMotor = Instance.new("Motor6D")
			newMotor.Name = "WeaponMotor"
			newMotor.Part0 = root
			newMotor.Part1 = weaponPart
			newMotor.C0 = root.CFrame:ToObjectSpace(hingeWorldCF)
			newMotor.C1 = weaponPart.CFrame:ToObjectSpace(hingeWorldCF)
			newMotor.Parent = root
			weaponMotor = newMotor
			weaponBaseC0 = newMotor.C0
		end
		if secondaryWeaponMotor and sawDisc and weaponPart then
			local secHingePos = if secondaryWeaponMotor.Part0
				then (secondaryWeaponMotor.Part0.CFrame * secondaryWeaponMotor.C0).Position
				else sawDisc.Position
			secondaryWeaponMotor:Destroy()
			local secHingeCF = CFrame.new(secHingePos) * (root.CFrame - root.CFrame.Position)
			local newSec = Instance.new("Motor6D")
			newSec.Name = "SecondaryWeaponMotor"
			newSec.Part0 = weaponPart
			newSec.Part1 = sawDisc
			newSec.C0 = weaponPart.CFrame:ToObjectSpace(secHingeCF)
			newSec.C1 = sawDisc.CFrame:ToObjectSpace(secHingeCF)
			newSec.Parent = weaponPart
			secondaryWeaponMotor = newSec
			secondaryWeaponBaseC0 = newSec.C0
		end

		physicsChassis = root
	else
		if not physicsChassis.CustomPhysicalProperties then
			physicsChassis.CustomPhysicalProperties = PhysicalProperties.new(3.5, 0.02, 0.18, 100, 0.5)
		end
	end

	clone.PrimaryPart = physicsChassis
	clone.WorldPivot = physicsChassis.CFrame

	local jointedParts: { [BasePart]: boolean } = {}
	for _, desc in clone:GetDescendants() do
		if desc:IsA("WeldConstraint") or desc:IsA("Weld") or desc:IsA("Motor6D") then
			if desc.Part0 and desc.Part0 ~= physicsChassis then
				jointedParts[desc.Part0] = true
			end
			if desc.Part1 and desc.Part1 ~= physicsChassis then
				jointedParts[desc.Part1] = true
			end
		end
	end

	local detachableParts: { BasePart } = {}
	local wheels: { BasePart } = {}
	for _, desc in clone:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = false
			if desc ~= physicsChassis then
				desc.Massless = true
			end

			local isDetach = desc:GetAttribute("Detachable") == true or string.sub(desc.Name, 1, 7) == "Detach_"
			local isWheel = string.sub(desc.Name, 1, 5) == "Wheel"

			if desc == weaponPart or desc == sawDisc or (isWheel and not isDetach) then
				desc.CanCollide = false
			end
			if isWheel or string.find(desc.Name, "Wheel") ~= nil then
				local localPos = physicsChassis.CFrame:PointToObjectSpace(desc.Position)
				desc:SetAttribute("WheelSide", if localPos.X < 0 then "Left" else "Right")
			end
			if isWheel and not isDetach then
				table.insert(wheels, desc)
			end
			if isDetach then
				desc:SetAttribute("Detachable", true)
				desc.CanCollide = true
				table.insert(detachableParts, desc)
			end
			if desc ~= physicsChassis and desc ~= weaponPart and desc ~= sawDisc then
				local hasJoint = jointedParts[desc] == true
				if not hasJoint then
					local weldName = if isDetach then "ArmorWeld" else "PartWeld"
					RobotModelBuilder.createWeld(physicsChassis, desc, weldName)
				end
			end
		end
	end

	local smokeEmitter, sparkEmitter, boostEmitter = RobotModelBuilder.attachEmitters(physicsChassis)
	local glowTarget = sawDisc or weaponPart
	local weaponGlowLight = RobotModelBuilder.attachWeaponGlowLight(glowTarget, spec.accentColor)
	local weaponTrail = RobotModelBuilder.attachWeaponTrail(glowTarget, spec.accentColor, spec.weaponType)
	local hpBarFill, statusLabel, heatBarFill = RobotModelBuilder.attachHudBillboard(physicsChassis, spec, Types.SLOT_COLORS[slot])

	return {
		model = clone,
		chassis = physicsChassis,
		weaponPart = weaponPart,
		weaponMotor = weaponMotor,
		weaponBaseC0 = weaponBaseC0,
		secondaryWeaponMotor = secondaryWeaponMotor,
		secondaryWeaponBaseC0 = secondaryWeaponBaseC0,
		flameEmitter = flameEmitter,
		flameLight = flameLight,
		dashEmitter = dashEmitter,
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
		spawned = RobotModelBuilder.buildProcedural(model, slot, spec)
	end

	local result = spawned :: SpawnedRobot
	local model = result.model
	model:SetAttribute("Slot", slot)
	model:SetAttribute("RobotId", spec.id)
	model:SetAttribute("RobotName", spec.name)
	model:SetAttribute("HP", spec.maxHp)
	model:SetAttribute("MaxHP", spec.maxHp)
	model:SetAttribute("Health", spec.maxHp)
	model:SetAttribute("MaxHealth", spec.maxHp)
	model:SetAttribute("Team", if slot == "red" or slot == "yellow" then "Red" else "Blue")
	model:SetAttribute("OwnerUserId", 0)
	model:SetAttribute("IsImmobilized", false)
	CollectionService:AddTag(model, "BattleBot")
	model:SetAttribute("WeaponRpm", 0)
	model:SetAttribute("WeaponEnergyJ", 0)
	model:SetAttribute("Inverted", false)
	model:SetAttribute("Failsafe", false)
	model:SetAttribute("WheelsLost", 0)
	model:SetAttribute("BoostActive", false)
	model:SetAttribute("BoostCooldown", 0)
	model:SetAttribute("WeaponHeat", 0)
	model:SetAttribute("WeaponOverheated", false)
	model:SetAttribute("SrimechCooldown", 0)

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

local function destroyNonChildWelds(model: Model, part: BasePart): ()
	for _, joint in part:GetJoints() do
		if (joint:IsA("WeldConstraint") or joint:IsA("Weld")) and joint.Name ~= "WheelChildWeld" then
			joint:Destroy()
		end
	end
	for _, desc in model:GetDescendants() do
		if
			(desc:IsA("WeldConstraint") or desc:IsA("Weld"))
			and desc.Name ~= "WheelChildWeld"
			and (desc.Part0 == part or desc.Part1 == part)
		then
			desc:Destroy()
		end
	end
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

	local wIdx = table.find(spawned.wheels, part)
	if wIdx then
		table.remove(spawned.wheels, wIdx)
	end

	destroyNonChildWelds(spawned.model, part)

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

function RobotSpawner.detachWheel(
	spawned: SpawnedRobot,
	preferredSide: ("Left" | "Right")?,
	impulseDir: Vector3
): ("Left" | "Right")?
	local count = #spawned.wheels
	if count == 0 then
		return nil
	end

	local idx: number? = nil
	if preferredSide then
		local matches: { number } = {}
		for i, w in spawned.wheels do
			if w.Parent ~= nil and w:GetAttribute("WheelSide") == preferredSide then
				table.insert(matches, i)
			end
		end
		if #matches > 0 then
			idx = matches[math.random(1, #matches)]
		end
	end
	if not idx then
		for i, w in spawned.wheels do
			if w.Parent ~= nil then
				idx = i
				break
			end
		end
	end
	if not idx then
		return nil
	end

	local wheel = table.remove(spawned.wheels, idx)
	if not wheel or not wheel.Parent then
		return nil
	end

	local dIdx = table.find(spawned.detachableParts, wheel)
	if dIdx then
		table.remove(spawned.detachableParts, dIdx)
	end

	local sideAttr = wheel:GetAttribute("WheelSide")
	local side: "Left" | "Right" = if sideAttr == "Left" then "Left" else "Right"

	-- Also detach wheel child spokes/rims cleanly together by keeping WheelChildWeld intact and only breaking chassis welds
	destroyNonChildWelds(spawned.model, wheel)

	local _, debrisFolder = getRobotsContainer()
	wheel.Massless = false
	wheel.CanCollide = true
	wheel.Parent = debrisFolder

	local dir = if impulseDir.Magnitude > 0.01 then impulseDir.Unit else Vector3.new(1, 0.4, 0).Unit
	wheel.AssemblyLinearVelocity = Vector3.new(dir.X * 16, math.max(10, math.abs(dir.Y) * 12 + 12), dir.Z * 16)
	wheel.AssemblyAngularVelocity = Vector3.new(
		(math.random() - 0.5) * 26,
		(math.random() - 0.5) * 20,
		(math.random() - 0.5) * 26
	)

	return side
end

function RobotSpawner.clearDebris(): ()
	local _, debrisFolder = getRobotsContainer()
	for _, child in debrisFolder:GetChildren() do
		child:Destroy()
	end
end

return table.freeze(RobotSpawner)
