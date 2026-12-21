--!strict
-- Hub (Трек Б): Кибер-Хаб «АНГАР» — безопасный балкон над ареной (Y = 28).
-- Спавн, подиум Топ-3, Гараж, Капсулы, Кузница, Портал Ребитха, 3 доски рекордов, 4 катапульты.

local Kit = require(script.Parent.Kit)
local Props = require(script.Parent.Props)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MapConfig = require(Shared:WaitForChild("TrackB"):WaitForChild("MapConfig"))

local P = MapConfig.Palette
local V = Vector3.new
local CF = CFrame.new

local Hub = {}

local Y = MapConfig.HubY
local FRONT = MapConfig.HubFrontZ
local BACK = MapConfig.HubBackZ
local HW = MapConfig.HubHalfWidth
local DEPTH = BACK - FRONT
local MIDZ = (FRONT + BACK) / 2

local function prompt(parent: BasePart, action: string, object: string, window: string, extra: { [string]: any }?)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.HoldDuration = 0
	pp.MaxActivationDistance = 14
	pp.RequiresLineOfSight = false
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp:SetAttribute("OpenWindow", window)
	if extra then
		for k, v in extra do
			pp:SetAttribute(k, v)
		end
	end
	pp.Parent = parent
	return pp
end

-- ===== Пол, балкон, стены, крыша-ферма =====
local function shell(hub: Model)
	-- основная плита балкона (студы) + цветные дорожки к станциям
	Kit.studs(hub, CF(0, Y - 1.5, MIDZ), V(HW * 2, 3, DEPTH), P.IndustrialBlue)
	Kit.part(hub, CF(0, Y - 4.5, MIDZ), V(HW * 2 - 4, 3, DEPTH - 4), P.GraphiteDark)
	-- титановые плиты-острова под станциями
	Kit.studs(hub, CF(0, Y + 0.1, 206), V(34, 0.2, 30), P.TitaniumDim)
	Kit.studs(hub, CF(-58, Y + 0.1, 196), V(36, 0.2, 40), P.Graphite)
	Kit.studs(hub, CF(58, Y + 0.1, 194), V(30, 0.2, 54), P.Graphite)
	Kit.studs(hub, CF(-52, Y + 0.1, 224), V(70, 0.2, 14), P.Graphite)
	Kit.studs(hub, CF(46, Y + 0.1, 226), V(60, 0.2, 10), P.Graphite)
	-- светящиеся дорожки от спавна к катапультам
	for _, c in MapConfig.Catapults do
		local a = V(c.pad.X * 0.35, Y + 0.25, 192)
		local b = V(c.pad.X, Y + 0.25, c.pad.Z + 7)
		local len = (b - a).Magnitude
		Kit.neon(hub, CFrame.lookAt((a + b) / 2, b), V(0.6, 0.1, len), c.color, { Transparency = 0.15 })
	end

	-- энерго-ограждение балкона: титановый бордюр + стекло + неон
	Kit.part(hub, CF(0, Y + 0.9, FRONT + 0.8), V(HW * 2, 1.8, 1.6), P.Titanium)
	Kit.part(hub, CF(0, Y + 3.8, FRONT + 0.6), V(HW * 2 - 2, 4.2, 0.4), P.Glass, Enum.Material.Glass, { Transparency = 0.72, CastShadow = false })
	Kit.neon(hub, CF(0, Y + 6.0, FRONT + 0.6), V(HW * 2 - 2, 0.3, 0.6), P.Cyan)
	for x = -HW + 2, HW - 2, 14 do
		Kit.part(hub, CF(x, Y + 3.4, FRONT + 0.6), V(1, 6.8, 1.2), P.TitaniumDim)
	end
	-- консоли балкона: скос под плитой (силуэт «нависающего» ангара)
	Kit.part(hub, CF(0, Y - 7.5, FRONT + 2), V(HW * 2, 3, 4), P.IndustrialBlue)
	Kit.neon(hub, CF(0, Y - 3.1, FRONT - 0.05), V(HW * 2, 0.4, 0.2), P.Cyan)

	-- опоры в арене + корпус ангара за стеной арены
	for _, x in { -84, -42, 42, 84 } do
		Kit.part(hub, CF(x, (Y - 6) / 2, FRONT + 8), V(6, Y - 6, 6), P.IndustrialBlue)
		Kit.part(hub, CF(x, (Y - 6) / 2, FRONT + 8 - 3.05), V(2, Y - 8, 0.2), P.Cyan, Enum.Material.Neon, { CanCollide = false })
		Kit.part(hub, CF(x, 1.5, FRONT + 8), V(9, 3, 9), P.GraphiteDark)
	end
	Kit.part(hub, CF(0, (Y - 6) / 2, 212), V(HW * 2, Y - 6, 44), P.Graphite)
	-- фасад ангара со стороны арены: ворота-панели с неоном
	for i = -3, 3 do
		local x = i * 24
		Kit.part(hub, CF(x, 11, 189.6), V(20, 18, 0.6), P.IndustrialBlueLight)
		Kit.neon(hub, CF(x, 11, 189.2), V(0.4, 16, 0.2), P.Orange)
		Kit.part(hub, CF(x - 5, 11, 189.25), V(8, 0.5, 0.3), P.TitaniumDim, nil, { CanCollide = false })
		Kit.part(hub, CF(x + 5, 11, 189.25), V(8, 0.5, 0.3), P.TitaniumDim, nil, { CanCollide = false })
	end

	-- боковые стены Хаба (с проёмами-окнами на арену и голо-вывесками)
	for _, sx in { -1, 1 } do
		local x = sx * (HW + 1)
		Kit.part(hub, CF(x, Y + 10, MIDZ + 6), V(2, 20, DEPTH - 12), P.IndustrialBlue)
		Kit.part(hub, CF(x - sx * 1.05, Y + 10, MIDZ + 6), V(0.1, 16, DEPTH - 18), P.Graphite, nil, { CanCollide = false })
		for z = FRONT + 16, BACK - 6, 12 do
			Kit.neon(hub, CF(x - sx * 1.12, Y + 10, z), V(0.12, 14, 0.5), if sx < 0 then P.Orange else P.Plasma)
		end
		Kit.part(hub, CF(x, Y + 20.5, MIDZ + 6), V(3, 1, DEPTH - 10), P.Titanium)
		-- скошенный нос стены у балкона
		Kit.wedge(hub, CF(x, Y + 10, FRONT + 6), V(2, 20, 12), P.IndustrialBlue)
	end
	-- задняя стена с огромной вывеской
	Kit.part(hub, CF(0, Y + 14, BACK + 1), V(HW * 2 + 4, 28, 2), P.IndustrialBlue)
	Kit.part(hub, CF(0, Y + 0.6, BACK - 0.2), V(HW * 2, 1.2, 0.6), P.TitaniumDim)
	local signBack = Kit.part(hub, CF(0, Y + 22, BACK - 0.2), V(78, 9, 0.4), P.GraphiteDark)
	Kit.screen(signBack, "MECHA CLASH", P.Cyan, nil, Enum.NormalId.Front, Enum.Font.GothamBlack)
	Kit.neon(hub, CF(0, Y + 17.2, BACK - 0.3), V(80, 0.4, 0.2), P.Orange)
	Kit.neon(hub, CF(0, Y + 26.8, BACK - 0.3), V(80, 0.4, 0.2), P.Orange)

	-- крыша-ферма над задней половиной (силуэт ангара, не закрывает вид на арену)
	for _, z in { 198, 214, 230 } do
		Kit.part(hub, CF(0, Y + 24, z), V(HW * 2 + 2, 1.6, 2), P.Graphite)
		Kit.neon(hub, CF(0, Y + 23.1, z), V(HW * 2, 0.25, 0.4), P.Cyan)
	end
	for _, x in { -HW, -46, 0, 46, HW } do
		Kit.part(hub, CF(x, Y + 24.9, 214), V(1.6, 1.6, 34), P.Graphite)
		local lamp = Kit.part(hub, CF(x, Y + 23.6, 206), V(3, 0.6, 3), P.Titanium, Enum.Material.Neon)
		Kit.spot(lamp, Enum.NormalId.Bottom, Color3.fromRGB(235, 245, 255), 40, 70, 2.2)
	end
