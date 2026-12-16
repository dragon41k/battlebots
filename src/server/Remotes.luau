--!strict
-- Remotes — создаёт сетевые объекты Трека Б в ReplicatedStorage (один раз, при первом require).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchContract = require(ReplicatedStorage.Shared.MatchContract)

local folder = Instance.new("Folder")
folder.Name = MatchContract.RemotesFolderName

local battleFx = Instance.new("RemoteEvent")
battleFx.Name = MatchContract.Remotes.BattleFx
battleFx.Parent = folder

folder.Parent = ReplicatedStorage

local Remotes = {
	BattleFx = battleFx,
}

return Remotes
