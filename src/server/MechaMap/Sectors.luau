--!strict
-- Sectors (Трек Б): 🏭 Заводской Сектор (запад), 🌋 Плазменный Полигон (восток), ❄ Крио-Башни (север).
-- Укрытия, двухуровневые мостики, джамп-пады, плазменные каналы, энерго-бочки, снайперские башни,
-- ледяные ускорители и неоновые зиплайны между флангами.

local Kit = require(script.Parent.Kit)
local Props = require(script.Parent.Props)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MapConfig = require(Shared:WaitForChild("TrackB"):WaitForChild("MapConfig"))

local P = MapConfig.Palette
local V = Vector3.new
local CF = CFrame.new

local Sectors = {}

-- мостик-катвок: плита со стадами, перила, неоновая кромка, опоры
local function catwalk(parent: Instance, a: Vector3, b: Vector3, width: number, glow: Color3)
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b)
	Kit.studs(parent, cf, V(width, 1.2, len), P.IndustrialBlueLight)
	Kit.part(parent, cf * CF(0, -1.1, 0), V(width - 2, 1, len), P.Graphite)
	for _, sx in { -1, 1 } do
		Kit.part(parent, cf * CF(sx * (width / 2 - 0.3), 2.2, 0), V(0.4, 0.4, len), P.Titanium)
		Kit.neon(parent, cf * CF(sx * (width / 2 + 0.05), 0, 0), V(0.12, 0.4, len), glow)
		for d = -len / 2 + 2, len / 2 - 1, 6 do
			Kit.part(parent, cf * CF(sx * (width / 2 - 0.3), 1.2, d), V(0.4, 2, 0.4), P.TitaniumDim, nil, { CanCollide = false })
		end
	end
	-- опоры до пола
	for d = -len / 2 + 3, len / 2 - 2, 16 do
		local top = (cf * CF(0, -1.6, d)).Position
		Kit.part(parent, CF(top.X, top.Y / 2, top.Z), V(2, top.Y, 2), P.IndustrialBlue)
	end
end

-- платформа-площадка (верх = y)
local function deck(parent: Instance, center: Vector3, size: Vector2, y: number, glow: Color3)
	Kit.studs(parent, CF(center.X, y - 0.6, center.Z), V(size.X, 1.2, size.Y), P.IndustrialBlueLight)
	Kit.part(parent, CF(center.X, y - 1.7, center.Z), V(size.X - 2, 1, size.Y - 2), P.Graphite)
	for _, c in { V(1, 0, 1), V(-1, 0, 1), V(1, 0, -1), V(-1, 0, -1) } do
		local px = center.X + c.X * (size.X / 2 - 1.5)
		local pz = center.Z + c.Z * (size.Y / 2 - 1.5)
		Kit.part(parent, CF(px, (y - 2.2) / 2, pz), V(2.4, y - 2.2, 2.4), P.IndustrialBlue)
	end
	Kit.neon(parent, CF(center.X, y - 0.6, center.Z + size.Y / 2 + 0.06), V(size.X, 0.4, 0.12), glow)
	Kit.neon(parent, CF(center.X, y - 0.6, center.Z - size.Y / 2 - 0.06), V(size.X, 0.4, 0.12), glow)
	Kit.neon(parent, CF(center.X + size.X / 2 + 0.06, y - 0.6, center.Z), V(0.12, 0.4, size.Y), glow)
	Kit.neon(parent, CF(center.X - size.X / 2 - 0.06, y - 0.6, center.Z), V(0.12, 0.4, size.Y), glow)
end

-- зиплайн: трос между двумя опорами, на концах подсказка "Зиплайн" (катание — клиент)
local function zipline(parent: Instance, a: Vector3, b: Vector3, color: Color3, name: string)
	local m = Kit.model("Zipline_" .. name, parent)
	local cable = Kit.rod(m, a, b, 0.45, color, Enum.Material.Neon, { CanCollide = false, CastShadow = false, Name = "Cable" })
	Kit.tag(cable, "Zipline", { A = a, B = b })
	for i, p in { a, b } do
		Kit.part(m, CF(p + V(0, 1.2, 0)), V(1.6, 3.4, 1.6), P.Titanium)
		Kit.ball(m, p + V(0, 3.1, 0), 1.6, color, Enum.Material.Neon)
		local hook = Kit.part(m, CF(p - V(0, 1.2, 0)), V(2.2, 0.6, 2.2), P.Orange, nil, { CanCollide = false, Name = "ZipHandle" })
		local pp = Instance.new("ProximityPrompt")
		pp.ActionText = "Прокатиться"
		pp.ObjectText = "⚡ Зиплайн"
		pp.HoldDuration = 0
		pp.MaxActivationDistance = 12
		pp.RequiresLineOfSight = false
		pp:SetAttribute("Zipline", true)
		pp:SetAttribute("FromEnd", i)
		pp.Parent = hook
	end
	return cable
