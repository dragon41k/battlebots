--!strict
-- Events (Трек Б): цикл событий арены.
--   «👑 ЦАРЬ ГОРЫ» — удерживай кольцо Реактора в одиночку: +1 очко в секунду, вдвоём зона оспаривается.
--   «💥 ЭНЕРГО-ШТОРМ» — энерго-бочки Плазменного Полигона возрождаются за 4 с.
-- Состояние для HUD — атрибуты Workspace: EventName, EventColor, EventEndsAt, EventInfo, EventNextName, EventNextAt.
-- Награды здесь не начисляются (экономика — общий модуль): места 1–3 уходят в
-- ServerStorage.TrackBEvents.EventReward:Fire(player, eventId, place).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local TrackB = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TrackB")
local MapConfig = require(TrackB:WaitForChild("MapConfig"))
local Net = require(TrackB:WaitForChild("Net"))

local Barrels = require(script.Parent.Barrels)

local P = MapConfig.Palette

local Events = {}

local INTERMISSION = 75
local STORM_RESPAWN = 4

type EventDef = { id: string, name: string, color: Color3, duration: number }
local EVENTS: { EventDef } = {
	{ id = "Koth", name = "👑 ЦАРЬ ГОРЫ", color = P.Gold, duration = 120 },
	{ id = "Storm", name = "💥 ЭНЕРГО-ШТОРМ", color = P.Orange, duration = 90 },
}

local reward: BindableEvent

local function notifyAll(text: string, kind: string)
	Net.event("Notify"):FireAllClients(text, kind)
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function captureZone(): (BasePart?, number)
	for _, z in CollectionService:GetTagged("CaptureZone") do
		if z:IsA("BasePart") then
			local r = z:GetAttribute("Radius")
			return z, if typeof(r) == "number" then r else 40
		end
	end
	return nil, 0
end

local function ringColor(zone: BasePart, color: Color3)
	local ring = zone.Parent
	if not ring then
		return
	end
	for _, d in ring:GetDescendants() do
		if d:IsA("BasePart") and d.Material == Enum.Material.Neon and d.Color ~= color then
			d.Color = color
		end
	end
end

local function playersInZone(center: Vector3, radius: number): { Player }
	local list: { Player } = {}
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if hum and hum.Health > 0 and root and root:IsA("BasePart") then
			local off = root.Position - center
			if Vector3.new(off.X, 0, off.Z).Magnitude <= radius and off.Y > -6 and off.Y < 24 then
				table.insert(list, p)
			end
		end
	end
	return list
end

local function runKoth(endsAt: number)
	local zone, radius = captureZone()
	if not zone then
		warn("[TrackB] Царь горы: нет зоны CaptureZone")
		task.wait(math.max(0, endsAt - now()))
		return
	end
	local center = Vector3.new(zone.Position.X, MapConfig.Zones.Reactor.center.Y, zone.Position.Z)
	local score: { [Player]: number } = {}
	while now() < endsAt do
		local inside = playersInZone(center, radius)
		local info: string
		if #inside == 1 then
			local p = inside[1]
			local s = (score[p] or 0) + 1
			score[p] = s
			p:SetAttribute("KothScore", s)
			ringColor(zone, P.Gold)
			info = `Держит: {p.DisplayName} · {s} очк.`
		elseif #inside > 1 then
			ringColor(zone, P.Red)
			info = `Оспаривается! В кольце: {#inside}`
		else
			ringColor(zone, P.Cyan)
			info = "Реактор свободен — займи кольцо!"
		end
		local leader: Player? = nil
		local best = 0
		for p, s in score do
			if p.Parent and s > best then
				leader, best = p, s
			end
		end
		if leader and not (#inside == 1 and inside[1] == leader) then
			info ..= ` · Лидер: {leader.DisplayName} ({best})`
		end
		Workspace:SetAttribute("EventInfo", info)
		task.wait(1)
	end
	ringColor(zone, P.Cyan)

	type Entry = { player: Player, score: number }
	local ranking: { Entry } = {}
	for p, s in score do
		p:SetAttribute("KothScore", nil)
		if p.Parent then
			table.insert(ranking, { player = p, score = s })
		end
	end
	table.sort(ranking, function(a: Entry, b: Entry): boolean
		return a.score > b.score
	end)
	for i, e in ranking do
		if i <= 3 then
			reward:Fire(e.player, "Koth", i)
		end
	end
	local top = ranking[1]
	if top then
		local wins = top.player:GetAttribute("KothWins")
		top.player:SetAttribute("KothWins", (if typeof(wins) == "number" then wins else 0) + 1)
		notifyAll(`👑 Царь горы — {top.player.DisplayName} ({top.score} очк.)!`, "good")
	else
		notifyAll("Царь горы: никто не удержал Реактор", "info")
	end
end

local function runStorm(endsAt: number)
	Barrels.setRespawnSeconds(STORM_RESPAWN)
	Workspace:SetAttribute("EventInfo", `Бочки Плазменного Полигона возрождаются за {STORM_RESPAWN} с — взрывай!`)
	task.wait(math.max(0, endsAt - now()))
	Barrels.setRespawnSeconds(MapConfig.Barrel.RespawnSeconds)
	notifyAll("Энерго-шторм стих", "info")
end

local function clear()
	for _, k in { "EventName", "EventColor", "EventEndsAt", "EventInfo" } do
		Workspace:SetAttribute(k, nil)
	end
end

function Events.start(rewardEvent: BindableEvent)
	reward = rewardEvent
	task.spawn(function()
		local i = 0
		while true do
			i = i % #EVENTS + 1
			local ev = EVENTS[i]
			clear()
			Workspace:SetAttribute("EventNextName", ev.name)
			Workspace:SetAttribute("EventNextAt", now() + INTERMISSION)
			task.wait(INTERMISSION)

			local endsAt = now() + ev.duration
			Workspace:SetAttribute("EventNextName", nil)
			Workspace:SetAttribute("EventNextAt", nil)
			Workspace:SetAttribute("EventName", ev.name)
			Workspace:SetAttribute("EventColor", ev.color)
			Workspace:SetAttribute("EventEndsAt", endsAt)
			notifyAll(`Началось событие: {ev.name}!`, "warn")
			local ok, err = pcall(function()
				if ev.id == "Koth" then
					runKoth(endsAt)
				else
					runStorm(endsAt)
				end
			end)
			if not ok then
				warn("[TrackB] событие", ev.id, "упало:", err)
				Barrels.setRespawnSeconds(MapConfig.Barrel.RespawnSeconds)
			end
		end
	end)
end

return Events
