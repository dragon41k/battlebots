--!strict

export type GameConfig = {
	GameName: string,
	Version: string,
	MetersToStuds: number,
	MatchDurationSec: number,
	CountdownSec: number,
	KoThresholdSec: number,
	PinLimitSec: number,
	MaxMassKg: number,
	MaxEnergyJ: number,
	MaxDimXZ: number,
	MaxDimY: number,
}

local Config: GameConfig = {
	GameName = "BattleBots",
	Version = "0.1.0",
	MetersToStuds = 4,
	MatchDurationSec = 180,
	CountdownSec = 3,
	KoThresholdSec = 10,
	PinLimitSec = 10,
	MaxMassKg = 54.4,
	MaxEnergyJ = 10000,
	MaxDimXZ = 1.5,
	MaxDimY = 1.2,
}

return table.freeze(Config)
