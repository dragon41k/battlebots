--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ArenaConfig = require(ReplicatedStorage.Shared.ArenaConfig)
local Config = require(ReplicatedStorage.Shared.Config)
local ArenaBuilder = require(script.ArenaBuilder)
local ArenaHazards = require(script.ArenaHazards)
local DummyBots = require(script.DummyBots)

print(`[Server] {Config.GameName} v{Config.Version} initialized`)

-- Трек Б: арена и ловушки.
local arena = ArenaBuilder.build()
ArenaHazards.init(arena)

-- Временно, до MatchManager (ветка 2): в Studio ловушки работают всегда + тестовые болванки.
if RunService:IsStudio() and ArenaConfig.Dev.HazardsAlwaysOnInStudio then
	if ArenaConfig.Dev.SpawnDummyBotsWhenEmpty then
		DummyBots.spawnPairIfEmpty()
	end
	ArenaHazards.setEnabled(true)
end