end

-- ===== Спавн =====
local function spawnPad(hub: Model)
	local pos = MapConfig.HubSpawn
	Kit.cyl(hub, pos + V(0, 0.4, 0), 18, 0.8, P.GraphiteDark)
	Kit.cyl(hub, pos + V(0, 0.85, 0), 16.5, 0.1, P.Cyan, Enum.Material.Neon)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Anchored = true
	spawn.Shape = Enum.PartType.Cylinder
	spawn.Size = V(1, 14, 14)
	spawn.CFrame = CF(pos + V(0, 0.9, 0)) * CFrame.Angles(0, 0, math.rad(90))
	spawn.Color = P.Titanium
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = hub
	for _, d in spawn:GetChildren() do
		d:Destroy()
	end
	-- шевроны «вперёд к арене»
	for i = 0, 2 do
		local z = pos.Z - 12 - i * 3.2
		Kit.neon(hub, CF(pos.X - 1.3, Y + 0.25, z) * CFrame.Angles(0, math.rad(40), 0), V(0.6, 0.1, 3.4), P.Cyan, { Transparency = 0.1 * i })
		Kit.neon(hub, CF(pos.X + 1.3, Y + 0.25, z) * CFrame.Angles(0, math.rad(-40), 0), V(0.6, 0.1, 3.4), P.Cyan, { Transparency = 0.1 * i })
	end
