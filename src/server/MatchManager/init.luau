--!strict
-- MatchManager (Трек Б): очередь и ход матча.
--   idle → intro (представление бойцов) → countdown (светофор) → fighting (3 мин) → finished (итог) → idle
-- Нокаут: HP = 0, вылет с арены или 10 с без движения. Не добили — решение 3 судей.
-- Пока очередь пуста — показательный бой двух ботов, чтобы на арене всегда что-то происходило.
-- Роботы, их физика, урон и ИИ — модули Трека А (RobotPhysics, BotAI), мы только вызываем их API.
-- Само наличие этого модуля (Server.MatchManager) выключает песочницу Трека А (TrackASandbox).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes")) :: any
local RobotCatalog = require(Shared:WaitForChild("RobotCatalog")) :: any
local ArenaConfig = require(Shared:WaitForChild("ArenaConfig")) :: any
local TB = Shared:WaitForChild("TrackB")
local Rules = require(TB:WaitForChild("MatchRules"))
local Venue = require(TB:WaitForChild("Venue"))
local Net = require(TB:WaitForChild("Net"))

local Server = script.Parent
local TrackBArena = require(Server:WaitForChild("TrackBArena"))
local Tracker = require(script:WaitForChild("Tracker"))
local Judges = require(script:WaitForChild("Judges"))

local MatchManager = {}

type Pilot = {
	slot: string,
	player: Player?,
	robotId: string,
	difficulty: string,
	ai: any,
	name: string,
}
type Entry = { player: Player, mode: string, arenaId: string, difficulty: string, joinedAt: number }

local ZERO_INPUT = {
	throttle = 0,
	steer = 0,
	strafe = 0,
	weapon = 0,
	boost = false,
	srimech = false,
	invertDrive = false,
	failsafe = false,
}

local physics: any = nil
local BotAI: any = nil
local available = false

local stage = "idle" -- idle | intro | countdown | fighting | finished
local stageEndsAt = 0
local fightStartedAt = 0
local idleSince = os.clock()
local mode = "ai" -- ai | pvp | exhibition
local arenaId = "kstu_official"
local pilots: { [string]: Pilot } = {}
local tracks: { [string]: Tracker.Track } = {}
local queue: { Entry } = {}
local inputs: { [Player]: any } = {}
local tapOutAt: { [Player]: number } = {}
local result: any = nil
local leftAtFinish = 0 -- сколько оставалось на часах, когда бой закончился (для табло итога)
local koSlot: string? = nil
local koLeft = 0
local lastBroadcast = 0
local lastBoards = 0

local matchStateRemote: RemoteEvent
local impactRemote: RemoteEvent
local notifyRemote: RemoteEvent

local function other(slot: string): string
	return if slot == "red" then "blue" else "red"
end

local function notify(player: Player?, text: string, kind: string?)
	if player then
		notifyRemote:FireClient(player, text, kind or "info")
	else
		notifyRemote:FireAllClients(text, kind or "info")
	end
end

local function isValidRobot(id: any): boolean
	if typeof(id) ~= "string" then
		return false
	end
	for _, spec in RobotCatalog.getAllRobots() do
		if spec.id == id then
			return true
		end
	end
	return false
end

local function robotName(id: string): string
	return RobotCatalog.getRobotSpecById(id).name
end

