--!strict
-- Props (Трек Б): повторяющийся декор карты — статуи мехов, контейнеры, ящики, столбы-прожекторы,
-- кольца-порталы, энерго-бочки. Только визуал + теги для клиентских эффектов.

local Kit = require(script.Parent.Kit)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MapConfig = require(Shared:WaitForChild("TrackB"):WaitForChild("MapConfig"))

local P = MapConfig.Palette
local V = Vector3.new
local CF = CFrame.new

local Props = {}

-- Декоративная статуя меха (подиум лидеров, голограмма гаража, витрины)
function Props.mechStatue(parent: Instance, base: CFrame, scale: number, main: Color3, accent: Color3, glow: Color3, holo: boolean?): Model
	local s = scale
	local m = Kit.model("MechStatue")
	local mat = if holo then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local tr = if holo then 0.45 else 0
	local function blk(cf: CFrame, size: Vector3, color: Color3): Part
		return Kit.part(m, base * cf, size * s, color, mat, { Transparency = tr, CanCollide = false })
	end
	-- ноги
	for _, sx in { -1, 1 } do
		blk(CF(sx * 1.1 * s, 0.6 * s, 0.2 * s), V(1.3, 1.2, 2.2), main) -- ступня
		blk(CF(sx * 1.1 * s, 2.2 * s, 0), V(1.0, 2.2, 1.0), accent) -- голень
		blk(CF(sx * 1.1 * s, 3.4 * s, -0.25 * s), V(1.3, 0.8, 1.4), main) -- колено-броня
		blk(CF(sx * 1.1 * s, 4.6 * s, 0), V(1.1, 1.8, 1.1), accent) -- бедро
	end
	-- таз и корпус
	blk(CF(0, 5.7 * s, 0), V(3.2, 0.9, 1.8), accent)
	blk(CF(0, 7.3 * s, 0), V(3.8, 2.4, 2.4), main)
	blk(CF(0, 8.9 * s, -0.1 * s), V(4.6, 1.0, 2.6), main) -- грудная плита
	local core = Kit.part(m, base * CF(0, 7.4 * s, -1.25 * s), V(1.1, 1.1, 0.2) * s, glow, Enum.Material.Neon, { CanCollide = false, Transparency = tr })
	-- плечи
	for _, sx in { -1, 1 } do
		blk(CF(sx * 2.9 * s, 8.9 * s, 0), V(1.8, 1.4, 2.2), accent)
		blk(CF(sx * 3.0 * s, 7.0 * s, 0), V(1.0, 2.4, 1.0), main) -- рука
		blk(CF(sx * 3.0 * s, 5.4 * s, -0.3 * s), V(1.3, 1.3, 1.6), accent) -- кулак/пушка
	end
	-- пушка на правой руке
	blk(CF(3.0 * s, 5.2 * s, -1.6 * s), V(0.6, 0.6, 2.2), main)
	Kit.part(m, base * CF(3.0 * s, 5.2 * s, -2.75 * s), V(0.5, 0.5, 0.15) * s, glow, Enum.Material.Neon, { CanCollide = false, Transparency = tr })
	-- голова с визором
	blk(CF(0, 10.1 * s, 0), V(1.6, 1.3, 1.6), main)
	Kit.part(m, base * CF(0, 10.15 * s, -0.82 * s), V(1.3, 0.35, 0.1) * s, glow, Enum.Material.Neon, { CanCollide = false, Transparency = tr })
	blk(CF(0.55 * s, 11.0 * s, 0.2 * s), V(0.2, 0.7, 0.2), accent) -- антенна
	m.PrimaryPart = core
	m.Parent = parent
	return m
end