end

-- ===== Подиум Топ-3 =====
local function podium(hub: Model)
	local f = Kit.model("Podium", hub)
	local z = 224
	local specs = {
		{ rank = 2, x = -10, h = 4, color = Color3.fromRGB(205, 215, 235), glow = P.Cyan },
		{ rank = 1, x = 0, h = 6, color = P.Gold, glow = P.Gold },
		{ rank = 3, x = 10, h = 2.6, color = Color3.fromRGB(230, 150, 90), glow = P.Orange },
	}
	for _, s in specs do
		local ped = Kit.part(f, CF(s.x, Y + s.h / 2, z), V(9, s.h, 8), P.Graphite)
		Kit.part(f, CF(s.x, Y + s.h + 0.2, z), V(8.4, 0.4, 7.4), s.color)
		Kit.neon(f, CF(s.x, Y + s.h - 0.4, z - 4.05), V(8.6, 0.25, 0.1), s.glow)
		local label = Kit.part(f, CF(s.x, Y + s.h * 0.45, z - 4.06), V(7.6, math.max(1.8, s.h * 0.55), 0.1), P.GraphiteDark, nil, { CanCollide = false })
		label.Name = "Rank" .. s.rank .. "Label"
		Kit.screen(label, "#" .. s.rank .. "  —", s.color, nil, Enum.NormalId.Front)
		local statue = Props.mechStatue(f, CF(s.x, Y + s.h + 0.4, z), 0.62 + (if s.rank == 1 then 0.12 else 0), P.Titanium, s.color, s.glow)
		statue.Name = "Rank" .. s.rank .. "Statue"
		if s.rank == 1 then
			-- корона лидера
			local cy = Y + s.h + 0.4 + 11.6 * 0.74
			Kit.cyl(f, V(s.x, cy, z), 2.2, 0.5, P.Gold, Enum.Material.Neon)
			for i = 0, 4 do
				local a = i / 5 * math.pi * 2
				Kit.part(f, CF(s.x + math.cos(a) * 0.95, cy + 0.6, z + math.sin(a) * 0.95), V(0.35, 0.9, 0.35), P.Gold, Enum.Material.Neon, { CanCollide = false })
			end
		end
	end
	local title = Kit.part(f, CF(0, Y + 16.5, z + 3), V(26, 3, 0.3), P.GraphiteDark, nil, { CanCollide = false })
	Kit.screen(title, "ТОП-3 СЕРВЕРА", P.Gold)
	Kit.tag(f, "TopPodium")
end

