--!strict

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

export type ArenaPillarSpec = {
	x: number,
	z: number,
	radius: number,
	height: number,
}

export type ArenaSawSpec = {
	x: number,
	z: number,
	radius: number,
}

export type ArenaDeflectorSpec = {
	x: number,
	z: number,
	w: number,
	h: number,
	d: number,
}

export type ArenaRampSpec = {
	halfBottom: number,
	halfTop: number,
	height: number,
}

export type ArenaSpec = {
	id: Types.ArenaId,
	halfSize: number,
	height: number,
	cornerOffset: number,
	boothZ: number,
	overheadY: number,
	hasObstacles: boolean,
	ramp: ArenaRampSpec?,
	pillars: { ArenaPillarSpec },
	deflectors: { ArenaDeflectorSpec },
	floorSaws: { ArenaSawSpec },
}

local KSTU_OFFICIAL: ArenaSpec = {
	id = "kstu_official",
	halfSize = 4.0,
	height = 4.0,
	cornerOffset = 2.85,
	boothZ = 5.85,
	overheadY = 7.6,
	hasObstacles = false,
	ramp = nil,
	pillars = {},
	deflectors = {},
	floorSaws = {},
}

local EXPANDED_OBSTACLES: ArenaSpec = {
	id = "expanded_obstacles",
	halfSize = 6.0,
	height = 4.8,
	cornerOffset = 4.65,
	boothZ = 7.85,
	overheadY = 11.2,
	hasObstacles = true,
	ramp = { halfBottom = 0.95, halfTop = 0.36, height = 0.19 },
	pillars = {
		{ x = -2.45, z = -2.45, radius = 0.42, height = 0.65 },
		{ x = 2.45, z = -2.45, radius = 0.42, height = 0.65 },
		{ x = -2.45, z = 2.45, radius = 0.42, height = 0.65 },
		{ x = 2.45, z = 2.45, radius = 0.42, height = 0.65 },
	},
	deflectors = {
		{ x = -5.55, z = 0, w = 0.85, h = 0.55, d = 1.75 },
		{ x = 5.55, z = 0, w = 0.85, h = 0.55, d = 1.75 },
	},
	floorSaws = {
		{ x = 0, z = -3.35, radius = 0.50 },
		{ x = 0, z = 3.35, radius = 0.50 },
	},
}

local ArenaConfig = {}

function ArenaConfig.toStuds(meters: number): number
	return meters * Config.MetersToStuds
end

function ArenaConfig.getArenaConfig(id: Types.ArenaId): ArenaSpec
	if id == "kstu_official" then
		return KSTU_OFFICIAL
	end
	return EXPANDED_OBSTACLES
end

function ArenaConfig.getStartPosition(arenaId: Types.ArenaId, slot: Types.SlotId): (Vector3, number)
	local spec = ArenaConfig.getArenaConfig(arenaId)
	local offsetStuds = ArenaConfig.toStuds(spec.cornerOffset)

	local x = -offsetStuds
	local z = -offsetStuds
	if slot == "blue" then
		x = offsetStuds
		z = offsetStuds
	elseif slot == "green" then
		x = -offsetStuds
		z = offsetStuds
	elseif slot == "yellow" then
		x = offsetStuds
		z = -offsetStuds
	end

	-- Yaw in radians around Y axis facing arena center (0, 0, 0)
	local yawRad = math.atan2(-x, -z)
	return Vector3.new(x, 0, z), yawRad
end

return table.freeze(ArenaConfig)
