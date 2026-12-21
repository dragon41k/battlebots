--!strict
-- Arena (Трек Б): основа Главной Арены (Y = 0, радиус 185) — пол с разметкой, стена-периметр,
-- невидимая граница, площадки PvE-дронов, Купол Дуэлей 1v1 и портал возврата в Хаб.

local Kit = require(script.Parent.Kit)
local Props = require(script.Parent.Props)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MapConfig = require(Shared:WaitForChild("TrackB"):WaitForChild("MapConfig"))

local P = MapConfig.Palette
local V = Vector3.new
local CF = CFrame.new
local RADIUS = MapConfig.ArenaRadius

local Arena = {}

-- кольцо из сегментов на полу (разметка)
local function floorRing(parent: Instance, center: Vector3, radius: number, width: number, color: Color3, neon: boolean, segments: number, gapEvery: number?)
	for i = 0, segments - 1 do
		if not (gapEvery and i % gapEvery == 0) then
			local a = (i + 0.5) / segments * math.pi * 2
			local seg = 2 * math.pi * radius / segments + 0.1
			local pos = center + V(math.cos(a) * radius, 0, math.sin(a) * radius)
			local cf = CFrame.lookAt(pos, center) * CFrame.Angles(0, math.pi / 2, 0)
			if neon then
				Kit.neon(parent, cf, V(seg, 0.12, width), color)
			else
				Kit.part(parent, cf, V(seg, 0.12, width), color, nil, { CanCollide = false, CastShadow = false })
			end
		end
	end
end
Arena.floorRing = floorRing

local function floor(arena: Model)
	-- внешнее основание (город за стеной не висит в пустоте)
	Kit.part(arena, CF(0, -3, 0), V(900, 2, 900), P.GraphiteDark)
	-- основной пол арены
	local f = Kit.part(arena, CF(0, -2, 0) * CFrame.Angles(0, 0, math.rad(90)), V(4, RADIUS * 2 + 8, RADIUS * 2 + 8), P.Graphite)
	f.Shape = Enum.PartType.Cylinder
	f.Name = "ArenaFloor"
	-- радиальные швы-панели
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local a0 = V(math.cos(a) * 46, 0.06, math.sin(a) * 46)
		local a1 = V(math.cos(a) * (RADIUS - 4), 0.06, math.sin(a) * (RADIUS - 4))
		Kit.part(arena, CFrame.lookAt((a0 + a1) / 2, a1), V(0.6, 0.12, (a1 - a0).Magnitude), P.GraphiteDark, nil, { CanCollide = false, CastShadow = false })
	end
	floorRing(arena, V(0, 0.06, 0), 92, 0.8, P.GraphiteDark, false, 64)
	floorRing(arena, V(0, 0.06, 0), 150, 0.8, P.GraphiteDark, false, 96)
	floorRing(arena, V(0, 0.07, 0), RADIUS - 6, 1.2, P.Cyan, true, 96, 4)
	-- светящиеся «полосы-трассы» от Хаба к центру
	for _, x in { -6, 6 } do
		Kit.neon(arena, CF(x, 0.07, 92), V(0.8, 0.1, 80), P.Cyan, { Transparency = 0.3 })
	end
end

local function wall(arena: Model)
	local m = Kit.model("PerimeterWall", arena)
	local n = 64
	local h = MapConfig.ArenaWallHeight
	for i = 0, n - 1 do
		local a = (i + 0.5) / n * math.pi * 2
		local seg = 2 * math.pi * (RADIUS + 2) / n + 0.6
		local pos = V(math.cos(a) * (RADIUS + 2), h / 2, math.sin(a) * (RADIUS + 2))
		local cf = CFrame.lookAt(pos, V(0, h / 2, 0))
		Kit.part(m, cf, V(seg, h, 4), P.IndustrialBlue)
		Kit.part(m, cf * CF(0, h / 2 + 0.4, 0), V(seg, 0.8, 4.6), P.Titanium)
		Kit.part(m, cf * CF(0, -h / 2 + 1.5, -2.2), V(seg, 3, 0.6), P.GraphiteDark)
		Kit.neon(m, cf * CF(0, h / 2 - 2, -2.06), V(seg - 0.6, 0.45, 0.1), if i % 2 == 0 then P.Cyan else P.Plasma)
		if i % 4 == 0 then
			-- пилон с прожектором
			Kit.part(m, cf * CF(0, 4, 0), V(5, h + 8, 6), P.Graphite)
			Kit.part(m, cf * CF(0, h / 2 + 8.4, 0), V(5.6, 0.8, 6.6), P.Titanium)
			local lamp = Kit.part(m, cf * CF(0, h / 2 + 6, -3.2), V(3, 2, 0.6), P.Titanium, Enum.Material.Neon)
			Kit.spot(lamp, Enum.NormalId.Front, Color3.fromRGB(230, 240, 255), 70, 55, 1.4)
			Kit.neon(m, cf * CF(0, 2, -3.05), V(0.6, h, 0.1), P.Orange)
		end
	end
	-- невидимая граница над стеной (кроме дуги под Хабом)
	local b = Kit.model("Boundary", arena)
	local bh = MapConfig.BoundaryHeight
	for i = 0, 47 do
		local a = (i + 0.5) / 48 * math.pi * 2
		local pos = V(math.cos(a) * (RADIUS + 5), h + bh / 2, math.sin(a) * (RADIUS + 5))
		if not (pos.Z > 120 and math.abs(pos.X) < MapConfig.HubHalfWidth + 8) then
			local seg = 2 * math.pi * (RADIUS + 5) / 48 + 1
			Kit.part(b, CFrame.lookAt(pos, V(0, pos.Y, 0)), V(seg, bh, 2), P.Graphite, nil, {
				Transparency = 1,
				CanQuery = false,
				CastShadow = false,
			})
		end
	end
	-- «потолок» над Хабом и ареной не нужен: выше 156 стадов игрок не допрыгнет
