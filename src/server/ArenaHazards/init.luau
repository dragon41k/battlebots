--!strict
-- ArenaHazards — создаёт и ведёт все ловушки арены. Только сервер.
-- MatchManager (ветка 2) будет вызывать setEnabled(true) на Fighting и setEnabled(false) на RoundOver.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ArenaConfig = require(ReplicatedStorage.Shared.ArenaConfig)
local ArenaBuilder = require(script.Parent.ArenaBuilder)
local HazardUtil = require(script.HazardUtil)
local Killsaw = require(script.Killsaw)
local Pulverizer = require(script.Pulverizer)
local WallScrew = require(script.WallScrew)

local ArenaHazards = {}

local hazards: { HazardUtil.Hazard } = {}
local enabled = false
local initialized = false

function ArenaHazards.init(arena: ArenaBuilder.ArenaRefs)
	assert(not initialized, "ArenaHazards.init уже вызван")
	initialized = true
	HazardUtil.setArena(arena)

	for i, position in ArenaConfig.Killsaw.Positions do
		table.insert(hazards, Killsaw.new(i, position, arena.Hazards))
	end
	for i, position in ArenaConfig.Pulverizer.Positions do
		table.insert(hazards, Pulverizer.new(i, position, arena.Hazards))
	end
	for i, position in ArenaConfig.WallScrew.Positions do
		table.insert(hazards, WallScrew.new(i, position, arena.Hazards))
	end

	RunService.Heartbeat:Connect(function(dt: number)
		if not enabled then
			return
		end
		local now = os.clock()
		for _, hazard in hazards do
			hazard.update(dt, now)
		end
	end)
end

function ArenaHazards.setEnabled(value: boolean)
	if value == enabled then
		return
	end
	enabled = value
	local now = os.clock()
	for _, hazard in hazards do
		if value then
			hazard.start(now)
		else
			hazard.stop()
		end
	end
	print(`[Hazards] {if value then "ON" else "OFF"}`)
end

function ArenaHazards.isEnabled(): boolean
	return enabled
end

return ArenaHazards