-- ===== Гараж сборки Меха =====
local function garage(hub: Model)
	local f = Kit.model("Garage", hub)
	local c = V(-58, Y, 194)
	Kit.cyl(f, c + V(0, 0.6, 0), 26, 1.2, P.GraphiteDark)
	Kit.cyl(f, c + V(0, 1.25, 0), 24, 0.1, P.Cyan, Enum.Material.Neon, { Transparency = 0.35 })
	Kit.cyl(f, c + V(0, 1.4, 0), 21, 0.3, P.IndustrialBlue)
	-- вращающееся голо-кольцо и голограмма меха
	local ringParts = {}
	for i = 0, 23 do
		local a = i / 24 * math.pi * 2
		if i % 3 ~= 0 then
			table.insert(ringParts, Kit.neon(f, CF(c + V(math.cos(a) * 11.6, 6, math.sin(a) * 11.6)) * CFrame.Angles(0, -a, 0), V(0.3, 0.3, 2.6), P.Cyan))
		end
	end
	for _, p in ringParts do
		Kit.tag(p, "Spinner", { Axis = "Y", Speed = 0.6, Center = CF(c) })
	end
	local holo = Props.mechStatue(f, CF(c + V(0, 1.6, 0)), 1.15, P.Cyan, P.Cyan, Color3.new(1, 1, 1), true)
	for _, d in holo:GetDescendants() do
		if d:IsA("BasePart") then
			Kit.tag(d, "Spinner", { Axis = "Y", Speed = 0.35, Center = CF(c) })
		end
	end
	-- верстак механика + манипулятор
	local bench = Kit.part(f, CF(c + V(14, 2, 10)), V(8, 4, 4), P.IndustrialBlueLight)
	Kit.part(f, CF(c + V(14, 4.15, 10)), V(8.4, 0.3, 4.4), P.Titanium)
	Kit.neon(f, CF(c + V(14, 2.5, 7.95)), V(7, 0.3, 0.1), P.Orange)
	Kit.rod(f, c + V(18, 4.3, 12), c + V(18, 12, 12), 0.9, P.Orange)
	Kit.rod(f, c + V(18, 12, 12), c + V(12, 14, 6), 0.8, P.Orange)
	Kit.ball(f, c + V(18, 12, 12), 1.4, P.Graphite)
	Kit.part(f, CF(c + V(11.4, 13.3, 5.4)), V(1.4, 1.4, 1.4), P.Graphite)
	-- NPC-механик (блочный робот в фартуке)
	local npc = Props.mechStatue(f, CF(c + V(9, 1.4, 14)) * CFrame.Angles(0, math.rad(200), 0), 0.42, P.Orange, P.Graphite, P.Acid)
	npc.Name = "MechanicNPC"
	Kit.tag(npc, "Bob", { Amp = 0.15, Speed = 1.4 })
	local sign = Kit.part(f, CF(c + V(0, 17, 0)), V(16, 3.2, 0.3), P.GraphiteDark, nil, { CanCollide = false })
	sign.CFrame = CFrame.lookAt(sign.Position, V(0, sign.Position.Y, 206))
	Kit.screen(sign, "ГАРАЖ МЕХА", P.Cyan)
	prompt(bench, "Собрать меха", "🔧 Гараж", "Garage")
end

