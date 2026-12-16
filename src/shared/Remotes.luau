--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

export type RemoteName = "ControlInput" | "MatchState" | "ImpactFX" | "SelectRobot" | "StartMatch" | "TapOut"

local REMOTES_FOLDER_NAME = "Remotes"

local NAMES: { [RemoteName]: RemoteName } = table.freeze({
	ControlInput = "ControlInput",
	MatchState = "MatchState",
	ImpactFX = "ImpactFX",
	SelectRobot = "SelectRobot",
	StartMatch = "StartMatch",
	TapOut = "TapOut",
})

local ALL_REMOTE_NAMES: { RemoteName } = {
	"ControlInput",
	"MatchState",
	"ImpactFX",
	"SelectRobot",
	"StartMatch",
	"TapOut",
}

local Remotes = {}
Remotes.NAMES = NAMES

function Remotes.initServer(): Folder
	assert(RunService:IsServer(), "Remotes.initServer() must only be called on the server")

	local existingFolder = ReplicatedStorage:FindFirstChild(REMOTES_FOLDER_NAME)
	local folder: Folder
	if existingFolder and existingFolder:IsA("Folder") then
		folder = existingFolder
	else
		local newFolder = Instance.new("Folder")
		newFolder.Name = REMOTES_FOLDER_NAME
		newFolder.Parent = ReplicatedStorage
		folder = newFolder
	end

	for _, name in ALL_REMOTE_NAMES do
		local existing = folder:FindFirstChild(name)
		if not existing then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
	end

	return folder
end

function Remotes.getEvent(name: RemoteName): RemoteEvent
	if RunService:IsServer() then
		local folder = Remotes.initServer()
		local remote = folder:FindFirstChild(name)
		assert(remote and remote:IsA("RemoteEvent"), `Missing RemoteEvent: {name}`)
		return remote
	end

	local folder = ReplicatedStorage:WaitForChild(REMOTES_FOLDER_NAME)
	local remote = folder:WaitForChild(name)
	assert(remote:IsA("RemoteEvent"), `Expected RemoteEvent for {name}`)
	return remote
end

return table.freeze(Remotes)
