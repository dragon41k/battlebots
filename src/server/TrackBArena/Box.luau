--!strict
-- Box (Трек Б): сама арена по размерам из ArenaConfig (Трек А): пол «ArenaFloor» с верхом на Y = 0,
-- стальной отбойник + прозрачные стены, невидимая крыша, стартовые квадраты, пульт пилотов,
-- светофоры старта и аварийные огни. Для арены с препятствиями — колонны, отбойники, рампа,
-- пилы в полу (их урон считает физика Трека А) и два молота (Hazards.luau).
-- Детали, о которые бьются роботы, имеют CanTouch = true: физика Трека А по Touched засчитывает удар о стену.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArenaConfig = require(Shared:WaitForChild("ArenaConfig")) :: any
local Venue = require(Shared:WaitForChild("TrackB"):WaitForChild("Venue"))
local Kit = require(script.Parent:WaitForChild("Kit"))

local P = Venue.Palette
local S = function(m: number): number
	return ArenaConfig.toStuds(m)
end

export type BoxInfo = {
	model: Model,
	arenaId: string,
	half: number,
	height: number,
	boothZ: number,
	overheadY: number,
	pilotCFrame: { [string]: CFrame },
	hammers: { Model },
	pillars: { any },
}

local Box = {}

local function wallPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, transparency: number?)
	return Kit.part(parent, {
		Name = name,
		Size = size,
		CFrame = cf,
		Color = color,
		Material = material,
		Transparency = transparency,
		CanTouch = true,
		CastShadow = transparency == nil,
	})
end

local function floorMarks(m: Model, h: number, spec: any)
	local marks = Kit.folder(m, "Marks")
	-- тонкая сетка
	local x = -h + 8
	while x < h - 0.5 do
		for _, axis in { "x", "z" } do
			Kit.part(marks, {
				Name = "Grid",
				Size = if axis == "x" then Vector3.new(0.14, 0.02, 2 * h) else Vector3.new(2 * h, 0.02, 0.14),
				CFrame = if axis == "x" then CFrame.new(x, 0.012, 0) else CFrame.new(0, 0.012, x),
				Color = P.Line,
				Transparency = 0.6,
				CanCollide = false,
				CastShadow = false,
			})
		end
		x += 8
	end
	-- полоса опасности по периметру
	local i = h - 0.7
	Kit.hazardStripe(marks, Vector3.new(-i, 0.018, -i), Vector3.new(i, 0.018, -i), 1.2, 2, P.Amber, P.AmberDark)
	Kit.hazardStripe(marks, Vector3.new(i, 0.018, -i), Vector3.new(i, 0.018, i), 1.2, 2, P.Amber, P.AmberDark)
	Kit.hazardStripe(marks, Vector3.new(i, 0.018, i), Vector3.new(-i, 0.018, i), 1.2, 2, P.Amber, P.AmberDark)
	Kit.hazardStripe(marks, Vector3.new(-i, 0.018, i), Vector3.new(-i, 0.018, -i), 1.2, 2, P.Amber, P.AmberDark)
	-- стартовые квадраты (как в ArenaConfig.getStartPosition: красный в -X -Z, синий в +X +Z)
	local off = S(spec.cornerOffset)
	for _, corner in { { "red", -1, P.Red }, { "blue", 1, P.Blue } } do
		local sgn = corner[2] :: number
		local color = corner[3] :: Color3
		local c = Vector3.new(sgn * off, 0.022, sgn * off)
		Kit.part(marks, {
			Name = "StartFill",
			Size = Vector3.new(8, 0.02, 8),
			CFrame = CFrame.new(c),
			Color = color,
			Transparency = 0.72,
			CanCollide = false,
			CastShadow = false,
		})
		for _, e in { Vector3.new(0, 0, 4), Vector3.new(0, 0, -4), Vector3.new(4, 0, 0), Vector3.new(-4, 0, 0) } do
			Kit.part(marks, {
				Name = "StartEdge",
				Size = if e.X ~= 0 then Vector3.new(0.4, 0.03, 8.4) else Vector3.new(8.4, 0.03, 0.4),
				CFrame = CFrame.new(c + e + Vector3.new(0, 0.004, 0)),
				Color = color,
				CanCollide = false,
				CastShadow = false,
			})
		end
	end
	if not spec.hasObstacles then
		-- центральный круг
		Kit.part(marks, {
			Name = "Center",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.02, 7, 7),
			CFrame = CFrame.new(0, 0.02, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = P.Line,
			Transparency = 0.7,
			CanCollide = false,
			CastShadow = false,
		})
	end