-- ===== Капсулы (4 тира) =====
local function capsules(hub: Model)
	local f = Kit.model("Capsules", hub)
	local tiers = {
		{ id = "Starter", name = "СТАРТОВАЯ", color = Color3.fromRGB(235, 240, 250) },
		{ id = "Battle", name = "БОЕВАЯ", color = Color3.fromRGB(60, 150, 255) },
		{ id = "Plasma", name = "ПЛАЗМЕННАЯ", color = P.Plasma },
		{ id = "Titan", name = "ТИТАНОВАЯ", color = P.Gold },
	}
	local x = 62
	for i, t in tiers do
		local z = 170 + (i - 1) * 15
		local base = V(x, Y, z)
		Kit.cyl(f, base + V(0, 1, 0), 9, 2, P.Graphite)
		Kit.cyl(f, base + V(0, 2.1, 0), 8, 0.2, t.color, Enum.Material.Neon)
		Kit.cyl(f, base + V(0, 6.6, 0), 7, 9, P.Glass, Enum.Material.Glass, { Transparency = 0.7, CastShadow = false })
		Kit.cyl(f, base + V(0, 11.4, 0), 8, 0.8, P.Graphite)
		Kit.ball(f, base + V(0, 12.2, 0), 4, t.color, Enum.Material.Neon)
		-- деталь-приз внутри (крутится)
		local prize = Kit.part(f, CF(base + V(0, 6.6, 0)) * CFrame.Angles(0.6, 0.4, 0.3), V(2.6, 2.6, 2.6), t.color, Enum.Material.Neon, { CanCollide = false })
		Kit.tag(prize, "Spinner", { Axis = "Y", Speed = 1.2, Center = CF(base + V(0, 6.6, 0)) })
		Kit.light(prize, t.color, 14, 1.6)
		local plate = Kit.part(f, CF(base + V(-4.6, 3.4, 0)) * CFrame.Angles(0, math.pi / 2, 0), V(7, 2.2, 0.2), P.GraphiteDark, nil, { CanCollide = false })
		Kit.screen(plate, t.name, t.color)
		prompt(plate, "Открыть", "📦 Капсула: " .. t.name, "Capsules", { Tier = t.id })
	end
	-- вывеска с открытыми шансами
	local board = Kit.part(f, CF(HW - 0.2, Y + 11, 192) * CFrame.Angles(0, math.pi / 2, 0), V(40, 9, 0.4), P.GraphiteDark, nil, { CanCollide = false })
	board.Name = "OddsBoard"
	Kit.screen(board, "КАПСУЛЫ · ЧЕСТНЫЕ ШАНСЫ", P.Gold)
	Kit.neon(f, CF(HW - 0.3, Y + 15.7, 192), V(0.1, 0.3, 41), P.Gold)
end

-- ===== Кузница слияния + Портал Ребитха =====
local function forgeAndRebirth(hub: Model)
	local f = Kit.model("Forge", hub)
	local c = V(-30, Y, 223)
	Kit.part(f, CF(c + V(0, 3, 2)), V(14, 6, 7), P.Graphite)
	Kit.part(f, CF(c + V(0, 6.3, 2)), V(14.6, 0.6, 7.6), P.Orange)
	local furnace = Kit.part(f, CF(c + V(0, 3, -1.55)), V(6, 3.4, 0.2), P.Orange, Enum.Material.Neon)
	Kit.light(furnace, P.Orange, 22, 3)
	Kit.part(f, CF(c + V(0, 9.5, 3)), V(4, 6.5, 4), P.IndustrialBlue)
	Kit.cyl(f, c + V(0, 14, 3), 3, 3, P.GraphiteDark)
	-- 3 входные ячейки → 1 выход
	for i = -1, 1 do
		Kit.cyl(f, c + V(i * 4.2, 6.9, -0.4), 2.6, 0.6, P.TitaniumDim)
		Kit.part(f, CF(c + V(i * 4.2, 8, -0.4)), V(1.2, 1.2, 1.2), P.Cyan, Enum.Material.Neon, { CanCollide = false })
	end
	local sign = Kit.part(f, CF(c + V(0, 17.5, 0)), V(16, 3, 0.3), P.GraphiteDark, nil, { CanCollide = false })
	Kit.screen(sign, "КУЗНИЦА 3 → 1", P.Orange)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(255, 170, 90), Color3.fromRGB(80, 80, 100))
	smoke.Size = NumberSequence.new(1.5, 4)
	smoke.Transparency = NumberSequence.new(0.5, 1)
	smoke.Lifetime = NumberRange.new(2, 3)
	smoke.Rate = 6
	smoke.Speed = NumberRange.new(3, 5)
	smoke.EmissionDirection = Enum.NormalId.Top
	local chimney = Kit.part(f, CF(c + V(0, 15.6, 3)), V(1, 0.2, 1), P.GraphiteDark, nil, { Transparency = 1, CanCollide = false })
	smoke.Parent = chimney
	prompt(furnace, "Слить детали", "🔥 Кузница", "Forge")

	local portal = Props.ringPortal(hub, CF(-74, Y + 9.5, 226), 7.5, P.GraphiteDark, P.Gold, 22)
	portal.Name = "RebirthPortal"
	Kit.cyl(hub, V(-74, Y + 0.5, 226), 14, 1, P.Graphite)
	Kit.cyl(hub, V(-74, Y + 1.05, 226), 12, 0.1, P.Gold, Enum.Material.Neon)
	local disc = portal.PrimaryPart :: BasePart
	Kit.tag(disc, "Pulse", { Speed = 1.6, Min = 0.35, Max = 0.7 })
	prompt(disc, "Ребитх", "⭐ Портал Ребитха", "Rebirth")
	local sign2 = Kit.part(hub, CF(-74, Y + 20, 226), V(14, 2.6, 0.3), P.GraphiteDark, nil, { CanCollide = false })
	Kit.screen(sign2, "РЕБИТХ +50%", P.Gold)
