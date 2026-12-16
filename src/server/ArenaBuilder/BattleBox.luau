--!strict
-- BattleBox — боевой пол, стартовые квадраты Red/Blue, стены (отбойник, Lexan, колонны), потолок.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaConfig = require(ReplicatedStorage.Shared.ArenaConfig)
local PartFactory = require(script.Parent.Parent.PartFactory)
local Layout = require(script.Parent.Layout)

local P = ArenaConfig.Palette
local A = ArenaConfig.Arena
local make = PartFactory.make

local HALF = Layout.HALF
local WALL_CENTER = Layout.WALL_CENTER
local SIDES = Layout.SIDES
local sideSize = Layout.sideSize

local function buildFloor(parent: Instance)
	local size = A.InnerSize + A.KickplateThickness * 2
	make({
		Name = "Floor",
		Size = Vector3.new(size, A.FloorThickness, size),
		CFrame = CFrame.new(0, -A.FloorThickness / 2, 0),
		Color = P.Gunmetal,
		Material = Enum.Material.DiamondPlate,
		Parent = parent,
	})

	local t = A.SeamThickness
	local w = A.SeamWidth
	local y = t / 2
	local function seam(name: string, seamSize: Vector3, position: Vector3)
		make({
			Name = name,
			Size = seamSize,
			CFrame = CFrame.new(position),
			Color = P.Seam,
			Material = Enum.Material.Metal,
			CastShadow = false,
			Decor = true,
			Parent = parent,
		})
	end

	-- Крест через центр + квадрат: ощущение собранных стальных листов.
	seam("SeamX", Vector3.new(A.InnerSize, t, w), Vector3.new(0, y, 0))
	seam("SeamZ", Vector3.new(w, t, A.InnerSize), Vector3.new(0, y, 0))
	local s = A.SeamInset
	for i, sign in { 1, -1 } do
		seam(`SeamSquareX{i}`, Vector3.new(2 * s, t, w), Vector3.new(0, y, sign * s))
		seam(`SeamSquareZ{i}`, Vector3.new(w, t, 2 * s), Vector3.new(sign * s, y, 0))
	end
end

local function buildCorner(name: string, center: Vector3, neonColor: Color3, parent: Instance)
	local C = ArenaConfig.Corners
	-- Неоновая плита снизу + стальная сверху чуть меньше = тонкая светящаяся рамка (2 детали вместо 5).
	make({
		Name = `{name}CornerFrame`,
		Size = Vector3.new(C.SquareSize, 0.05, C.SquareSize),
		CFrame = CFrame.new(center + Vector3.new(0, 0.025, 0)),
		Color = neonColor,
		Material = Enum.Material.Neon,
		CastShadow = false,
		Decor = true,
		Parent = parent,
	})
	local inner = C.SquareSize - C.FrameWidth * 2
	make({
		Name = `{name}CornerPlate`,
		Size = Vector3.new(inner, 0.08, inner),
		CFrame = CFrame.new(center + Vector3.new(0, 0.04, 0)),
		Color = P.CornerPlate,
		Material = Enum.Material.Metal,
		Decor = true,
		Parent = parent,
	})
end

-- Грань неповёрнутой детали, смотрящая внутрь арены (против нормали стены).
local function inwardFace(n: Vector3): Enum.NormalId
	if n.Z > 0 then
		return Enum.NormalId.Front -- внутрь = -Z
	elseif n.Z < 0 then
		return Enum.NormalId.Back -- внутрь = +Z
	elseif n.X > 0 then
		return Enum.NormalId.Left -- внутрь = -X
	end
	return Enum.NormalId.Right -- внутрь = +X
end

