--!strict
-- Killsaw — выдвижная пила в полу. Цикл: Idle (14–18 с) -> Telegraph (1.5 с, пульс рамки)
-- -> Active (3.5 с: выезд на 2.2 studs, урон 12 HP, кулдаун 0.4 с и максимум 2 удара за цикл на бота) -> Retract.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaConfig = require(ReplicatedStorage.Shared.ArenaConfig)
local BotRegistry = require(script.Parent.Parent.BotRegistry)
local HazardUtil = require(script.Parent.HazardUtil)
local PartFactory = require(script.Parent.Parent.PartFactory)

local K = ArenaConfig.Killsaw
local P = ArenaConfig.Palette
local make = PartFactory.make

type State = "Idle" | "Telegraph" | "Active" | "Retract"

local rng = Random.new()

local Killsaw = {}

function Killsaw.new(index: number, position: Vector3, parent: Instance): HazardUtil.Hazard
	local folder = PartFactory.folder(`Killsaw{index}`, parent)

	-- Янтарная плита + тёмный слот поверх = слот в янтарной рамке.
	local frame = make({
		Name = "SlotFrame",
		Size = Vector3.new(K.SlotWidth + K.FrameMargin * 2, 0.06, K.SlotLength + K.FrameMargin * 2),
		CFrame = CFrame.new(position + Vector3.new(0, 0.03, 0)),
		Color = P.Hazard,
		Material = Enum.Material.SmoothPlastic,
		CastShadow = false,
		Decor = true,
		Parent = folder,
	})
	make({
		Name = "Slot",
		Size = Vector3.new(K.SlotWidth, 0.1, K.SlotLength),
		CFrame = CFrame.new(position + Vector3.new(0, 0.05, 0)),
		Color = P.SlotDark,
		Material = Enum.Material.Metal,
		CastShadow = false,
		Decor = true,
		Parent = folder,
	})

	-- Ось цилиндра Roblox = X, слот вытянут вдоль Z -> диск стоит в плоскости YZ и крутится вокруг X.
	local radius = K.DiscDiameter / 2
	local lowY = -0.15 - radius -- диск полностью спрятан под полом
	local highY = lowY + K.RiseHeight
	local function hubCFrame(alpha: number): CFrame
		return CFrame.new(position.X, HazardUtil.lerp(lowY, highY, alpha), position.Z)
	end

	local hub = make({
		Name = "Hub",
		Size = Vector3.new(0.4, 0.4, 0.4),
		CFrame = hubCFrame(0),
		Color = P.Charcoal,
		Material = Enum.Material.Metal,
		Transparency = 1,
		CastShadow = false,
		Decor = true,
		Parent = folder,
	})
	local disc = make({
		Name = "Disc",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(K.DiscThickness, K.DiscDiameter, K.DiscDiameter),
		CFrame = hubCFrame(0),
		Color = P.SawSteel,
		Material = Enum.Material.Metal,
		Anchored = false,
		Decor = true,
		Parent = folder,
	})
	-- Тёмные зубья по кромке — без них вращение симметричного диска не видно.
	for i = 0, 3 do
		local tooth = make({
			Name = "Tooth",
			Size = Vector3.new(K.DiscThickness + 0.1, 0.7, 0.9),
			CFrame = disc.CFrame * CFrame.Angles(i * math.pi / 2, 0, 0) * CFrame.new(0, radius - 0.1, 0),
			Color = P.HazardDark,
			Material = Enum.Material.Metal,
			Anchored = false,
			Decor = true,
			Parent = folder,
		})
		PartFactory.weld(disc, tooth)
	end
	HazardUtil.attachSpinner(hub, disc, K.SpinSpeed)

	local state: State = "Idle"
	local stateStart = 0
	local nextCycleAt = 0
	local currentAlpha = 0
	local lastHit: { [Model]: number } = {}
	local hitsThisCycle: { [Model]: number } = {}

	local function enter(newState: State, now: number)
		state = newState
		stateStart = now
	end

	local function setHeight(alpha: number)
		if alpha ~= currentAlpha then
			currentAlpha = alpha
			hub.CFrame = hubCFrame(alpha)
		end
	end

	-- level: 0 = обычная рамка, 0..1 = яркость пульса телеграфа.
	local function setAlert(level: number)
		if level <= 0 then
			frame.Material = Enum.Material.SmoothPlastic
			frame.Color = P.Hazard
		else
			frame.Material = Enum.Material.Neon
			frame.Color = P.Hazard:Lerp(P.HazardBright, level)
		end
	end

	local function tryHit(now: number)
		local zone = CFrame.new(position.X, 1.2, position.Z)
		local zoneSize = Vector3.new(K.SlotWidth + 1, 2.4, K.SlotLength)
		for _, bot in HazardUtil.botsInBox(zone, zoneSize) do
			local last = lastHit[bot]
			local hits = hitsThisCycle[bot] or 0
			if hits < K.MaxHitsPerCycle and (last == nil or now - last >= K.HitCooldown) then
				lastHit[bot] = now
				hitsThisCycle[bot] = hits + 1
				local side = K.LaunchSideways
				local launch = K.LaunchVelocity + Vector3.new(rng:NextNumber(-side, side), 0, rng:NextNumber(-side, side))
				BotRegistry.applyHazardHit(bot, K.Damage, launch, "Killsaw")

				local botZ = bot:GetPivot().Position.Z
				local halfSlot = K.SlotLength / 2
				HazardUtil.fx({
					kind = "Sparks",
					position = Vector3.new(position.X, 1.2, math.clamp(botZ, position.Z - halfSlot, position.Z + halfSlot)),
					normal = Vector3.yAxis,
					intensity = 0.8,
				})
			end
		end
	end

	local hazard: HazardUtil.Hazard = {
		start = function(now: number)
			nextCycleAt = now + rng:NextNumber(K.FirstDelayMin, K.FirstDelayMax)
			enter("Idle", now)
		end,

		stop = function()
			state = "Idle"
			setHeight(0)
			setAlert(0)
			table.clear(lastHit)
			table.clear(hitsThisCycle)
		end,

		update = function(_dt: number, now: number)
			local t = now - stateStart
			if state == "Idle" then
				if now >= nextCycleAt then
					enter("Telegraph", now)
					HazardUtil.fx({
						kind = "HazardTelegraph",
						hazard = "Killsaw",
						position = position,
						duration = K.TelegraphTime,
					})
				end
			elseif state == "Telegraph" then
				-- 4 вспышки в секунду, яркость никогда не падает до нуля.
				setAlert(0.15 + 0.85 * (0.5 + 0.5 * math.sin(t * math.pi * 8)))
				if t >= K.TelegraphTime then
					setAlert(1)
					enter("Active", now)
				end
			elseif state == "Active" then
				setHeight(math.min(1, t / K.RiseTime))
				if t >= K.RiseTime * 0.6 then
					tryHit(now)
				end
				if t >= K.ActiveTime then
					enter("Retract", now)
				end
			elseif state == "Retract" then
				local alpha = math.min(1, t / K.RetractTime)
				setHeight(1 - alpha)
				if alpha >= 1 then
					setAlert(0)
					table.clear(lastHit)
					table.clear(hitsThisCycle)
					nextCycleAt = now + rng:NextNumber(K.IntervalMin, K.IntervalMax)
					enter("Idle", now)
				end
			end
		end,
	}
	return hazard
end

return Killsaw