end

-- ===== 3 физические доски рекордов =====
local function leaderboards(hub: Model)
	local defs = {
		{ id = "Kills", title = "УБИЙСТВА", color = P.Red, x = 26 },
		{ id = "MechPower", title = "МОЩЬ МЕХА", color = P.Cyan, x = 46 },
		{ id = "DuelWins", title = "ПОБЕДЫ 1v1", color = P.Gold, x = 66 },
	}
	for _, d in defs do
		local m = Kit.model("Leaderboard_" .. d.id, hub)
		local z = BACK - 1.2
		Kit.part(m, CF(d.x, Y + 8, z), V(17, 15, 1), P.Graphite)
		Kit.neon(m, CF(d.x, Y + 15.3, z - 0.55), V(17, 0.4, 0.1), d.color)
		local screen = Kit.part(m, CF(d.x, Y + 7.6, z - 0.6), V(15.6, 13, 0.1), P.GraphiteDark, nil, { CanCollide = false })
		screen.Name = "Screen"
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Front
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 24
		sg.LightInfluence = 0
		sg.Brightness = 1.3
		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.Size = UDim2.fromScale(1, 0.16)
		title.BackgroundColor3 = d.color
		title.BackgroundTransparency = 0.15
		title.Font = Enum.Font.GothamBlack
		title.TextScaled = true
		title.TextColor3 = Color3.fromRGB(12, 14, 22)
		title.Text = d.title
		title.Parent = sg
		local list = Instance.new("TextLabel")
		list.Name = "List"
		list.Position = UDim2.fromScale(0.05, 0.19)
		list.Size = UDim2.fromScale(0.9, 0.78)
		list.BackgroundTransparency = 1
		list.Font = Enum.Font.GothamBold
		list.TextSize = 30
		list.TextXAlignment = Enum.TextXAlignment.Left
		list.TextYAlignment = Enum.TextYAlignment.Top
		list.TextColor3 = P.Titanium
		list.RichText = true
		list.Text = "Пока нет рекордов"
		list.Parent = sg
		sg.Parent = screen
		Kit.tag(m, "Leaderboard", { Stat = d.id })
	end
end

