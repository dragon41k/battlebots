--!strict
-- Duel (Трек Б): дуэли 1v1 в Куполе Дуэлей.
-- Очередь — из меню «Дуэль» (UIRequest DuelQueue / DuelLeave). Как только в очереди двое живых игроков,
-- сервер переносит их внутрь купола на противоположные края, держит 3 с отсчёта и даёт 90 с на бой.
-- Победа: соперник погиб, вышел из игры или покинул купол. По таймауту — ничья.
-- Победителю +1 к атрибуту DuelWins (доска «ПОБЕДЫ 1v1» в Хабе). Урон наносит боевая система (Трек А).
-- Атрибуты игрока для интерфейса: DuelQueued (в очереди), InDuel (в бою — «В ХАБ» заблокирован).

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local TrackB = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TrackB")
local MapConfig = require(TrackB:WaitForChild("MapConfig"))
local Net = require(TrackB:WaitForChild("Net"))

local Travel = require(script.Parent.Travel)

local Duel = {}

local COUNTDOWN = 3
local FIGHT_SECONDS = 90
local SPAWN_OFFSET = 14
local WIN_COLOR = "#FFD232"

local queue: { Player } = {}
local busy = false -- в куполе идёт бой (один ринг на сервер)

local zone = MapConfig.Zones.Duel

local function notify(player: Player, text: string, kind: string)
	Net.event("Notify"):FireClient(player, text, kind)
end

local function humanoidOf(player: Player): (Humanoid?, BasePart?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and hum.Health > 0 and root and root:IsA("BasePart") then
		return hum, root
	end
	return nil, nil
end

local function removeFromQueue(player: Player)
	local i = table.find(queue, player)
	if i then
		table.remove(queue, i)
	end
	player:SetAttribute("DuelQueued", nil)
end

local function insideDome(root: BasePart): boolean
	local off = root.Position - zone.center
	return Vector3.new(off.X, 0, off.Z).Magnitude <= zone.radius and off.Y < 16
end

local function addWin(player: Player)
	local v = player:GetAttribute("DuelWins")
	player:SetAttribute("DuelWins", (if typeof(v) == "number" then v else 0) + 1)
end

local function finish(a: Player, b: Player, winner: Player?)
	for _, p in { a, b } do
		p:SetAttribute("InDuel", nil)
		local _, root = humanoidOf(p)
		if root then
			root.Anchored = false
		end
	end
	if winner then
		local loser = if winner == a then b else a
		addWin(winner)
		Net.event("KillFeed"):FireAllClients(winner.DisplayName, loser.DisplayName .. " (дуэль)", WIN_COLOR)
		notify(winner, "🏆 ПОБЕДА В ДУЭЛИ!", "good")
		if loser.Parent then
			notify(loser, "Поражение в дуэли — реванш в меню «Дуэль»", "info")
		end
		task.delay(3, function()
			if winner.Parent and humanoidOf(winner) then
				Travel.teleportToHub(winner)
			end
		end)
	else
		for _, p in { a, b } do
			if p.Parent then
				notify(p, "Ничья — время дуэли вышло", "info")
				Travel.teleportToHub(p)
			end
		end
	end
	busy = false
end

local function fight(a: Player, b: Player)
	busy = true
	local c = zone.center
	local spots = {
		CFrame.lookAt(c + Vector3.new(-SPAWN_OFFSET, 4, 0), c + Vector3.new(0, 4, 0)),
		CFrame.lookAt(c + Vector3.new(SPAWN_OFFSET, 4, 0), c + Vector3.new(0, 4, 0)),
	}
	for i, p in { a, b } do
		removeFromQueue(p)
		p:SetAttribute("InDuel", true)
		p:SetAttribute("LastCombatAt", Workspace:GetServerTimeNow())
		local char = p.Character
		if char then
			char:PivotTo(spots[i])
		end
		local _, root = humanoidOf(p)
		if root then
			root.Anchored = true
		end
		notify(p, `⚔ Дуэль: {a.DisplayName} против {b.DisplayName}! Старт через {COUNTDOWN}…`, "warn")
	end
	task.wait(COUNTDOWN)
	for _, p in { a, b } do
		local _, root = humanoidOf(p)
		if root then
			root.Anchored = false
		end
		if p.Parent then
			notify(p, "БОЙ!", "warn")
		end
	end

	local deadline = os.clock() + FIGHT_SECONDS
	while os.clock() < deadline do
		local aAlive = a.Parent ~= nil and humanoidOf(a) ~= nil
		local bAlive = b.Parent ~= nil and humanoidOf(b) ~= nil
		-- вышел за купол (баг физики, телепорт) — засчитываем поражение
		local _, ra = humanoidOf(a)
		local _, rb = humanoidOf(b)
		if aAlive and ra and not insideDome(ra) then
			aAlive = false
		end
		if bAlive and rb and not insideDome(rb) then
			bAlive = false
		end
		if not aAlive or not bAlive then
			local winner: Player? = if aAlive and not bAlive then a elseif bAlive and not aAlive then b else nil
			finish(a, b, winner)
			return
		end
		for _, p in { a, b } do
			p:SetAttribute("LastCombatAt", Workspace:GetServerTimeNow())
		end
		task.wait(0.25)
	end
	finish(a, b, nil)
end

local function tryStart()
	if busy then
		return
	end
	-- убрать из очереди тех, кто вышел или сейчас летит/мертв
	local ready: { Player } = {}
	for _, p in queue do
		if p.Parent and humanoidOf(p) and not Travel.isFlying(p) then
			table.insert(ready, p)
		end
	end
	if #ready >= 2 then
		local a, b = ready[1], ready[2]
		task.spawn(function()
			local ok, err = pcall(fight, a, b)
			if not ok then
				warn("[TrackB] дуэль прервана:", err)
				finish(a, b, nil)
			end
		end)
	end
end

function Duel.request(player: Player, action: string)
	if action == "DuelQueue" then
		if player:GetAttribute("InDuel") == true or table.find(queue, player) then
			return
		end
		table.insert(queue, player)
		player:SetAttribute("DuelQueued", true)
		notify(player, `В очереди на дуэль: {#queue}`, "info")
		tryStart()
	elseif action == "DuelLeave" then
		removeFromQueue(player)
		notify(player, "Ты покинул очередь дуэлей", "info")
	end
end

function Duel.start()
	Players.PlayerRemoving:Connect(removeFromQueue)
	task.spawn(function()
		while true do
			task.wait(2)
			tryStart()
		end
	end)
end

return Duel