end

-- ===== 🏭 ЗАВОД =====
local function factory(map: Instance)
	local z = MapConfig.Zones.Factory
	local c = z.center
	local m = Kit.model("FactorySector")
	-- плиты пола сектора
	for ix = -1, 1 do
		for iz = -1, 1 do
			Kit.part(m, CF(c + V(ix * 34, 0.08, iz * 34)), V(32.6, 0.16, 32.6), if (ix + iz) % 2 == 0 then P.IndustrialBlue else P.Graphite, nil, { CastShadow = false })
		end
	end
	-- коридоры из контейнеров (проходы ≥ 14)
	local colors = { P.Orange, P.IndustrialBlueLight, P.Titanium, Color3.fromRGB(60, 150, 255) }
	local stacks = {
		{ V(-30, 0, -30), 0, 2 },
		{ V(-30, 0, 4), 0, 1 },
		{ V(-48, 0, 28), math.pi / 2, 2 },
		{ V(6, 0, -40), math.pi / 2, 1 },
		{ V(4, 0, 32), 0, 2 },
		{ V(38, 0, -8), 0, 1 },
	}
	for i, s in stacks do
		local base = CF(c + s[1]) * CFrame.Angles(0, s[2], 0)
		for lvl = 0, s[3] - 1 do
			Props.container(m, base * CF(0, lvl * 9.3, 0) * CFrame.Angles(0, lvl * 0.06, 0), colors[(i + lvl) % #colors + 1], if lvl == 0 then "MC-" .. (100 + i * 7) else nil)
		end
	end
	-- двухуровневые мостики: нижний (Y=12) и верхний (Y=24)
	deck(m, c + V(-30, 0, -30), Vector2.new(16, 26), 19, P.Orange) -- крыша стопки (2 контейнера = 18.6)
	catwalk(m, c + V(-22, 12, -30), c + V(20, 12, -30), 14, P.Orange)
	deck(m, c + V(28, 0, -30), Vector2.new(18, 18), 12, P.Orange)
	catwalk(m, c + V(28, 24, -21), c + V(28, 24, 18), 14, P.Cyan)
	deck(m, c + V(28, 0, 26), Vector2.new(18, 18), 24, P.Cyan)
	-- джамп-пады на верхние площадки
	Props.jumpPad(m, c + V(10, 0, -12), P.Acid, 84, nil)
	Props.jumpPad(m, c + V(44, 0, 8), P.Acid, 108, nil)
	Props.jumpPad(m, c + V(-14, 0, -46), P.Acid, 98, nil)
	-- портальный кран
	local crane = Kit.model("GantryCrane", m)
	for _, sx in { -1, 1 } do
		Kit.part(crane, CF(c + V(sx * 26, 17, 48)), V(2.4, 34, 2.4), P.Gold)
		Kit.part(crane, CF(c + V(sx * 26, 1, 48)), V(6, 2, 6), P.GraphiteDark)
	end
	Kit.part(crane, CF(c + V(0, 34.5, 48)), V(56, 3, 3), P.Gold)
	Kit.hazardStripes(crane, CF(c + V(0, 36.1, 48)), 54, 3.2, 18, P.Gold, P.GraphiteDark)
	Kit.part(crane, CF(c + V(-8, 31, 48)), V(5, 4, 5), P.GraphiteDark)
	Kit.rod(crane, c + V(-8, 29, 48), c + V(-8, 18, 48), 0.3, P.TitaniumDim)
	Kit.part(crane, CF(c + V(-8, 15, 48)), V(6, 6, 6), P.Orange)
	-- турбины-вентиляторы (крутятся)
	for _, p in { c + V(-48, 0, -48), c + V(48, 0, 44) } do
		Kit.cyl(m, p + V(0, 3, 0), 12, 6, P.Graphite)
		Kit.cyl(m, p + V(0, 6.2, 0), 13, 0.4, P.Orange, Enum.Material.Neon)
		for b = 0, 3 do
			local blade = Kit.part(m, CF(p + V(0, 7, 0)) * CFrame.Angles(0, b * math.pi / 4, math.rad(15)), V(10, 0.3, 1.6), P.TitaniumDim, nil, { CanCollide = false })
			Kit.tag(blade, "Spinner", { Axis = "Y", Speed = 2.4, Center = CF(p + V(0, 7, 0)) })
		end
	end
	-- ящики-укрытия
	Props.crate(m, CF(c + V(-6, 0, 14)), 5, P.IndustrialBlueLight, P.Orange)
	Props.crate(m, CF(c + V(-1, 0, 16)) * CFrame.Angles(0, 0.5, 0), 4, P.Graphite, P.Cyan)
	Props.crate(m, CF(c + V(50, 0, -38)), 5, P.Orange, P.Graphite)
	-- голо-вывеска сектора
	local anchor = Kit.part(m, CF(c + V(0, 44, 0)), V(0.2, 0.2, 0.2), z.accent, nil, { Transparency = 1, CanCollide = false, CanQuery = false })
	Kit.holo(anchor, z.name, z.accent, Vector2.new(56, 8), 0, 520)
	m.Parent = map
	task.wait()
end

-- ===== 🌋 ПЛАЗМА =====
local function plasma(map: Instance)
	local z = MapConfig.Zones.Plasma
	local c = z.center
	local m = Kit.model("PlasmaSector")
	for ix = -1, 1 do
		for iz = -1, 1 do
			Kit.part(m, CF(c + V(ix * 34, 0.08, iz * 34)), V(32.6, 0.16, 32.6), if (ix + iz) % 2 == 0 then Color3.fromRGB(40, 30, 62) else P.Graphite, nil, { CastShadow = false })
		end
	end
	-- светящиеся каналы энергии (ускоряют бег: клиент проверяет, стоит ли игрок на канале)
	local channels = {
		{ V(0, 0, -30), V(96, 0, 7), P.Plasma },
		{ V(0, 0, 0), V(7, 0, 96), P.Orange },
		{ V(0, 0, 30), V(96, 0, 7), P.Plasma },
	}
	for _, ch in channels do
		local pos = c + ch[1]
		Kit.part(m, CF(pos + V(0, 0.1, 0)), ch[2] + V(2, 0.2, 2), P.GraphiteDark, nil, { CastShadow = false })
		local glow = Kit.part(m, CF(pos + V(0, 0.22, 0)), V(ch[2].X, 0.1, ch[2].Z), ch[3], Enum.Material.Neon, { CastShadow = false, Name = "PlasmaChannel" })
		Kit.tag(glow, "PlasmaChannel")
		Kit.tag(glow, "Pulse", { Speed = 1.8, Min = 0, Max = 0.35 })
	end
	-- энерго-пилоны с дугами
	for _, off in { V(-36, 0, -46), V(36, 0, -46), V(-36, 0, 46), V(36, 0, 46) } do
		local p = c + off
		Kit.cyl(m, p + V(0, 1, 0), 8, 2, P.GraphiteDark)
		Kit.cyl(m, p + V(0, 9, 0), 3, 16, P.IndustrialBlue)
		for _, y in { 5, 9, 13 } do
			Kit.cyl(m, p + V(0, y, 0), 4.4, 0.8, P.Plasma, Enum.Material.Neon)
		end
		local orb = Kit.ball(m, p + V(0, 18.6, 0), 4, P.Plasma, Enum.Material.Neon)
		Kit.light(orb, P.Plasma, 30, 3)
		Kit.tag(orb, "Pulse", { Speed = 3, Min = 0, Max = 0.4 })
	end
	-- бронированные баррикады-укрытия
	for _, s in { { V(-14, 0, -14), 0 }, { V(16, 0, 12), math.pi / 2 }, { V(-40, 0, 14), math.pi / 4 }, { V(44, 0, -14), -math.pi / 4 } } do
		Kit.armor(m, CF(c + s[1] + V(0, 3, 0)) * CFrame.Angles(0, s[2], 0), V(14, 6, 3), P.IndustrialBlue, P.TitaniumDim, P.Plasma)
	end
	-- снайперская вышка восточного фланга (сюда приходит зиплайн с Крио)
	deck(m, c + V(-12, 0, -52), Vector2.new(16, 16), 22, P.Plasma)
	local truss = Instance.new("TrussPart")
	truss.Anchored = true
	truss.Size = V(2, 24, 2)
	truss.CFrame = CF(c + V(-12, 12, -43))
	truss.Color = P.Titanium
	truss.Parent = m
	-- кластеры взрывных бочек
	for _, off in { V(-24, 0, 0), V(-21, 0, 3), V(-26, 0, 4), V(26, 0, -22), V(30, 0, -20), V(8, 0, 44), V(12, 0, 46) } do
		Props.barrel(m, c + off)
	end
	local anchor = Kit.part(m, CF(c + V(0, 44, 0)), V(0.2, 0.2, 0.2), z.accent, nil, { Transparency = 1, CanCollide = false, CanQuery = false })
	Kit.holo(anchor, z.name, z.accent, Vector2.new(56, 8), 0, 520)
	m.Parent = map
	task.wait()
end

-- ===== ❄ КРИО =====
local function cryo(map: Instance)
	local z = MapConfig.Zones.Cryo
	local c = z.center
	local m = Kit.model("CryoSector")
	local ice = Color3.fromRGB(190, 235, 255)
	for ix = -1, 1 do
		for iz = -1, 0 do
			Kit.part(m, CF(c + V(ix * 34, 0.08, iz * 34 + 10)), V(32.6, 0.16, 32.6), if (ix + iz) % 2 == 0 then P.TitaniumDim else Color3.fromRGB(150, 200, 230), nil, { CastShadow = false })
		end
	end
	-- 3 снайперские башни разной высоты
	local towers = { { V(-40, 0, -8), 30 }, { V(0, 0, -30), 40 }, { V(40, 0, -8), 34 } }
	local tops: { Vector3 } = {}
	for _, t in towers do
		local p = c + t[1]
		local h = t[2]
		Kit.part(m, CF(p + V(0, h / 2, 0)), V(8, h, 8), P.Titanium)
		for y = 6, h - 4, 8 do
			Kit.neon(m, CF(p + V(0, y, -4.06)), V(6, 0.4, 0.1), P.Cyan)
			Kit.neon(m, CF(p + V(0, y, 4.06)), V(6, 0.4, 0.1), P.Cyan)
		end
		deck(m, p, Vector2.new(18, 18), h + 1.2, P.Cyan)
		-- лестница-ферма
		local truss = Instance.new("TrussPart")
		truss.Anchored = true
		truss.Size = V(2, h + 2, 2)
		truss.CFrame = CF(p + V(0, (h + 2) / 2, 10))
		truss.Color = P.IndustrialBlueLight
		truss.Parent = m
		-- бойницы-укрытия наверху
		Kit.armor(m, CF(p + V(0, h + 2.5, -7.4)), V(10, 2.6, 1.6), P.IndustrialBlue, P.Titanium, P.Cyan)
		table.insert(tops, p + V(0, h + 1.2, 0))
	end
	-- ледяные ускорители (толкают вперёд по стрелке)
	for _, s in { { V(-20, 0, 30), V(0, 0, 1) }, { V(20, 0, 30), V(0, 0, 1) }, { V(0, 0, 12), V(0, 0, 1) } } do
		local pos = c + s[1]
		local dir = s[2]
		local cf = CFrame.lookAt(pos + V(0, 0.25, 0), pos + V(0, 0.25, 0) + dir)
		Kit.part(m, cf, V(10, 0.3, 22), ice, nil, { CastShadow = false })
		local glow = Kit.part(m, cf * CF(0, 0.12, 0), V(8, 0.1, 20), Color3.fromRGB(130, 240, 255), Enum.Material.Neon, { CastShadow = false, Name = "IceBoost" })
		Kit.tag(glow, "IceBoost", { Direction = dir })
		for i = 0, 3 do
			Kit.neon(m, cf * CF(-1.4, 0.2, 7 - i * 5) * CFrame.Angles(0, math.rad(35), 0), V(0.6, 0.05, 4), Color3.new(1, 1, 1))
			Kit.neon(m, cf * CF(1.4, 0.2, 7 - i * 5) * CFrame.Angles(0, math.rad(-35), 0), V(0.6, 0.05, 4), Color3.new(1, 1, 1))
		end
	end
	-- ледяные кристаллы (декор и укрытия)
	for _, off in { V(-24, 0, -24), V(26, 0, -26), V(-52, 0, 10), V(54, 0, 12), V(-8, 0, 30), V(10, 0, -46) } do
		local p = c + off
		for k = 0, 2 do
			local hgt = 7 + k * 3
			Kit.part(m, CF(p + V(k * 1.5 - 1.5, hgt / 2, (k % 2) * 1.5)) * CFrame.Angles(math.rad(8 * (k - 1)), k, math.rad(6 * (1 - k))), V(2.4, hgt, 2.4), ice, Enum.Material.Glass, { Transparency = 0.25 })
		end
	end
	local anchor = Kit.part(m, CF(c + V(0, 58, -10)), V(0.2, 0.2, 0.2), z.accent, nil, { Transparency = 1, CanCollide = false, CanQuery = false })
	Kit.holo(anchor, z.name, z.accent, Vector2.new(56, 8), 0, 520)
	m.Parent = map
	task.wait()
	return tops
end

function Sectors.build(map: Instance)
	factory(map)
	plasma(map)
	local tops = cryo(map)
	-- неоновые зиплайны между флангами: Крио ↔ Завод, Крио ↔ Плазма
	local zips = Kit.model("Ziplines", map)
	local f = MapConfig.Zones.Factory.center
	local p = MapConfig.Zones.Plasma.center
	zipline(zips, tops[1] + V(0, 5, 0), f + V(28, 29, 26), P.Cyan, "CryoFactory")
	zipline(zips, tops[3] + V(0, 5, 0), p + V(-12, 27, -52), P.Plasma, "CryoPlasma")
	task.wait()
end

return Sectors
