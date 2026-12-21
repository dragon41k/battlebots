--!strict
-- GameData (Трек Б): справочные данные для интерфейса — редкости, эволюции, капсулы с открытыми шансами,
-- награды за время в игре, слоты меха. Сервер экономики/прогресса берёт те же таблицы (единый источник).

export type Rarity = { id: string, name: string, color: Color3 }
export type Capsule = { id: string, name: string, price: number, currency: string, color: Color3, odds: { [string]: number } }

local R = Color3.fromRGB

local GameData = {}

GameData.Rarities = table.freeze({
	{ id = "Common", name = "Обычный", color = R(235, 240, 250) } :: Rarity,
	{ id = "Rare", name = "Редкий", color = R(60, 150, 255) } :: Rarity,
	{ id = "Epic", name = "Эпический", color = R(175, 75, 255) } :: Rarity,
	{ id = "Legendary", name = "Легендарный", color = R(255, 210, 50) } :: Rarity,
	{ id = "Mythic", name = "Мифический", color = R(255, 60, 90) } :: Rarity,
	{ id = "Titan", name = "Титановый", color = R(0, 225, 255) } :: Rarity,
})

GameData.Evolutions = table.freeze({
	{ name = "Обычный", mult = 1, color = R(235, 240, 250) },
	{ name = "Золотой", mult = 2, color = R(255, 210, 50) },
	{ name = "Неоновый", mult = 4, color = R(70, 255, 115) },
	{ name = "Космический", mult = 8, color = R(175, 75, 255) },
})
GameData.CraftCount = 3

-- Открытые шансы (сумма по капсуле = 100%)
GameData.Capsules = table.freeze({
	{ id = "Starter", name = "Стартовая", price = 250, currency = "Credits", color = R(235, 240, 250),
		odds = { Common = 70, Rare = 25, Epic = 5 } } :: Capsule,
	{ id = "Battle", name = "Боевая", price = 1500, currency = "Credits", color = R(60, 150, 255),
		odds = { Common = 40, Rare = 40, Epic = 17, Legendary = 3 } } :: Capsule,
	{ id = "Plasma", name = "Плазменная", price = 60, currency = "Scrap", color = R(175, 75, 255),
		odds = { Rare = 45, Epic = 40, Legendary = 13, Mythic = 2 } } :: Capsule,
	{ id = "Titan", name = "Титановая", price = 25, currency = "Cores", color = R(255, 210, 50),
		odds = { Epic = 55, Legendary = 33, Mythic = 10.5, Titan = 1.5 } } :: Capsule,
})

GameData.Currencies = table.freeze({
	{ id = "Credits", icon = "💰", name = "Кредиты", color = R(255, 210, 50) },
	{ id = "Scrap", icon = "🔩", name = "Детали", color = R(205, 215, 235) },
	{ id = "Cores", icon = "⚡", name = "Ядра", color = R(0, 225, 255) },
	{ id = "Rebirths", icon = "⭐", name = "Ребитх", color = R(255, 130, 25) },
})

GameData.MechSlots = table.freeze({
	{ id = "Chassis", name = "Корпус", hint = "HP, щит, скорость и УЛЬТА (R)" },
	{ id = "RightArm", name = "Правая рука", hint = "Основное оружие (ЛКМ)" },
	{ id = "LeftArm", name = "Левая рука", hint = "Спец-оружие (ПКМ / E)" },
	{ id = "Shoulder", name = "Плечевой модуль", hint = "Пассивка / авто-турель" },
	{ id = "Engine", name = "Двигатель", hint = "Рывок / джетпак (Q)" },
	{ id = "Core", name = "Ядро-аура", hint = "Свечение и бонус к статам" },
})

GameData.PlaytimeRewards = table.freeze({
	{ minutes = 5, text = "500 💰" },
	{ minutes = 10, text = "20 🔩" },
	{ minutes = 20, text = "Боевая капсула" },
	{ minutes = 35, text = "3 ⚡" },
	{ minutes = 60, text = "Плазменная капсула" },
})

GameData.DailyQuests = table.freeze({
	{ id = "Drones", text = "Уничтожь 5 дронов", goal = 5, reward = "300 💰" },
	{ id = "Damage", text = "Нанеси 5 000 урона", goal = 5000, reward = "10 🔩" },
	{ id = "Capsules", text = "Открой 2 капсулы", goal = 2, reward = "1 ⚡" },
	{ id = "Duel", text = "Победи в дуэли 1v1", goal = 1, reward = "Боевая капсула" },
})

GameData.RebirthBonus = 0.5

return table.freeze(GameData)
