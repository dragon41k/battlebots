--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

print(`[Server] {Config.GameName} v{Config.Version} initialized`)