-- ===== 4 катапульты высадки =====
local function catapults(hub: Model)
	local f = Kit.model("Catapults", hub)
	for _, c in MapConfig.Catapults do
		local pos = c.pad
		local look = V(c.target.X, pos.Y, c.target.Z)
		local frame = CFrame.lookAt(pos, look)
		Kit.cyl(f, pos + V(0, 0.5, 0), 13, 1, P.GraphiteDark)
		local ring = Kit.cyl(f, pos + V(0, 1.05, 0), 11.5, 0.1, c.color, Enum.Material.Neon)
		Kit.tag(ring, "Pulse", { Speed = 2.2, Min = 0, Max = 0.45 })
		Kit.cyl(f, pos + V(0, 1.15, 0), 9, 0.15, P.Graphite)
		-- рельсы-направляющие катапульты, задранные к арене
		for _, sx in { -1, 1 } do
			local a = (frame * CF(sx * 4.2, 1, 2)).Position
			local b = (frame * CF(sx * 4.2, 9, -6)).Position
			Kit.rod(f, a, b, 1, P.TitaniumDim)
			Kit.neon(f, CFrame.lookAt((a + b) / 2, b) * CF(0, 0.55, 0), V(0.2, 0.2, (b - a).Magnitude * 0.9), c.color)
		end
		Kit.part(f, frame * CF(0, 9.2, -6.2), V(10, 1.2, 1.4), P.IndustrialBlue)
		-- шевроны направления
		for i = 0, 2 do
			Kit.neon(f, frame * CF(-1.1, 1.3, 1.5 - i * 2.4) * CFrame.Angles(0, math.rad(-40), 0), V(0.5, 0.05, 2.6), Color3.new(1, 1, 1), { Transparency = 0.2 })
			Kit.neon(f, frame * CF(1.1, 1.3, 1.5 - i * 2.4) * CFrame.Angles(0, math.rad(40), 0), V(0.5, 0.05, 2.6), Color3.new(1, 1, 1), { Transparency = 0.2 })
		end
		-- невидимый датчик прыжка (клиент ловит касание своим персонажем)
		local sensor = Kit.cyl(f, pos + V(0, 3, 0), 9, 5, c.color, nil, {
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			Name = "CatapultSensor",
		})
		Kit.tag(sensor, "CatapultSensor", { CatapultId = c.id })
		local holoAnchor = Kit.part(f, CF(pos + V(0, 12, 0)), V(0.2, 0.2, 0.2), c.color, nil, { Transparency = 1, CanCollide = false, CanQuery = false })
		Kit.holo(holoAnchor, c.label, c.color, Vector2.new(12, 3), 0, 160)
		local beam = Kit.cyl(f, pos + V(0, 10, 0), 6, 18, c.color, Enum.Material.Neon, { Transparency = 0.88, CanCollide = false, CanQuery = false, CastShadow = false })
		Kit.tag(beam, "Pulse", { Speed = 1.2, Min = 0.82, Max = 0.94 })
	end
end

-- ===== Декор: ящики, энерго-ячейки, мониторы =====
local function decor(hub: Model)
	local f = Kit.model("HubDecor", hub)
	Props.crate(f, CF(-84, Y, 168), 4, P.IndustrialBlueLight, P.Orange)
	Props.crate(f, CF(-84, Y + 4, 168) * CFrame.Angles(0, 0.4, 0), 3, P.Graphite, P.Cyan)
	Props.crate(f, CF(-78, Y, 172), 3, P.Orange, P.Graphite)
	Props.crate(f, CF(84, Y, 216), 4, P.IndustrialBlueLight, P.Plasma)
	Props.crate(f, CF(80, Y, 220), 3, P.Graphite, P.Gold)
	-- энерго-ячейки вдоль стен
	for _, p in { V(-86, Y, 186), V(-86, Y, 204), V(86, Y, 206) } do
		Kit.cyl(f, p + V(0, 2.5, 0), 3, 5, P.Graphite)
		Kit.cyl(f, p + V(0, 2.5, 0), 3.15, 2.4, P.Acid, Enum.Material.Neon, { CanCollide = false })
	end
	-- большие обзорные мониторы на балконе (показывают арену: заголовок зоны)
	for _, x in { -80, 80 } do
		Kit.part(f, CF(x, Y + 4, 170), V(1.2, 8, 1.2), P.TitaniumDim)
		local scr = Kit.part(f, CF(x, Y + 10, 170) * CFrame.Angles(0, math.pi, 0), V(14, 6, 0.5), P.GraphiteDark)
		Kit.neon(f, CF(x, Y + 13.2, 170), V(14.4, 0.3, 0.6), P.Cyan)
		Kit.screen(scr, "В БОЙ → КАТАПУЛЬТЫ", P.Orange, nil, Enum.NormalId.Front)
		Kit.screen(scr, "АРЕНА В ПРЯМОМ ЭФИРЕ", P.Cyan, nil, Enum.NormalId.Back)
	end
end

function Hub.build(map: Instance)
	local hub = Kit.model("Hub")
	shell(hub)
	hub.Parent = map
	task.wait()
	spawnPad(hub)
	podium(hub)
	garage(hub)
	task.wait()
	capsules(hub)
	forgeAndRebirth(hub)
	leaderboards(hub)
	catapults(hub)
	decor(hub)
	task.wait()
	return hub
end

return Hub
