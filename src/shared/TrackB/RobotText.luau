--!strict
-- RobotText (Трек Б): русские подписи для типов оружия и весовых классов из RobotCatalog (Трек А).

local RobotText = {}

RobotText.Weapon = table.freeze({
	vert_spinner = "Вертикальный спиннер",
	horiz_spinner = "Горизонтальный спиннер",
	flipper = "Флиппер",
	wedge = "Клин",
	hammer = "Молот",
	hammersaw = "Молот-пила",
	crusher = "Дробилка",
	lifter = "Подъёмник",
	flamethrower = "Огнемёт",
	dash_ram = "Таран-рывок",
	lifter_spinner = "Подъёмник + спиннер",
	punch_drum = "Ударный барабан",
} :: { [string]: string })

RobotText.Weight = table.freeze({ light = "Лёгкий", medium = "Средний", heavy = "Тяжёлый" } :: { [string]: string })

function RobotText.weapon(weaponType: string): string
	return RobotText.Weapon[weaponType] or weaponType
end

return table.freeze(RobotText)