local function buildWalls(parent: Instance)
	local glassHeight = A.GlassTop - A.KickplateHeight
	local containmentHeight = A.CeilingY - A.GlassTop
	local fullLength = A.InnerSize + A.KickplateThickness * 2

	for _, side in SIDES do
		local n = side.normal

		make({
			Name = `{side.name}Kickplate`,
			Size = sideSize(n, A.InnerSize, A.KickplateHeight, A.KickplateThickness),
			CFrame = CFrame.new(n * WALL_CENTER + Vector3.new(0, A.KickplateHeight / 2, 0)),
			Color = P.Kickplate,
			Material = Enum.Material.Metal,
			Parent = parent,
		})

		make({
			Name = `{side.name}HazardStripe`,
			Size = sideSize(n, A.InnerSize, 0.3, 0.1),
			CFrame = CFrame.new(n * (HALF - 0.05) + Vector3.new(0, A.HazardStripeY, 0)),
			Color = P.Hazard,
			Material = Enum.Material.SmoothPlastic,
			CastShadow = false,
			Decor = true,
			Parent = parent,
		})

		-- Тонкий холодный LED-контур по верху отбойника + SurfaceLight, мягко светящий на пол у стены.
		local led = ArenaConfig.Lighting.WallLed
		local ledStrip = make({
			Name = `{side.name}WallLed`,
			Size = sideSize(n, A.InnerSize, led.Thickness, led.Thickness),
			CFrame = CFrame.new(n * (HALF - led.Thickness / 2) + Vector3.new(0, led.Height, 0)),
			Color = P.Telemetry,
			Material = Enum.Material.Neon,
			CastShadow = false,
			Decor = true,
			Parent = parent,
		})
		local glow = Instance.new("SurfaceLight")
		glow.Face = inwardFace(n)
		glow.Angle = led.LightAngle
		glow.Range = led.LightRange
		glow.Brightness = led.LightBrightness
		glow.Color = led.LightColor
		glow.Shadows = false
		glow.Parent = ledStrip

		make({
			Name = `{side.name}Lexan`,
			Size = sideSize(n, A.InnerSize, glassHeight, A.GlassThickness),
			CFrame = CFrame.new(n * WALL_CENTER + Vector3.new(0, A.KickplateHeight + glassHeight / 2, 0)),
			Color = P.Lexan,
			Material = Enum.Material.Glass,
			Transparency = A.GlassTransparency,
			CastShadow = false,
			Parent = parent,
		})

		-- Невидимая стенка над стеклом до потолка: боты не перелетают через раму.
		make({
			Name = `{side.name}Containment`,
			Size = sideSize(n, fullLength, containmentHeight, A.KickplateThickness),
			CFrame = CFrame.new(n * WALL_CENTER + Vector3.new(0, A.GlassTop + containmentHeight / 2, 0)),
			Color = P.Charcoal,
			Material = Enum.Material.SmoothPlastic,
			Transparency = 1,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})

		make({
			Name = `{side.name}TopBeam`,
			Size = sideSize(n, fullLength + 1, A.TopBeamSize, A.TopBeamSize),
			CFrame = CFrame.new(n * WALL_CENTER + Vector3.new(0, A.PillarSize.Y - A.TopBeamSize / 2, 0)),
			Color = P.Charcoal,
			Material = Enum.Material.Metal,
			Parent = parent,
		})

		local count = A.IntermediatePostsPerSide
		for i = 1, count do
			local offset = -HALF + i * A.InnerSize / (count + 1)
			local along = if n.X == 0 then Vector3.new(offset, 0, 0) else Vector3.new(0, 0, offset)
			make({
				Name = `{side.name}Post{i}`,
				Size = Vector3.new(A.IntermediatePostSize, A.PillarSize.Y, A.IntermediatePostSize),
				CFrame = CFrame.new(n * WALL_CENTER + along + Vector3.new(0, A.PillarSize.Y / 2, 0)),
				Color = P.Charcoal,
				Material = Enum.Material.Metal,
				Parent = parent,
			})
		end
	end

	local pillarCenter = HALF + A.PillarSize.X / 2
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			make({
				Name = "CornerPillar",
				Size = A.PillarSize,
				CFrame = CFrame.new(sx * pillarCenter, A.PillarSize.Y / 2, sz * pillarCenter),
				Color = P.Charcoal,
				Material = Enum.Material.Metal,
				Parent = parent,
			})
		end
	end

	make({
		Name = "Ceiling",
		Size = Vector3.new(fullLength, 1, fullLength),
		CFrame = CFrame.new(0, A.CeilingY + 0.5, 0),
		Color = P.Charcoal,
		Material = Enum.Material.SmoothPlastic,
		Transparency = 1,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
end

local BattleBox = {}

function BattleBox.build(parent: Instance)
	buildFloor(parent)
	buildCorner("Red", ArenaConfig.Corners.Red, P.RedCorner, parent)
	buildCorner("Blue", ArenaConfig.Corners.Blue, P.BlueCorner, parent)
	buildWalls(parent)
end

return BattleBox
