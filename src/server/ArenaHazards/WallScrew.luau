--!strict
-- WallScrew — горизонтальный шнек у боковой стены. Во время боя постоянно крутится
-- (меняет направление каждые 20 с). Бот у шнека: 4 HP каждые 0.5 с, искры и толчок к центру арены.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaConfig = require(ReplicatedStorage.Shared.ArenaConfig)
local BotRegistry = require(script.Parent.Parent.BotRegistry)
local HazardUtil = require(script.Parent.HazardUtil)
local PartFactory = require(script.Parent.Parent.PartFactory)

local W = ArenaConfig.WallScrew
local P = ArenaConfig.Palette
local make = PartFactory.make

local WallScrew = {}

function WallScrew.new(index: number, center: Vector3, parent: Instance): HazardUtil.Hazard
	local folder = PartFactory.folder(`WallScrew{index}`, parent)

	local wallSign = math.sign(center.X) -- -1 Западная стена, +1 Восточная
	local wallFace = wallSign * ArenaConfig.Arena.InnerSize / 2
	local inward = Vector3.new(-wallSign, 0, 0)

	-- Ось цилиндра (локальная X) смотрит вдоль мировой Z — вдоль стены.
	local axisCFrame = CFrame.fromMatrix(center, Vector3.zAxis, Vector3.yAxis)

	-- Кронштейны на концах вала: от стены до оси.
	local bracketDepth = math.abs(wallFace - center.X) + 0.6
	for i, sign in { -1, 1 } do
		make({
			Name = `Bracket{i}`,
			Size = Vector3.new(bracketDepth, W.Radius * 2 + 0.4, 0.8),
			CFrame = CFrame.new((wallFace + center.X) / 2, center.Y, center.Z + sign * (W.Length / 2 + 0.4)),
			Color = P.Charcoal,
			Material = Enum.Material.Metal,
			Parent = folder,
		})
	end

	-- Невидимый коллайдер вокруг шнека: бот упирается в него, а не проваливается в крутящийся вал.
	local front = center.X + inward.X * W.Radius
	make({
		Name = "Collider",
		Size = Vector3.new(math.abs(wallFace - front), W.Radius * 2, W.Length),
		CFrame = CFrame.new((wallFace + front) / 2, center.Y, center.Z),
		Color = P.Charcoal,
		Material = Enum.Material.SmoothPlastic,
		Transparency = 1,
		CanQuery = false,
		CastShadow = false,
		Parent = folder,
	})

	local hub = make({
		Name = "Hub",
		Size = Vector3.new(0.4, 0.4, 0.4),
		CFrame = axisCFrame,
		Color = P.Charcoal,
		Material = Enum.Material.Metal,
		Transparency = 1,
		CastShadow = false,
		Decor = true,
		Parent = folder,
	})
	local shaft = make({
		Name = "Shaft",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(W.Length, W.Radius * 2, W.Radius * 2),
		CFrame = axisCFrame,
		Color = P.ScrewSteel,
		Material = Enum.Material.Metal,
		Anchored = false,
		Decor = true,
		Parent = folder,
	})

	-- Контрастные янтарные кольца вдоль оси.
	for i = 1, W.RingCount do
		local x = -W.Length / 2 + i * W.Length / (W.RingCount + 1)
		local ring = make({
			Name = `Ring{i}`,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.5, W.Radius * 2 + 0.1, W.Radius * 2 + 0.1),
			CFrame = axisCFrame * CFrame.new(x, 0, 0),
			Color = P.Hazard,
			Material = Enum.Material.SmoothPlastic,
			Anchored = false,
			Decor = true,
			Parent = folder,
		})
		PartFactory.weld(shaft, ring)
	end

	-- Наклонные лопасти по спирали: по ним видно вращение и «бег» шнека.
	for i = 1, W.FlightCount do
		local x = -W.Length / 2 + (i - 0.5) * W.Length / W.FlightCount
		local flight = make({
			Name = `Flight{i}`,
			Size = Vector3.new(1.6, 0.5, 0.35),
			CFrame = axisCFrame
				* CFrame.new(x, 0, 0)
				* CFrame.Angles(i * math.rad(60), 0, 0)
				* CFrame.new(0, W.Radius, 0)
				* CFrame.Angles(0, math.rad(30), 0),
			Color = P.SawSteel,
			Material = Enum.Material.Metal,
			Anchored = false,
			Decor = true,
			Parent = folder,
		})
		PartFactory.weld(shaft, flight)
	end

	local hinge = HazardUtil.attachSpinner(hub, shaft, 0)

	local zone = CFrame.new(wallFace + inward.X * W.ZoneDepth / 2, W.ZoneHeight / 2, center.Z)
	local zoneSize = Vector3.new(W.ZoneDepth, W.ZoneHeight, W.Length)
	local push = inward * W.PushSpeed + Vector3.new(0, W.PushUp, 0)

	local spinSign = 1
	local nextReverseAt = 0
	local nextDamageAt = 0

	local hazard: HazardUtil.Hazard = {
		start = function(now: number)
			spinSign = 1
			hinge.AngularVelocity = W.SpinSpeed * spinSign
			nextReverseAt = now + W.ReverseInterval
			nextDamageAt = now + W.DamageInterval
		end,

		stop = function()
			hinge.AngularVelocity = 0
		end,

		update = function(_dt: number, now: number)
			if now >= nextReverseAt then
				spinSign = -spinSign
				hinge.AngularVelocity = W.SpinSpeed * spinSign
				nextReverseAt = now + W.ReverseInterval
			end

			if now < nextDamageAt then
				return
			end
			nextDamageAt = now + W.DamageInterval

			for _, bot in HazardUtil.botsInBox(zone, zoneSize) do
				BotRegistry.applyHazardHit(bot, W.Damage, push, "WallScrew")
				local botZ = bot:GetPivot().Position.Z
				local halfLength = W.Length / 2
				HazardUtil.fx({
					kind = "Sparks",
					position = Vector3.new(front, center.Y, math.clamp(botZ, center.Z - halfLength, center.Z + halfLength)),
					normal = inward,
					intensity = 0.45,
				})
			end
		end,
	}
	return hazard
end

return WallScrew
