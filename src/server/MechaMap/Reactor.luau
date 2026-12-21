--!strict
-- Reactor (Трек Б): ⚡ Центральный Реактор — главный ориентир карты (энерго-колонна в небо)
-- и кольцо захвата «Царь Горы». Зона помечена тегом "CaptureZone" для боевой/событийной логики.

local Kit = require(script.Parent.Kit)
local Arena = require(script.Parent.Arena)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MapConfig = require(Shared:WaitForChild("TrackB"):WaitForChild("MapConfig"))

local P = MapConfig.Palette
local V = Vector3.new
local CF = CFrame.new

local Reactor = {}

function Reactor.build(map: Instance)
	local zone = MapConfig.Zones.Reactor
	local c = zone.center
	local m = Kit.model("CentralReactor")

	-- ступенчатое основание (ступени по 1 стаду — заходим без прыжка)
	Kit.cyl(m, c + V(0, 0.5, 0), 50, 1, P.IndustrialBlue)
	Kit.cyl(m, c + V(0, 1.02, 0), 49, 0.05, P.IndustrialBlueLight)
	Kit.cyl(m, c + V(0, 1.5, 0), 38, 1, P.Graphite)
	Kit.cyl(m, c + V(0, 2.5, 0), 26, 1, P.IndustrialBlue)
	Arena.floorRing(m, c + V(0, 1.06, 0), 23.5, 0.8, P.Cyan, true, 40, 5)
	Arena.floorRing(m, c + V(0, 2.06, 0), 17.5, 0.6, P.Orange, true, 32, 4)

	-- корпус ядра: 6 титановых рёбер + кольца-обручи
	local h = 46
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		local p = c + V(math.cos(a) * 8, 0, math.sin(a) * 8)
		Kit.part(m, CFrame.lookAt(p + V(0, 3 + h / 2, 0), c + V(0, 3 + h / 2, 0)), V(2.2, h, 3), P.Titanium)
		Kit.part(m, CFrame.lookAt(p + V(0, 5, 0), c + V(0, 5, 0)) * CF(0, 0, 1), V(3.6, 4, 5.4), P.IndustrialBlue)
		Kit.neon(m, CFrame.lookAt(p + V(0, 3 + h / 2, 0), c + V(0, 3 + h / 2, 0)) * CF(0, 0, 1.55), V(0.5, h - 6, 0.12), P.Cyan)
		-- силовые кабели к кольцу захвата
		local cableEnd = c + V(math.cos(a) * zone.radius, 0.2, math.sin(a) * zone.radius)
		Kit.neon(m, CFrame.lookAt((p + cableEnd) / 2 + V(0, 0.15, 0), cableEnd + V(0, 0.15, 0)), V(1, 0.2, (cableEnd - p).Magnitude), P.Cyan, { Transparency = 0.25 })
	end
	for _, y in { 12, 26, 40 } do
		for i = 0, 17 do
			local a = (i + 0.5) / 18 * math.pi * 2
			local seg = 2 * math.pi * 9.2 / 18 + 0.15
			local p = c + V(math.cos(a) * 9.2, y, math.sin(a) * 9.2)
			Kit.part(m, CFrame.lookAt(p, c + V(0, y, 0)), V(seg, 1.4, 1.2), P.Graphite)
		end
	end
	-- светящийся столп энергии — виден со всей карты
	local core = Kit.cyl(m, c + V(0, 3 + 260 / 2, 0), 9, 260, P.Cyan, Enum.Material.Neon, { CastShadow = false, Name = "ReactorCore" })
	core.Transparency = 0.12
	Kit.tag(core, "Pulse", { Speed = 1.1, Min = 0.05, Max = 0.3 })
	local glow = Kit.cyl(m, c + V(0, 3 + 260 / 2, 0), 15, 260, P.Cyan, Enum.Material.Neon, { CastShadow = false, CanCollide = false, CanQuery = false })
	glow.Transparency = 0.82
	Kit.light(core, P.Cyan, 60, 4)
	local top = Kit.ball(m, c + V(0, 265, 0), 22, P.Cyan, Enum.Material.Neon, { CanCollide = false, Transparency = 0.2 })
	Kit.light(top, P.Cyan, 60, 5)

	-- орбитальные энерго-кольца (крутятся на клиенте)
	for idx, y in { 20, 34, 52 } do
		local r = 14 + idx * 2
		for i = 0, 15 do
			if i % 4 ~= 3 then
				local a = (i + 0.5) / 16 * math.pi * 2
				local seg = 2 * math.pi * r / 16 * 0.9
				local p = c + V(math.cos(a) * r, y, math.sin(a) * r)
				local piece = Kit.part(m, CFrame.lookAt(p, c + V(0, y, 0)) * CFrame.Angles(math.rad(12 * idx), 0, 0), V(seg, 0.7, 1.4), if idx == 2 then P.Orange else P.Cyan, Enum.Material.Neon, {
					CanCollide = false,
					CastShadow = false,
				})
				Kit.tag(piece, "Spinner", { Axis = "Y", Speed = if idx % 2 == 0 then -0.5 else 0.4, Center = CF(c) })
			end
		end
	end

	-- кольцо захвата «Царь Горы»
	local ring = Kit.model("CaptureRing", m)
	Arena.floorRing(ring, c + V(0, 0.08, 0), zone.radius, 2.4, P.Cyan, true, 72, 6)
	Arena.floorRing(ring, c + V(0, 0.08, 0), zone.radius - 3, 0.4, P.Cyan, true, 72)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local p = c + V(math.cos(a) * (zone.radius + 3), 0, math.sin(a) * (zone.radius + 3))
		local post = Kit.part(ring, CFrame.lookAt(p + V(0, 2, 0), c + V(0, 2, 0)), V(2.4, 4, 1.4), P.Graphite)
		local lamp = Kit.part(ring, CFrame.lookAt(p + V(0, 4.4, 0), c + V(0, 4.4, 0)), V(2.6, 0.8, 1.6), P.Cyan, Enum.Material.Neon)
		Kit.tag(lamp, "Pulse", { Speed = 2, Min = 0, Max = 0.5 })
		local _ = post
	end
	local capture = Kit.cyl(ring, c + V(0, 10, 0), zone.radius * 2, 20, P.Cyan, nil, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Name = "CaptureZone",
	})
	Kit.tag(capture, "CaptureZone", { Radius = zone.radius })

	-- точка падения золотых аирдропов и спавна Мега-Босса
	local bossMarker = Kit.part(m, CF(c + V(0, 3, 0)), V(1, 1, 1), P.Gold, nil, { Transparency = 1, CanCollide = false, CanQuery = false, Name = "BossSpawn" })
	Kit.tag(bossMarker, "BossSpawn")

	m.Parent = map
	task.wait()
	return m
end

return Reactor
