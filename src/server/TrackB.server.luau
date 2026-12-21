--!strict
-- TrackB (сервер): точка входа Трека Б — карта «MECHA CLASH», свет, катапульты, бочки, доски рекордов.
-- Отдельный Script, чтобы не трогать общий init.server.luau (Трек А).

local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("TrackB"):WaitForChild("Net"))

local ServerRoot = script.Parent
local MechaMap = require(ServerRoot:WaitForChild("MechaMap"))
local Systems = ServerRoot:WaitForChild("TrackBSystems")
local Travel = require(Systems:WaitForChild("Travel"))
local Barrels = require(Systems:WaitForChild("Barrels"))
local Boards = require(Systems:WaitForChild("Boards"))
local Events = require(Systems:WaitForChild("Events"))
local Duel = require(Systems:WaitForChild("Duel"))

Net.init()

-- Публичный контракт для других треков: ServerStorage.TrackBEvents.KillFeed:Fire(killerName, victimName, colorHex?)
local events = ServerStorage:FindFirstChild("TrackBEvents") or Instance.new("Folder")
events.Name = "TrackBEvents"
events.Parent = ServerStorage
local function bindable(name: string): BindableEvent
	local e = events:FindFirstChild(name)
	if e and e:IsA("BindableEvent") then
		return e
	end
	local n = Instance.new("BindableEvent")
	n.Name = name
	n.Parent = events
	return n
end
local killFeed = bindable("KillFeed")
-- EventReward:Fire(player, eventId, place) — награды за события (слушает экономика)
local eventReward = bindable("EventReward")
-- UIRequest:Fire(player, action, arg) — действия из меню; экономика ставит events:SetAttribute("EconomyBound", true)
local uiRequest = bindable("UIRequest")

-- группы звука (громкость каждой настраивается в меню)
for name, volume in { Music = 0.45, SFX = 0.8, UI = 0.6 } do
	if not SoundService:FindFirstChild(name) then
		local g = Instance.new("SoundGroup")
		g.Name = name
		g.Volume = volume
		g.Parent = SoundService
	end
end

local UI_ACTIONS: { [string]: boolean } = {
	OpenCapsule = true,
	Equip = true,
	CraftAll = true,
	ClaimQuest = true,
	ClaimPlaytime = true,
	DuelQueue = true,
	DuelLeave = true,
	Rebirth = true,
}
Net.event("UIRequest").OnServerEvent:Connect(function(player: Player, action: any, arg: any)
	if typeof(action) ~= "string" or not UI_ACTIONS[action] then
		return
	end
	if arg ~= nil and typeof(arg) ~= "string" and typeof(arg) ~= "number" then
		return
	end
	if not Net.allow(player, "UIRequest", 0.3) then
		return
	end
	-- дуэли — логика матча Трека Б, остальное — экономика
	if action == "DuelQueue" or action == "DuelLeave" then
		Duel.request(player, action)
	elseif events:GetAttribute("EconomyBound") == true then
		uiRequest:Fire(player, action, arg)
	else
		Net.event("Notify"):FireClient(player, "Раздел заработает после подключения экономики", "info")
	end
end)
;(killFeed :: BindableEvent).Event:Connect(function(killer: any, victim: any, color: any)
	if typeof(killer) == "string" and typeof(victim) == "string" then
		Net.event("KillFeed"):FireAllClients(killer, victim, if typeof(color) == "string" then color else "#FF8219")
	end
end)

-- игроки появляются в Хабе, пока карта строится — ждём её готовности
Players.CharacterAutoLoads = false
MechaMap.build()
Travel.start()
Barrels.start()
Boards.start()
Events.start(eventReward)
Duel.start()

local function spawnPlayer(player: Player)
	if not player.Character then
		local ok, err = pcall(function()
			player:LoadCharacter()
		end)
		if not ok then
			warn("[TrackB] не удалось заспавнить", player.Name, err)
		end
	end
end
Players.CharacterAutoLoads = true
for _, p in Players:GetPlayers() do
	task.spawn(spawnPlayer, p)
end

local _ = ServerScriptService
print("[TrackB] Сервер Трека Б запущен")
