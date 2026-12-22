--!strict
-- Venue (Трек Б): палитра и разметка зала «Робо-Арена».
-- Арена стоит в центре (0, 0, 0), верх её пола = 0 (так ждёт физика Трека А).
-- Пульт пилотов и пит-зона — со стороны +Z, трибуны — по -Z, -X и +X.
-- Стиль спокойный, для широкой аудитории: приглушённая сталь, тёплый свет, без кислотного неона.

local R = Color3.fromRGB

local Venue = {}

Venue.Name = "РОБО-АРЕНА"

Venue.Palette = table.freeze({
	HallFloor = R(70, 74, 82),
	HallWall = R(104, 110, 120),
	HallWallLow = R(74, 80, 90),
	Ceiling = R(58, 62, 70),
	Trim = R(52, 57, 66),
	Steel = R(132, 138, 148),
	SteelDark = R(66, 71, 80),
	ArenaFloor = R(112, 118, 128),
	Line = R(206, 212, 220),
	Lexan = R(214, 230, 242),
	Amber = R(228, 172, 70),
	AmberDark = R(60, 56, 50),
	Red = R(208, 82, 74),
	Blue = R(72, 130, 214),
	Green = R(98, 180, 116),
	SeatA = R(78, 112, 142),
	SeatB = R(92, 128, 158),
	Wood = R(156, 122, 88),
	Epoxy = R(84, 90, 100),
	Warm = R(255, 236, 210),
	Screen = R(22, 26, 32),
	Rubber = R(38, 40, 44),
	ToolRed = R(178, 64, 58),
})

-- зал (на максимальную арену 12×12 м = 48×48 стадов)
Venue.Hall = table.freeze({
	halfX = 72,
	minZ = -74,
	maxZ = 114,
	height = 56,
})

-- трибуны: ряды поднимаются от арены наружу
Venue.Stands = table.freeze({
	inner = 34, -- расстояние от центра до первого ряда
	rows = 7,
	rowDepth = 4.5,
	rowRise = 1.2,
	sideMinZ = -46,
	sideMaxZ = 24,
	backHalfX = 34,
})

-- пит-зона за пультом пилотов
Venue.Pits = table.freeze({
	minZ = 44,
	maxZ = 112,
	spawn = Vector3.new(0, 0, 98),
	robotTerminal = Vector3.new(-16, 0, 74),
	queueDesk = Vector3.new(16, 0, 74),
	turntable = Vector3.new(0, 0, 66),
})

-- подписи арен из ArenaConfig друга
Venue.ArenaNames = table.freeze({
	kstu_official = "Арена КГТУ",
	expanded_obstacles = "Арена с ловушками",
})
Venue.ArenaInfo = table.freeze({
	kstu_official = "8×8 м · ровный пол · по правилам соревнований",
	expanded_obstacles = "12×12 м · колонны, пилы в полу, молоты, рампа",
})
Venue.ArenaOrder = table.freeze({ "kstu_official", "expanded_obstacles" })

return table.freeze(Venue)
