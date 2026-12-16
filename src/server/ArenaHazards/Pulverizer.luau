--!strict
-- Pulverizer — угловой молот на шарнире. Срабатывает, когда бот въезжает в зону 12x12 под молотом.
-- Цикл: Idle -> Telegraph (0.55 с: лампа, отвод назад) -> Slam (0.15 с) -> Hold (0.35 с)
-- -> Rise (1.0 с) -> Idle; кулдаун 6 с с момента удара. Урон 22 HP + прижимающий импульс.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaConfig = require(ReplicatedStorage.Shared.ArenaConfig)
local BotRegistry = require(script.Parent.Parent.BotRegistry)
local HazardUtil = require(script.Parent.HazardUtil)
local PartFactory = require(script.Parent.Parent.PartFactory)

local U = ArenaConfig.Pulverizer
local P = ArenaConfig.Palette
local make = PartFactory.make

type State = "Idle" | "Telegraph" | "Slam" | "Hold" | "Rise"

local Pulverizer = {}

function Pulverizer.new(index: number, strike: Vector3, parent: Instance): HazardUtil.Hazard
	local folder = PartFactory.folder(`Pulverizer{index}`, parent)

	-- Геометрия: шарнир стоит между точкой удара и ближайшим углом арены.
	local half = ArenaConfig.Arena.InnerSize / 2
	local corner = Vector3.new(math.sign(strike.X) * half, 0, math.sign(strike.Z) * half)
	local toCorner = (corner - strike) * Vector3.new(1, 0, 1)
	local dir = toCorner.Unit

	local headDownY = U.HeadSize.Y / 2 + 0.05
	local drop = U.PivotHeight - headDownY
	local reach = math.sqrt(math.max(U.ArmLength * U.ArmLength - drop * drop, 1))
	local pivot = Vector3.new(strike.X, U.PivotHeight, strike.Z) + dir * reach
	local headDown = Vector3.new(strike.X, headDownY, strike.Z)
	-- up x dir: при положительном угле голова молота поднимается.
	local axis = Vector3.yAxis:Cross(dir)

	-- Неподвижная часть: стойка, лампа, разметка зоны удара на полу.
	local postHeight = U.PivotHeight + 1
	make({
		Name = "Post",
		Size = Vector3.new(U.PostSize, postHeight, U.PostSize),
		CFrame = CFrame.new(pivot.X, postHeight / 2, pivot.Z),
		Color = P.Charcoal,
		Material = Enum.Material.Metal,
		Parent = folder,
	})
	local lamp = make({
		Name = "Lamp",
		Size = Vector3.new(0.8, 0.6, 0.8),
		CFrame = CFrame.new(pivot.X, postHeight + 0.3, pivot.Z),
		Color = P.LampIdle,
		Material = Enum.Material.Neon,
		CastShadow = false,
		Decor = true,
		Parent = folder,
	})

	local zoneSize = U.TriggerZone
	local outline = make({
		Name = "ZoneOutline",
		Size = Vector3.new(zoneSize.X, 0.03, zoneSize.Z),
		CFrame = CFrame.new(strike.X, 0.015, strike.Z),
		Color = P.Hazard,
		Material = Enum.Material.SmoothPlastic,
		CastShadow = false,
		Decor = true,
		Parent = folder,
	})
	make({
		Name = "ZoneFill",
		Size = Vector3.new(zoneSize.X - U.ZoneOutline * 2, 0.04, zoneSize.Z - U.ZoneOutline * 2),
		CFrame = CFrame.new(strike.X, 0.02, strike.Z),
		Color = P.Gunmetal,
		Material = Enum.Material.DiamondPlate,
		CastShadow = false,
		Decor = true,
		Parent = folder,
	})

	-- Подвижная часть строится в положении «удар» (угол 0), дальше крутим вокруг шарнира.
	local movable: { BasePart } = {}
	local function addMovable(part: BasePart)
		table.insert(movable, part)
	end

	addMovable(make({
		Name = "Hinge",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(2.4, 1.8, 1.8),
		CFrame = CFrame.fromMatrix(pivot, axis, Vector3.yAxis),
		Color = P.Charcoal,
		Material = Enum.Material.Metal,
		Decor = true,
		Parent = folder,
	}))
	addMovable(make({
		Name = "Arm",
		Size = Vector3.new(U.ArmThickness, U.ArmThickness, U.ArmLength),
		CFrame = CFrame.lookAt((pivot + headDown) / 2, headDown),
		Color = P.Charcoal,
		Material = Enum.Material.Metal,
		Decor = true,
		Parent = folder,
	}))
	local headCFrame = CFrame.lookAt(headDown, headDown - dir)
	addMovable(make({
		Name = "Head",
		Size = U.HeadSize,
		CFrame = headCFrame,
		Color = P.HazardDark,
		Material = Enum.Material.Metal,
		Decor = true,
		Parent = folder,
	}))
	for i, offsetY in { 0.55, -0.55 } do
		addMovable(make({
			Name = `HeadStripe{i}`,
			Size = U.HeadSize + Vector3.new(0.08, -U.HeadSize.Y + 0.35, 0.08),
			CFrame = headCFrame * CFrame.new(0, offsetY, 0),
			Color = P.Hazard,
			Material = Enum.Material.SmoothPlastic,
			CastShadow = false,
			Decor = true,
			Parent = folder,
		}))
	end

	local pivotFrame = CFrame.new(pivot)
	local offsets: { CFrame } = {}
	for i, part in movable do
		offsets[i] = pivotFrame:ToObjectSpace(part.CFrame)
	end

	local raised = math.rad(U.RaisedAngle)
	local pulled = math.rad(U.RaisedAngle + U.PullbackAngle)
	local currentAngle = 0

	local function setAngle(angle: number)
		if angle == currentAngle then
			return
		end
		currentAngle = angle
		local base = pivotFrame * CFrame.fromAxisAngle(axis, angle)
		for i, part in movable do
			part.CFrame = base * offsets[i]
		end
	end

	local function setAlert(on: boolean)
		lamp.Color = if on then P.HazardBright else P.LampIdle
		outline.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end

	local state: State = "Idle"
	local stateStart = 0
	local cooldownUntil = 0
	local nextTriggerCheck = 0
	local triggerZone = CFrame.new(strike.X, zoneSize.Y / 2, strike.Z)
	local hitZone = CFrame.new(strike.X, U.HitZone.Y / 2, strike.Z)

	local function enter(newState: State, now: number)
		state = newState
		stateStart = now
	end

	local function impact(now: number)
		setAlert(false)
		cooldownUntil = now + U.Cooldown
		for _, bot in HazardUtil.botsInBox(hitZone, U.HitZone) do
			BotRegistry.applyHazardHit(bot, U.Damage, U.PinVelocity, "Pulverizer")
		end
		local floorPoint = Vector3.new(strike.X, 0.05, strike.Z)
		HazardUtil.fx({ kind = "PulverizerSlam", position = floorPoint })
		HazardUtil.fx({ kind = "Sparks", position = floorPoint, normal = Vector3.yAxis, intensity = 1 })
	end

	setAngle(raised)

	local hazard: HazardUtil.Hazard = {
		start = function(now: number)
			setAngle(raised)
			setAlert(false)
			cooldownUntil = now + U.StartGrace
			enter("Idle", now)
		end,

		stop = function()
			state = "Idle"
			setAngle(raised)
			setAlert(false)
		end,

		update = function(_dt: number, now: number)
			local t = now - stateStart
			if state == "Idle" then
				if now >= cooldownUntil and now >= nextTriggerCheck then
					nextTriggerCheck = now + U.TriggerCheckInterval
					if #HazardUtil.botsInBox(triggerZone, zoneSize) > 0 then
						setAlert(true)
						enter("Telegraph", now)
						HazardUtil.fx({
							kind = "HazardTelegraph",
							hazard = "Pulverizer",
							position = strike,
							duration = U.TelegraphTime,
						})
						HazardUtil.flashEmergency(P.Hazard, U.TelegraphTime + U.SlamTime + U.HoldTime)
					end
				end
			elseif state == "Telegraph" then
				local alpha = math.min(1, t / U.TelegraphTime)
				setAngle(HazardUtil.lerp(raised, pulled, HazardUtil.easeOutQuad(alpha)))
				if alpha >= 1 then
					enter("Slam", now)
				end
			elseif state == "Slam" then
				local alpha = math.min(1, t / U.SlamTime)
				setAngle(HazardUtil.lerp(pulled, 0, HazardUtil.easeInQuad(alpha)))
				if alpha >= 1 then
					impact(now)
					enter("Hold", now)
				end
			elseif state == "Hold" then
				if t >= U.HoldTime then
					enter("Rise", now)
				end
			elseif state == "Rise" then
				local alpha = math.min(1, t / U.RiseTime)
				setAngle(HazardUtil.lerp(0, raised, HazardUtil.smoothstep(alpha)))
				if alpha >= 1 then
					enter("Idle", now)
				end
			end
		end,
	}
	return hazard
end

return Pulverizer
