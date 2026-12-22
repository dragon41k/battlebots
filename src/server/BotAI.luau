--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local ArenaConfig = require(Shared:WaitForChild("ArenaConfig"))

local RobotPhysics = require(script.Parent.RobotPhysics)

export type Difficulty = "easy" | "normal" | "pro"

export type BotAIController = {
	computeInput: (
		self: BotAIController,
		selfRobot: RobotPhysics.PhysicsRobot,
		opponents: { RobotPhysics.PhysicsRobot },
		pinSec: number,
		dt: number,
		pillars: { ArenaConfig.ArenaPillarSpec }?
	) -> Types.ControlInput,
	setDifficulty: (self: BotAIController, difficulty: Difficulty) -> (),
	getDifficulty: (self: BotAIController) -> Difficulty,
	reset: (self: BotAIController) -> (),
}

local BotAI = {}

local function flatUnit(vec: Vector3, fallback: Vector3): Vector3
	local flat = Vector3.new(vec.X, 0, vec.Z)
	if flat.Magnitude > 0.001 then
		return flat.Unit
	end
	return fallback
end

function BotAI.new(): BotAIController
	local backOffTimers: { [Types.SlotId]: number } = {}
	local invertedSecs: { [Types.SlotId]: number } = {}
	local difficulty: Difficulty = "normal"

	local controller: BotAIController = {} :: any

	function controller:setDifficulty(nextDifficulty: Difficulty): ()
		difficulty = nextDifficulty
	end

	function controller:getDifficulty(): Difficulty
		return difficulty
	end

	function controller:reset(): ()
		table.clear(backOffTimers)
		table.clear(invertedSecs)
	end

	function controller:computeInput(
		selfRobot: RobotPhysics.PhysicsRobot,
		opponents: { RobotPhysics.PhysicsRobot },
		pinSec: number,
		dt: number,
		pillars: { ArenaConfig.ArenaPillarSpec }?
	): Types.ControlInput
		local alive: { RobotPhysics.PhysicsRobot } = {}
		for _, opp in opponents do
			if opp.id ~= selfRobot.id and opp.hp > 0 and opp.chassis.Parent ~= nil then
				table.insert(alive, opp)
			end
		end

		if #alive == 0 or selfRobot.hp <= 0 or not selfRobot.chassis.Parent then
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

		local slotId = selfRobot.id
		local invSec = invertedSecs[slotId] or 0
		if selfRobot.inverted then
			invSec += dt
		else
			invSec = 0
		end
		invertedSecs[slotId] = invSec
		local srimechDelay = if difficulty == "easy" then 1.4 else if difficulty == "normal" then 0.55 else 0.25
		local srimech = selfRobot.inverted and invSec >= srimechDelay

		local pSelf = selfRobot.chassis.Position
		local posSelf = Vector3.new(pSelf.X, 0, pSelf.Z)

		local target = alive[1]
		local bestDist = math.huge
		for _, cand in alive do
			local pC = cand.chassis.Position
			local d = (Vector3.new(pC.X, 0, pC.Z) - posSelf).Magnitude
			if d < bestDist then
				bestDist = d
				target = cand
			end
		end

		local backOffTimer = backOffTimers[slotId] or 0
		local pinThreshold = if difficulty == "pro" then 5.8 else 6.8
		if pinSec > pinThreshold and backOffTimer <= 0 then
			backOffTimer = if difficulty == "pro" then 1.25 else 1.6
			backOffTimers[slotId] = backOffTimer
		end

		local pTarget = target.chassis.Position
		local posTarget = Vector3.new(pTarget.X, 0, pTarget.Z)
		local forward = flatUnit(selfRobot.chassis.CFrame.LookVector, Vector3.new(0, 0, -1))

		local toTarget = posTarget - posSelf
		local distStuds = toTarget.Magnitude
		local toTargetUnit = if distStuds > 0.05 then toTarget.Unit else forward
		local desiredDir = toTargetUnit

		local isSpinner = selfRobot.spec.weaponType == "vert_spinner"
			or selfRobot.spec.weaponType == "horiz_spinner"
			or selfRobot.spec.weaponType == "punch_drum"

		-- Flank around a spun-up opponent spinner (normal/pro) or head-to-head opponents (pro)
		local targetFwd = flatUnit(target.chassis.CFrame.LookVector, Vector3.new(0, 0, -1))
		local targetFacingUs = targetFwd:Dot(-toTargetUnit) > 0.55
		local targetHotSpinner = target.weaponRpm > target.spec.weaponMaxRpm * 0.35
			and (not isSpinner or selfRobot.weaponRpm < target.weaponRpm)
		local shouldFlank = (difficulty == "normal" and targetHotSpinner and targetFacingUs and distStuds < ArenaConfig.toStuds(3.2))
			or (difficulty == "pro" and targetFacingUs and distStuds < ArenaConfig.toStuds(3.6) and (targetHotSpinner or not isSpinner))

		local wType = selfRobot.spec.weaponType
		local flankSign = if (selfRobot.id < target.id) then 1 else -1
		local flankVec = Vector3.new(-toTargetUnit.Z * flankSign, 0, toTargetUnit.X * flankSign)
		local isHeavySpinner = selfRobot.spec.id == "tombstone"
			or selfRobot.spec.id == "grom_oh"
			or selfRobot.spec.fullBody360 == true

		local crusherCarry = wType == "crusher" and selfRobot.crushTargetSlot ~= nil
		local heavySpinnerKite = (difficulty == "normal" or difficulty == "pro")
			and isHeavySpinner
			and not selfRobot.weaponOverheated
			and selfRobot.weaponRpm < selfRobot.spec.weaponMaxRpm * 0.65
			and distStuds < ArenaConfig.toStuds(3.4)
		local flameOrbit = wType == "flamethrower"
			and not selfRobot.flameOverheated
			and distStuds < ArenaConfig.toStuds(1.65)
		local flipperSideBoard = (difficulty == "normal" or difficulty == "pro")
			and (wType == "flipper" or wType == "lifter" or wType == "lifter_spinner")
			and targetFacingUs
			and distStuds < ArenaConfig.toStuds(3.2)

		if crusherCarry then
			desiredDir = if posSelf.Magnitude > 0.5 then posSelf.Unit else forward
		elseif heavySpinnerKite then
			desiredDir = -toTargetUnit + flankVec * 0.7
		elseif flameOrbit then
			desiredDir = toTargetUnit * 0.45 + flankVec * 0.85
		elseif flipperSideBoard then
			desiredDir += flankVec * 1.05
		elseif shouldFlank then
			local flankWeight = if difficulty == "pro" then 0.95 else 0.75
			desiredDir += flankVec * flankWeight
		end

		-- Obstacle pillar avoidance on 12x12m arena
		if pillars then
			local avoidMargin = ArenaConfig.toStuds(1.15)
			for _, pil in pillars do
				local pilPos = Vector3.new(ArenaConfig.toStuds(pil.x), 0, ArenaConfig.toStuds(pil.z))
				local away = posSelf - pilPos
				local d = away.Magnitude
				local safeRadius = ArenaConfig.toStuds(pil.radius) + avoidMargin
				if d < safeRadius and d > 0.05 then
					desiredDir += away.Unit * 1.8
				end
			end
		end

		if desiredDir.Magnitude > 0.001 then
			desiredDir = desiredDir.Unit
		else
			desiredDir = forward
		end

		local crossY = forward.X * desiredDir.Z - forward.Z * desiredDir.X
		local dot = math.clamp(forward:Dot(desiredDir), -1, 1)
		local angleErr = math.atan2(crossY, dot)

		local targetCrossY = forward.X * toTargetUnit.Z - forward.Z * toTargetUnit.X
		local targetDot = math.clamp(forward:Dot(toTargetUnit), -1, 1)
		local targetAngleErr = math.atan2(targetCrossY, targetDot)

		if backOffTimer > 0 then
			backOffTimers[slotId] = math.max(0, backOffTimer - dt)
			return {
				throttle = -0.85,
				steer = if angleErr > 0 then -0.4 else 0.4,
				strafe = 0,
				weapon = if isSpinner then 1 else 0,
				boost = false,
				srimech = srimech,
				invertDrive = false,
				failsafe = false,
			}
		end

		local combinedHalfM = (selfRobot.spec.dimensions.length + target.spec.dimensions.length) * 0.5
		local weapon = 0
		if wType == "vert_spinner" or wType == "horiz_spinner" then
			weapon = 1.0
		elseif wType == "punch_drum" then
			if (distStuds < ArenaConfig.toStuds(combinedHalfM + 0.42) and math.abs(targetAngleErr) < 0.45) or selfRobot.inverted then
				weapon = 1.0
			elseif distStuds < ArenaConfig.toStuds(4.0) then
				weapon = 0.4
			end
		elseif wType == "lifter_spinner" then
			if (distStuds < ArenaConfig.toStuds(combinedHalfM + 0.42) and math.abs(targetAngleErr) < 0.48) or selfRobot.inverted then
				weapon = 1.0
			elseif distStuds < ArenaConfig.toStuds(4.0) then
				weapon = 0.4
			end
		elseif wType == "hammersaw" then
			if (distStuds < ArenaConfig.toStuds(combinedHalfM + 0.45) and math.abs(targetAngleErr) < 0.45) or selfRobot.inverted then
				weapon = 1.0
			elseif distStuds < ArenaConfig.toStuds(4.0) then
				weapon = 0.4
			end
		elseif wType == "crusher" then
			if distStuds < ArenaConfig.toStuds(combinedHalfM + 0.36) and math.abs(targetAngleErr) < 0.5 then
				weapon = 1.0
			end
		elseif wType == "lifter" then
			if (distStuds < ArenaConfig.toStuds(combinedHalfM + 0.36) and math.abs(targetAngleErr) < 0.5) or selfRobot.inverted then
				weapon = 1.0
			end
		elseif wType == "flamethrower" then
			if distStuds < ArenaConfig.toStuds(combinedHalfM + 0.95) and math.abs(targetAngleErr) < 0.55 then
				weapon = 1.0
			end
		elseif wType == "dash_ram" then
			if
				(
					distStuds > ArenaConfig.toStuds(combinedHalfM + 0.25)
					and distStuds < ArenaConfig.toStuds(combinedHalfM + 3.2)
					and math.abs(targetAngleErr) < 0.28
				) or selfRobot.inverted
			then
				weapon = 1.0
			end
		elseif distStuds < ArenaConfig.toStuds(combinedHalfM + (if difficulty == "easy" then 0.26 else 0.34)) and math.abs(targetAngleErr) < 0.45 then
			weapon = 1.0
		elseif selfRobot.inverted and (wType == "flipper" or wType == "hammer") then
			weapon = 1.0
		end

		-- Pro AI briefly cuts spinner power when overheated at long range to cool down faster
		if
			difficulty == "pro"
			and selfRobot.weaponOverheated
			and (wType == "vert_spinner" or wType == "horiz_spinner")
			and distStuds > ArenaConfig.toStuds(2.4)
		then
			weapon = 0
		end

		local needsSpinUp = isSpinner
			and weapon > 0
			and selfRobot.weaponRpm < selfRobot.spec.weaponMaxRpm * 0.45
			and distStuds > ArenaConfig.toStuds(2.2)

		local steerMult = if difficulty == "easy" then 0.9 else if difficulty == "pro" then 1.65 else 1.4
		local speedScale = if difficulty == "easy" then 0.72 else if difficulty == "pro" then 1.0 else 0.88
		local steer = math.clamp(angleErr * steerMult, -1, 1)
		local throttle = speedScale
		if crusherCarry then
			throttle = 1.0
		elseif flameOrbit then
			throttle = math.min(speedScale, 0.65)
		elseif heavySpinnerKite then
			throttle = if math.abs(angleErr) > 1.4 then 0.45 else math.min(speedScale, 0.85)
		elseif math.abs(angleErr) > 1.1 then
			throttle = 0.2
		elseif needsSpinUp then
			throttle = 0.35
		end

		local strafe = 0
		if selfRobot.spec.omniDrive and distStuds < ArenaConfig.toStuds(3.2) and math.abs(targetAngleErr) < 0.65 then
			local strafeRate = if difficulty == "pro" then 1.35 else 0.7
			local strafeSign = if (math.floor(os.clock() * strafeRate) % 2 == 0) then 1 else -1
			strafe = strafeSign * (if difficulty == "pro" then 0.95 else 0.75)
		end

		local boost = false
		if difficulty == "normal" then
			boost = distStuds > ArenaConfig.toStuds(3.5) and math.abs(angleErr) < 0.25
		elseif difficulty == "pro" then
			boost = (distStuds > ArenaConfig.toStuds(2.6) and math.abs(angleErr) < 0.32)
				or (shouldFlank and distStuds < ArenaConfig.toStuds(2.8))
		end

		return {
			throttle = throttle,
			steer = steer,
			strafe = strafe,
			weapon = weapon,
			boost = boost,
			srimech = srimech,
			invertDrive = false,
			failsafe = false,
		}
	end

	return controller
end

return table.freeze(BotAI)
