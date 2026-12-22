--!strict

export type WeaponType =
	"vert_spinner"
	| "horiz_spinner"
	| "flipper"
	| "wedge"
	| "hammer"
	| "hammersaw"
	| "crusher"
	| "lifter"
	| "flamethrower"
	| "dash_ram"
	| "lifter_spinner"
	| "punch_drum"

export type RobotWeightClass = "light" | "medium" | "heavy"

export type ArenaId = "expanded_obstacles" | "kstu_official"

export type GameMode = "training" | "ai" | "pvp"

export type CameraMode = "booth1" | "booth2" | "overhead" | "corner" | "chase" | "free"

export type MixerMode = "arcade" | "tank"

export type SignalLightState = "red" | "yellow" | "green"

export type SlotId = "red" | "blue" | "green" | "yellow"

export type MatchPhase = "menu" | "countdown" | "fighting" | "paused" | "finished"

export type RosterEntry = {
	slot: SlotId,
	robotId: string,
}

export type RobotDimensions = {
	width: number,
	length: number,
	height: number,
}

export type RobotSpec = {
	id: string,
	name: string,
	subtitle: string,
	weaponType: WeaponType,
	modelName: string,
	massKg: number,
	dimensions: RobotDimensions,
	maxSpeedMps: number,
	driveForceN: number,
	turnTorqueNm: number,
	weaponInertiaKgM2: number,
	weaponMaxRpm: number,
	weaponSpinUpSec: number,
	weaponCoastDownSec: number,
	flipperImpulseNs: number,
	maxHp: number,
	accentColor: Color3,
	fullBody360: boolean?,
	weightClass: RobotWeightClass?,
	weaponCooldownSec: number?,
	weaponDamage: number?,
	maxEnergyJ: number?,
	omniDrive: boolean?,
	highClearance: boolean?,
	recoilScale: number?,
	gyroScale: number?,
}

export type ControlInput = {
	throttle: number,
	steer: number,
	strafe: number?,
	weapon: number,
	boost: boolean?,
	srimech: boolean?,
	invertDrive: boolean,
	failsafe: boolean,
}

export type RobotTelemetry = {
	id: SlotId,
	name: string,
	hp: number,
	maxHp: number,
	speedMps: number,
	weaponRpm: number,
	weaponMaxRpm: number,
	weaponEnergyJ: number,
	weaponActive: boolean,
	inverted: boolean,
	failsafe: boolean,
	eliminated: boolean,
	immobilizedSec: number,
	pinningSec: number,
	damageDealt: number,
	controlSec: number,
	aggressionHits: number,
}

export type JudgeBreakdown = {
	judgeIndex: number,
	redDamage: number,
	blueDamage: number,
	redControl: number,
	blueControl: number,
	redAggression: number,
	blueAggression: number,
}

export type MatchResult = {
	winner: SlotId | "draw",
	reason: string,
	judges: { JudgeBreakdown }?,
	redTotal: number?,
	blueTotal: number?,
}

export type MatchHudState = {
	phase: MatchPhase,
	mode: GameMode,
	signalLight: SignalLightState,
	countdownValue: number,
	remainingSec: number,
	activeSlots: { SlotId },
	koTarget: SlotId?,
	koCountdownSec: number,
	pinHolder: SlotId?,
	pinSec: number,
	pinWarnings: { [SlotId]: number },
	robots: { [SlotId]: RobotTelemetry },
	result: MatchResult?,
}

export type ImpactEvent = {
	position: Vector3,
	energyJ: number,
	attacker: SlotId | "wall" | "hazard",
	defender: SlotId | "prop" | "wall",
}

local ALL_SLOTS: { SlotId } = table.freeze({ "red", "blue", "green", "yellow" })

local SLOT_LABELS: { [SlotId]: string } = table.freeze({
	red = "Красный",
	blue = "Синий",
	green = "Зелёный",
	yellow = "Жёлтый",
})

local SLOT_COLORS: { [SlotId]: Color3 } = table.freeze({
	red = Color3.fromHex("#ef4444"),
	blue = Color3.fromHex("#3b82f6"),
	green = Color3.fromHex("#22c55e"),
	yellow = Color3.fromHex("#eab308"),
})

local Types = {
	ALL_SLOTS = ALL_SLOTS,
	SLOT_LABELS = SLOT_LABELS,
	SLOT_COLORS = SLOT_COLORS,
}

return table.freeze(Types)
