--!strict
-- Hall (Трек Б): зал вокруг арены — пол, стены в два тона, крыша с зенитными фонарями (мягкий дневной свет),
-- осветительная ферма над ареной, два больших экрана (их заполняет клиент), баннеры и настройка Lighting.
-- Свет спокойный: тёплые прожекторы, лёгкая дымка, без пересвета — глаза не устают.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Venue = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TrackB"):WaitForChild("Venue"))
local Kit = require(script.Parent:WaitForChild("Kit"))

local P = Venue.Palette
local HALL = Venue.Hall

local Hall = {}

local function lighting()
	Lighting.ClockTime = 13.2
	Lighting.GeographicLatitude = 24
	Lighting.Brightness = 2
	Lighting.Ambient = Color3.fromRGB(98, 102, 112)
	Lighting.OutdoorAmbient = Color3.fromRGB(122, 126, 134)
	Lighting.EnvironmentDiffuseScale = 0.45
	Lighting.EnvironmentSpecularScale = 0.45
	Lighting.ExposureCompensation = 0.1
	Lighting.ShadowSoftness = 0.45
	Lighting.GlobalShadows = true
	for _, child in Lighting:GetChildren() do
		if child.Name:sub(1, 6) == "TrackB" then
			child:Destroy()
		end
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "TrackBColor"
	cc.Brightness = 0.02
	cc.Contrast = 0.06
	cc.Saturation = -0.04
	cc.TintColor = Color3.fromRGB(255, 251, 246)
	cc.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "TrackBBloom"
	bloom.Intensity = 0.22
	bloom.Size = 18
	bloom.Threshold = 1.7
	bloom.Parent = Lighting
	local atm = Instance.new("Atmosphere")
	atm.Name = "TrackBAtmosphere"
	atm.Density = 0.2
	atm.Offset = 0.1
	atm.Color = Color3.fromRGB(196, 202, 212)
	atm.Decay = Color3.fromRGB(128, 134, 146)
	atm.Glare = 0
	atm.Haze = 0.8
	atm.Parent = Lighting
end

local function shell(m: Model)
	local x0, x1 = -HALL.halfX, HALL.halfX
	local z0, z1 = HALL.minZ, HALL.maxZ
	local top = HALL.height
	Kit.part(m, {
		Name = "HallFloor",
		Size = Vector3.new(x1 - x0, 1, z1 - z0),
		CFrame = CFrame.new(0, -0.55, (z0 + z1) / 2),
		Color = P.HallFloor,
		Material = Enum.Material.Concrete,
	})
	-- линия безопасности вокруг арены
	local r = 29
	Kit.hazardStripe(m, Vector3.new(-r, -0.03, -r), Vector3.new(r, -0.03, -r), 0.8, 3, P.Amber, P.HallFloor)
	Kit.hazardStripe(m, Vector3.new(r, -0.03, -r), Vector3.new(r, -0.03, r), 0.8, 3, P.Amber, P.HallFloor)
	Kit.hazardStripe(m, Vector3.new(-r, -0.03, r), Vector3.new(-r, -0.03, -r), 0.8, 3, P.Amber, P.HallFloor)
	-- стены: светлый верх и тёмная панель снизу
	local walls = {
		{ Vector3.new(x0 - 2, -1, z0 - 2), Vector3.new(x1 + 2, top, z0) },
		{ Vector3.new(x0 - 2, -1, z1), Vector3.new(x1 + 2, top, z1 + 2) },
		{ Vector3.new(x0 - 2, -1, z0), Vector3.new(x0, top, z1) },
		{ Vector3.new(x1, -1, z0), Vector3.new(x1 + 2, top, z1) },
	}
	for _, w in walls do
		Kit.box(m, "HallWall", w[1], w[2], P.HallWall, Enum.Material.SmoothPlastic)
	end
	local low = 9
	Kit.box(m, "WallPanel", Vector3.new(x0, -0.05, z0), Vector3.new(x1, low, z0 + 0.3), P.HallWallLow, Enum.Material.Concrete)
	Kit.box(m, "WallPanel", Vector3.new(x0, -0.05, z1 - 0.3), Vector3.new(x1, low, z1), P.HallWallLow, Enum.Material.Concrete)
	Kit.box(m, "WallPanel", Vector3.new(x0, -0.05, z0), Vector3.new(x0 + 0.3, low, z1), P.HallWallLow, Enum.Material.Concrete)
	Kit.box(m, "WallPanel", Vector3.new(x1 - 0.3, -0.05, z0), Vector3.new(x1, low, z1), P.HallWallLow, Enum.Material.Concrete)
	-- тонкая тёплая полоса по периметру над панелью
	for _, seg in {
		{ Vector3.new(x0, low, z0 + 0.3), Vector3.new(x1, low + 0.5, z0 + 0.45) },
		{ Vector3.new(x0, low, z1 - 0.45), Vector3.new(x1, low + 0.5, z1 - 0.3) },
		{ Vector3.new(x0 + 0.3, low, z0), Vector3.new(x0 + 0.45, low + 0.5, z1) },
		{ Vector3.new(x1 - 0.45, low, z0), Vector3.new(x1 - 0.3, low + 0.5, z1) },
	} do
		Kit.box(m, "WallStrip", seg[1], seg[2], P.Amber, Enum.Material.SmoothPlastic)
	end
	-- крыша: сплошные панели + стеклянные фонари (дневной свет падает полосами)
	local zz = z0 - 2
	local i = 0
	while zz < z1 + 2 do
		local solid = 18
		local glass = 6
		local zEnd = math.min(zz + solid, z1 + 2)
		Kit.box(m, "Roof", Vector3.new(x0 - 2, top, zz), Vector3.new(x1 + 2, top + 1.5, zEnd), P.Ceiling, Enum.Material.SmoothPlastic)
		if zEnd < z1 + 2 then
			local gEnd = math.min(zEnd + glass, z1 + 2)
			local g = Kit.box(m, "Skylight", Vector3.new(x0 - 2, top + 0.6, zEnd), Vector3.new(x1 + 2, top + 0.9, gEnd), P.Lexan, Enum.Material.Glass)
			g.Transparency = 0.55
			g.CastShadow = false
			-- ферма под фонарём
			Kit.box(m, "RoofTruss", Vector3.new(x0, top - 2.2, zEnd - 0.6), Vector3.new(x1, top - 0.4, zEnd + 0.6), P.Trim, Enum.Material.Metal)
			zz = gEnd
		else
			zz = zEnd
		end
		i += 1
	end
