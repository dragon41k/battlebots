--!strict
-- Net (Трек Б): собственные RemoteEvent'ы Трека Б в ReplicatedStorage.TrackBRemotes.
-- Общие события Трека А (ControlInput, MatchState, ImpactFX, SelectRobot, TapOut) остаются в Shared/Remotes.
--   Queue   (клиент → сервер)  { action = "join" | "leave", mode = "ai" | "pvp", arena, difficulty }
--   Preview (клиент → сервер)  robotId — собрать модель для витрины выбора робота
--   Notify  (сервер → клиент)  text, kind ("info" | "good" | "warn")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER = "TrackBRemotes"
local NAMES = { "Queue", "Preview", "Notify" }

local Net = {}

function Net.init(): Folder
	assert(RunService:IsServer(), "Net.init — только на сервере")
	local folder = ReplicatedStorage:FindFirstChild(FOLDER)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER
		folder.Parent = ReplicatedStorage
	end
	for _, name in NAMES do
		if not folder:FindFirstChild(name) then
			local e = Instance.new("RemoteEvent")
			e.Name = name
			e.Parent = folder
		end
	end
	return folder :: Folder
end

function Net.event(name: string): RemoteEvent
	if RunService:IsServer() then
		return Net.init():FindFirstChild(name) :: RemoteEvent
	end
	return ReplicatedStorage:WaitForChild(FOLDER):WaitForChild(name) :: RemoteEvent
end

-- простой ограничитель частоты запросов на игрока
local last: { [Player]: { [string]: number } } = {}
function Net.allow(player: Player, key: string, interval: number): boolean
	local now = os.clock()
	local t = last[player]
	if not t then
		t = {}
		last[player] = t
	end
	if t[key] and now - t[key] < interval then
		return false
	end
	t[key] = now
	return true
end

function Net.forget(player: Player)
	last[player] = nil
end

return Net