end

local function dronePads(arena: Model)
	local f = Kit.model("DroneSpawns", arena)
	for i, p in MapConfig.DroneSpawns do
		Kit.cyl(f, p + V(0, 0.3, 0), 16, 0.6, P.GraphiteDark)
		floorRing(f, p + V(0, 0.65, 0), 7, 0.6, P.Orange, true, 16)
		Kit.hazardStripes(f, CFrame.lookAt(p + V(0, 0.65, 0), V(0, 0.65, 0)) * CF(0, 0, -5.8), 8, 1.2, 8, P.Gold, P.GraphiteDark)
		local beacon = Kit.part(f, CF(p + V(5.6, 2.5, 0)), V(1, 5, 1), P.TitaniumDim)
		local bulb = Kit.ball(f, p + V(5.6, 5.4, 0), 1.4, P.Orange, Enum.Material.Neon)
		Kit.tag(bulb, "Blink", { Speed = 2 })
		Kit.light(bulb, P.Orange, 16, 1.5)
		local marker = Kit.part(f, CF(p + V(0, 0.7, 0)), V(1, 0.2, 1), P.Orange, nil, { Transparency = 1, CanCollide = false, CanQuery = false, Name = "DroneSpawn" .. i })
		Kit.tag(marker, "DroneSpawn", { Index = i })
		local _ = beacon
	end
end

local function duelDome(arena: Model)
	local z = MapConfig.Zones.Duel
	local c = z.center
	local m = Kit.model("DuelDome", arena)
	Kit.cyl(m, c + V(0, 0.4, 0), z.radius * 2 + 4, 0.8, P.GraphiteDark)
	Kit.studs(m, CF(c + V(0, 0.85, 0)), V(30, 0.1, 30), P.IndustrialBlue)
	floorRing(m, c + V(0, 0.9, 0), z.radius - 1, 0.7, P.Gold, true, 40)
	-- полоса центра ринга
	Kit.neon(m, CF(c + V(0, 0.92, 0)), V(0.5, 0.1, 30), P.Gold)
	-- стенки ринга (внутри купола)
	local wallR = 22
	for i = 0, 23 do
		local a = (i + 0.5) / 24 * math.pi * 2
		local seg = 2 * math.pi * wallR / 24 + 0.2
		local pos = c + V(math.cos(a) * wallR, 6.8, math.sin(a) * wallR)
		Kit.part(m, CFrame.lookAt(pos, V(c.X, pos.Y, c.Z)), V(seg, 12, 0.6), P.Glass, Enum.Material.Glass, { Transparency = 0.78, CastShadow = false })
	end
	-- купол + неоновые меридианы
	Kit.ball(m, c, z.radius * 2, P.Glass, Enum.Material.Glass, { Transparency = 0.86, CanCollide = false, CastShadow = false, Name = "Dome" })
	for k = 0, 5 do
		local yaw = k / 6 * math.pi
		for j = 1, 8 do
			local t0 = (j - 1) / 8 * math.pi
			local t1 = j / 8 * math.pi
			local function pt(t: number): Vector3
				return c + CFrame.Angles(0, yaw, 0):VectorToWorldSpace(V(math.cos(t) * z.radius, math.sin(t) * z.radius, 0))
			end
			Kit.rod(m, pt(t0), pt(t1), 0.35, P.Gold, Enum.Material.Neon, { CanCollide = false, CastShadow = false })
		end
	end
	-- потолок, чтобы бой шёл внутри
	Kit.cyl(m, c + V(0, 13.2, 0), wallR * 2, 0.4, P.Glass, nil, { Transparency = 1, CanQuery = false })
	-- табло дуэли
	local board = Kit.part(m, CF(c + V(0, 30, 0)), V(14, 3, 0.4), P.GraphiteDark, nil, { CanCollide = false })
	board.CFrame = CFrame.lookAt(board.Position, V(0, board.Position.Y, 160))
	Kit.screen(board, "ДУЭЛИ 1v1", P.Gold)
	Kit.tag(m, "DuelDome", { Radius = wallR })