-- Грузовой контейнер-укрытие (рёбра + торцевые двери + маркировка)
function Props.container(parent: Instance, cf: CFrame, color: Color3, label: string?): Model
	local m = Kit.model("Container")
	local size = V(10, 9, 22)
	Kit.part(m, cf * CF(0, size.Y / 2, 0), size, color)
	local rib = color:Lerp(Color3.new(0, 0, 0), 0.25)
	for i = -4, 4 do
		local z = i * 2.4
		Kit.part(m, cf * CF(size.X / 2 + 0.15, size.Y / 2, z), V(0.3, size.Y - 0.6, 0.6), rib, nil, { CanCollide = false })
		Kit.part(m, cf * CF(-size.X / 2 - 0.15, size.Y / 2, z), V(0.3, size.Y - 0.6, 0.6), rib, nil, { CanCollide = false })
	end
	Kit.part(m, cf * CF(0, size.Y + 0.15, 0), V(size.X - 0.4, 0.3, size.Z - 0.4), rib)
	-- торцы: двери с запорными штангами
	for _, sz in { -1, 1 } do
		local door = Kit.part(m, cf * CF(0, size.Y / 2, sz * (size.Z / 2 + 0.12)), V(size.X - 0.6, size.Y - 0.6, 0.24), rib)
		door.CanCollide = false
		for _, x in { -2.5, -0.8, 0.8, 2.5 } do
			Kit.part(m, cf * CF(x, size.Y / 2, sz * (size.Z / 2 + 0.3)), V(0.25, size.Y - 1.2, 0.2), P.TitaniumDim, nil, { CanCollide = false })
		end
	end
	Kit.neon(m, cf * CF(size.X / 2 + 0.32, size.Y - 1.2, 0), V(0.1, 0.4, size.Z - 2), P.Cyan)
	Kit.neon(m, cf * CF(-size.X / 2 - 0.32, size.Y - 1.2, 0), V(0.1, 0.4, size.Z - 2), P.Cyan)
	if label then
		local plate = Kit.part(m, cf * CF(size.X / 2 + 0.35, size.Y * 0.5, 0) * CFrame.Angles(0, math.pi / 2, 0), V(12, 3.2, 0.1), color, nil, { CanCollide = false })
		Kit.screen(plate, label, P.Titanium, nil, Enum.NormalId.Front)
	end
	m.Parent = parent
	return m
end

-- Ящик с припасами (мелкое укрытие)
function Props.crate(parent: Instance, cf: CFrame, size: number, color: Color3, trim: Color3)
	Kit.part(parent, cf * CF(0, size / 2, 0), V(size, size, size), color)
	local t = 0.3
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			Kit.part(parent, cf * CF(sx * (size / 2 - t / 2 + 0.05), size / 2, sz * (size / 2 - t / 2 + 0.05)), V(t, size + 0.1, t), trim, nil, { CanCollide = false })
		end
	end
	Kit.part(parent, cf * CF(0, size + 0.05, 0), V(size * 0.7, 0.1, size * 0.18), trim, nil, { CanCollide = false })
end

-- Мачта-прожектор с лучом в небо (луч качается на клиенте, тег "SkyBeam")
function Props.searchlight(parent: Instance, base: Vector3, color: Color3, height: number, tilt: number)
	local m = Kit.model("Searchlight")
	Kit.cyl(m, base + V(0, height / 2, 0), 2.2, height, P.IndustrialBlue)
	Kit.cyl(m, base + V(0, 0.6, 0), 5, 1.2, P.GraphiteDark)
	local head = Kit.part(m, CF(base + V(0, height + 1.4, 0)), V(3.4, 2.4, 3.4), P.Graphite)
	Kit.neon(m, CF(base + V(0, height + 2.7, 0)), V(2.6, 0.2, 2.6), color)
	local beamLen = 320
	local pivot = CF(base + V(0, height + 2.8, 0))
	local beam = Kit.part(m, pivot * CFrame.Angles(math.rad(tilt), 0, 0) * CF(0, beamLen / 2, 0), V(3, beamLen, 3), color, Enum.Material.Neon, {
		Transparency = 0.86,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Name = "Beam",
	})
	beam.Shape = Enum.PartType.Cylinder
	beam.CFrame = pivot * CFrame.Angles(math.rad(tilt), 0, 0) * CF(0, beamLen / 2, 0) * CFrame.Angles(0, 0, math.rad(90))
	beam.Size = V(beamLen, 3, 3)
	Kit.tag(beam, "SkyBeam", { Pivot = pivot, Tilt = tilt, Speed = 0.18 + math.random() * 0.12, Phase = math.random() * 6.28 })
	Kit.light(head, color, 24, 2)
	m.Parent = parent