end

local function walls(m: Model, h: number, H: number, arenaName: string)
	local w = Kit.folder(m, "Walls")
	local kick = 2.4
	local glassH = H - kick
	for _, s in { -1, 1 } do
		local z = s * (h + 0.5)
		local kz = wallPart(w, "KickPlate", Vector3.new(2 * h + 2, kick, 1), CFrame.new(0, kick / 2, z), P.SteelDark, Enum.Material.Metal)
		Kit.sign(kz, if s < 0 then Enum.NormalId.Front else Enum.NormalId.Back, Venue.Name .. "  ·  " .. arenaName, P.Line, 20)
		wallPart(w, "Lexan", Vector3.new(2 * h + 2, glassH, 0.5), CFrame.new(0, kick + glassH / 2, z), P.Lexan, Enum.Material.Glass, 0.8)
		local x = s * (h + 0.5)
		local kx = wallPart(w, "KickPlate", Vector3.new(1, kick, 2 * h), CFrame.new(x, kick / 2, 0), P.SteelDark, Enum.Material.Metal)
		Kit.sign(kx, if s < 0 then Enum.NormalId.Left else Enum.NormalId.Right, Venue.Name .. "  ·  " .. arenaName, P.Line, 20)
		wallPart(w, "Lexan", Vector3.new(0.5, glassH, 2 * h), CFrame.new(x, kick + glassH / 2, 0), P.Lexan, Enum.Material.Glass, 0.8)
		-- верхние балки
		wallPart(w, "TopRail", Vector3.new(2 * h + 2.8, 0.8, 1.4), CFrame.new(0, H + 0.4, z), P.SteelDark, Enum.Material.Metal)
		wallPart(w, "TopRail", Vector3.new(1.4, 0.8, 2 * h + 2.8), CFrame.new(x, H + 0.4, 0), P.SteelDark, Enum.Material.Metal)
	end
	-- стойки каждые 8 стадов
	local ts = { -h - 0.5 }
	local t = -h + 8
	while t < h - 3 do
		table.insert(ts, t)
		t += 8
	end
	table.insert(ts, h + 0.5)
	local done: { [string]: boolean } = {}
	for _, tt in ts do
		for _, s in { -1, 1 } do
			for _, pos in { Vector2.new(tt, s * (h + 0.5)), Vector2.new(s * (h + 0.5), tt) } do
				local key = string.format("%.1f:%.1f", pos.X, pos.Y)
				if not done[key] then
					done[key] = true
					wallPart(w, "Post", Vector3.new(1.4, H + 0.6, 1.4), CFrame.new(pos.X, (H + 0.6) / 2, pos.Y), P.SteelDark, Enum.Material.Metal)
				end
			end
		end
	end
	-- невидимая крыша — чтобы подброшенный робот не вылетел из арены
	Kit.part(w, {
		Name = "ArenaRoof",
		Size = Vector3.new(2 * h + 2, 1, 2 * h + 2),
		CFrame = CFrame.new(0, H + 0.5, 0),
		Transparency = 1,
		CanTouch = true,
		CastShadow = false,
	})
	-- аварийные огни на угловых стойках
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			Kit.part(w, {
				Name = "AlarmLed",
				Size = Vector3.new(1.6, 0.7, 1.6),
				CFrame = CFrame.new(sx * (h + 0.5), H + 0.95, sz * (h + 0.5)),
				Color = Color3.fromRGB(90, 70, 50),
				CanCollide = false,
				CastShadow = false,
				Tags = { "TrackBAlarm" },
			})
		end
	end
	-- ворота для роботов (декор снаружи стены +Z)
	local gz = h + 1.3
	for _, sx in { -1, 1 } do
		Kit.part(w, { Name = "GatePost", Size = Vector3.new(0.8, 7, 0.8), CFrame = CFrame.new(sx * 4.2, 3.5, gz), Color = P.Amber, Material = Enum.Material.Metal })
	end
	local header = Kit.part(w, { Name = "GateHeader", Size = Vector3.new(9.2, 1.2, 0.8), CFrame = CFrame.new(0, 7.6, gz), Color = P.Amber, Material = Enum.Material.Metal })
	Kit.sign(header, Enum.NormalId.Back, "ВХОД РОБОТОВ", P.AmberDark, 30)