end

local function returnPortal(arena: Model)
	local pos = MapConfig.ReturnPortal
	Kit.cyl(arena, pos + V(0, 0.4, 0), 18, 0.8, P.GraphiteDark)
	floorRing(arena, pos + V(0, 0.85, 0), 8, 0.6, P.Cyan, true, 20)
	local portal = Props.ringPortal(arena, CF(pos + V(0, 8.5, 0)), 7, P.Titanium, P.Cyan, 20)
	portal.Name = "HubReturnPortal"
	local disc = portal.PrimaryPart :: BasePart
	disc.CanTouch = true
	Kit.tag(disc, "HubPortal")
	Kit.tag(disc, "Pulse", { Speed = 1.4, Min = 0.4, Max = 0.7 })
	local anchor = Kit.part(arena, CF(pos + V(0, 19, 0)), V(0.2, 0.2, 0.2), P.Cyan, nil, { Transparency = 1, CanCollide = false, CanQuery = false })
	Kit.holo(anchor, "В ХАБ", P.Cyan, Vector2.new(10, 2.6), 0, 180)
end

-- укрытия между секторами: нет пустых полей, проходы ≥ 14 стадов
local function cover(arena: Model)
	local m = Kit.model("Cover", arena)
	local barricades = {
		{ V(-40, 0, 70), 0.3 }, { V(40, 0, 70), -0.3 }, { V(-26, 0, 104), 0 }, { V(26, 0, 104), 0 },
		{ V(-60, 0, -72), -0.5 }, { V(60, 0, -72), 0.5 }, { V(-62, 0, 12), math.pi / 2 }, { V(62, 0, 12), math.pi / 2 },
	}
	for i, b in barricades do
		local glow = if i % 2 == 0 then P.Orange else P.Cyan
		Kit.armor(m, CF(b[1] + V(0, 2.75, 0)) * CFrame.Angles(0, b[2], 0), V(16, 5.5, 3), P.IndustrialBlue, P.TitaniumDim, glow)
	end
	-- бункеры с пандусом на крышу (точка обзора)
	for _, b in { { V(-62, 0, 128), 0.25 }, { V(62, 0, 128), -0.25 }, { V(-96, 0, 50), math.pi / 2 }, { V(96, 0, 50), -math.pi / 2 } } do
		local cf = CF(b[1]) * CFrame.Angles(0, b[2], 0)
		Kit.armor(m, cf * CF(0, 3, 0), V(16, 6, 12), P.Graphite, P.IndustrialBlueLight, P.Cyan)
		Kit.wedge(m, cf * CF(0, 3.2, -12), V(10, 6.4, 12), P.IndustrialBlueLight)
		Kit.neon(m, cf * CF(0, 0.5, -6.1), V(10, 0.3, 0.12), P.Gold)
	end
	-- штабели ящиков
	for _, p in { V(-74, 0, 40), V(74, 0, 40), V(-80, 0, -104), V(80, 0, -104), V(-30, 0, -60), V(30, 0, -60) } do
		Props.crate(m, CF(p), 5, P.IndustrialBlueLight, P.Orange)
		Props.crate(m, CF(p + V(5.4, 0, 1)) * CFrame.Angles(0, 0.35, 0), 4, P.Graphite, P.Cyan)
		Props.crate(m, CF(p + V(0.6, 5, 0.3)) * CFrame.Angles(0, -0.2, 0), 3.4, P.Orange, P.Graphite)
	end
	-- фонари-столбы вдоль трасс
	for _, p in { V(-14, 0, 60), V(14, 0, 60), V(-14, 0, 120), V(14, 0, 120), V(-50, 0, -30), V(50, 0, -30) } do
		Kit.cyl(m, p + V(0, 5, 0), 1, 10, P.TitaniumDim)
		local lamp = Kit.part(m, CF(p + V(0, 10.4, 0)), V(2.4, 0.8, 2.4), P.Cyan, Enum.Material.Neon)
		Kit.light(lamp, P.Cyan, 22, 1.4)
	end
end

function Arena.build(map: Instance)
	local arena = Kit.model("Arena")
	floor(arena)
	arena.Parent = map
	task.wait()
	wall(arena)
	task.wait()
	dronePads(arena)
	duelDome(arena)
	returnPortal(arena)
	cover(arena)
	task.wait()
	return arena
end

return Arena
