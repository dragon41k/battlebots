--!strict
-- MapConfig (Трек Б): единый источник размеров, палитры, координат зон карты «MECHA CLASH»,
-- параметров света и цикла дня. Меняем баланс/вид карты только здесь.

export type ZoneDef = {
	id: string,
	name: string,
	center: Vector3,
	radius: number,
	accent: Color3,
}

export type CatapultDef = {
	id: string,
	label: string,
	pad: Vector3, -- точка катапульты на балконе Хаба
	target: Vector3, -- точка приземления на арене
	color: Color3,
}

export type LightPhase = {
	clockFrom: number,
	clockTo: number,
	duration: number, -- сек, сколько длится фаза
	brightness: number,
	ambient: Color3,
	outdoorAmbient: Color3,
	atmosphereColor: Color3,
	atmosphereDecay: Color3,
	tint: Color3,
	sunRays: number,
}

local R = Color3.fromRGB

local MapConfig = {}

-- ===== Палитра «Stylized Neo-Blocky Mecha» =====
MapConfig.Palette = table.freeze({
	Graphite = R(34, 40, 54),
	GraphiteDark = R(24, 28, 40),
	Titanium = R(225, 232, 245),
	TitaniumDim = R(178, 188, 208),
	IndustrialBlue = R(48, 62, 88),
	IndustrialBlueLight = R(72, 92, 128),
	Cyan = R(0, 225, 255),
	Orange = R(255, 130, 25),
	Acid = R(70, 255, 115),
	Plasma = R(175, 75, 255),
	Gold = R(255, 210, 50),
	Red = R(255, 60, 80),
	Outline = R(12, 14, 22),
	Glass = R(150, 225, 255),
})

-- ===== Габариты =====
MapConfig.ArenaRadius = 185
MapConfig.ArenaWallHeight = 16
MapConfig.HubY = 28 -- верх пола Хаба
MapConfig.HubFrontZ = 150 -- край балкона (стекло)
MapConfig.HubBackZ = 232
MapConfig.HubHalfWidth = 92
MapConfig.HubSpawn = Vector3.new(0, 28, 206)
MapConfig.HubSpawnFacing = Vector3.new(0, 28, 150) -- смотрим на арену
MapConfig.BoundaryHeight = 140
MapConfig.KillY = -40

-- Игрок стоит в безопасном Хабе (общая проверка для сервера и клиента)
function MapConfig.isInHub(pos: Vector3): boolean
	return pos.Y > MapConfig.HubY - 3
		and pos.Z > MapConfig.HubFrontZ - 2
		and pos.Z < MapConfig.HubBackZ + 2
		and math.abs(pos.X) < MapConfig.HubHalfWidth + 2
end

-- ===== Зоны арены =====
MapConfig.Zones = table.freeze({
	Reactor = { id = "Reactor", name = "Центральный Реактор", center = Vector3.new(0, 0, 0), radius = 42, accent = R(0, 225, 255) } :: ZoneDef,
	Factory = { id = "Factory", name = "Заводской Сектор", center = Vector3.new(-118, 0, -18), radius = 58, accent = R(255, 130, 25) } :: ZoneDef,
	Plasma = { id = "Plasma", name = "Плазменный Полигон", center = Vector3.new(118, 0, -18), radius = 58, accent = R(175, 75, 255) } :: ZoneDef,
	Cryo = { id = "Cryo", name = "Крио-Башни", center = Vector3.new(0, 0, -128), radius = 52, accent = R(120, 235, 255) } :: ZoneDef,
	Duel = { id = "Duel", name = "Купол Дуэлей 1v1", center = Vector3.new(-122, 0, 104), radius = 26, accent = R(255, 210, 50) } :: ZoneDef,
})

-- Точки спавна PvE-дронов по внешнему кольцу (для боевой системы)
MapConfig.DroneSpawns = table.freeze({
	Vector3.new(150, 0, 70),
	Vector3.new(165, 0, -60),
	Vector3.new(80, 0, -155),
	Vector3.new(-80, 0, -155),
	Vector3.new(-165, 0, -60),
	Vector3.new(-160, 0, 40),
})

-- ===== Катапульты высадки (балкон Хаба → сектор арены) =====
MapConfig.Catapults = table.freeze({
	{ id = "West", label = "ЗАВОД", pad = Vector3.new(-66, 28, 160), target = Vector3.new(-112, 0, -6), color = R(255, 130, 25) } :: CatapultDef,
	{ id = "North", label = "КРИО", pad = Vector3.new(-22, 28, 160), target = Vector3.new(-14, 0, -96), color = R(120, 235, 255) } :: CatapultDef,
	{ id = "Center", label = "РЕАКТОР", pad = Vector3.new(22, 28, 160), target = Vector3.new(16, 0, 54), color = R(0, 225, 255) } :: CatapultDef,
	{ id = "East", label = "ПЛАЗМА", pad = Vector3.new(66, 28, 160), target = Vector3.new(112, 0, -6), color = R(175, 75, 255) } :: CatapultDef,
})
MapConfig.CatapultFlightTime = 2.4
MapConfig.CatapultArcHeight = 70
MapConfig.CatapultCooldown = 3
MapConfig.LandingShieldSeconds = 4

-- ===== Возврат в Хаб =====
MapConfig.HubReturnDelay = 3 -- сек стоять на месте вне боя
MapConfig.ReturnPortal = Vector3.new(0, 0, 132) -- портал на арене под балконом

-- ===== Движение по карте (клиент) =====
MapConfig.JumpPadPower = 95
MapConfig.PlasmaSpeedBonus = 10
MapConfig.IceBoostSpeed = 110
MapConfig.ZiplineSpeed = 70

-- ===== Взрывные энерго-бочки =====
MapConfig.Barrel = table.freeze({
	MaxHealth = 30,
	Radius = 16,
	Damage = 35,
	Knockback = 70,
	RespawnSeconds = 20,
})

-- ===== Свет: 2 кинематографичные фазы, полный цикл 12 минут =====
MapConfig.LightPhases = table.freeze({
	{
		clockFrom = 16.8,
		clockTo = 17.8,
		duration = 330,
		brightness = 2.4,
		ambient = R(68, 76, 102),
		outdoorAmbient = R(105, 120, 155),
		atmosphereColor = R(125, 165, 235),
		atmosphereDecay = R(70, 55, 120),
		tint = R(255, 250, 244),
		sunRays = 0.08,
	} :: LightPhase,
	{
		clockFrom = 21.5,
		clockTo = 23.0,
		duration = 330,
		brightness = 1.6,
		ambient = R(70, 72, 120),
		outdoorAmbient = R(92, 98, 160),
		atmosphereColor = R(70, 90, 170),
		atmosphereDecay = R(40, 30, 90),
		tint = R(235, 240, 255),
		sunRays = 0,
	} :: LightPhase,
})
MapConfig.LightTransitionSeconds = 30 -- плавный переход между фазами (2 × 30 + 2 × 330 = 12 мин)

return table.freeze(MapConfig)