end

local function booth(m: Model, bz: number): { [string]: CFrame }
	local b = Kit.folder(m, "PilotBooth")
	local top = 2.4
	Kit.part(b, {
		Name = "BoothDeck",
		Size = Vector3.new(24, top + 0.05, 8),
		CFrame = CFrame.new(0, (top - 0.05) / 2, bz + 1),
		Color = P.SteelDark,
		Material = Enum.Material.DiamondPlate,
	})
	Kit.part(b, {
		Name = "BoothGlass",
		Size = Vector3.new(24, 3.4, 0.3),
		CFrame = CFrame.new(0, top + 1.7, bz - 2.85),
		Color = P.Lexan,
		Material = Enum.Material.Glass,
		Transparency = 0.75,
		CastShadow = false,
	})
	Kit.part(b, { Name = "BoothRail", Size = Vector3.new(24.4, 0.35, 0.5), CFrame = CFrame.new(0, top + 3.5, bz - 2.85), Color = P.Steel, Material = Enum.Material.Metal })
	-- ступени по бокам
	for _, sx in { -1, 1 } do
		for k = 1, 2 do
			Kit.part(b, {
				Name = "BoothStep",
				Size = Vector3.new(1.4, top - 0.8 * k + 0.05, 4),
				CFrame = CFrame.new(sx * (12 + 1.4 * k - 0.7), (top - 0.8 * k - 0.05) / 2, bz + 3),
				Color = P.SteelDark,
				Material = Enum.Material.DiamondPlate,
			})
		end
	end
	-- навес с вывеской
	for _, sx in { -1, 1 } do
		for _, dz in { -2.6, 4.6 } do
			Kit.part(b, { Name = "CanopyPost", Size = Vector3.new(0.6, 9, 0.6), CFrame = CFrame.new(sx * 11.6, top + 4.5, bz + dz), Color = P.Trim, Material = Enum.Material.Metal })
		end
	end
	local roof = Kit.part(b, { Name = "CanopyRoof", Size = Vector3.new(24.6, 0.6, 8.4), CFrame = CFrame.new(0, top + 9.3, bz + 1), Color = P.Trim, Material = Enum.Material.Metal })
	Kit.spot(roof, Enum.NormalId.Bottom, P.Warm, 1.1, 16, 110)
	local sign = Kit.part(b, { Name = "BoothSign", Size = Vector3.new(16, 2, 0.4), CFrame = CFrame.new(0, top + 8.2, bz - 2.9), Color = P.Screen })
	Kit.sign(sign, Enum.NormalId.Front, "ПУЛЬТ ПИЛОТОВ", P.Line, 30, true)
	-- пульты и площадки пилотов
	local cfs: { [string]: CFrame } = {}
	for _, d in { { "red", -1, P.Red, "КРАСНЫЙ УГОЛ" }, { "blue", 1, P.Blue, "СИНИЙ УГОЛ" } } do
		local slot = d[1] :: string
		local sx = d[2] :: number
		local color = d[3] :: Color3
		local x = sx * 5
		Kit.part(b, { Name = "Console", Size = Vector3.new(5, 2.4, 1.3), CFrame = CFrame.new(x, top + 1.2, bz - 1.9), Color = P.Trim, Material = Enum.Material.Metal })
		local panel = Kit.part(b, {
			Name = "ConsolePanel",
			Size = Vector3.new(5, 0.25, 1.8),
			CFrame = CFrame.new(x, top + 2.55, bz - 1.75) * CFrame.Angles(math.rad(-28), 0, 0),
			Color = P.Screen,
		})
		Kit.sign(panel, Enum.NormalId.Top, d[4] :: string, color, 40, true)
		local pad = Kit.part(b, {
			Name = "PilotPad",
			Size = Vector3.new(4, 0.06, 3),
			CFrame = CFrame.new(x, top + 0.03, bz + 0.6),
			Color = color,
			CanCollide = false,
			CastShadow = false,
		})
		Kit.surfaceLight(pad, Enum.NormalId.Top, color, 0.6, 6)
		local pos = Vector3.new(x, top + 3.1, bz + 0.6)
		cfs[slot] = CFrame.lookAt(pos, Vector3.new(0, pos.Y, 0))
	end
	return cfs
end

