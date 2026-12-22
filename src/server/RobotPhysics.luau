--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local RobotCatalog = require(Shared:WaitForChild("RobotCatalog"))
local ArenaConfig = require(Shared:WaitForChild("ArenaConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local RobotSpawner = require(script.Parent.RobotSpawner)

export type KoBehavior = "disable_smoke" | "shatter"

export type PhysicsRobot = {
	id: Types.SlotId,
	spec: Types.RobotSpec,
	spawned: RobotSpawner.SpawnedRobot,
	chassis: BasePart,
	weaponRpm: number,
	weaponAngleRad: number,
	weaponLiftRad: number,
	weaponSpinSecondaryRad: number,
	flipperCooldownSec: number,
	dashActiveSec: number,
	dashHitDone: boolean,
	punchActiveSec: number,
	punchHitDone: boolean,
	flameHeat: number,
	flameOverheated: boolean,
	flameTickAccum: number,
	crushTargetSlot: Types.SlotId?,
	crushHoldSec: number,
	crushTickAccum: number,
	wheelAngleRad: number,
	airbornePeakY: number,
	wasAirborne: boolean,
	lastAttackerSlot: Types.SlotId?,
	lastAttackedAtSec: number,
	initialWheelDetachCount: number,
	boostActiveSec: number,
	boostCooldownSec: number,
	srimechCooldownSec: number,
	weaponHeat: number,
	weaponOverheated: boolean,
	nextOverheatSparkAt: number,
	leftWheelsLost: number,
	rightWheelsLost: number,
	totalInitialWheels: number,
	nextShortCircuitAt: number,
	lastScrapeSparkAt: number,
	hp: number,
	lastSyncedHealth: number,
	inverted: boolean,
	failsafe: boolean,
	koTriggered: boolean,
	damageDealt: number,
	aggressionHits: number,
	lastHitAtSec: number,
	lastHazardAtSec: number,
	nextDetachHpRatio: number,
	ownerPlayer: Player?,
	touchedConn: RBXScriptConnection?,
}

export type RobotPhysicsController = {
	setArena: (self: RobotPhysicsController, arenaId: Types.ArenaId) -> (),
	setKoBehavior: (self: RobotPhysicsController, behavior: KoBehavior) -> (),
	sanitizeInput: (self: RobotPhysicsController, raw: any) -> Types.ControlInput,
	spawnRobot: (
		self: RobotPhysicsController,
		slot: Types.SlotId,
		robotId: string,
		positionStuds: Vector3?,
		yawRad: number?,
		ownerPlayer: Player?
	) -> PhysicsRobot,
	removeRobot: (self: RobotPhysicsController, slot: Types.SlotId) -> (),
	clearRobots: (self: RobotPhysicsController) -> (),
	getRobot: (self: RobotPhysicsController, slot: Types.SlotId) -> PhysicsRobot?,
	getAllRobots: (self: RobotPhysicsController) -> { PhysicsRobot },
	getTelemetry: (
		self: RobotPhysicsController,
		slot: Types.SlotId,
		controlSec: number?,
		immobilizedSec: number?,
		pinningSec: number?
	) -> Types.RobotTelemetry?,
	step: (
		self: RobotPhysicsController,
		dt: number,
		inputs: { [Types.SlotId]: Types.ControlInput },
		weaponAllowed: boolean,
		driveAllowed: boolean
	) -> { Types.ImpactEvent },
}

type PendingCollision = {
	kind: "robot_robot" | "robot_wall",
	slotA: Types.SlotId,
	slotB: Types.SlotId?,
	position: Vector3,
}

local RobotPhysics = {}

local function clampFinite(val: any, minVal: number, maxVal: number, fallback: number): number
	if typeof(val) ~= "number" or val ~= val then
		return fallback
	end
	return math.clamp(val, minVal, maxVal)
end

local function flatUnit(vec: Vector3, fallback: Vector3): Vector3
	local flat = Vector3.new(vec.X, 0, vec.Z)
	if flat.Magnitude > 0.001 then
		return flat.Unit
	end
	return fallback
end

local function getMeleeReachStuds(attacker: PhysicsRobot, target: PhysicsRobot, extraMeters: number, scale: number): number
	local combinedHalfLen = (attacker.spec.dimensions.length + target.spec.dimensions.length) * 0.5
	return (combinedHalfLen + extraMeters) * scale
end

function RobotPhysics.new(initialArenaId: Types.ArenaId?): RobotPhysicsController
	local arenaId: Types.ArenaId = initialArenaId or "expanded_obstacles"
	local arenaSpec = ArenaConfig.getArenaConfig(arenaId)
	local koBehavior: KoBehavior = "disable_smoke"
	local robots: { [Types.SlotId]: PhysicsRobot } = {}
	local pendingCollisions: { PendingCollision } = {}

	local impactEvent: RemoteEvent? = nil
	local okRemote, resolved = pcall(function()
		return Remotes.getEvent("ImpactFX")
	end)
	if okRemote then
		impactEvent = resolved
	end

	local function getSlotFromPart(part: BasePart): Types.SlotId?
		local current: Instance? = part
		while current and current ~= Workspace do
			if current:IsA("Model") then
				local slotAttr = current:GetAttribute("Slot")
				if typeof(slotAttr) == "string" then
					for _, s in Types.ALL_SLOTS do
						if s == slotAttr then
							return s
						end
					end
				end
			end
			current = current.Parent
		end
		return nil
	end

	local function updateRobotVisualHud(robot: PhysicsRobot): ()
		local model = robot.spawned.model
		local energyJ = RobotCatalog.computeWeaponEnergyJ(robot.spec.weaponInertiaKgM2, robot.weaponRpm)
		local wheelsLost = robot.leftWheelsLost + robot.rightWheelsLost
		local weaponHeat = if robot.spec.weaponType == "flamethrower"
			then robot.flameHeat
			elseif robot.spec.weaponMaxRpm > 0
			then math.max(robot.weaponHeat, math.clamp(robot.weaponRpm / robot.spec.weaponMaxRpm, 0, 1) * 0.65)
			else 0

		model:SetAttribute("HP", robot.hp)
		model:SetAttribute("Health", robot.hp)
		robot.lastSyncedHealth = robot.hp
		local immobilized = robot.hp <= 0 or robot.failsafe or (robot.totalInitialWheels > 0 and wheelsLost >= robot.totalInitialWheels)
		model:SetAttribute("IsImmobilized", immobilized)
		model:SetAttribute("WeaponRpm", math.round(robot.weaponRpm))
		model:SetAttribute("WeaponEnergyJ", math.round(energyJ))
		model:SetAttribute("Inverted", robot.inverted)
		model:SetAttribute("Failsafe", robot.failsafe)
		model:SetAttribute("WheelsLost", wheelsLost)
		model:SetAttribute("BoostActive", robot.boostActiveSec > 0)
		model:SetAttribute("BoostCooldown", math.max(0, math.floor(robot.boostCooldownSec * 10 + 0.5) / 10))
		model:SetAttribute("WeaponHeat", math.round(weaponHeat * 100))
		model:SetAttribute("WeaponOverheated", robot.weaponOverheated or robot.flameOverheated)
		model:SetAttribute("SrimechCooldown", math.max(0, math.floor(robot.srimechCooldownSec * 10 + 0.5) / 10))
		if robot.spec.weaponType == "flamethrower" then
			model:SetAttribute("FlameHeat", math.round(robot.flameHeat * 100))
		end

		local glowLight = robot.spawned.weaponGlowLight
		if glowLight then
			if robot.weaponOverheated and robot.hp > 0 then
				glowLight.Enabled = true
				glowLight.Brightness = 3.8
				glowLight.Color = Color3.fromRGB(255, 65, 25)
			elseif weaponHeat > 0.35 and robot.hp > 0 then
				glowLight.Enabled = true
				local heatT = (weaponHeat - 0.35) / 0.65
				glowLight.Brightness = 0.6 + heatT * 3.4
				glowLight.Color = robot.spec.accentColor:Lerp(Color3.fromRGB(255, 225, 130), heatT * 0.75)
			else
				glowLight.Enabled = false
				glowLight.Brightness = 0
			end
		end

		local trail = robot.spawned.weaponTrail
		if trail then
			local activeTrail = robot.hp > 0
				and not robot.failsafe
				and (
					robot.weaponRpm > 450
					or robot.weaponLiftRad > 0.12
					or robot.dashActiveSec > 0
					or robot.punchActiveSec > 0
				)
			trail.Enabled = activeTrail
			if activeTrail then
				if robot.weaponOverheated then
					trail.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), Color3.fromRGB(239, 68, 68))
				else
					trail.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), robot.spec.accentColor)
				end
			end
		end

		local heatFill = robot.spawned.heatBarFill
		if heatFill then
			heatFill.Size = UDim2.fromScale(math.clamp(weaponHeat, 0, 1), 1)
			if robot.weaponOverheated or (robot.spec.weaponType == "flamethrower" and robot.flameOverheated) then
				heatFill.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
			elseif weaponHeat > 0.5 then
				heatFill.BackgroundColor3 = Color3.fromRGB(245, 158, 11)
			else
				heatFill.BackgroundColor3 = Color3.fromRGB(56, 189, 248)
			end
		end

		local fill = robot.spawned.hpBarFill
		if fill then
			local ratio = math.clamp(robot.hp / math.max(1, robot.spec.maxHp), 0, 1)
			fill.Size = UDim2.fromScale(ratio, 1)
			if ratio > 0.5 then
				fill.BackgroundColor3 = Types.SLOT_COLORS[robot.id]
			elseif ratio > 0.25 then
				fill.BackgroundColor3 = Color3.fromRGB(245, 158, 11)
			else
				fill.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
			end
		end

		local statusLabel = robot.spawned.statusLabel
		if statusLabel then
			if robot.hp <= 0 then
				statusLabel.Text = "KO · 0 HP"
			elseif robot.failsafe then
				statusLabel.Text = `{math.round(robot.hp)} HP · FAILSAFE`
			elseif robot.weaponOverheated or (robot.spec.weaponType == "flamethrower" and robot.flameOverheated) then
				statusLabel.Text = `{math.round(robot.hp)} HP · ПЕРЕГРЕВ`
			elseif
				robot.spec.weaponType == "flamethrower"
				and robot.spawned.flameEmitter
				and robot.spawned.flameEmitter.Enabled
			then
				statusLabel.Text = `{math.round(robot.hp)} HP · ОГОНЬ {math.round(robot.flameHeat * 100)}%`
			elseif robot.spec.weaponType == "crusher" and robot.crushTargetSlot ~= nil then
				statusLabel.Text = `{math.round(robot.hp)} HP · ЗАХВАТ`
		elseif robot.spec.weaponType == "punch_drum" and robot.punchActiveSec > 0 then
			statusLabel.Text = `{math.round(robot.hp)} HP · ВЫПАД`
		elseif robot.boostActiveSec > 0 then
			statusLabel.Text = `{math.round(robot.hp)} HP · BOOST!`
		elseif wheelsLost > 0 then
			statusLabel.Text = `{math.round(robot.hp)} HP · -{wheelsLost} КОЛ.`
		elseif robot.weaponRpm > 200 then
				statusLabel.Text = `{math.round(robot.hp)} HP · {math.round(robot.weaponRpm)} RPM`
			else
				statusLabel.Text = `{math.round(robot.hp)}/{robot.spec.maxHp} HP`
			end
		end
	end

	local function countIntactHugeWheels(robot: PhysicsRobot): number
		local count = 0
		for _, part in robot.spawned.detachableParts do
			if part.Parent ~= nil and string.sub(part.Name, 1, 12) == "Detach_Wheel" then
				count += 1
			end
		end
		return count
	end

	local function isHighClearanceProtected(defender: PhysicsRobot, attacker: PhysicsRobot): boolean
		if defender.spec.highClearance ~= true then
			return false
		end
		if countIntactHugeWheels(defender) <= 0 then
			return false
		end
		local attType = attacker.spec.weaponType
		if attacker.spec.id == "grom_oh" or attType == "hammer" or attType == "hammersaw" or attType == "lifter_spinner" then
			return false
		end
		if attType == "horiz_spinner" or attType == "flipper" or attType == "wedge" or attacker.spec.dimensions.height < 0.30 then
			return true
		end
		return false
	end

	local function applyDamageAndDetach(
		defender: PhysicsRobot,
		dmg: number,
		impulseDir: Vector3,
		attackerSlot: Types.SlotId?,
		preferWheelDetach: boolean?,
		isSideHit: boolean?,
		hitSide: ("Left" | "Right")?
	): ()
		if dmg <= 0 or defender.hp <= 0 then
			return
		end

		if attackerSlot then
			defender.lastAttackerSlot = attackerSlot
			defender.lastAttackedAtSec = os.clock()
		end

		defender.hp = math.max(0, defender.hp - dmg)

		local hpRatio = defender.hp / math.max(1, defender.spec.maxHp)
		if dmg >= 8 or hpRatio <= defender.nextDetachHpRatio then
			if hpRatio <= defender.nextDetachHpRatio then
				defender.nextDetachHpRatio = math.max(0, defender.nextDetachHpRatio - 0.25)
			end
			local detached: BasePart? = nil
			if preferWheelDetach then
				detached = RobotSpawner.detachPart(defender.spawned, impulseDir, "Detach_Wheel")
			else
				detached = RobotSpawner.detachPart(defender.spawned, impulseDir)
			end
			if detached and string.sub(detached.Name, 1, 12) == "Detach_Wheel" then
				local sideAttr = detached:GetAttribute("WheelSide")
				if sideAttr == "Left" then
					defender.leftWheelsLost += 1
				elseif sideAttr == "Right" then
					defender.rightWheelsLost += 1
				end
			end
		end

		-- Standard wheeled robots can lose wheels on heavy side hits or low HP
		if not defender.spec.highClearance and defender.totalInitialWheels > 0 then
			local totalLost = defender.leftWheelsLost + defender.rightWheelsLost
			local intact = defender.totalInitialWheels - totalLost
			local shouldLoseWheel = (isSideHit == true and dmg >= 9 and intact > 1)
				or (hpRatio <= 0.35 and totalLost == 0 and intact > 1)
				or (hpRatio <= 0.15 and totalLost < 2 and intact > 0)
			if shouldLoseWheel then
				local lostSide = RobotSpawner.detachWheel(defender.spawned, hitSide, impulseDir)
				if lostSide == "Left" then
					defender.leftWheelsLost += 1
				elseif lostSide == "Right" then
					defender.rightWheelsLost += 1
				end
			end
		end

		local sparks = defender.spawned.sparkEmitter
		if sparks then
			sparks:Emit(math.clamp(math.round(dmg * 2.5), 8, 36))
		end
	end

	local function handleKo(robot: PhysicsRobot): ()
		if robot.koTriggered then
			return
		end
		robot.koTriggered = true
		robot.weaponRpm = 0
		robot.dashActiveSec = 0
		robot.punchActiveSec = 0
		robot.crushTargetSlot = nil
		robot.crushHoldSec = 0
		if robot.spawned.flameEmitter then
			robot.spawned.flameEmitter.Enabled = false
		end
		if robot.spawned.flameLight then
			robot.spawned.flameLight.Enabled = false
		end
		if robot.spawned.boostEmitter then
			robot.spawned.boostEmitter.Enabled = false
		end
		if robot.spawned.weaponGlowLight then
			robot.spawned.weaponGlowLight.Enabled = false
		end
		if robot.spawned.weaponTrail then
			robot.spawned.weaponTrail.Enabled = false
		end

		local smoke = robot.spawned.smokeEmitter
		if smoke then
			smoke.Enabled = true
		end
		local sparks = robot.spawned.sparkEmitter
		if sparks then
			sparks:Emit(30)
		end

		if koBehavior == "shatter" then
			while #robot.spawned.detachableParts > 0 do
				local randDir = Vector3.new(math.random() - 0.5, 0.7, math.random() - 0.5)
				RobotSpawner.detachPart(robot.spawned, randDir)
			end
		end
	end

	local function tryHammerStrike(attacker: PhysicsRobot, grounded: boolean): { Types.ImpactEvent }
		local events: { Types.ImpactEvent } = {}
		local scale = Config.MetersToStuds
		local gravityScale = math.sqrt(scale * Workspace.Gravity / 9.81)
		local posA = attacker.chassis.Position
		local fwdA = attacker.chassis.CFrame.LookVector

		for _, target in robots do
			if target.id ~= attacker.id and target.hp > 0 then
				local posB = target.chassis.Position
				local delta = posB - posA
				local dist = delta.Magnitude
				if dist < getMeleeReachStuds(attacker, target, 0.36, scale) and dist > 0.01 and delta.Unit:Dot(fwdA) > 0.3 then
					local imp = attacker.spec.flipperImpulseNs
					local massScale = target.chassis.AssemblyMass / math.max(1, target.spec.massKg)
					local pushImpulse = Vector3.new(
						fwdA.X * imp * 0.4 * scale * massScale,
						imp * 0.45 * gravityScale * massScale,
						fwdA.Z * imp * 0.4 * scale * massScale
					)
					target.chassis:ApplyImpulse(pushImpulse)
					target.chassis:ApplyAngularImpulse(
						Vector3.new(
							(math.random() - 0.5) * 45 * massScale,
							0,
							(math.random() - 0.5) * 45 * massScale
						)
					)

					local dmg = attacker.spec.weaponDamage or 14
					applyDamageAndDetach(target, dmg, fwdA + Vector3.new(0, 0.6, 0), attacker.id)
					attacker.damageDealt += dmg
					attacker.aggressionHits += 1

					table.insert(events, {
						position = (posA + posB) * 0.5,
						energyJ = 1600,
						attacker = attacker.id,
						defender = target.id,
					})
				end
			end
		end

		-- Self-righting impulse if inverted
		if attacker.inverted and grounded then
			local m = attacker.chassis.AssemblyMass
			attacker.chassis:ApplyImpulse(Vector3.new(0, m * 22 * gravityScale, 0))
			attacker.chassis:ApplyAngularImpulse(fwdA * (m * 14))
		end

		return events
	end

	local function tryFlipperStrike(attacker: PhysicsRobot, grounded: boolean): { Types.ImpactEvent }
		local events: { Types.ImpactEvent } = {}
		local scale = Config.MetersToStuds
		local gravityScale = math.sqrt(scale * Workspace.Gravity / 9.81)
		local posA = attacker.chassis.Position
		local fwdA = attacker.chassis.CFrame.LookVector

		for _, target in robots do
			if target.id ~= attacker.id and target.hp > 0 then
				local posB = target.chassis.Position
				local delta = posB - posA
				local dist = delta.Magnitude
				if dist < getMeleeReachStuds(attacker, target, 0.32, scale) and dist > 0.01 and delta.Unit:Dot(fwdA) > 0.35 then
					local protected = isHighClearanceProtected(target, attacker)
					local imp = attacker.spec.flipperImpulseNs * (if protected then 0.45 else 1.0)
					local verticalMult = if attacker.spec.weaponType == "flipper" then 1.12 else 1.0
					local massScale = target.chassis.AssemblyMass / math.max(1, target.spec.massKg)
					local launchImpulse = Vector3.new(
						fwdA.X * imp * 0.45 * scale * massScale,
						imp * verticalMult * gravityScale * massScale,
						fwdA.Z * imp * 0.45 * scale * massScale
					)
					target.chassis:ApplyImpulse(launchImpulse)
					target.chassis:ApplyAngularImpulse(
						Vector3.new(
							(math.random() - 0.5) * imp * 0.25 * massScale,
							0,
							(math.random() - 0.5) * imp * 0.25 * massScale
						)
					)

					local baseDmg = attacker.spec.weaponDamage or (if attacker.spec.weaponType == "flipper" then 5 else 4)
					local dmg = if protected then math.max(2, math.round(baseDmg * 0.55)) else baseDmg
					applyDamageAndDetach(target, dmg, fwdA + Vector3.new(0, 0.8, 0), attacker.id, protected)
					attacker.damageDealt += dmg
					attacker.aggressionHits += 1

					table.insert(events, {
						position = (posA + posB) * 0.5,
						energyJ = if attacker.spec.weaponType == "flipper" then 2400 else 800,
						attacker = attacker.id,
						defender = target.id,
					})
				end
			end
		end

		-- Flipper can self-right when upside down
		if attacker.inverted and grounded and attacker.spec.weaponType == "flipper" then
			local m = attacker.chassis.AssemblyMass
			attacker.chassis:ApplyImpulse(Vector3.new(0, m * 28 * gravityScale, 0))
			attacker.chassis:ApplyAngularImpulse(attacker.chassis.CFrame.LookVector * (m * 18))
		end

		return events
	end

	local function tryHammersawStrike(attacker: PhysicsRobot, grounded: boolean): { Types.ImpactEvent }
		local events: { Types.ImpactEvent } = {}
		local scale = Config.MetersToStuds
		local gravityScale = math.sqrt(scale * Workspace.Gravity / 9.81)
		local posA = attacker.chassis.Position
		local fwdA = attacker.chassis.CFrame.LookVector
		local sawEnergy = RobotCatalog.computeWeaponEnergyJ(attacker.spec.weaponInertiaKgM2, attacker.weaponRpm)
		local sawRatio = math.clamp(sawEnergy / 16000, 0.35, 1.15)

		for _, target in robots do
			if target.id ~= attacker.id and target.hp > 0 then
				local posB = target.chassis.Position
				local delta = posB - posA
				local dist = delta.Magnitude
				if dist < getMeleeReachStuds(attacker, target, 0.48, scale) and dist > 0.01 and delta.Unit:Dot(fwdA) > 0.35 then
					local imp = attacker.spec.flipperImpulseNs
					local massScale = target.chassis.AssemblyMass / math.max(1, target.spec.massKg)
					target.chassis:ApplyImpulse(
						Vector3.new(
							fwdA.X * imp * 0.45 * scale * massScale,
							imp * 0.32 * gravityScale * massScale,
							fwdA.Z * imp * 0.45 * scale * massScale
						)
					)
					target.chassis:ApplyAngularImpulse(
						Vector3.new(
							(math.random() - 0.5) * 55 * massScale,
							0,
							(math.random() - 0.5) * 55 * massScale
						)
					)

					local baseDmg = attacker.spec.weaponDamage or 15
					local dmg = math.round(baseDmg * (0.5 + 0.65 * sawRatio))
					applyDamageAndDetach(target, dmg, fwdA + Vector3.new(0, 0.5, 0), attacker.id)
					attacker.damageDealt += dmg
					attacker.aggressionHits += 1
					attacker.weaponRpm *= 0.55
					attacker.weaponHeat = math.min(1, attacker.weaponHeat + 0.07 * sawRatio)

					table.insert(events, {
						position = (posA + posB) * 0.5,
						energyJ = math.max(1200, math.round(sawEnergy)),
						attacker = attacker.id,
						defender = target.id,
					})
				end
			end
		end

		if attacker.inverted and grounded then
			local m = attacker.chassis.AssemblyMass
			attacker.chassis:ApplyImpulse(Vector3.new(0, m * 24 * gravityScale, 0))
			attacker.chassis:ApplyAngularImpulse(fwdA * (m * 16))
		end

		return events
	end

	local function tryLifterStrike(attacker: PhysicsRobot, grounded: boolean): { Types.ImpactEvent }
		local events: { Types.ImpactEvent } = {}
		local scale = Config.MetersToStuds
		local gravityScale = math.sqrt(scale * Workspace.Gravity / 9.81)
		local posA = attacker.chassis.Position
		local fwdA = attacker.chassis.CFrame.LookVector

		for _, target in robots do
			if target.id ~= attacker.id and target.hp > 0 then
				local posB = target.chassis.Position
				local delta = posB - posA
				local dist = delta.Magnitude
				if dist < getMeleeReachStuds(attacker, target, 0.38, scale) and dist > 0.01 and delta.Unit:Dot(fwdA) > 0.35 then
					local imp = attacker.spec.flipperImpulseNs
					local massScale = target.chassis.AssemblyMass / math.max(1, target.spec.massKg)
					target.chassis:ApplyImpulse(
						Vector3.new(
							fwdA.X * imp * 0.32 * scale * massScale,
							imp * 0.85 * gravityScale * massScale,
							fwdA.Z * imp * 0.32 * scale * massScale
						)
					)
					target.chassis:ApplyAngularImpulse(
						Vector3.new(
							(math.random() - 0.5) * imp * 0.34 * massScale,
							0,
							(math.random() - 0.5) * imp * 0.34 * massScale
						)
					)

					local dmg = attacker.spec.weaponDamage or 6
					applyDamageAndDetach(target, dmg, fwdA + Vector3.new(0, 0.9, 0), attacker.id)
					attacker.damageDealt += dmg
					attacker.aggressionHits += 1

					table.insert(events, {
						position = (posA + posB) * 0.5,
						energyJ = 1700,
						attacker = attacker.id,
						defender = target.id,
					})
				end
			end
		end

		if attacker.inverted and grounded then
			local m = attacker.chassis.AssemblyMass
			attacker.chassis:ApplyImpulse(Vector3.new(0, m * 28 * gravityScale, 0))
			attacker.chassis:ApplyAngularImpulse(fwdA * (m * 18))
		end

		return events
	end

	local function tryLifterSpinnerStrike(attacker: PhysicsRobot, grounded: boolean): { Types.ImpactEvent }
		local events: { Types.ImpactEvent } = {}
		local scale = Config.MetersToStuds
		local gravityScale = math.sqrt(scale * Workspace.Gravity / 9.81)
		local posA = attacker.chassis.Position
		local fwdA = attacker.chassis.CFrame.LookVector
		local sawEnergy = RobotCatalog.computeWeaponEnergyJ(attacker.spec.weaponInertiaKgM2, attacker.weaponRpm)
		local sawRatio = math.clamp(sawEnergy / 15000, 0.25, 1.1)

		for _, target in robots do
			if target.id ~= attacker.id and target.hp > 0 then
				local posB = target.chassis.Position
				local delta = posB - posA
				local dist = delta.Magnitude
				if dist < getMeleeReachStuds(attacker, target, 0.44, scale) and dist > 0.01 and delta.Unit:Dot(fwdA) > 0.35 then
					local imp = attacker.spec.flipperImpulseNs
					local massScale = target.chassis.AssemblyMass / math.max(1, target.spec.massKg)
					target.chassis:ApplyImpulse(
						Vector3.new(
							fwdA.X * imp * 0.38 * scale * massScale,
							imp * 0.80 * gravityScale * massScale,
							fwdA.Z * imp * 0.38 * scale * massScale
						)
					)
					target.chassis:ApplyAngularImpulse(
						Vector3.new(
							(math.random() - 0.5) * imp * 0.32 * massScale,
							0,
							(math.random() - 0.5) * imp * 0.32 * massScale
						)
					)

					local baseDmg = attacker.spec.weaponDamage or 9
					local dmg = math.round(baseDmg + sawRatio * 8)
					applyDamageAndDetach(target, dmg, fwdA + Vector3.new(0, 0.85, 0), attacker.id)
					attacker.damageDealt += dmg
					attacker.aggressionHits += 1
					attacker.weaponRpm *= 0.65
					attacker.weaponHeat = math.min(1, attacker.weaponHeat + 0.07 * sawRatio)

					table.insert(events, {
						position = (posA + posB) * 0.5,
						energyJ = math.max(1400, math.round(sawEnergy)),
						attacker = attacker.id,
						defender = target.id,
					})
				end
			end
		end

		if attacker.inverted and grounded then
			local m = attacker.chassis.AssemblyMass
			attacker.chassis:ApplyImpulse(Vector3.new(0, m * 28 * gravityScale, 0))
			attacker.chassis:ApplyAngularImpulse(fwdA * (m * 18))
		end

		return events
	end

	local function tryCrusherBite(attacker: PhysicsRobot): { Types.ImpactEvent }
		local events: { Types.ImpactEvent } = {}
		local scale = Config.MetersToStuds
		local posA = attacker.chassis.Position
		local fwdA = attacker.chassis.CFrame.LookVector

		local bestTarget: PhysicsRobot? = nil
		local bestDist = math.huge
		for _, target in robots do
			if target.id ~= attacker.id and target.hp > 0 then
				local delta = target.chassis.Position - posA
				local dist = delta.Magnitude
				local maxReach = getMeleeReachStuds(attacker, target, 0.38, scale)
				if dist < maxReach and dist < bestDist and dist > 0.01 and delta.Unit:Dot(fwdA) > 0.45 then
					bestDist = dist
					bestTarget = target
				end
			end
		end

		if bestTarget then
			local baseDmg = attacker.spec.weaponDamage or 18
			local dmg = math.round(baseDmg * 0.45)
			applyDamageAndDetach(bestTarget, dmg, Vector3.new(0, -0.5, 0) + fwdA * 0.4, attacker.id)
			attacker.damageDealt += dmg
			attacker.aggressionHits += 1
			attacker.crushTargetSlot = bestTarget.id
			attacker.crushHoldSec = 1.65
			attacker.crushTickAccum = 0

			table.insert(events, {
				position = (posA + bestTarget.chassis.Position) * 0.5,
				energyJ = 1800,
				attacker = attacker.id,
				defender = bestTarget.id,
			})
		end

		return events
	end

	local function stepCrusherHold(
		attacker: PhysicsRobot,
		clampedDt: number,
		weaponAllowed: boolean,
		activeFailsafe: boolean,
		forwardXZ: Vector3
	): { Types.ImpactEvent }
		local events: { Types.ImpactEvent } = {}
		local targetSlot = attacker.crushTargetSlot
		if not targetSlot then
			return events
		end

		local target = robots[targetSlot]
		local scale = Config.MetersToStuds
		if
			not target
			or target.hp <= 0
			or attacker.hp <= 0
			or not weaponAllowed
			or activeFailsafe
			or attacker.inverted
			or attacker.crushHoldSec <= 0
			or (target.chassis.Position - attacker.chassis.Position).Magnitude > getMeleeReachStuds(attacker, target, 0.72, scale)
		then
			attacker.crushTargetSlot = nil
			attacker.crushHoldSec = 0
			return events
		end

		attacker.crushHoldSec -= clampedDt
		attacker.weaponLiftRad = 0.78

		-- Gently pull grabbed opponent toward the front jaw fork without physics explosion
		local holdPoint = attacker.chassis.Position + forwardXZ * (0.9 * scale)
		local pullVec = Vector3.new(holdPoint.X - target.chassis.Position.X, 0, holdPoint.Z - target.chassis.Position.Z)
		local pullMag = pullVec.Magnitude
		if pullMag > 0.05 then
			local targetMass = target.chassis.AssemblyMass
			local pullSpeed = math.min(pullMag * 10, 14)
			target.chassis:ApplyImpulse(pullVec.Unit * (pullSpeed * targetMass * clampedDt))
		end

		attacker.crushTickAccum += clampedDt
		if attacker.crushTickAccum >= 0.30 then
			attacker.crushTickAccum -= 0.30
			local baseDmg = attacker.spec.weaponDamage or 18
			local tickDmg = math.max(2, math.round(baseDmg * 0.14))
			applyDamageAndDetach(target, tickDmg, Vector3.new(0, 0.3, 0), attacker.id)
			attacker.damageDealt += tickDmg
			attacker.aggressionHits += 1

			table.insert(events, {
				position = (attacker.chassis.Position + target.chassis.Position) * 0.5,
				energyJ = 550,
				attacker = attacker.id,
				defender = target.id,
			})
		end

		return events
	end

	local function stepFlamethrower(
		attacker: PhysicsRobot,
		clampedDt: number,
		firing: boolean
	): { Types.ImpactEvent }
		local events: { Types.ImpactEvent } = {}

		if firing then
			attacker.flameHeat = math.min(1, attacker.flameHeat + clampedDt / 2.8)
			if attacker.flameHeat >= 1 then
				attacker.flameOverheated = true
			end
		else
			attacker.flameHeat = math.max(0, attacker.flameHeat - clampedDt / 2.2)
			if attacker.flameOverheated and attacker.flameHeat <= 0.25 then
				attacker.flameOverheated = false
			end
		end

		local actuallyActive = firing and not attacker.flameOverheated
		if attacker.spawned.flameEmitter then
			attacker.spawned.flameEmitter.Enabled = actuallyActive
		end
		if attacker.spawned.flameLight then
			attacker.spawned.flameLight.Enabled = actuallyActive
		end

		if not actuallyActive then
			attacker.flameTickAccum = 0
			return events
		end

		attacker.flameTickAccum += clampedDt
		if attacker.flameTickAccum < 0.2 then
			return events
		end
		attacker.flameTickAccum -= 0.2

		local scale = Config.MetersToStuds
		local posA = attacker.chassis.Position
		local fwdA = attacker.chassis.CFrame.LookVector
		local dps = attacker.spec.weaponDamage or 13
		local tickDmg = dps * 0.2

		for _, target in robots do
			if target.id ~= attacker.id and target.hp > 0 then
				local posB = target.chassis.Position
				local delta = posB - posA
				local dist = delta.Magnitude
				if dist < getMeleeReachStuds(attacker, target, 1.0, scale) and dist > 0.01 and delta.Unit:Dot(fwdA) > 0.65 then
					applyDamageAndDetach(target, tickDmg, fwdA + Vector3.new(0, 0.4, 0), attacker.id)
					attacker.damageDealt += tickDmg
					attacker.aggressionHits += 1

					table.insert(events, {
						position = (posA + posB) * 0.5,
						energyJ = 420,
						attacker = attacker.id,
						defender = target.id,
					})
				end
			end
		end

		return events
	end

	local function stepDashImpact(attacker: PhysicsRobot, scale: number): { Types.ImpactEvent }
		local events: { Types.ImpactEvent } = {}
		if attacker.dashActiveSec <= 0 or attacker.dashHitDone then
			return events
		end

		local posA = attacker.chassis.Position
		local fwdA = attacker.chassis.CFrame.LookVector
		local vA = attacker.chassis.AssemblyLinearVelocity
		local gravityScale = math.sqrt(scale * Workspace.Gravity / 9.81)

		for _, target in robots do
			if target.id ~= attacker.id and target.hp > 0 then
				local posB = target.chassis.Position
				local delta = posB - posA
				local dist = delta.Magnitude
				if dist < getMeleeReachStuds(attacker, target, 0.40, scale) and dist > 0.01 and delta.Unit:Dot(fwdA) > 0.40 then
					local vB = target.chassis.AssemblyLinearVelocity
					local relSpeedMps = Vector3.new(vA.X - vB.X, 0, vA.Z - vB.Z).Magnitude / scale
					local baseDmg = attacker.spec.weaponDamage or 16
					local dmg = math.clamp(math.round(baseDmg + relSpeedMps * 0.6), 12, 22)

					local imp = attacker.spec.flipperImpulseNs
					local massScale = target.chassis.AssemblyMass / math.max(1, target.spec.massKg)
					target.chassis:ApplyImpulse(
						Vector3.new(
							fwdA.X * imp * 0.55 * scale * massScale,
							imp * 0.35 * gravityScale * massScale,
							fwdA.Z * imp * 0.55 * scale * massScale
						)
					)
					target.chassis:ApplyAngularImpulse(
						Vector3.new(
							(math.random() - 0.5) * 45 * massScale,
							(math.random() - 0.5) * 35 * massScale,
							(math.random() - 0.5) * 45 * massScale
						)
					)

					applyDamageAndDetach(target, dmg, fwdA + Vector3.new(0, 0.5, 0), attacker.id)
					attacker.damageDealt += dmg
					attacker.aggressionHits += 1
					attacker.dashHitDone = true

					table.insert(events, {
						position = (posA + posB) * 0.5,
						energyJ = 2600,
						attacker = attacker.id,
						defender = target.id,
					})
					break
				end
			end
		end

		return events
	end

	local function stepPunchDrumImpact(attacker: PhysicsRobot, scale: number): { Types.ImpactEvent }
		local events: { Types.ImpactEvent } = {}
		if attacker.punchActiveSec <= 0 or attacker.punchHitDone then
			return events
		end

		local posA = attacker.chassis.Position
		local fwdA = attacker.chassis.CFrame.LookVector
		local gravityScale = math.sqrt(scale * Workspace.Gravity / 9.81)
		local drumEnergy = RobotCatalog.computeWeaponEnergyJ(attacker.spec.weaponInertiaKgM2, attacker.weaponRpm)
		local energyRatio = math.clamp(drumEnergy / 11000, 0.25, 1.15)

		for _, target in robots do
			if target.id ~= attacker.id and target.hp > 0 then
				local posB = target.chassis.Position
				local delta = posB - posA
				local dist = delta.Magnitude
				if dist < getMeleeReachStuds(attacker, target, 0.42, scale) and dist > 0.01 and delta.Unit:Dot(fwdA) > 0.40 then
					local imp = math.max(220, attacker.spec.flipperImpulseNs) * (0.55 + 0.5 * energyRatio)
					local massScale = target.chassis.AssemblyMass / math.max(1, target.spec.massKg)
					target.chassis:ApplyImpulse(
						Vector3.new(
							fwdA.X * imp * 0.55 * scale * massScale,
							imp * 0.85 * gravityScale * massScale,
							fwdA.Z * imp * 0.55 * scale * massScale
						)
					)
					target.chassis:ApplyAngularImpulse(
						Vector3.new(
							(math.random() - 0.5) * 65 * massScale,
							0,
							(math.random() - 0.5) * 65 * massScale
						)
					)

					local dmg = math.round(6 + energyRatio * 14)
					applyDamageAndDetach(target, dmg, fwdA + Vector3.new(0, 0.8, 0), attacker.id)
					attacker.damageDealt += dmg
					attacker.aggressionHits += 1
					attacker.punchHitDone = true
					attacker.weaponRpm *= 0.65
					attacker.weaponHeat = math.min(1, attacker.weaponHeat + 0.07 * energyRatio)

					table.insert(events, {
						position = (posA + posB) * 0.5,
						energyJ = math.max(1500, math.round(drumEnergy)),
						attacker = attacker.id,
						defender = target.id,
					})
					break
				end
			end
		end

		return events
	end

	local function resolveRobotVsRobot(idA: Types.SlotId, idB: Types.SlotId): Types.ImpactEvent?
		local a = robots[idA]
		local b = robots[idB]
		if not a or not b or a.hp <= 0 or b.hp <= 0 then
			return nil
		end
		local now = os.clock()
		if now - a.lastHitAtSec < 0.14 and now - b.lastHitAtSec < 0.14 then
			return nil
		end

		local scale = Config.MetersToStuds
		local gravityScale = math.sqrt(scale * Workspace.Gravity / 9.81)
		local posA = a.chassis.Position
		local posB = b.chassis.Position
		local mid = (posA + posB) * 0.5
		local delta = posB - posA
		if delta.Magnitude < 0.01 then
			return nil
		end
		local dirAtoB = delta.Unit

		local fwdA = a.chassis.CFrame.LookVector
		local fwdB = b.chassis.CFrame.LookVector

		local aFrontHit = a.spec.fullBody360 == true or fwdA:Dot(dirAtoB) > 0.32
		local bFrontHit = b.spec.fullBody360 == true or fwdB:Dot(-dirAtoB) > 0.32

		local aSpinnerPower = if aFrontHit then RobotCatalog.computeWeaponEnergyJ(a.spec.weaponInertiaKgM2, a.weaponRpm) else 0
		local bSpinnerPower = if bFrontHit then RobotCatalog.computeWeaponEnergyJ(b.spec.weaponInertiaKgM2, b.weaponRpm) else 0
		if a.spec.weaponType == "hammersaw" and a.weaponLiftRad <= 0.65 then
			aSpinnerPower = 0
		elseif a.spec.weaponType == "lifter_spinner" then
			aSpinnerPower *= 0.65
		elseif a.spec.weaponType == "punch_drum" and a.punchActiveSec <= 0 then
			aSpinnerPower *= 0.45
		end
		if b.spec.weaponType == "hammersaw" and b.weaponLiftRad <= 0.65 then
			bSpinnerPower = 0
		elseif b.spec.weaponType == "lifter_spinner" then
			bSpinnerPower *= 0.65
		elseif b.spec.weaponType == "punch_drum" and b.punchActiveSec <= 0 then
			bSpinnerPower *= 0.45
		end

		local function applySpinnerStrike(
			attacker: PhysicsRobot,
			defender: PhysicsRobot,
			energyJ: number,
			dir: Vector3,
			defenderFrontHit: boolean
		): Types.ImpactEvent?
			if energyJ < 250 then
				return nil
			end
			attacker.lastHitAtSec = now

			local ratio = math.clamp(energyJ / Config.MaxEnergyJ, 0, 1.05)
			local defMassScale = defender.chassis.AssemblyMass / math.max(1, defender.spec.massKg)
			local attMassScale = attacker.chassis.AssemblyMass / math.max(1, attacker.spec.massKg)
			local protected = isHighClearanceProtected(defender, attacker)
			local impulseScale = if protected then 0.45 else 1.0

			local launchUp = (if attacker.spec.weaponType == "vert_spinner" then 340 else 115)
				* ratio
				* gravityScale
				* defMassScale
				* impulseScale
			local pushAway = 360 * ratio * scale * 1.35 * defMassScale * impulseScale

			defender.chassis:ApplyImpulse(Vector3.new(dir.X * pushAway, launchUp, dir.Z * pushAway))
			defender.chassis:ApplyAngularImpulse(
				Vector3.new(
					(math.random() - 0.5) * 85 * ratio * defMassScale * impulseScale,
					(if attacker.spec.weaponType == "horiz_spinner" then 110 else 30) * ratio * defMassScale * impulseScale,
					(math.random() - 0.5) * 85 * ratio * defMassScale * impulseScale
				)
			)

			local recoilScale = attacker.spec.recoilScale or 1.0
			local recoilPush = 340 * ratio * scale * 0.35 * recoilScale * attMassScale
			attacker.chassis:ApplyImpulse(
				Vector3.new(-dir.X * recoilPush, 24 * ratio * gravityScale * recoilScale * attMassScale, -dir.Z * recoilPush)
			)

			attacker.weaponRpm *= 0.65
			attacker.weaponHeat = math.min(1, attacker.weaponHeat + 0.07 * ratio)

			local rawDmg = 5 + ratio * 23
			if protected then
				rawDmg *= 0.55
			elseif defenderFrontHit and defender.spec.weaponType == "wedge" then
				rawDmg *= 0.75
			elseif defenderFrontHit and defender.spec.weaponType == "punch_drum" and defender.punchActiveSec <= 0 then
				rawDmg *= 0.80
			end
			local dmg = math.max(2, math.round(rawDmg))

			local localHit = defender.chassis.CFrame:PointToObjectSpace(attacker.chassis.Position)
			local isSideHit = math.abs(localHit.X) > math.abs(localHit.Z) * 0.65
			local hitSide: "Left" | "Right" = if localHit.X < 0 then "Left" else "Right"

			applyDamageAndDetach(defender, dmg, dir + Vector3.new(0, 0.4, 0), attacker.id, protected, isSideHit, hitSide)
			attacker.damageDealt += dmg
			attacker.aggressionHits += 1

			local attSparks = attacker.spawned.sparkEmitter
			if attSparks then
				attSparks:Emit(math.clamp(math.round(6 + ratio * 22), 6, 28))
			end

			return {
				position = mid,
				energyJ = energyJ,
				attacker = attacker.id,
				defender = defender.id,
			}
		end

		if aSpinnerPower >= bSpinnerPower and aSpinnerPower > 250 then
			return applySpinnerStrike(a, b, aSpinnerPower, dirAtoB, bFrontHit)
		elseif bSpinnerPower > 250 then
			return applySpinnerStrike(b, a, bSpinnerPower, -dirAtoB, aFrontHit)
		end

		local vA = a.chassis.AssemblyLinearVelocity
		local vB = b.chassis.AssemblyLinearVelocity
		local relSpeedMps = Vector3.new(vA.X - vB.X, 0, vA.Z - vB.Z).Magnitude / scale
		if relSpeedMps > 1.8 then
			a.lastHitAtSec = now
			b.lastHitAtSec = now
			local ramDmg = math.min(4, math.floor(relSpeedMps * 0.6))
			if ramDmg > 0 then
				if aFrontHit then
					applyDamageAndDetach(b, ramDmg, dirAtoB, a.id)
					a.damageDealt += ramDmg
					a.aggressionHits += 1
				end
				if bFrontHit then
					applyDamageAndDetach(a, ramDmg, -dirAtoB, b.id)
					b.damageDealt += ramDmg
					b.aggressionHits += 1
				end
			end
			return {
				position = mid,
				energyJ = 0.5 * ((a.spec.massKg + b.spec.massKg) * 0.5) * relSpeedMps * relSpeedMps,
				attacker = idA,
				defender = idB,
			}
		end

		return nil
	end

	local function resolveRobotVsWall(slot: Types.SlotId, hitPos: Vector3): Types.ImpactEvent?
		local r = robots[slot]
		local now = os.clock()
		if not r or now - r.lastHitAtSec < 0.2 then
			return nil
		end

		local scale = Config.MetersToStuds
		local vel = r.chassis.AssemblyLinearVelocity
		local speedMps = Vector3.new(vel.X, 0, vel.Z).Magnitude / scale
		local energyJ = RobotCatalog.computeWeaponEnergyJ(r.spec.weaponInertiaKgM2, r.weaponRpm)

		if speedMps > 2.6 or energyJ > 2000 then
			r.lastHitAtSec = now
			local sparks = r.spawned.sparkEmitter
			if sparks then
				sparks:Emit(10)
			end
			return {
				position = hitPos,
				energyJ = math.max(energyJ * 0.25, 0.5 * r.spec.massKg * speedMps * speedMps),
				attacker = slot,
				defender = "wall",
			}
		end
		return nil
	end

	local controller: RobotPhysicsController = {} :: any

	function controller:setArena(nextArenaId: Types.ArenaId): ()
		arenaId = nextArenaId
		arenaSpec = ArenaConfig.getArenaConfig(arenaId)
	end

	function controller:setKoBehavior(behavior: KoBehavior): ()
		koBehavior = behavior
	end

	function controller:sanitizeInput(raw: any): Types.ControlInput
		if typeof(raw) ~= "table" then
			return {
				throttle = 0,
				steer = 0,
				strafe = 0,
				weapon = 0,
				boost = false,
				srimech = false,
				invertDrive = false,
				failsafe = false,
			}
		end
		return {
			throttle = clampFinite(raw.throttle, -1, 1, 0),
			steer = clampFinite(raw.steer, -1, 1, 0),
			strafe = clampFinite(raw.strafe, -1, 1, 0),
			weapon = clampFinite(raw.weapon, 0, 1, 0),
			boost = raw.boost == true,
			srimech = raw.srimech == true,
			invertDrive = raw.invertDrive == true,
			failsafe = raw.failsafe == true,
		}
	end

	function controller:removeRobot(slot: Types.SlotId): ()
		local existing = robots[slot]
		if not existing then
			return
		end
		if existing.touchedConn then
			existing.touchedConn:Disconnect()
			existing.touchedConn = nil
		end
		if existing.spawned.model.Parent then
			existing.spawned.model:Destroy()
		end
		robots[slot] = nil
	end

	function controller:clearRobots(): ()
		for _, slot in Types.ALL_SLOTS do
			self:removeRobot(slot)
		end
		table.clear(pendingCollisions)
		RobotSpawner.clearDebris()
	end

	function controller:spawnRobot(
		slot: Types.SlotId,
		robotId: string,
		positionStuds: Vector3?,
		yawRad: number?,
		ownerPlayer: Player?
	): PhysicsRobot
		self:removeRobot(slot)

		local defaultPos, defaultYaw = ArenaConfig.getStartPosition(arenaId, slot)
		local spawnPos = positionStuds or defaultPos
		local spawnYaw = yawRad or defaultYaw
		local spawned = RobotSpawner.spawn(slot, robotId, spawnPos, spawnYaw)
		if ownerPlayer then
			spawned.model:SetAttribute("OwnerUserId", ownerPlayer.UserId)
		end

		local physRobot: PhysicsRobot = {
			id = slot,
			spec = spawned.spec,
			spawned = spawned,
			chassis = spawned.chassis,
			weaponRpm = 0,
			weaponAngleRad = 0,
			weaponLiftRad = 0,
			weaponSpinSecondaryRad = 0,
			flipperCooldownSec = 0,
			dashActiveSec = 0,
			dashHitDone = false,
			punchActiveSec = 0,
			punchHitDone = false,
			flameHeat = 0,
			flameOverheated = false,
			flameTickAccum = 0,
			crushTargetSlot = nil,
			crushHoldSec = 0,
			crushTickAccum = 0,
			wheelAngleRad = 0,
			airbornePeakY = spawned.chassis.Position.Y,
			wasAirborne = false,
			lastAttackerSlot = nil,
			lastAttackedAtSec = 0,
			initialWheelDetachCount = 0,
			boostActiveSec = 0,
			boostCooldownSec = 0,
			srimechCooldownSec = 0,
			weaponHeat = 0,
			weaponOverheated = false,
			nextOverheatSparkAt = 0,
			leftWheelsLost = 0,
			rightWheelsLost = 0,
			totalInitialWheels = #spawned.wheels,
			nextShortCircuitAt = os.clock() + 1.0,
			lastScrapeSparkAt = 0,
			hp = spawned.spec.maxHp,
			lastSyncedHealth = spawned.spec.maxHp,
			inverted = false,
			failsafe = false,
			koTriggered = false,
			damageDealt = 0,
			aggressionHits = 0,
			lastHitAtSec = os.clock() - 10,
			lastHazardAtSec = os.clock() - 10,
			nextDetachHpRatio = 0.75,
			ownerPlayer = ownerPlayer,
			touchedConn = nil,
		}

		physRobot.touchedConn = spawned.chassis.Touched:Connect(function(hit: BasePart)
			if hit:IsDescendantOf(spawned.model) then
				return
			end
			if hit.Name == "Floor" or hit.Name == "ArenaFloor" or hit.Name == "Baseplate" then
				return
			end
			local otherSlot = getSlotFromPart(hit)
			if otherSlot and otherSlot ~= slot then
				table.insert(pendingCollisions, {
					kind = "robot_robot",
					slotA = slot,
					slotB = otherSlot,
					position = (spawned.chassis.Position + hit.Position) * 0.5,
				})
			elseif hit.Anchored then
				-- Ignore gentle floor seams or low ramps beneath the robot
				local hitTopY = hit.Position.Y + hit.Size.Y * 0.5
				local chassisBottomY = spawned.chassis.Position.Y - spawned.chassis.Size.Y * 0.35
				if hit.Size.Y > 0.8 and hitTopY > chassisBottomY then
					table.insert(pendingCollisions, {
						kind = "robot_wall",
						slotA = slot,
						slotB = nil,
						position = spawned.chassis.Position,
					})
				end
			end
		end)

		physRobot.initialWheelDetachCount = countIntactHugeWheels(physRobot)
		robots[slot] = physRobot
		updateRobotVisualHud(physRobot)
		return physRobot
	end

	function controller:getRobot(slot: Types.SlotId): PhysicsRobot?
		return robots[slot]
	end

	function controller:getAllRobots(): { PhysicsRobot }
		local list: { PhysicsRobot } = {}
		for _, slot in Types.ALL_SLOTS do
			local r = robots[slot]
			if r then
				table.insert(list, r)
			end
		end
		return list
	end

	function controller:getTelemetry(
		slot: Types.SlotId,
		controlSec: number?,
		immobilizedSec: number?,
		pinningSec: number?
	): Types.RobotTelemetry?
		local r = robots[slot]
		if not r then
			return nil
		end
		local scale = Config.MetersToStuds
		local vel = r.chassis.AssemblyLinearVelocity
		local speedMps = Vector3.new(vel.X, 0, vel.Z).Magnitude / scale
		local energyJ = RobotCatalog.computeWeaponEnergyJ(r.spec.weaponInertiaKgM2, r.weaponRpm)

		return {
			id = slot,
			name = r.spec.name,
			hp = r.hp,
			maxHp = r.spec.maxHp,
			speedMps = speedMps,
			weaponRpm = math.round(r.weaponRpm),
			weaponMaxRpm = r.spec.weaponMaxRpm,
			weaponEnergyJ = math.round(energyJ),
			weaponActive = r.weaponRpm > 200
				or r.weaponLiftRad > 0.05
				or r.dashActiveSec > 0
				or r.punchActiveSec > 0
				or (r.spawned.flameEmitter ~= nil and r.spawned.flameEmitter.Enabled)
				or r.crushTargetSlot ~= nil,
			inverted = r.inverted,
			failsafe = r.failsafe,
			eliminated = r.hp <= 0,
			immobilizedSec = immobilizedSec or 0,
			pinningSec = pinningSec or 0,
			damageDealt = r.damageDealt,
			controlSec = controlSec or 0,
			aggressionHits = r.aggressionHits,
		}
	end

	function controller:step(
		dt: number,
		inputs: { [Types.SlotId]: Types.ControlInput },
		weaponAllowed: boolean,
		driveAllowed: boolean
	): { Types.ImpactEvent }
		local clampedDt = math.min(dt, 0.05)
		local now = os.clock()

		local scale = Config.MetersToStuds
		local gravityScale = math.sqrt(scale * Workspace.Gravity / 9.81)
		local impacts: { Types.ImpactEvent } = {}

		local rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Exclude
		local robotsFolder = Workspace:FindFirstChild("BattleBotsRobots")
		if robotsFolder then
			rayParams.FilterDescendantsInstances = { robotsFolder }
		end

		for _, robot in robots do
			local chassis = robot.chassis
			if chassis.Parent then
				-- Accept external hazard damage written to Track B's "Health" attribute (Killsaw/Pulverizer/WallScrew)
				local extHealth = robot.spawned.model:GetAttribute("Health")
				if typeof(extHealth) == "number" and extHealth < robot.lastSyncedHealth then
					local extDmg = robot.lastSyncedHealth - extHealth
					applyDamageAndDetach(robot, extDmg, Vector3.new(0, 1, 0), nil)
				end

				local cf = chassis.CFrame
				local up = cf.UpVector
				robot.inverted = up.Y < 0

				local rawInput = inputs[robot.id]
				local input: Types.ControlInput? = if rawInput then self:sanitizeInput(rawInput) else nil
				local activeFailsafe = not input or input.failsafe
				robot.failsafe = activeFailsafe

				local forwardXZ = flatUnit(cf.LookVector, Vector3.new(0, 0, -1))
				local rightXZ = Vector3.new(-forwardXZ.Z, 0, forwardXZ.X)
				local lv = chassis.AssemblyLinearVelocity
				local av = chassis.AssemblyAngularVelocity
				local mass = chassis.AssemblyMass

				local hStuds = robot.spec.dimensions.height * scale
				local extraClearance = if robot.spec.highClearance then 1.2 else 0
				local groundHit = Workspace:Raycast(
					chassis.Position,
					Vector3.new(0, -(hStuds * 0.65 + 1.4 + extraClearance), 0),
					rayParams
				)
				local grounded = groundHit ~= nil and math.abs(up.Y) > 0.35

				-- Fall damage tracking (useful for Hydra / high flippers / vertical spinners)
				if not grounded then
					robot.wasAirborne = true
					if chassis.Position.Y > robot.airbornePeakY then
						robot.airbornePeakY = chassis.Position.Y
					end
				elseif robot.wasAirborne then
					local dropMeters = (robot.airbornePeakY - chassis.Position.Y) / scale
					robot.wasAirborne = false
					robot.airbornePeakY = chassis.Position.Y
					if dropMeters > 1.8 and robot.hp > 0 then
						local fallDmg = math.clamp(math.round((dropMeters - 1.5) * 4.5), 3, 16)
						local creditAttacker = if robot.lastAttackerSlot and (now - robot.lastAttackedAtSec) < 4.5
							then robot.lastAttackerSlot
							else nil
						applyDamageAndDetach(robot, fallDmg, Vector3.new(0, 1, 0), creditAttacker)
						if creditAttacker then
							local att = robots[creditAttacker]
							if att then
								att.damageDealt += fallDmg
							end
						end
						table.insert(impacts, {
							position = chassis.Position,
							energyJ = fallDmg * 180,
							attacker = creditAttacker or "wall",
							defender = robot.id,
						})
					end
				else
					robot.airbornePeakY = chassis.Position.Y
				end

				-- Wheel-loss mobility penalty (HUGE giant wheels + standard wheeled bots)
				local mobilityScale = 1.0
				if robot.spec.highClearance and robot.initialWheelDetachCount > 0 then
					local intactWheels = countIntactHugeWheels(robot)
					if intactWheels == 0 then
						mobilityScale = 0.45
					elseif intactWheels < robot.initialWheelDetachCount then
						mobilityScale = 0.70
					end
				elseif robot.totalInitialWheels > 0 then
					local totalLost = robot.leftWheelsLost + robot.rightWheelsLost
					if totalLost > 0 then
						mobilityScale = math.max(0.45, 1.0 - totalLost * 0.14)
					end
				end

				-- Cooldowns & Overdrive Boost
				if robot.boostCooldownSec > 0 then
					robot.boostCooldownSec = math.max(0, robot.boostCooldownSec - clampedDt)
				end
				if robot.boostActiveSec > 0 then
					robot.boostActiveSec = math.max(0, robot.boostActiveSec - clampedDt)
				end

				if
					grounded
					and driveAllowed
					and not activeFailsafe
					and input
					and robot.hp > 0
					and input.boost == true
					and robot.boostCooldownSec <= 0
					and robot.boostActiveSec <= 0
				then
					robot.boostActiveSec = 1.5
					robot.boostCooldownSec = 6.5
					local boostInvSign = if input.invertDrive then -1 else 1
					local boostDirSign = if input.throttle < -0.2 then -boostInvSign else boostInvSign
					chassis:ApplyImpulse(forwardXZ * (2.6 * scale * mass * boostDirSign))
				end

				if robot.spawned.boostEmitter then
					robot.spawned.boostEmitter.Enabled = (robot.boostActiveSec > 0 and robot.hp > 0 and not activeFailsafe)
				end

				-- Self-righting (Srimech)
				if robot.srimechCooldownSec > 0 then
					robot.srimechCooldownSec = math.max(0, robot.srimechCooldownSec - clampedDt)
				end
				if
					robot.inverted
					and grounded
					and driveAllowed
					and not activeFailsafe
					and input
					and robot.hp > 0
					and input.srimech == true
					and robot.srimechCooldownSec <= 0
				then
					robot.srimechCooldownSec = 3.5
					local rollAxis = flatUnit(cf.LookVector, Vector3.new(0, 0, -1))
					chassis:ApplyImpulse(Vector3.new(0, mass * 22 * gravityScale, 0))
					chassis:ApplyAngularImpulse(rollAxis * (mass * 18.5))
					local wt = robot.spec.weaponType
					if wt == "flipper" or wt == "lifter" or wt == "lifter_spinner" or wt == "hammer" or wt == "wedge" then
						robot.weaponLiftRad = math.max(robot.weaponLiftRad, 0.85)
					end
					if robot.spawned.sparkEmitter then
						robot.spawned.sparkEmitter:Emit(10)
					end
				end

				local boostSpeedMult = if robot.boostActiveSec > 0 then 1.35 else 1.0
				local boostAccelMult = if robot.boostActiveSec > 0 then 1.45 else 1.0

				-- Progressive damage smoke & electrical short-circuit sparks
				if robot.hp > 0 then
					local hpRatio = robot.hp / math.max(1, robot.spec.maxHp)
					local smoke = robot.spawned.smokeEmitter
					if smoke then
						if hpRatio <= 0.25 then
							smoke.Enabled = true
							smoke.Rate = 18
							smoke.Color = ColorSequence.new(Color3.fromRGB(48, 52, 60), Color3.fromRGB(18, 20, 24))
						elseif hpRatio <= 0.50 then
							smoke.Enabled = true
							smoke.Rate = 8
							smoke.Color = ColorSequence.new(Color3.fromRGB(120, 128, 140), Color3.fromRGB(70, 76, 86))
						else
							smoke.Enabled = false
						end
					end

					if hpRatio <= 0.25 and now >= robot.nextShortCircuitAt then
						robot.nextShortCircuitAt = now + 0.6 + math.random() * 0.8
						if robot.spawned.sparkEmitter then
							robot.spawned.sparkEmitter:Emit(math.random(6, 10))
						end
					end
				end

				-- Inverted spinner scraping steel floor sparks
				if robot.inverted and grounded and robot.weaponRpm > 800 and robot.hp > 0 then
					if now - robot.lastScrapeSparkAt >= 0.18 then
						robot.lastScrapeSparkAt = now
						if robot.spawned.sparkEmitter then
							robot.spawned.sparkEmitter:Emit(8)
						end
						table.insert(impacts, {
							position = chassis.Position - Vector3.new(0, hStuds * 0.3, 0),
							energyJ = 400,
							attacker = robot.id,
							defender = "wall",
						})
					end
				end

				if grounded and driveAllowed and not activeFailsafe and input and robot.hp > 0 then
					local invSign = if input.invertDrive then -1 else 1
					local throttle = math.clamp(input.throttle, -1, 1) * invSign
					local steer = math.clamp(input.steer, -1, 1)
					local strafe = clampFinite(input.strafe, -1, 1, 0) * invSign

					local flatVel = Vector3.new(lv.X, 0, lv.Z)
					local fwdSpeedStuds = flatVel:Dot(forwardXZ)
					local latSpeedStuds = flatVel:Dot(rightXZ)

					local desiredSpeedStuds = throttle * robot.spec.maxSpeedMps * mobilityScale * boostSpeedMult * scale
					local speedErrStuds = desiredSpeedStuds - fwdSpeedStuds
					local maxAccelStuds = (robot.spec.driveForceN / math.max(1, robot.spec.massKg)) * mobilityScale * boostAccelMult * scale * 2.2
					local accelStuds = math.clamp(speedErrStuds * 12, -maxAccelStuds, maxAccelStuds)
					local driveImpulse = forwardXZ * (accelStuds * mass * clampedDt)
					chassis:ApplyImpulse(driveImpulse)

					if robot.spec.omniDrive then
						local desiredLatStuds = strafe * robot.spec.maxSpeedMps * 0.85 * mobilityScale * boostSpeedMult * scale
						local latErrStuds = desiredLatStuds - latSpeedStuds
						local latAccelStuds = math.clamp(latErrStuds * 12, -maxAccelStuds, maxAccelStuds)
						chassis:ApplyImpulse(rightXZ * (latAccelStuds * mass * clampedDt))
					else
						local latImpulse = rightXZ * (-latSpeedStuds * 8.5 * mass * clampedDt)
						chassis:ApplyImpulse(latImpulse)
					end

					local driftBias = robot.rightWheelsLost - robot.leftWheelsLost
					local driftYaw = -driftBias * throttle * 0.95
					local desiredYawRate = -steer * 5.2 * mobilityScale + driftYaw
					local yawErr = desiredYawRate - av.Y
					local wStuds = robot.spec.dimensions.width * scale
					local lStuds = robot.spec.dimensions.length * scale
					local approxIyy = mass * (wStuds * wStuds + lStuds * lStuds) / 12
					local maxAlpha = (robot.spec.turnTorqueNm / math.max(1, robot.spec.massKg)) * mobilityScale * 16
					local yawAlpha = math.clamp(yawErr * 16, -maxAlpha, maxAlpha)
					chassis:ApplyAngularImpulse(Vector3.new(0, yawAlpha * approxIyy * clampedDt, 0))

					robot.wheelAngleRad = (robot.wheelAngleRad + (fwdSpeedStuds / (0.075 * scale)) * clampedDt) % (math.pi * 2)
				elseif grounded then
					local flatVel = Vector3.new(lv.X, 0, lv.Z)
					chassis:ApplyImpulse(-flatVel * (4.0 * mass * clampedDt))
				end

				if robot.flipperCooldownSec > 0 then
					robot.flipperCooldownSec = math.max(0, robot.flipperCooldownSec - clampedDt)
				end
				if robot.dashActiveSec > 0 then
					robot.dashActiveSec = math.max(0, robot.dashActiveSec - clampedDt)
				end
				if robot.punchActiveSec > 0 then
					robot.punchActiveSec = math.max(0, robot.punchActiveSec - clampedDt)
				end

				local function updateSpinnerHeat(maxBaseRpm: number): number
					local rpmRatio = if maxBaseRpm > 0 then math.clamp(robot.weaponRpm / maxBaseRpm, 0, 1) else 0
					if not robot.weaponOverheated and rpmRatio > 0.78 then
						robot.weaponHeat = math.min(1, robot.weaponHeat + (rpmRatio - 0.70) * 0.24 * clampedDt)
						if robot.weaponHeat >= 1.0 then
							robot.weaponOverheated = true
						end
					else
						local coolRate = if rpmRatio < 0.25 then 0.24 else 0.14
						robot.weaponHeat = math.max(0, robot.weaponHeat - coolRate * clampedDt)
						if robot.weaponOverheated and robot.weaponHeat <= 0.55 then
							robot.weaponOverheated = false
						end
					end
					if robot.weaponOverheated and robot.hp > 0 and now >= robot.nextOverheatSparkAt then
						robot.nextOverheatSparkAt = now + 0.45 + math.random() * 0.35
						if robot.spawned.sparkEmitter then
							robot.spawned.sparkEmitter:Emit(5)
						end
					end
					return if robot.weaponOverheated then maxBaseRpm * 0.72 else maxBaseRpm
				end

				local wType = robot.spec.weaponType
				if wType == "vert_spinner" or wType == "horiz_spinner" then
					local targetPower = if weaponAllowed and not activeFailsafe and input and robot.hp > 0
						then math.clamp(input.weapon, 0, 1)
						else 0
					local maxBaseRpm = if robot.spec.maxEnergyJ
						then RobotCatalog.clampWeaponRpmToKstuLimit(
							robot.spec.weaponInertiaKgM2,
							robot.spec.weaponMaxRpm,
							robot.spec.maxEnergyJ
						)
						else robot.spec.weaponMaxRpm
					local maxAllowedRpm = updateSpinnerHeat(maxBaseRpm)
					local targetRpm = targetPower * maxAllowedRpm

					if targetRpm > robot.weaponRpm then
						local spinRate = maxBaseRpm / math.max(0.5, robot.spec.weaponSpinUpSec)
						robot.weaponRpm = math.min(targetRpm, robot.weaponRpm + spinRate * clampedDt)
					else
						local coastRate = maxBaseRpm / math.max(1.0, robot.spec.weaponCoastDownSec)
						robot.weaponRpm = math.max(targetRpm, robot.weaponRpm - coastRate * clampedDt)
					end

					local omega = (robot.weaponRpm * math.pi * 2) / 60
					robot.weaponAngleRad = (robot.weaponAngleRad + omega * clampedDt) % (math.pi * 2)

					if wType == "vert_spinner" and robot.weaponRpm > 800 and math.abs(av.Y) > 0.4 and maxBaseRpm > 0 then
						local gyroScale = robot.spec.gyroScale or 1.0
						local gyroRoll = av.Y * (robot.weaponRpm / maxBaseRpm) * (mass * 0.45 * gyroScale) * clampedDt
						chassis:ApplyAngularImpulse(forwardXZ * gyroRoll)
					end
				elseif wType == "punch_drum" then
					local drumAllowed = weaponAllowed and not activeFailsafe and robot.hp > 0
					local drumSpinning = drumAllowed and input ~= nil and input.weapon > 0.1
					local maxBaseRpm = if robot.spec.maxEnergyJ
						then RobotCatalog.clampWeaponRpmToKstuLimit(
							robot.spec.weaponInertiaKgM2,
							robot.spec.weaponMaxRpm,
							robot.spec.maxEnergyJ
						)
						else robot.spec.weaponMaxRpm
					local maxAllowedRpm = updateSpinnerHeat(maxBaseRpm)
					local targetRpm = if drumSpinning then maxAllowedRpm else 0
					if targetRpm > robot.weaponRpm then
						local spinRate = maxBaseRpm / math.max(0.5, robot.spec.weaponSpinUpSec)
						robot.weaponRpm = math.min(targetRpm, robot.weaponRpm + spinRate * clampedDt)
					else
						local coastRate = maxBaseRpm / math.max(1.0, robot.spec.weaponCoastDownSec)
						robot.weaponRpm = math.max(targetRpm, robot.weaponRpm - coastRate * clampedDt)
					end
					local omega = (robot.weaponRpm * math.pi * 2) / 60
					robot.weaponAngleRad = (robot.weaponAngleRad + omega * clampedDt) % (math.pi * 2)

					local triggered = drumAllowed and input ~= nil and input.weapon > 0.5
					if triggered and robot.flipperCooldownSec <= 0 then
						if robot.inverted then
							if grounded then
								robot.flipperCooldownSec = 0.85
								chassis:ApplyImpulse(Vector3.new(0, mass * 22 * gravityScale, 0))
								chassis:ApplyAngularImpulse(cf.LookVector * (mass * 14))
							end
						else
							robot.flipperCooldownSec = robot.spec.weaponCooldownSec or 1.0
							robot.punchActiveSec = 0.28
							robot.punchHitDone = false
							robot.weaponLiftRad = 0.30 * scale
						end
					end

					if robot.punchActiveSec > 0 then
						for _, ev in stepPunchDrumImpact(robot, scale) do
							table.insert(impacts, ev)
						end
					else
						robot.weaponLiftRad = math.max(0, robot.weaponLiftRad - clampedDt * (1.2 * scale))
					end
				elseif wType == "lifter_spinner" then
					local sawAllowed = weaponAllowed and not activeFailsafe and robot.hp > 0
					local sawSpinning = sawAllowed and input ~= nil and input.weapon > 0.1
					local maxBaseRpm = if robot.spec.maxEnergyJ
						then RobotCatalog.clampWeaponRpmToKstuLimit(
							robot.spec.weaponInertiaKgM2,
							robot.spec.weaponMaxRpm,
							robot.spec.maxEnergyJ
						)
						else robot.spec.weaponMaxRpm
					local maxAllowedRpm = updateSpinnerHeat(maxBaseRpm)
					local targetRpm = if sawSpinning then maxAllowedRpm else 0
					if targetRpm > robot.weaponRpm then
						local spinRate = maxBaseRpm / math.max(0.5, robot.spec.weaponSpinUpSec)
						robot.weaponRpm = math.min(targetRpm, robot.weaponRpm + spinRate * clampedDt)
					else
						local coastRate = maxBaseRpm / math.max(1.0, robot.spec.weaponCoastDownSec)
						robot.weaponRpm = math.max(targetRpm, robot.weaponRpm - coastRate * clampedDt)
					end
					local omega = (robot.weaponRpm * math.pi * 2) / 60
					robot.weaponSpinSecondaryRad = (robot.weaponSpinSecondaryRad + omega * clampedDt) % (math.pi * 2)

					local triggered = sawAllowed and input ~= nil and input.weapon > 0.5
					if triggered and robot.flipperCooldownSec <= 0 then
						robot.weaponLiftRad = 1.25
						robot.flipperCooldownSec = robot.spec.weaponCooldownSec or 1.15
						for _, ev in tryLifterSpinnerStrike(robot, grounded) do
							table.insert(impacts, ev)
						end
					else
						robot.weaponLiftRad = math.max(0, robot.weaponLiftRad - clampedDt * 3.0)
					end
				elseif wType == "hammersaw" then
					local sawAllowed = weaponAllowed and not activeFailsafe and robot.hp > 0
					local sawSpinning = sawAllowed and input ~= nil and input.weapon > 0.1
					local maxBaseRpm = if robot.spec.maxEnergyJ
						then RobotCatalog.clampWeaponRpmToKstuLimit(
							robot.spec.weaponInertiaKgM2,
							robot.spec.weaponMaxRpm,
							robot.spec.maxEnergyJ
						)
						else robot.spec.weaponMaxRpm
					local maxAllowedRpm = updateSpinnerHeat(maxBaseRpm)
					local targetRpm = if sawSpinning then maxAllowedRpm else 0
					if targetRpm > robot.weaponRpm then
						local spinRate = maxBaseRpm / math.max(0.5, robot.spec.weaponSpinUpSec)
						robot.weaponRpm = math.min(targetRpm, robot.weaponRpm + spinRate * clampedDt)
					else
						local coastRate = maxBaseRpm / math.max(1.0, robot.spec.weaponCoastDownSec)
						robot.weaponRpm = math.max(targetRpm, robot.weaponRpm - coastRate * clampedDt)
					end
					local omega = (robot.weaponRpm * math.pi * 2) / 60
					robot.weaponSpinSecondaryRad = (robot.weaponSpinSecondaryRad + omega * clampedDt) % (math.pi * 2)

					local triggered = sawAllowed and input ~= nil and input.weapon > 0.5
					if triggered and robot.flipperCooldownSec <= 0 then
						robot.weaponLiftRad = 1.75
						robot.flipperCooldownSec = robot.spec.weaponCooldownSec or 1.25
						for _, ev in tryHammersawStrike(robot, grounded) do
							table.insert(impacts, ev)
						end
					else
						robot.weaponLiftRad = math.max(0, robot.weaponLiftRad - clampedDt * 3.8)
					end
				elseif wType == "crusher" then
					local triggered = weaponAllowed and not activeFailsafe and input ~= nil and robot.hp > 0 and input.weapon > 0.5
					if triggered and robot.flipperCooldownSec <= 0 and robot.crushTargetSlot == nil then
						robot.weaponLiftRad = 0.85
						robot.flipperCooldownSec = robot.spec.weaponCooldownSec or 1.5
						for _, ev in tryCrusherBite(robot) do
							table.insert(impacts, ev)
						end
					elseif robot.crushTargetSlot ~= nil then
						for _, ev in stepCrusherHold(robot, clampedDt, weaponAllowed, activeFailsafe, forwardXZ) do
							table.insert(impacts, ev)
						end
					else
						robot.weaponLiftRad = math.max(0, robot.weaponLiftRad - clampedDt * 2.5)
					end
				elseif wType == "lifter" then
					local triggered = weaponAllowed and not activeFailsafe and input ~= nil and robot.hp > 0 and input.weapon > 0.5
					if triggered and robot.flipperCooldownSec <= 0 then
						robot.weaponLiftRad = 1.05
						robot.flipperCooldownSec = robot.spec.weaponCooldownSec or 0.65
						for _, ev in tryLifterStrike(robot, grounded) do
							table.insert(impacts, ev)
						end
					else
						robot.weaponLiftRad = math.max(0, robot.weaponLiftRad - clampedDt * 3.2)
					end
				elseif wType == "flamethrower" then
					local firing = weaponAllowed and not activeFailsafe and input ~= nil and robot.hp > 0 and input.weapon > 0.5
					for _, ev in stepFlamethrower(robot, clampedDt, firing) do
						table.insert(impacts, ev)
					end
				elseif wType == "dash_ram" then
					local triggered = weaponAllowed and not activeFailsafe and input ~= nil and robot.hp > 0 and input.weapon > 0.5
					if triggered and robot.flipperCooldownSec <= 0 then
						if robot.inverted then
							if grounded then
								robot.flipperCooldownSec = 0.9
								chassis:ApplyImpulse(Vector3.new(0, mass * 22 * gravityScale, 0))
								chassis:ApplyAngularImpulse(cf.LookVector * (mass * 14))
							end
						elseif grounded then
							robot.flipperCooldownSec = robot.spec.weaponCooldownSec or 1.35
							robot.dashActiveSec = 0.38
							robot.dashHitDone = false
							robot.weaponLiftRad = 0.55
							chassis:ApplyImpulse(forwardXZ * (6.5 * scale * mass))
							if robot.spawned.dashEmitter then
								robot.spawned.dashEmitter:Emit(18)
							end
						end
					end

					if robot.dashActiveSec > 0 then
						for _, ev in stepDashImpact(robot, scale) do
							table.insert(impacts, ev)
						end
					else
						robot.weaponLiftRad = math.max(0, robot.weaponLiftRad - clampedDt * 3.5)
					end
				elseif wType == "hammer" then
					local triggered = weaponAllowed and not activeFailsafe and input ~= nil and robot.hp > 0 and input.weapon > 0.5
					if triggered and robot.flipperCooldownSec <= 0 then
						robot.weaponLiftRad = 1.65
						robot.flipperCooldownSec = robot.spec.weaponCooldownSec or 1.15
						for _, ev in tryHammerStrike(robot, grounded) do
							table.insert(impacts, ev)
						end
					else
						robot.weaponLiftRad = math.max(0, robot.weaponLiftRad - clampedDt * 4.2)
					end
				else
					local triggered = weaponAllowed and not activeFailsafe and input ~= nil and robot.hp > 0 and input.weapon > 0.5
					if triggered and robot.flipperCooldownSec <= 0 then
						robot.weaponLiftRad = 0.85
						robot.flipperCooldownSec = robot.spec.weaponCooldownSec or 1.35
						for _, ev in tryFlipperStrike(robot, grounded) do
							table.insert(impacts, ev)
						end
					else
						robot.weaponLiftRad = math.max(0, robot.weaponLiftRad - clampedDt * 2.4)
					end
				end

				-- Animate rigged weapon Motor6D
				local motor = robot.spawned.weaponMotor
				local baseC0 = robot.spawned.weaponBaseC0
				if motor and baseC0 then
					if wType == "vert_spinner" then
						motor.C0 = baseC0 * CFrame.Angles(-robot.weaponAngleRad, 0, 0)
					elseif wType == "punch_drum" then
						motor.C0 = baseC0
							* CFrame.new(0, 0, -robot.weaponLiftRad)
							* CFrame.Angles(-robot.weaponAngleRad, 0, 0)
					elseif wType == "horiz_spinner" then
						motor.C0 = CFrame.new(baseC0.Position)
							* CFrame.Angles(0, robot.weaponAngleRad, 0)
							* (baseC0 - baseC0.Position)
					elseif wType == "hammer" or wType == "hammersaw" or wType == "crusher" then
						motor.C0 = baseC0 * CFrame.Angles(-robot.weaponLiftRad, 0, 0)
					elseif wType == "dash_ram" then
						motor.C0 = baseC0 * CFrame.new(0, 0, -robot.weaponLiftRad)
					elseif wType ~= "flamethrower" then
						motor.C0 = baseC0 * CFrame.Angles(robot.weaponLiftRad, 0, 0)
					end
				end

				local secMotor = robot.spawned.secondaryWeaponMotor
				local secBaseC0 = robot.spawned.secondaryWeaponBaseC0
				if secMotor and secBaseC0 then
					secMotor.C0 = secBaseC0 * CFrame.Angles(-robot.weaponSpinSecondaryRad, 0, 0)
				end
			end
		end

		-- Drain Touched collision queue
		local seenPairs: { [string]: boolean } = {}
		for _, col in pendingCollisions do
			if col.kind == "robot_robot" and col.slotB then
				local pairKey = if col.slotA < col.slotB
					then `{col.slotA}:{col.slotB}`
					else `{col.slotB}:{col.slotA}`
				if not seenPairs[pairKey] then
					seenPairs[pairKey] = true
					local ev = resolveRobotVsRobot(col.slotA, col.slotB)
					if ev then
						table.insert(impacts, ev)
					end
				end
			elseif col.kind == "robot_wall" then
				local ev = resolveRobotVsWall(col.slotA, col.position)
				if ev then
					table.insert(impacts, ev)
				end
			end
		end
		table.clear(pendingCollisions)

		-- Deterministic spatial overlap detection (catches high-RPM spinners before Touched misses)
		local overlapParams = OverlapParams.new()
		overlapParams.FilterType = Enum.RaycastFilterType.Include
		if robotsFolder then
			overlapParams.FilterDescendantsInstances = { robotsFolder }
		end

		for _, robot in robots do
			if robot.hp > 0 and robot.chassis.Parent then
				local chassis = robot.chassis
				local boxCFrame: CFrame
				local boxSize: Vector3
				if robot.weaponRpm > 200 then
					if robot.spec.fullBody360 then
						boxCFrame = chassis.CFrame
						boxSize = chassis.Size + Vector3.new(1.1, 0.4, 1.1)
					elseif robot.spec.id == "grom_oh" or robot.spec.id == "tombstone" then
						boxCFrame = chassis.CFrame * CFrame.new(0, 0, if robot.spec.id == "tombstone" then -0.55 else 0)
						boxSize = chassis.Size + Vector3.new(1.25, 0.5, 1.25)
					else
						boxCFrame = chassis.CFrame * CFrame.new(0, 0, -0.35)
						boxSize = chassis.Size + Vector3.new(0.7, 0.4, 1.0)
					end
				else
					boxCFrame = chassis.CFrame
					boxSize = chassis.Size + Vector3.new(0.25, 0.2, 0.25)
				end

				for _, hitPart in Workspace:GetPartBoundsInBox(boxCFrame, boxSize, overlapParams) do
					local otherSlot = getSlotFromPart(hitPart)
					if otherSlot and otherSlot ~= robot.id then
						local pairKey = if robot.id < otherSlot
							then `{robot.id}:{otherSlot}`
							else `{otherSlot}:{robot.id}`
						if not seenPairs[pairKey] then
							seenPairs[pairKey] = true
							local ev = resolveRobotVsRobot(robot.id, otherSlot)
							if ev then
								table.insert(impacts, ev)
							end
						end
					end
				end
			end
		end

		-- Floor killsaw hazards check
		if arenaSpec.hasObstacles and #arenaSpec.floorSaws > 0 then
			for _, r in robots do
				if r.hp > 0 and now - r.lastHazardAtSec >= 0.85 then
					local p = r.chassis.Position
					if p.Y <= 0.65 * scale then
						for _, saw in arenaSpec.floorSaws do
							local sawX = ArenaConfig.toStuds(saw.x)
							local sawZ = ArenaConfig.toStuds(saw.z)
							local sawR = ArenaConfig.toStuds(saw.radius)
							local dx = p.X - sawX
							local dz = p.Z - sawZ
							local dist = math.sqrt(dx * dx + dz * dz)
							if dist < sawR + 0.14 * scale then
								r.lastHazardAtSec = now
								local nx = if dist > 0.01 then dx / dist else 1
								local nz = if dist > 0.01 then dz / dist else 0
								local massScale = r.chassis.AssemblyMass / math.max(1, r.spec.massKg)
								r.chassis:ApplyImpulse(
									Vector3.new(
										nx * 95 * scale * massScale,
										120 * gravityScale * massScale,
										nz * 95 * scale * massScale
									)
								)
								r.chassis:ApplyAngularImpulse(
									Vector3.new(
										(math.random() - 0.5) * 35 * massScale,
										45 * massScale,
										(math.random() - 0.5) * 35 * massScale
									)
								)
								applyDamageAndDetach(r, 3, Vector3.new(nx, 0.8, nz))
								table.insert(impacts, {
									position = Vector3.new(p.X, p.Y, p.Z),
									energyJ = 2200,
									attacker = "hazard",
									defender = r.id,
								})
								break
							end
						end
					end
				end
			end
		end

		-- Trigger KO visuals and update Billboard HUDs
		for _, r in robots do
			if r.hp <= 0 and not r.koTriggered then
				handleKo(r)
			end
			updateRobotVisualHud(r)
		end

		-- Broadcast impacts for client FX
		if impactEvent and #impacts > 0 then
			for _, ev in impacts do
				impactEvent:FireAllClients(ev)
			end
		end

		return impacts
	end

	return controller
end

return table.freeze(RobotPhysics)