local function randomRobot(except: string?): string
	local all = RobotCatalog.getAllRobots()
	for _ = 1, 10 do
		local spec = all[math.random(1, #all)]
		if spec.id ~= except then
			return spec.id
		end
	end
	return all[1].id
end

local function isArena(id: any): boolean
	return table.find(Venue.ArenaOrder, id) ~= nil
end

local function isPilot(player: Player): string?
	for slot, p in pilots do
		if p.player == player then
			return slot
		end
	end
	return nil
end

local function inMatch(): boolean
	return stage == "intro" or stage == "countdown" or stage == "fighting"
end

local function stat(player: Player, name: string): IntValue?
	local ls = player:FindFirstChild("leaderstats")
	local v = ls and ls:FindFirstChild(name)
	return if v and v:IsA("IntValue") then v else nil
end

-- ── пилоты в будке ───────────────────────────────────────────────────────────

local function rootOf(player: Player): BasePart?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function placePilot(player: Player, slot: string)
	local info = TrackBArena.current()
	local root = rootOf(player)
	if not (info and root and player.Character) then
		return
	end
	local cf = info.pilotCFrame[slot]
	if cf then
		root.Anchored = true
		player.Character:PivotTo(cf)
	end
end

local function releasePilot(player: Player)
	player:SetAttribute("TrackBSlot", nil)
	local root = rootOf(player)
	if root and player.Character then
		root.Anchored = false
		local spawn = Venue.Pits.spawn
		player.Character:PivotTo(CFrame.new(spawn + Vector3.new(math.random(-6, 6), 3.5, math.random(-8, -3))))
	end
end

-- ── очередь ──────────────────────────────────────────────────────────────────

local function queueIndex(player: Player): number?
	for i, e in queue do
		if e.player == player then
			return i
		end
	end
	return nil
end

local function leaveQueue(player: Player)
	local i = queueIndex(player)
	if i then
		table.remove(queue, i)
	end
	player:SetAttribute("TrackBQueued", nil)
end

local function syncQueueAttributes()
	for i, e in queue do
		e.player:SetAttribute("TrackBQueued", e.mode)
		e.player:SetAttribute("TrackBQueuePos", i)
	end
end

local function joinQueue(player: Player, m: string, arena: string, difficulty: string)
	if not available then
		notify(player, "Роботы Трека А не подключены — бой пока недоступен", "warn")
		return
	end
	if isPilot(player) and inMatch() then
		notify(player, "Ты уже на арене", "warn")
		return
	end
	leaveQueue(player)
	table.insert(queue, { player = player, mode = m, arenaId = arena, difficulty = difficulty, joinedAt = os.clock() })
	syncQueueAttributes()
	local pos = queueIndex(player) or #queue
	local busy = stage ~= "idle" and mode ~= "exhibition"
	local text = if m == "ai" then "Бой с ботом" else "Бой с игроком"
	if pos == 1 and not busy then
		notify(player, text .. ": готовим арену…", "good")
	else
		notify(player, text .. ": ты " .. pos .. "-й в очереди", "info")
	end
end

-- ── матч ─────────────────────────────────────────────────────────────────────

local function setStage(s: string, duration: number)
	stage = s
	stageEndsAt = os.clock() + duration
	if s == "fighting" then
		fightStartedAt = os.clock()
	elseif s == "idle" then
		idleSince = os.clock()
	end
end

local function pillarsFor(id: string): { any }?
	local spec = ArenaConfig.getArenaConfig(id)
	return if spec.hasObstacles then spec.pillars else nil
end

local function startMatch(m: string, arena: string, red: Pilot, blue: Pilot)
	mode = m
	arenaId = arena
	result = nil
	koSlot = nil
	TrackBArena.setArena(arena)
	physics:setArena(arena)
	physics:clearRobots()
	TrackBArena.Hazards.reset()
	pilots = { red = red, blue = blue }
	tracks = { red = Tracker.new(), blue = Tracker.new() }
	table.clear(tapOutAt)
	for slot, p in pilots do
		local pos, yaw = ArenaConfig.getStartPosition(arena, slot)
		physics:spawnRobot(slot, p.robotId, pos, yaw, p.player)
		if p.player then
			inputs[p.player] = ZERO_INPUT
			p.player:SetAttribute("TrackBSlot", slot)
			leaveQueue(p.player)
			placePilot(p.player, slot)
		else
			p.ai = BotAI.new()
			p.ai:setDifficulty(p.difficulty)
		end
	end
	syncQueueAttributes()
	setStage("intro", if m == "exhibition" then 3 else Rules.IntroSec)
end

local function humanPilot(e: Entry, slot: string): Pilot
	local id = e.player:GetAttribute("TrackBRobot")
	if not isValidRobot(id) then
		id = RobotCatalog.getAllRobots()[1].id
	end
	return { slot = slot, player = e.player, robotId = id :: string, difficulty = e.difficulty, ai = nil, name = e.player.DisplayName }
end

local function botPilot(slot: string, robotId: string, difficulty: string): Pilot
	return {
		slot = slot,
		player = nil,
		robotId = robotId,
		difficulty = difficulty,
		ai = nil,
		name = "Бот · " .. (Rules.DifficultyNames :: any)[difficulty],
	}
end

local function tryStartFromQueue(): boolean
	for i = #queue, 1, -1 do
		if not queue[i].player.Parent then
			table.remove(queue, i)
		end
	end
	for i, e in queue do
		if e.mode == "ai" then
			table.remove(queue, i)
			local red = humanPilot(e, "red")
			startMatch("ai", e.arenaId, red, botPilot("blue", randomRobot(red.robotId), e.difficulty))
			return true
		end
		for j = i + 1, #queue do
			local f = queue[j]
			if f.mode == "pvp" and e.mode == "pvp" then
				table.remove(queue, j)
				table.remove(queue, i)
				startMatch("pvp", e.arenaId, humanPilot(e, "red"), humanPilot(f, "blue"))
				return true
			end
		end
	end
	return false
end

local function startExhibition()
	local a = randomRobot(nil)
	local arena = Venue.ArenaOrder[math.random(1, #Venue.ArenaOrder)]
	startMatch("exhibition", arena, botPilot("red", a, "normal"), botPilot("blue", randomRobot(a), "pro"))
end

local function telemetry(slot: string): any
	local t = tracks[slot]
	local ok, tel = pcall(function()
		return physics:getTelemetry(slot, t and t.controlSec or 0, t and t.immobileSec or 0, t and t.pinSec or 0)
	end)
	return if ok then tel else nil
end

local function finish(winner: string, reason: string, holdSec: number?)
	if stage == "finished" or stage == "idle" then
		return
	end
	leftAtFinish = if stage == "fighting" then math.max(0, stageEndsAt - os.clock()) else 0
	local judges, redTotal, blueTotal = nil, nil, nil
	if reason == "decision" then
		winner, judges, redTotal, blueTotal = Judges.decide({ red = telemetry("red"), blue = telemetry("blue") }, tracks)
	end
	local wp = pilots[winner]
	result = {
		winner = winner,
		reason = reason,
		reasonText = (Rules.ReasonText :: any)[reason] or reason,
		judges = judges,
		redTotal = redTotal,
		blueTotal = blueTotal,
		winnerName = if wp then wp.name else nil,
		winnerRobot = if wp then robotName(wp.robotId) else nil,
	}
	koSlot = nil
	setStage("finished", holdSec or Rules.ResultSec)
	if mode ~= "exhibition" then
		for slot, p in pilots do
			if p.player and p.player.Parent then
				local played = stat(p.player, "Бои")
				if played then
					played.Value += 1
				end
				if slot == winner then
					local wins = stat(p.player, "Победы")
					if wins then
						wins.Value += 1
					end
				end
			end
		end
		if wp then
			TrackBArena.Pits.setChampion(wp.robotId, robotName(wp.robotId), wp.name)
		end
	end
end

local function cleanup()
	physics:clearRobots()
	TrackBArena.Hazards.reset()
	for _, p in pilots do
		if p.player and p.player.Parent then
			inputs[p.player] = nil
			releasePilot(p.player)
		end
	end
	pilots = {}
	tracks = {}
	koSlot = nil
	setStage("idle", 0)
end

local function checkRules(dt: number)
	local robots = { red = physics:getRobot("red"), blue = physics:getRobot("blue") }
	local info = TrackBArena.current()
	local limit = (if info then info.half else 24) + 8
	local redDown, blueDown = false, false
	for slot, r in robots do
		local down = r == nil or not r.chassis.Parent or r.hp <= 0
		local out = false
		if not down then
			local p = r.chassis.Position
			out = p.Y < -12 or math.abs(p.X) > limit or math.abs(p.Z) > limit
		end
		if down or out then
			if slot == "red" then
				redDown = true
			else
				blueDown = true
			end
			if out and not down then
				finish(other(slot), "out")
				return
			end
		end
	end
	if redDown and blueDown then
		finish("draw", "ko")
		return
	elseif redDown then
		finish("blue", "ko")
		return
	elseif blueDown then
		finish("red", "ko")
		return
	end

	local warned = Tracker.step(tracks, robots, dt)
	if warned then
		local p = pilots[warned]
		notify(nil, "Предупреждение: " .. (if p then p.name else warned) .. " — не прижимай дольше 10 секунд!", "warn")
	end

	local worst, worstSec = nil, 0
	for slot, t in tracks do
		if t.immobileSec > worstSec then
			worst, worstSec = slot, t.immobileSec
		end
	end
	if worst and worstSec >= Rules.KoSec then
		finish(other(worst), "immobile")
		return
	end
	if worst and worstSec >= Rules.KoShowAfterSec then
		koSlot = worst
		koLeft = math.max(0, Rules.KoSec - worstSec)
	else
		koSlot = nil
	end

	TrackBArena.Hazards.update(dt, physics:getAllRobots(), true, function(pos: Vector3, energy: number, slot: string)
		impactRemote:FireAllClients({ position = pos, energyJ = energy, attacker = "hazard", defender = slot })
	end)
end

local function stepPhysics(dt: number)
	local all = physics:getAllRobots()
	local ins = {}
	local fighting = stage == "fighting"
	for slot, p in pilots do
		local r = physics:getRobot(slot)
		if r then
			if not fighting then
				ins[slot] = ZERO_INPUT
			elseif p.player then
				ins[slot] = inputs[p.player] or ZERO_INPUT
			elseif p.ai then
				local t = tracks[slot]
				local ok, input = pcall(p.ai.computeInput, p.ai, r, all, t and t.pinSec or 0, dt, pillarsFor(arenaId))
				ins[slot] = if ok then input else ZERO_INPUT
			end
		end
	end
	physics:step(dt, ins, fighting, fighting)
end

-- ── рассылка состояния ───────────────────────────────────────────────────────

local PHASE = { idle = "menu", intro = "countdown", countdown = "countdown", fighting = "fighting", finished = "finished" }

local function buildState(): any
	local now = os.clock()
	local serverNow = Workspace:GetServerTimeNow()
	local left = math.max(0, stageEndsAt - now)
	local signal = "red"
	local countdownValue = 0
	if stage == "countdown" then
		countdownValue = math.max(1, math.ceil(left))
		signal = if countdownValue >= 3 then "red" else "yellow"
	elseif stage == "fighting" then
		signal = "green"
	elseif stage == "finished" then
		signal = "red"
	end
	local duration = if mode == "exhibition" then Rules.ExhibitionSec else Rules.DurationSec
	local pilotInfo = {}
	local robotsTel = {}
	for slot, p in pilots do
		pilotInfo[slot] = {
			name = p.name,
			userId = if p.player then p.player.UserId else nil,
			robotId = p.robotId,
			robotName = robotName(p.robotId),
			bot = p.player == nil,
		}
		robotsTel[slot] = telemetry(slot)
	end
	local q = {}
	for i, e in queue do
		if i > 8 then
			break
		end
		table.insert(q, { name = e.player.DisplayName, mode = e.mode })
	end
	local pinHolder, pinSec = nil, 0
	for slot, t in tracks do
		if t.pinSec > pinSec then
			pinHolder, pinSec = slot, t.pinSec
		end
	end
	return {
		phase = PHASE[stage],
		stage = stage,
		mode = if mode == "exhibition" then "training" else mode,
		exhibition = mode == "exhibition",
		arenaId = arenaId,
		arenaName = (Venue.ArenaNames :: any)[arenaId],
		signalLight = signal,
		countdownValue = countdownValue,
		remainingSec = if stage == "fighting" then left elseif stage == "finished" then leftAtFinish else duration,
		stageEndsAt = serverNow + left,
		activeSlots = if stage == "idle" then {} else { "red", "blue" },
		koTarget = koSlot,
		koCountdownSec = if koSlot then koLeft else 0,
		pinHolder = if pinSec > 3 then pinHolder else nil,
		pinSec = pinSec,
		pinWarnings = { red = tracks.red and tracks.red.warnings or 0, blue = tracks.blue and tracks.blue.warnings or 0 },
		robots = robotsTel,
		pilots = pilotInfo,
		result = result,
		queue = q,
		queueSize = #queue,
		available = available,
	}
end

local function updateBoards()
	local lines = {}
	if inMatch() or stage == "finished" then
		local r, b = pilots.red, pilots.blue
		if r and b then
			local tag = if mode == "exhibition" then "Показательный бой" else "Сейчас на арене"
			table.insert(lines, tag .. ": " .. r.name .. " vs " .. b.name)
		end
	else
		table.insert(lines, "Арена свободна — запишись у стойки «НА АРЕНУ»")
	end
	for i, e in queue do
		if #lines >= 7 then
			break
		end
		table.insert(lines, i .. ". " .. e.player.DisplayName .. (if e.mode == "ai" then " · с ботом" else " · с игроком"))
	end
	TrackBArena.Pits.setRows("QueueBoard", lines)

	local list = {}
	for _, pl in Players:GetPlayers() do
		local w = stat(pl, "Победы")
		local m = stat(pl, "Бои")
		table.insert(list, { name = pl.DisplayName, wins = w and w.Value or 0, matches = m and m.Value or 0 })
	end
	table.sort(list, function(a, b)
		if a.wins ~= b.wins then
			return a.wins > b.wins
		end
		return a.matches < b.matches
	end)
	local top = {}
	for i, e in list do
		if i > 7 then
			break
		end
		table.insert(top, i .. ". " .. e.name .. " — побед: " .. e.wins .. " из " .. e.matches)
	end
	TrackBArena.Pits.setRows("LeadersBoard", top)
end

-- ── главный цикл ─────────────────────────────────────────────────────────────

local function tick(dt: number)
	local now = os.clock()
	if available then
		if stage == "idle" then
			if not tryStartFromQueue() and #Players:GetPlayers() > 0 and now - idleSince >= Rules.IdleBeforeExhibitionSec then
				startExhibition()
			end
		elseif stage == "intro" then
			if now >= stageEndsAt then
				setStage("countdown", Rules.CountdownSec)
			end
		elseif stage == "countdown" then
			if now >= stageEndsAt then
				setStage("fighting", if mode == "exhibition" then Rules.ExhibitionSec else Rules.DurationSec)
			end
		elseif stage == "fighting" then
			-- показательный бой уступает арену живым пилотам
			if mode == "exhibition" and #queue > 0 and now - fightStartedAt > 3 then
				result = nil
				finish("draw", "aborted", 2.5)
			elseif now >= stageEndsAt then
				finish("red", "decision")
			end
		elseif stage == "finished" then
			if now >= stageEndsAt then
				cleanup()
			end
		end

		if stage ~= "idle" then
			stepPhysics(dt)
			if stage == "fighting" then
				checkRules(dt)
			end
		end
	end

	local interval = if stage == "idle" then 0.5 else 0.1
	if now - lastBroadcast >= interval then
		lastBroadcast = now
		matchStateRemote:FireAllClients(buildState())
	end
	if now - lastBoards >= 2 then
		lastBoards = now
		updateBoards()
	end
end

-- ── игроки и события ─────────────────────────────────────────────────────────

local function onPlayerAdded(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local wins = Instance.new("IntValue")
	wins.Name = "Победы"
	wins.Parent = ls
	local played = Instance.new("IntValue")
	played.Name = "Бои"
	played.Parent = ls
	ls.Parent = player
	player:SetAttribute("TrackBRobot", RobotCatalog.getAllRobots()[1].id)
	player:SetAttribute("TrackBDifficulty", "normal")
	player:SetAttribute("TrackBArena", "kstu_official")
	player.CharacterAdded:Connect(function()
		local slot = isPilot(player)
		if slot and inMatch() then
			task.wait(0.2)
			placePilot(player, slot)
		end
	end)
end

local function onPlayerRemoving(player: Player)
	leaveQueue(player)
	syncQueueAttributes()
	inputs[player] = nil
	tapOutAt[player] = nil
	Net.forget(player)
	local slot = isPilot(player)
	if slot then
		pilots[slot].player = nil
		if inMatch() then
			finish(other(slot), "left")
		end
	end
end

function MatchManager.start()
	Net.init()
	Remotes.initServer()
	matchStateRemote = Remotes.getEvent("MatchState")
	impactRemote = Remotes.getEvent("ImpactFX")
	notifyRemote = Net.event("Notify")

	local physicsModule = Server:FindFirstChild("RobotPhysics")
	local aiModule = Server:FindFirstChild("BotAI")
	if physicsModule and aiModule then
		local ok, err = pcall(function()
			local RobotPhysics = require(physicsModule) :: any
			BotAI = require(aiModule)
			physics = RobotPhysics.new(arenaId)
		end)
		available = ok
		if not ok then
			warn("[TrackB] Модули Трека А не загрузились:", err)
		end
	else
		warn("[TrackB] RobotPhysics / BotAI (Трек А) не найдены — арена работает без боёв")
	end

	for _, pl in Players:GetPlayers() do
		onPlayerAdded(pl)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	Remotes.getEvent("ControlInput").OnServerEvent:Connect(function(player: Player, raw: any)
		if physics and isPilot(player) and inMatch() then
			inputs[player] = physics:sanitizeInput(raw)
		end
	end)

	Remotes.getEvent("SelectRobot").OnServerEvent:Connect(function(player: Player, robotId: any, _slot: any, difficulty: any)
		if not Net.allow(player, "select", 0.25) then
			return
		end
		if isValidRobot(robotId) then
			player:SetAttribute("TrackBRobot", robotId)
			notify(player, "Робот выбран: " .. robotName(robotId), "good")
		end
		if table.find(Rules.Difficulties, difficulty) then
			player:SetAttribute("TrackBDifficulty", difficulty)
		end
	end)

	Net.event("Queue").OnServerEvent:Connect(function(player: Player, req: any)
		if typeof(req) ~= "table" or not Net.allow(player, "queue", 0.5) then
			return
		end
		if req.action == "leave" then
			leaveQueue(player)
			syncQueueAttributes()
			notify(player, "Ты вышел из очереди", "info")
			return
		end
		if req.action ~= "join" then
			return
		end
		local m = if req.mode == "pvp" then "pvp" else "ai"
		local arena = if isArena(req.arena) then req.arena else "kstu_official"
		local difficulty = if table.find(Rules.Difficulties, req.difficulty) then req.difficulty else "normal"
		player:SetAttribute("TrackBArena", arena)
		player:SetAttribute("TrackBDifficulty", difficulty)
		joinQueue(player, m, arena, difficulty)
	end)

	-- старое событие Трека А «StartMatch» = быстрая запись на бой с ботом
	Remotes.getEvent("StartMatch").OnServerEvent:Connect(function(player: Player)
		if Net.allow(player, "queue", 0.5) then
			joinQueue(player, "ai", player:GetAttribute("TrackBArena") or "kstu_official", player:GetAttribute("TrackBDifficulty") or "normal")
		end
	end)

	Remotes.getEvent("TapOut").OnServerEvent:Connect(function(player: Player)
		local slot = isPilot(player)
		if not slot or not inMatch() then
			return
		end
		local now = os.clock()
		local last = tapOutAt[player]
		if last and now - last <= Rules.TapOutConfirmSec then
			tapOutAt[player] = nil
			finish(other(slot), "tapout")
		else
			tapOutAt[player] = now
			notify(player, "Нажми «Сдаться» (Q) ещё раз, чтобы сдаться", "warn")
		end
	end)

	Net.event("Preview").OnServerEvent:Connect(function(player: Player, robotId: any)
		if Net.allow(player, "preview", 0.05) and isValidRobot(robotId) then
			TrackBArena.Previews.get(robotId)
		end
	end)

	RunService.Heartbeat:Connect(tick)
end

return MatchManager
