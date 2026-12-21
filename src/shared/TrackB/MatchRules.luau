--!strict
-- MatchRules (Трек Б): правила матча. Длительности берутся из общего Config (Трек А / фундамент),
-- здесь — только то, что относится к арене, судьям и очереди.

local Shared = script.Parent.Parent
local Config = require(Shared:WaitForChild("Config")) :: any

local MatchRules = {}

MatchRules.IntroSec = 5 -- представление бойцов
MatchRules.CountdownSec = Config.CountdownSec or 3 -- светофор красный → жёлтый → зелёный
MatchRules.DurationSec = Config.MatchDurationSec or 180
MatchRules.KoSec = Config.KoThresholdSec or 10 -- столько секунд без движения = нокаут
MatchRules.KoShowAfterSec = 2 -- через сколько секунд неподвижности показывать отсчёт
MatchRules.PinLimitSec = Config.PinLimitSec or 10
MatchRules.ResultSec = 9
MatchRules.ExhibitionSec = 75 -- показательный бой ботов, пока никто не встал в очередь
MatchRules.IdleBeforeExhibitionSec = 12
MatchRules.TapOutConfirmSec = 2.5

-- неподвижность: за окно 0.5 с робот сместился меньше, чем на столько стадов
MatchRules.ImmobileWindowSec = 0.5
MatchRules.ImmobileStuds = 0.45
MatchRules.ContactStuds = 9 -- ближе этого центры роботов = контакт (прижатие)

-- судьи: 3 судьи, у каждого 11 очков (урон 5, агрессия 3, контроль 3) — итого 33, ничьей не бывает
MatchRules.Judges = 3
MatchRules.Points = table.freeze({ damage = 5, aggression = 3, control = 3 })

MatchRules.Difficulties = table.freeze({ "easy", "normal", "pro" })
MatchRules.DifficultyNames = table.freeze({ easy = "Лёгкий", normal = "Средний", pro = "Профи" })

MatchRules.ReasonText = table.freeze({
	ko = "Нокаут",
	immobile = "Нокаут: 10 секунд без движения",
	out = "Вылет с арены",
	decision = "Решение судей",
	tapout = "Соперник сдался",
	left = "Соперник покинул игру",
	aborted = "Бой остановлен",
})

return table.freeze(MatchRules)