local function signalTowers(m: Model, h: number, H: number)
	local f = Kit.folder(m, "SignalTowers")
	for _, sx in { -1, 1 } do
		local base = Vector3.new(sx * (h + 3.5), 0, -(h + 3.5))
		Kit.part(f, { Name = "Pole", Size = Vector3.new(0.8, H + 2, 0.8), CFrame = CFrame.new(base + Vector3.new(0, (H + 2) / 2, 0)), Color = P.Trim, Material = Enum.Material.Metal })
		Kit.part(f, { Name = "Back", Size = Vector3.new(2.2, 6.4, 0.5), CFrame = CFrame.new(base + Vector3.new(0, H + 5, -0.6)), Color = P.SteelDark, Material = Enum.Material.Metal })
		for i, lamp in { "red", "yellow", "green" } do
			Kit.part(f, {
				Name = "Lamp",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(1.7, 1.7, 1.7),
				CFrame = CFrame.new(base + Vector3.new(0, H + 7 - i * 2, 0)),
				Color = Color3.fromRGB(60, 60, 62),
				CanCollide = false,
				CastShadow = false,
				Tags = { "TrackBSignal" },
			}):SetAttribute("Lamp", lamp)
		end
	end
end

local function obstacles(m: Model, spec: any, h: number, H: number): ({ Model }, { any })
	local o = Kit.folder(m, "Obstacles")
	-- колонны (CanTouch: удар о колонну = удар о стену)
	for _, p in spec.pillars do
		local r = S(p.radius)
		local hh = S(p.height)
		Kit.part(o, {
			Name = "Pillar",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(hh, 2 * r, 2 * r),
			CFrame = CFrame.new(S(p.x), hh / 2, S(p.z)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = P.SteelDark,
			Material = Enum.Material.Metal,
			CanTouch = true,
		})
		Kit.part(o, {
			Name = "PillarCap",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.35, 2 * r + 0.25, 2 * r + 0.25),
			CFrame = CFrame.new(S(p.x), hh - 0.1, S(p.z)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = P.Amber,
			CanCollide = false,
			CastShadow = false,
		})
	end
	-- отбойники у стен: скос смотрит в центр
	for _, d in spec.deflectors do
		local x, z = S(d.x), S(d.z)
		local w, hh, dd = S(d.w), S(d.h), S(d.d)
		Kit.part(o, {
			Name = "Deflector",
			Class = "WedgePart",
			Size = Vector3.new(dd, hh, w),
			CFrame = CFrame.lookAt(Vector3.new(x, hh / 2, z), Vector3.new(0, hh / 2, z)),
			Color = P.Steel,
			Material = Enum.Material.DiamondPlate,
			CanTouch = true,
		})
	end
	-- рампа в центре
	if spec.ramp then
		local hb, ht, rh = S(spec.ramp.halfBottom), S(spec.ramp.halfTop), S(spec.ramp.height)
		Kit.part(o, { Name = "RampTop", Size = Vector3.new(2 * ht, rh, 2 * ht), CFrame = CFrame.new(0, rh / 2, 0), Color = P.Steel, Material = Enum.Material.DiamondPlate })
		for _, dir in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
			local c = dir * (ht + (hb - ht) / 2) + Vector3.new(0, rh / 2, 0)
			Kit.part(o, {
				Name = "RampSide",
				Class = "WedgePart",
				Size = Vector3.new(2 * ht, rh, hb - ht),
				CFrame = CFrame.lookAt(c, c + dir),
				Color = P.Steel,
				Material = Enum.Material.DiamondPlate,
			})
		end
	end
	-- пилы в полу (урон и подброс считает RobotPhysics по spec.floorSaws)
	for _, s in spec.floorSaws do
		local x, z, r = S(s.x), S(s.z), S(s.radius)
		local flat = CFrame.Angles(0, 0, math.rad(90))
		Kit.part(o, { Name = "SawRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.03, 2 * r + 2.2, 2 * r + 2.2), CFrame = CFrame.new(x, 0.016, z) * flat, Color = P.Amber, CanCollide = false, CastShadow = false })
		Kit.part(o, { Name = "SawSlot", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.04, 2 * r + 1.2, 2 * r + 1.2), CFrame = CFrame.new(x, 0.024, z) * flat, Color = P.Rubber, CanCollide = false, CastShadow = false })
		local blade = Kit.part(o, {
			Name = "SawBlade",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.25, 2 * r * 0.9, 2 * r * 0.9),
			CFrame = CFrame.new(x, -r * 0.9 + 1.0, z),
			Color = P.Steel,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Tags = { "TrackBSaw" },
		})
		blade:SetAttribute("Axis", "X")
	end
	-- молоты в свободных углах (логика — Hazards.luau)
	local hammers: { Model } = {}
	local c = S(spec.cornerOffset)
	for _, corner in { Vector2.new(-1, 1), Vector2.new(1, -1) } do
		local hm = Kit.model(o, "Hammer")
		local zone = Vector3.new(corner.X * c, 0, corner.Y * c)
		local flat = CFrame.Angles(0, 0, math.rad(90))
		Kit.part(hm, { Name = "ZoneDark", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.02, 9.2, 9.2), CFrame = CFrame.new(zone + Vector3.new(0, 0.014, 0)) * flat, Color = P.AmberDark, CanCollide = false, CastShadow = false })
		Kit.part(hm, {
			Name = "Zone",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.02, 8.4, 8.4),
			CFrame = CFrame.new(zone + Vector3.new(0, 0.02, 0)) * flat,
			Color = P.Amber,
			Transparency = 0.55,
			CanCollide = false,
			CastShadow = false,
			Tags = { "TrackBHammerZone" },
		})
		-- колонна снаружи угла, стрела над зоной удара
		local col = Vector3.new(corner.X * (h + 3.2), 0, corner.Y * (h + 3.2))
		Kit.part(hm, { Name = "Column", Size = Vector3.new(2, H + 6, 2), CFrame = CFrame.new(col + Vector3.new(0, (H + 6) / 2, 0)), Color = P.SteelDark, Material = Enum.Material.Metal })
		local a = col + Vector3.new(0, H + 5, 0)
		local bpt = zone + Vector3.new(0, H + 5, 0)
		Kit.part(hm, { Name = "Arm", Size = Vector3.new(1.6, 1.6, (bpt - a).Magnitude + 2), CFrame = CFrame.lookAt((a + bpt) / 2, bpt), Color = P.Amber, Material = Enum.Material.Metal })
		Kit.part(hm, { Name = "Housing", Size = Vector3.new(3, 3, 3), CFrame = CFrame.new(bpt), Color = P.SteelDark, Material = Enum.Material.Metal })
		local restY = H - 2.5
		local head = Kit.part(hm, {
			Name = "Head",
			Size = Vector3.new(3.6, 1.8, 3.6),
			CFrame = CFrame.new(zone.X, restY, zone.Z),
			Color = P.SteelDark,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Tags = { "TrackBHammerHead" },
		})
		head:SetAttribute("RestY", restY)
		head:SetAttribute("TopY", H + 3.5)
		hm:SetAttribute("Zone", zone)
		hm:SetAttribute("Radius", 4.2)
		hm:SetAttribute("State", "idle")
		hm:SetAttribute("At", 0)
		table.insert(hammers, hm)
	end
	return hammers, spec.pillars
