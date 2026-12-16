--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local RobotCatalog = require(Shared:WaitForChild("RobotCatalog"))
local ArenaConfig = require(Shared:WaitForChild("ArenaConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local _matchStateEvent = Remotes.getEvent("MatchState")
local _defaultArena = ArenaConfig.getArenaConfig("expanded_obstacles")
local robotCount = #RobotCatalog.getAllRobots()

print(`[Client] {Config.GameName} v{Config.Version} ready ({robotCount} robots loaded)`)
