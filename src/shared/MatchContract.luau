--!strict
-- MatchContract — контракт между Треком А (боты) и Треком Б (арена/матч).
--
-- Как Трек Б видит любого бота:
--   * Model в Workspace с тегом CollectionService "BattleBot" и заданным PrimaryPart.
--   * Атрибуты на модели:
--       OwnerUserId: number   — UserId пилота (0 для NPC/тестового бота)
--       Team: "Red" | "Blue"
--       Health: number, MaxHealth: number
--       IsImmobilized: boolean — опционально, если у бота сломаны колёса
--   * Урон от ловушек: сервер уменьшает атрибут Health (не ниже 0) и даёт импульс PrimaryPart.
--     Если бот принадлежит клиенту (network owner = игрок), импульс лучше применить у владельца:
--     подпишитесь на BotRegistry.HazardHit (src/server/BotRegistry.luau).

export type Team = "Red" | "Blue"

export type Phase = "Waiting" | "Countdown" | "Fighting" | "RoundOver"

export type HazardName = "Killsaw" | "Pulverizer" | "WallScrew"

-- Все визуальные события идут клиентам через один RemoteEvent "BattleFx".
export type FxEvent =
	{ kind: "Sparks", position: Vector3, normal: Vector3, intensity: number }
	| { kind: "PulverizerSlam", position: Vector3 }
	| { kind: "HazardTelegraph", hazard: HazardName, position: Vector3, duration: number }
	| { kind: "KOExplosion", position: Vector3, winnerTeam: Team }

local MatchContract = {
	BotTag = "BattleBot",

	Attributes = {
		OwnerUserId = "OwnerUserId",
		Team = "Team",
		Health = "Health",
		MaxHealth = "MaxHealth",
		IsImmobilized = "IsImmobilized",
	},

	RemotesFolderName = "BattleBotsRemotes",
	Remotes = {
		BattleFx = "BattleFx",
	},
}

return MatchContract
