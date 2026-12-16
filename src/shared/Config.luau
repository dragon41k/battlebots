--!strict

export type GameConfig = {
	GameName: string,
	Version: string,
}

local Config: GameConfig = {
	GameName = "BattleBots",
	Version = "0.1.0",
}

return Config