end

function Box.build(parent: Instance, arenaId: string): BoxInfo
	local spec = ArenaConfig.getArenaConfig(arenaId)
	local h = S(spec.halfSize)
	local H = S(spec.height)
	local m = Kit.model(parent, "TrackBArenaBox")
	Kit.part(m, {
		Name = "ArenaFloor",
		Size = Vector3.new(2 * h + 2, 1, 2 * h + 2),
		CFrame = CFrame.new(0, -0.5, 0),
		Color = P.ArenaFloor,
		Material = Enum.Material.DiamondPlate,
		CanTouch = true,
	})
	local arenaName = (Venue.ArenaNames :: any)[arenaId] or arenaId
	floorMarks(m, h, spec)
	walls(m, h, H, arenaName)
	local bz = S(spec.boothZ)
	local cfs = booth(m, bz)
	signalTowers(m, h, H)
	local hammers: { Model } = {}
	local pillars: { any } = {}
	if spec.hasObstacles then
		hammers, pillars = obstacles(m, spec, h, H)
	end
	m:SetAttribute("ArenaId", arenaId)
	m:SetAttribute("Half", h)
	m:SetAttribute("Height", H)
	m:SetAttribute("BoothZ", bz)
	m:SetAttribute("OverheadY", S(spec.overheadY))
	CollectionService:AddTag(m, "TrackBArenaBox")
	return {
		model = m,
		arenaId = arenaId,
		half = h,
		height = H,
		boothZ = bz,
		overheadY = S(spec.overheadY),
		pilotCFrame = cfs,
		hammers = hammers,
		pillars = pillars,
	}
end

return Box
