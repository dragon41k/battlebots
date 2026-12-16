--!strict

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local ROBOT_CATALOG: { Types.RobotSpec } = {
	{
		id = "bars_v",
		name = "БАРС-V",
		subtitle = "Вертикальный драм-спиннер · 53,8 кг · 9,4 кДж",
		weaponType = "vert_spinner",
		modelName = "robot_vert_spinner",
		massKg = 53.8,
		dimensions = { width = 0.74, length = 0.88, height = 0.24 },
		maxSpeedMps = 5.4,
		driveForceN = 420,
		turnTorqueNm = 145,
		weaponInertiaKgM2 = 0.042,
		weaponMaxRpm = 6400,
		weaponSpinUpSec = 2.8,
		weaponCoastDownSec = 24,
		flipperImpulseNs = 0,
		maxHp = 100,
		accentColor = Color3.fromHex("#dc2626"),
	},
	{
		id = "tulpar_h",
		name = "ТУЛПАР-H",
		subtitle = "Горизонтальный бар-андеркаттер · 52,5 кг · 9,6 кДж",
		weaponType = "horiz_spinner",
		modelName = "robot_horiz_spinner",
		massKg = 52.5,
		dimensions = { width = 0.68, length = 0.78, height = 0.19 },
		maxSpeedMps = 5.8,
		driveForceN = 400,
		turnTorqueNm = 138,
		weaponInertiaKgM2 = 0.095,
		weaponMaxRpm = 4300,
		weaponSpinUpSec = 3.4,
		weaponCoastDownSec = 28,
		flipperImpulseNs = 0,
		maxHp = 95,
		accentColor = Color3.fromHex("#2563eb"),
	},
	{
		id = "berkut_f",
		name = "БЕРКУТ-F",
		subtitle = "Электро-флиппер · 54,0 кг · Лифт/бросок",
		weaponType = "flipper",
		modelName = "robot_flipper",
		massKg = 54.0,
		dimensions = { width = 0.72, length = 0.90, height = 0.24 },
		maxSpeedMps = 5.5,
		driveForceN = 450,
		turnTorqueNm = 150,
		weaponInertiaKgM2 = 0,
		weaponMaxRpm = 0,
		weaponSpinUpSec = 0.2,
		weaponCoastDownSec = 1,
		flipperImpulseNs = 390,
		maxHp = 110,
		accentColor = Color3.fromHex("#ea580c"),
	},
	{
		id = "titan_w",
		name = "ТИТАН-W",
		subtitle = "4WD Тяжёлый клин-толкатель · 54,4 кг · AR500",
		weaponType = "wedge",
		modelName = "robot_wedge",
		massKg = 54.4,
		dimensions = { width = 0.78, length = 0.87, height = 0.20 },
		maxSpeedMps = 5.2,
		driveForceN = 560,
		turnTorqueNm = 175,
		weaponInertiaKgM2 = 0,
		weaponMaxRpm = 0,
		weaponSpinUpSec = 0.2,
		weaponCoastDownSec = 1,
		flipperImpulseNs = 190,
		maxHp = 135,
		accentColor = Color3.fromHex("#ca8a04"),
	},
	{
		id = "ala_too_e",
		name = "АЛА-ТОО-E",
		subtitle = "Эггбитер-спиннер · 51,6 кг · 8,9 кДж · Быстрый",
		weaponType = "vert_spinner",
		modelName = "robot_eggbeater",
		massKg = 51.6,
		dimensions = { width = 0.67, length = 0.86, height = 0.23 },
		maxSpeedMps = 6.1,
		driveForceN = 440,
		turnTorqueNm = 162,
		weaponInertiaKgM2 = 0.036,
		weaponMaxRpm = 6700,
		weaponSpinUpSec = 2.2,
		weaponCoastDownSec = 20,
		flipperImpulseNs = 0,
		maxHp = 98,
		accentColor = Color3.fromHex("#14b8a6"),
	},
	{
		id = "taifun_fs",
		name = "ТАЙФУН-FS",
		subtitle = "Купольный спиннер 360° · 53,2 кг · 9,9 кДж",
		weaponType = "horiz_spinner",
		modelName = "robot_fullbody",
		massKg = 53.2,
		dimensions = { width = 0.85, length = 0.85, height = 0.26 },
		maxSpeedMps = 5.0,
		driveForceN = 390,
		turnTorqueNm = 145,
		weaponInertiaKgM2 = 0.145,
		weaponMaxRpm = 3530,
		weaponSpinUpSec = 3.9,
		weaponCoastDownSec = 32,
		flipperImpulseNs = 0,
		maxHp = 108,
		accentColor = Color3.fromHex("#9333ea"),
		fullBody360 = true,
	},
	{
		id = "molot_h",
		name = "МОЛОТ-H",
		subtitle = "Ударный молот / топор · 54,1 кг · Точный удар",
		weaponType = "hammer",
		modelName = "robot_hammer",
		massKg = 54.1,
		dimensions = { width = 0.72, length = 0.79, height = 0.61 },
		maxSpeedMps = 5.6,
		driveForceN = 480,
		turnTorqueNm = 160,
		weaponInertiaKgM2 = 0,
		weaponMaxRpm = 0,
		weaponSpinUpSec = 0.15,
		weaponCoastDownSec = 1,
		flipperImpulseNs = 240,
		maxHp = 118,
		accentColor = Color3.fromHex("#e11d48"),
	},
	{
		id = "shakal_s",
		name = "ШАКАЛ-S",
		subtitle = "Высокий диск-пила · 52,9 кг · 9,1 кДж",
		weaponType = "vert_spinner",
		modelName = "robot_saw",
		massKg = 52.9,
		dimensions = { width = 0.66, length = 0.79, height = 0.36 },
		maxSpeedMps = 5.9,
		driveForceN = 430,
		turnTorqueNm = 158,
		weaponInertiaKgM2 = 0.048,
		weaponMaxRpm = 5880,
		weaponSpinUpSec = 2.5,
		weaponCoastDownSec = 22,
		flipperImpulseNs = 0,
		maxHp = 102,
		accentColor = Color3.fromHex("#84cc16"),
	},
}

local RobotCatalog = {}

function RobotCatalog.computeWeaponEnergyJ(inertiaKgM2: number, rpm: number): number
	local omega = (rpm * math.pi * 2) / 60
	return 0.5 * inertiaKgM2 * omega * omega
end

function RobotCatalog.clampWeaponRpmToKstuLimit(inertiaKgM2: number, targetRpm: number): number
	if inertiaKgM2 <= 0 then
		return 0
	end
	local maxOmega = math.sqrt((2 * Config.MaxEnergyJ) / inertiaKgM2)
	local maxAllowedRpm = (maxOmega * 60) / (math.pi * 2)
	return math.min(targetRpm, math.floor(maxAllowedRpm))
end

function RobotCatalog.getRobotSpecById(id: string): Types.RobotSpec
	for _, spec in ROBOT_CATALOG do
		if spec.id == id then
			return spec
		end
	end
	return ROBOT_CATALOG[1]
end

function RobotCatalog.getAllRobots(): { Types.RobotSpec }
	return ROBOT_CATALOG
end

return table.freeze(RobotCatalog)