end

-- Кольцо-портал из сегментов + светящийся диск
function Props.ringPortal(parent: Instance, cf: CFrame, radius: number, frame: Color3, glow: Color3, segments: number?): Model
	local m = Kit.model("Portal")
	local n = segments or 20
	local thick = 1.6
	for i = 0, n - 1 do
		local a = (i + 0.5) / n * math.pi * 2
		local seg = 2 * math.pi * radius / n + 0.15
		Kit.part(m, cf * CFrame.Angles(0, 0, a) * CF(0, radius, 0), V(seg, thick, 2.2), frame)
		if i % 2 == 0 then
			Kit.neon(m, cf * CFrame.Angles(0, 0, a) * CF(0, radius - thick / 2 - 0.1, 0), V(seg * 0.8, 0.25, 1.2), glow)
		end
	end
	local disc = Kit.part(m, cf * CFrame.Angles(0, math.rad(90), 0), V(0.3, radius * 2 - 2, radius * 2 - 2), glow, Enum.Material.Neon, {
		Shape = Enum.PartType.Cylinder,
		Transparency = 0.55,
		CanCollide = false,
		CastShadow = false,
		Name = "Disc",
	})
	Kit.light(disc, glow, radius * 3, 2.5)
	local swirl = Instance.new("ParticleEmitter")
	swirl.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	swirl.Color = ColorSequence.new(glow, Color3.new(1, 1, 1))
	swirl.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	swirl.Lifetime = NumberRange.new(0.8, 1.4)
	swirl.Rate = 18
	swirl.Speed = NumberRange.new(2, 5)
	swirl.SpreadAngle = Vector2.new(180, 180)
	swirl.LightEmission = 1
	swirl.Parent = disc
	m.PrimaryPart = disc
	m.Parent = parent
	return m
end

-- Взрывная энерго-бочка (жизнь бочки — атрибут Health; боевая система уменьшает его выстрелами)
function Props.barrel(parent: Instance, pos: Vector3): Model
	local m = Kit.model("EnergyBarrel")
	local body = Kit.cyl(m, pos + V(0, 2.4, 0), 3.4, 4.8, P.Orange)
	body.Name = "Body"
	Kit.cyl(m, pos + V(0, 0.9, 0), 3.6, 0.5, P.GraphiteDark, nil, { CanCollide = false })
	Kit.cyl(m, pos + V(0, 3.9, 0), 3.6, 0.5, P.GraphiteDark, nil, { CanCollide = false })
	Kit.cyl(m, pos + V(0, 2.4, 0), 3.5, 1.0, P.Plasma, Enum.Material.Neon, { CanCollide = false, CastShadow = false })
	Kit.cyl(m, pos + V(0, 5.0, 0), 1.2, 0.5, P.Gold, Enum.Material.Neon, { CanCollide = false, CastShadow = false })
	m.PrimaryPart = body
	Kit.tag(m, "ExplosiveBarrel", { Health = MapConfig.Barrel.MaxHealth, MaxHealth = MapConfig.Barrel.MaxHealth, Home = pos })
	m.Parent = parent
	return m
end

-- Джамп-пад: платформа с бегущими шевронами (тег "JumpPad", сила — атрибут Power)
function Props.jumpPad(parent: Instance, pos: Vector3, color: Color3, power: number, forward: Vector3?): Part
	Kit.cyl(parent, pos + V(0, 0.4, 0), 10, 0.8, P.GraphiteDark)
	local pad = Kit.cyl(parent, pos + V(0, 0.9, 0), 8, 0.3, color, Enum.Material.Neon, { CastShadow = false, Name = "JumpPad" })
	pad.CanCollide = true
	for i = 0, 2 do
		Kit.neon(parent, CF(pos + V(0, 1.1 + i * 0.01, 0)) * CFrame.Angles(0, i * math.pi / 3, 0), V(8.4, 0.05, 0.4), Color3.new(1, 1, 1), { Transparency = 0.3 })
	end
	Kit.tag(pad, "JumpPad", { Power = power, Forward = forward or V(0, 0, 0) })
	return pad
end

return Props
