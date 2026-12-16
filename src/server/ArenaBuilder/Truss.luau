--!strict
-- Truss — верхняя световая ферма: 4 центральных + 4 заливочных прожектора, 2 акцентных (Red/Blue),
-- 4 аварийных LED.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaConfig = require(ReplicatedStorage.Shared.ArenaConfig)
local PartFactory = require(script.Parent.Parent.PartFactory)

local P = ArenaConfig.Palette
local make = PartFactory.make

local function addSpot(
	name: string,
	fixtureCFrame: CFrame,
	face: Enum.NormalId,
	lensOffset: CFrame,
	color: Color3,
	settings: { Angle: number, Range: number, Brightness: number },
	parent: Instance
)
	local T = ArenaConfig.Truss
	local fixture = make({
		Name = `{name}Fixture`,
		Size = T.FixtureSize,
		CFrame = fixtureCFrame,
		Color = P.Charcoal,
		Material = Enum.Material.Metal,
		Decor = true,
		Parent = parent,
	})
	make({
		Name = `{name}Lens`,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.12, 1.2, 1.2),
		CFrame = fixtureCFrame * lensOffset,
		Color = color,
		Material = Enum.Material.Neon,
		CastShadow = false,
		Decor = true,
		Parent = parent,
	})

	local spot = Instance.new("SpotLight")
	spot.Face = face
	spot.Angle = settings.Angle
	spot.Range = settings.Range
	spot.Brightness = settings.Brightness
	spot.Color = color
	spot.Shadows = true
	spot.Parent = fixture
end

local Truss = {}

-- Возвращает аварийные LED-блоки (их мигание ведут ловушки и MatchManager).
function Truss.build(structure: Instance, lights: Instance): { BasePart }
	local T = ArenaConfig.Truss
	local L = ArenaConfig.Lighting
	local r = T.RingHalfSize
	local b = T.Beam
	local y = T.Y

	local function beam(name: string, size: Vector3, position: Vector3)
		make({
			Name = name,
			Size = size,
			CFrame = CFrame.new(position),
			Color = P.Charcoal,
			Material = Enum.Material.Metal,
			Decor = true,
			Parent = structure,
		})
	end

	for i, sign in { 1, -1 } do
		beam(`TrussRingX{i}`, Vector3.new(2 * r + b, b, b), Vector3.new(0, y, sign * r))
		beam(`TrussRingZ{i}`, Vector3.new(b, b, 2 * r + b), Vector3.new(sign * r, y, 0))
	end
	beam("TrussCrossX", Vector3.new(2 * r, b, b), Vector3.new(0, y, 0))
	beam("TrussCrossZ", Vector3.new(b, b, 2 * r), Vector3.new(0, y, 0))

	local fixtureY = y - b / 2 - T.FixtureSize.Y / 2
	local downLens = CFrame.new(0, -(T.FixtureSize.Y / 2 + 0.06), 0) * CFrame.Angles(0, 0, math.rad(90))
	local o = T.CenterSpotOffset
	local centerSpots = {
		Vector3.new(o, fixtureY, 0),
		Vector3.new(-o, fixtureY, 0),
		Vector3.new(0, fixtureY, o),
		Vector3.new(0, fixtureY, -o),
	}
	for i, position in centerSpots do
		addSpot(`CenterSpot{i}`, CFrame.new(position), Enum.NormalId.Bottom, downLens, P.SpotWarm, L.CenterSpot, lights)
	end

	-- Заливочные прожекторы на диагоналях: без них углы арены и ловушки у стен в темноте.
	local w = T.WashSpotOffset
	local washIndex = 0
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			washIndex += 1
			local position = Vector3.new(sx * w, fixtureY, sz * w)
			addSpot(`WashSpot{washIndex}`, CFrame.new(position), Enum.NormalId.Bottom, downLens, P.SpotWarm, L.WashSpot, lights)
		end
	end

	-- Акцентные прожекторы висят на кольце фермы и смотрят на свои стартовые квадраты.
	local frontLens = CFrame.new(0, 0, -(T.FixtureSize.Z / 2 + 0.06)) * CFrame.Angles(0, math.rad(90), 0)
	local C = ArenaConfig.Corners
	local redFixture = Vector3.new(C.Red.X, fixtureY, -r)
	local blueFixture = Vector3.new(C.Blue.X, fixtureY, r)
	addSpot(
		"RedAccent",
		CFrame.lookAt(redFixture, C.Red),
		Enum.NormalId.Front,
		frontLens,
		P.SpotRed,
		L.AccentSpot,
		lights
	)
	addSpot(
		"BlueAccent",
		CFrame.lookAt(blueFixture, C.Blue),
		Enum.NormalId.Front,
		frontLens,
		P.SpotBlue,
		L.AccentSpot,
		lights
	)

	-- Аварийные LED-блоки на углах фермы (мигают при срабатывании ловушек и KO).
	local emergency: { BasePart } = {}
	local ledY = y - b / 2 - T.EmergencySize.Y / 2
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local led = make({
				Name = "EmergencyLight",
				Size = T.EmergencySize,
				CFrame = CFrame.new(sx * r, ledY, sz * r),
				Color = P.EmergencyIdle,
				Material = Enum.Material.Neon,
				CastShadow = false,
				Decor = true,
				Parent = lights,
			})
			table.insert(emergency, led)
		end
	end
	return emergency
end

return Truss
