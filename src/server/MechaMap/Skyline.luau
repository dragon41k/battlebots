--!strict
-- Skyline (Трек Б): кибер-город за стеной арены — небоскрёбы с неоновыми окнами-полосами,
-- антенны с мигающими огнями, голо-билборды и прожекторы в небе. Только декор (без коллизий для игрока).

local Kit = require(script.Parent.Kit)
local Props = require(script.Parent.Props)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MapConfig = require(Shared:WaitForChild("TrackB"):WaitForChild("MapConfig"))

local P = MapConfig.Palette
local V = Vector3.new
local CF = CFrame.new

local Skyline = {}

local GLOWS = { P.Cyan, P.Orange, P.Plasma, P.Acid, P.Cyan, P.Plasma }
local BILLBOARDS = { "MECHA CLASH", "⚡ РЕАКТОР", "ТИТАН-ОМЕГА", "РЕЙД ТИТАНА", "КАПСУЛЫ", "ДУЭЛИ 1v1" }

local function tower(parent: Instance, base: Vector3, w: number, d: number, h: number, body: Color3, glow: Color3, facing: Vector3, rng: Random, billboard: string?)
	local m = Kit.model("Tower")
	local cf = CFrame.lookAt(base, V(facing.X, base.Y, facing.Z))
	Kit.part(m, cf * CF(0, h / 2, 0), V(w, h, d), body, nil, { CanCollide = false })
	-- ступенчатый верх
	local h2 = h * rng:NextNumber(0.12, 0.22)
	Kit.part(m, cf * CF(0, h + h2 / 2, 0), V(w * 0.7, h2, d * 0.7), body:Lerp(Color3.new(1, 1, 1), 0.08), nil, { CanCollide = false })
	Kit.part(m, cf * CF(0, h + 0.4, 0), V(w + 0.8, 0.8, d + 0.8), P.Titanium, nil, { CanCollide = false })
	-- неоновые полосы окон на лицевой стороне (к арене)
	for y = 8, h - 6, rng:NextInteger(7, 11) do
		Kit.neon(m, cf * CF(0, y, -d / 2 - 0.08), V(w * 0.86, 0.6, 0.15), if rng:NextNumber() < 0.75 then glow else P.Titanium)
	end
	-- вертикальные рёбра
	for _, sx in { -1, 1 } do
		Kit.part(m, cf * CF(sx * (w / 2 + 0.3), h / 2, -d / 2 + 0.6), V(0.8, h, 1.2), P.GraphiteDark, nil, { CanCollide = false })
	end
	-- антенна с маячком
	local top = h + h2
	Kit.part(m, cf * CF(w * 0.15, top + 6, 0), V(0.6, 12, 0.6), P.TitaniumDim, nil, { CanCollide = false })
	local beacon = Kit.ball(m, (cf * CF(w * 0.15, top + 12.5, 0)).Position, 1.6, P.Red, Enum.Material.Neon, { CanCollide = false })
	Kit.tag(beacon, "Blink", { Speed = rng:NextNumber(0.6, 1.2) })
	if billboard then
		local bb = Kit.part(m, cf * CF(0, h * 0.62, -d / 2 - 0.8), V(w * 0.9, w * 0.32, 0.4), P.GraphiteDark, nil, { CanCollide = false })
		Kit.screen(bb, billboard, glow, nil, Enum.NormalId.Front)
		Kit.neon(m, cf * CF(0, h * 0.62 + w * 0.16 + 0.3, -d / 2 - 0.8), V(w * 0.9, 0.3, 0.5), glow)
	end
	m.Parent = parent
end

function Skyline.build(map: Instance)
	local city = Kit.model("Skyline")
	local rng = Random.new(77)
	local count = 26
	local bb = 1
	for i = 0, count - 1 do
		local a = (i + rng:NextNumber(-0.25, 0.25)) / count * math.pi * 2
		local r = rng:NextNumber(250, 300)
		local base = V(math.cos(a) * r, -2, math.sin(a) * r)
		-- позади Хаба (юг) ставим ниже, чтобы не закрывать вид с балкона на город
		local behindHub = base.Z > 180 and math.abs(base.X) < 160
		local h = if behindHub then rng:NextNumber(50, 80) else rng:NextNumber(80, 170)
		local w = rng:NextNumber(26, 40)
		local d = rng:NextNumber(22, 34)
		local body = if i % 3 == 0 then P.IndustrialBlue elseif i % 3 == 1 then P.Graphite else P.IndustrialBlueLight
		local label: string? = nil
		if i % 4 == 1 and not behindHub then
			label = BILLBOARDS[bb]
			bb = bb % #BILLBOARDS + 1
		end
		tower(city, base, w, d, h, body, GLOWS[i % #GLOWS + 1], V(0, 0, 0), rng, label)
		if i % 5 == 0 then
			task.wait()
		end
	end
	-- второй ряд — силуэты дальних башен в дымке
	for i = 0, 17 do
		local a = (i + 0.5) / 18 * math.pi * 2
		local r = rng:NextNumber(350, 400)
		local base = V(math.cos(a) * r, -2, math.sin(a) * r)
		local h = rng:NextNumber(140, 230)
		Kit.part(city, CFrame.lookAt(base + V(0, h / 2, 0), V(0, h / 2, 0)), V(rng:NextNumber(30, 46), h, 30), P.GraphiteDark, nil, { CanCollide = false })
		Kit.neon(city, CFrame.lookAt(base + V(0, h - 10, 0), V(0, h - 10, 0)) * CF(0, 0, -15.1), V(24, 0.8, 0.2), GLOWS[i % #GLOWS + 1])
	end
	-- прожекторы в небе по периметру
	for i = 0, 5 do
		-- углы подобраны так, чтобы лучи не проходили сквозь Хаб (юг, +Z)
		local a = math.rad(({ -150, -100, -50, -10, 190, 230 })[i + 1])
		local base = V(math.cos(a) * 214, -2, math.sin(a) * 214)
		Props.searchlight(city, base, if i % 2 == 0 then P.Cyan else P.Plasma, 24, rng:NextNumber(-18, 18))
	end
	-- эстакада-кольцо между стеной и городом (чтобы не было пустоты)
	for i = 0, 47 do
		local a = (i + 0.5) / 48 * math.pi * 2
		local rr = 228
		local seg = 2 * math.pi * rr / 48 + 0.4
		local pos = V(math.cos(a) * rr, 10, math.sin(a) * rr)
		local cf = CFrame.lookAt(pos, V(0, 10, 0))
		Kit.part(city, cf, V(seg, 2, 16), P.Graphite, nil, { CanCollide = false })
		Kit.neon(city, cf * CF(0, 1.1, -7.6), V(seg, 0.2, 0.3), P.Orange)
		Kit.neon(city, cf * CF(0, 1.1, 7.6), V(seg, 0.2, 0.3), P.Cyan)
		if i % 3 == 0 then
			Kit.part(city, cf * CF(0, -6, 0), V(3, 10, 3), P.IndustrialBlue, nil, { CanCollide = false })
		end
	end
	city.Parent = map
	task.wait()
	return city
end

return Skyline
