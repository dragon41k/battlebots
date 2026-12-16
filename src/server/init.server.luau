--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local RobotCatalog = require(Shared:WaitForChild("RobotCatalog"))
local ArenaConfig = require(Shared:WaitForChild("ArenaConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

Remotes.initServer()

local robotCount = #RobotCatalog.getAllRobots()
local defaultArena = ArenaConfig.getArenaConfig("expanded_obstacles")
local arenaSpanStuds = ArenaConfig.toStuds(defaultArena.halfSize * 2)

print(
	`[Server] {Config.GameName} v{Config.Version} initialized ({robotCount} robots, default arena {arenaSpanStuds}x{arenaSpanStuds} studs)`
)