end

-- ферма с прожекторами над ареной (выше камеры «сверху» для большой арены, Y = 44.8)
local function lightRig(m: Model)
	local y = 48
	local s = 34
	for _, seg in {
		{ Vector3.new(-s, y, -s - 1), Vector3.new(s, y + 1.6, -s + 1) },
		{ Vector3.new(-s, y, s - 1), Vector3.new(s, y + 1.6, s + 1) },
		{ Vector3.new(-s - 1, y, -s), Vector3.new(-s + 1, y + 1.6, s) },
		{ Vector3.new(s - 1, y, -s), Vector3.new(s + 1, y + 1.6, s) },
	} do
		Kit.box(m, "RigTruss", seg[1], seg[2], P.Trim, Enum.Material.Metal)
	end
	-- подвесы к крыше
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			Kit.box(m, "RigCable", Vector3.new(sx * s - 0.15, y + 1.6, sz * s - 0.15), Vector3.new(sx * s + 0.15, Venue.Hall.height, sz * s + 0.15), P.Trim, Enum.Material.Metal)
		end
	end
	-- прожекторы: смотрят в центр арены, тёплый белый
	local lamps = {
		Vector3.new(-s, y - 1, -s),
		Vector3.new(s, y - 1, -s),
		Vector3.new(-s, y - 1, s),
		Vector3.new(s, y - 1, s),
		Vector3.new(0, y - 1, -s),
		Vector3.new(0, y - 1, s),
		Vector3.new(-s, y - 1, 0),
		Vector3.new(s, y - 1, 0),
	}
	for _, pos in lamps do
		local target = Vector3.new(pos.X * 0.25, 0, pos.Z * 0.25)
		local lamp = Kit.part(m, {
			Name = "Floodlight",
			Size = Vector3.new(2.2, 2.2, 3),
			CFrame = CFrame.lookAt(pos, target),
			Color = P.SteelDark,
			Material = Enum.Material.Metal,
			CanCollide = false,
		})
		Kit.spot(lamp, Enum.NormalId.Front, P.Warm, 1.4, 60, 38)
		Kit.part(m, {
			Name = "FloodlightLens",
			Size = Vector3.new(1.8, 1.8, 0.1),
			CFrame = lamp.CFrame * CFrame.new(0, 0, -1.55),
			Color = P.Warm,
			Material = Enum.Material.Neon,
			Transparency = 0.25,
			CanCollide = false,
			CastShadow = false,
		})
	end
end

-- два больших экрана: на дальней стене (-Z) и двусторонний над проходом в пит-зону
local function screens(m: Model)
	local back = Kit.part(m, {
		Name = "JumboWall",
		Size = Vector3.new(46, 22, 1),
		CFrame = CFrame.new(0, 31, HALL.minZ + 0.9),
		Color = P.Screen,
	})
	Kit.box(m, "JumboFrame", Vector3.new(-24, 19.4, HALL.minZ + 0.3), Vector3.new(24, 42.6, HALL.minZ + 0.5), P.Trim, Enum.Material.Metal)
	Kit.screen(back, Enum.NormalId.Back, "JumboScreen", 22)
	CollectionService:AddTag(back, "TrackBJumbo")

	local hang = Kit.part(m, {
		Name = "JumboHang",
		Size = Vector3.new(34, 14, 1),
		CFrame = CFrame.new(0, 31, 41),
		Color = P.Screen,
	})
	Kit.screen(hang, Enum.NormalId.Front, "JumboScreen", 22)
	Kit.screen(hang, Enum.NormalId.Back, "JumboScreenBack", 22)
	CollectionService:AddTag(hang, "TrackBJumbo")
	for _, sx in { -1, 1 } do
		Kit.box(m, "JumboCable", Vector3.new(sx * 14 - 0.15, 38, 40.85), Vector3.new(sx * 14 + 0.15, HALL.height, 41.15), P.Trim, Enum.Material.Metal)
	end
end

local function banners(m: Model)
	-- баннеры на боковых стенах над трибунами
	for _, sx in { -1, 1 } do
		for _, z in { -30, 0 } do
			local face = if sx < 0 then Enum.NormalId.Right else Enum.NormalId.Left
			local b = Kit.part(m, {
				Name = "Banner",
				Size = Vector3.new(0.4, 9, 24),
				CFrame = CFrame.new(sx * (HALL.halfX - 0.6), 24, z),
				Color = if z == 0 then P.Blue else P.Red,
				Material = Enum.Material.Fabric,
			})
			Kit.sign(b, face, Venue.Name, Color3.fromRGB(248, 248, 250), 14, true)
		end
	end
end

function Hall.build(parent: Instance): Model
	local m = Kit.model(parent, "Hall")
	lighting()
	shell(m)
	lightRig(m)
	screens(m)
	banners(m)
	return m
end

return Hall
