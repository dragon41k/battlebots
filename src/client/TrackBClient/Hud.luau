--!strict
-- Hud (Трек Б): ТВ-графика матча для всех — пилотов и зрителей.
--   • табло сверху: красный угол | таймер | синий угол, полоски HP, предупреждения за прижатие
--   • представление бойцов, светофор 3-2-1, «БОЙ!», отсчёт нокаута
--   • итог: победитель, причина, таблица 3 судей (урон / агрессия / контроль)
--   • короткие уведомления (Notify) внизу экрана

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RobotCatalog = require(Shared:WaitForChild("RobotCatalog")) :: any
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local T = UIKit.Theme
local F = UIKit.Font
local new = UIKit.new

local Hud = {}

local gui: ScreenGui
local state: any = nil
local localSlot: string? = nil
local scales: { UIScale } = {}

local CORNER = { red = T.Red, blue = T.Blue }
local CORNER_NAME = { red = "КРАСНЫЙ УГОЛ", blue = "СИНИЙ УГОЛ" }

local function scaled(frame: GuiObject): GuiObject
	local s = new("UIScale", { Parent = frame })
	table.insert(scales, s)
	return frame
end

local function rescale()
	local vp = Workspace.CurrentCamera.ViewportSize
	local k = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.55, 1.15)
	for _, s in scales do
		s.Scale = k
	end
end

local function spec(robotId: string?): any
	return if robotId then RobotCatalog.getRobotSpecById(robotId) else nil
end

-- ── табло ────────────────────────────────────────────────────────────────────

type Side = { root: Frame, name: TextLabel, robot: TextLabel, hp: TextLabel, setHp: (number, Color3?) -> (), warn: TextLabel }
local sides: { [string]: Side } = {}
local bug: Frame
local timerLabel: TextLabel
local arenaLabel: TextLabel
local statusPill: Frame
local statusText: TextLabel
local idlePill: Frame
local idleText: TextLabel

local function makeSide(parent: Instance, slot: string, x: number, alignRight: boolean): Side
	local root = UIKit.panel({ Parent = parent, Size = UDim2.fromOffset(282, 74), Position = UDim2.fromOffset(x, 0), Radius = 10 })
	new("Frame", {
		Parent = root,
		Size = UDim2.new(0, 6, 1, -16),
		Position = UDim2.fromOffset(if alignRight then 268 else 8, 8),
		BackgroundColor3 = CORNER[slot],
		BorderSizePixel = 0,
	})
	local align = if alignRight then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	local px = if alignRight then 16 else 22
	local name = UIKit.label({ Parent = root, Size = UDim2.fromOffset(188, 24), Position = UDim2.fromOffset(px, 7), TextXAlignment = align, TextSize = 20, FontFace = F.Heavy, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false })
	local robot = UIKit.label({ Parent = root, Size = UDim2.fromOffset(188, 18), Position = UDim2.fromOffset(px, 31), TextXAlignment = align, TextSize = 14, FontFace = F.Medium, TextColor3 = T.Muted, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false })
	local hp = UIKit.label({
		Parent = root,
		Size = UDim2.fromOffset(60, 20),
		Position = UDim2.fromOffset(if alignRight then 16 else 206, 9),
		TextXAlignment = if alignRight then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
		TextSize = 16,
		FontFace = F.Mono,
	})
	local warn = UIKit.label({
		Parent = root,
		Size = UDim2.fromOffset(80, 16),
		Position = UDim2.fromOffset(if alignRight then 16 else 186, 31),
		TextXAlignment = if alignRight then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
		TextSize = 13,
		TextColor3 = T.Amber,
		Text = "",
	})
	local setHp = UIKit.bar(root, { Size = UDim2.fromOffset(244, 10), Position = UDim2.fromOffset(if alignRight then 16 else 22, 54) }, CORNER[slot])
	return { root = root, name = name, robot = robot, hp = hp, setHp = setHp, warn = warn }
end

local function buildBug()
	bug = scaled(new("Frame", {
		Parent = gui,
		Name = "Scorebug",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.fromOffset(714, 74),
		BackgroundTransparency = 1,
		Visible = false,
	})) :: Frame
	sides.red = makeSide(bug, "red", 0, false)
	local mid = UIKit.panel({ Parent = bug, Size = UDim2.fromOffset(138, 74), Position = UDim2.fromOffset(288, 0), BackgroundColor3 = T.Panel2 })
	timerLabel = UIKit.label({ Parent = mid, Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 6), TextSize = 34, FontFace = F.Mono, Text = "3:00" })
	arenaLabel = UIKit.label({ Parent = mid, Size = UDim2.new(1, -8, 0, 20), Position = UDim2.fromOffset(4, 46), TextSize = 13, FontFace = F.Medium, TextColor3 = T.Muted, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false })
	sides.blue = makeSide(bug, "blue", 432, true)

	statusPill = UIKit.panel({
		Parent = bug,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 80),
		Size = UDim2.fromOffset(360, 26),
		Radius = 13,
		BackgroundColor3 = T.Panel,
	})
	statusText = UIKit.label({ Parent = statusPill, Size = UDim2.fromScale(1, 1), TextSize = 14, FontFace = F.Bold, TextColor3 = T.Text })

	idlePill = scaled(UIKit.panel({
		Parent = gui,
		Name = "IdlePill",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(420, 34),
		Radius = 17,
	})) :: Frame
	idleText = UIKit.label({ Parent = idlePill, Size = UDim2.fromScale(1, 1), TextSize = 16, Text = "Арена свободна" })
end

-- ── центр экрана ─────────────────────────────────────────────────────────────

local intro: Frame
local introCards: { [string]: { frame: Frame, name: TextLabel, robot: TextLabel, info: TextLabel } } = {}
local lights: Frame
local lamps: { Frame } = {}
local lightsText: TextLabel
local fightFlash: TextLabel
local koBanner: Frame
local koText: TextLabel
local resultPanel: Frame

local function buildCenter()
	intro = scaled(new("Frame", {
		Parent = gui,
		Name = "Intro",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.62),
		Size = UDim2.fromOffset(760, 190),
		BackgroundTransparency = 1,
		Visible = false,
	})) :: Frame
	for _, d in { { "red", 0 }, { "blue", 420 } } do
		local slot = d[1] :: string
		local card = UIKit.panel({ Parent = intro, Size = UDim2.fromOffset(340, 170), Position = UDim2.fromOffset(d[2] :: number, 10), Radius = 12 })
		new("Frame", { Parent = card, Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = CORNER[slot], BorderSizePixel = 0 })
		UIKit.label({ Parent = card, Size = UDim2.new(1, -32, 0, 20), Position = UDim2.fromOffset(16, 16), Text = CORNER_NAME[slot], TextSize = 14, TextColor3 = CORNER[slot], TextXAlignment = Enum.TextXAlignment.Left })
		local name = UIKit.label({ Parent = card, Size = UDim2.new(1, -32, 0, 34), Position = UDim2.fromOffset(16, 38), TextSize = 30, FontFace = F.Heavy, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false })
		local robot = UIKit.label({ Parent = card, Size = UDim2.new(1, -32, 0, 26), Position = UDim2.fromOffset(16, 76), TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left })
		local info = UIKit.label({ Parent = card, Size = UDim2.new(1, -32, 0, 50), Position = UDim2.fromOffset(16, 106), TextSize = 15, FontFace = F.Medium, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
		introCards[slot] = { frame = card, name = name, robot = robot, info = info }
	end
	UIKit.label({ Parent = intro, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 95), Size = UDim2.fromOffset(80, 50), Text = "VS", TextSize = 40, FontFace = F.Heavy, TextColor3 = T.Amber })

	lights = scaled(UIKit.panel({
		Parent = gui,
		Name = "Lights",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromOffset(300, 128),
		Radius = 16,
		Visible = false,
	})) :: Frame
	for i = 1, 3 do
		local lamp = new("Frame", {
			Parent = lights,
			Size = UDim2.fromOffset(64, 64),
			Position = UDim2.fromOffset(30 + (i - 1) * 86, 14),
			BackgroundColor3 = Color3.fromRGB(56, 58, 62),
			BorderSizePixel = 0,
		})
		UIKit.corner(32, lamp)
		UIKit.stroke(lamp, Color3.new(0, 0, 0), 0.6, 2)
		table.insert(lamps, lamp)
	end
	lightsText = UIKit.label({ Parent = lights, Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 88), TextSize = 22, FontFace = F.Heavy, Text = "" })

	fightFlash = scaled(UIKit.label({
		Parent = gui,
		Name = "FightFlash",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromOffset(500, 120),
		Text = "БОЙ!",
		TextSize = 96,
		FontFace = F.Heavy,
		TextColor3 = T.Green,
		Visible = false,
	})) :: TextLabel
	new("UIStroke", { Parent = fightFlash, Color = Color3.fromRGB(20, 24, 28), Thickness = 3, Transparency = 0.2 })

	koBanner = scaled(UIKit.panel({
		Parent = gui,
		Name = "KoBanner",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 124),
		Size = UDim2.fromOffset(520, 52),
		Radius = 12,
		BackgroundColor3 = T.Amber,
		NoStroke = true,
		Visible = false,
	})) :: Frame
	koText = UIKit.label({ Parent = koBanner, Size = UDim2.fromScale(1, 1), TextSize = 22, FontFace = F.Heavy, TextColor3 = T.AmberText })

	resultPanel = scaled(UIKit.panel({
		Parent = gui,
		Name = "Result",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(560, 300),
		Radius = 14,
		Visible = false,
	})) :: Frame
end

local function cell(parent: Instance, text: string, x: number, w: number, color: Color3?, font: Font?)
	UIKit.label({
		Parent = parent,
		Position = UDim2.fromOffset(x, 0),
		Size = UDim2.new(0, w, 1, 0),
		Text = text,
		TextSize = 16,
		FontFace = font or F.Bold,
		TextColor3 = color or T.Text,
	})
end

local function showResult(s: any)
	for _, c in resultPanel:GetChildren() do
		if not c:IsA("UICorner") and not c:IsA("UIStroke") and not c:IsA("UIScale") then
			c:Destroy()
		end
	end
	local r = s.result
	local winner = r.winner
	local color = CORNER[winner] or T.Amber
	new("Frame", { Parent = resultPanel, Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = color, BorderSizePixel = 0 })
	local headline: string
	if r.reason == "aborted" then
		headline = "ПОКАЗАТЕЛЬНЫЙ БОЙ ОКОНЧЕН"
	elseif winner == "draw" then
		headline = "НИЧЬЯ"
	elseif localSlot then
		headline = if localSlot == winner then "ТЫ ПОБЕДИЛ!" else "ПОРАЖЕНИЕ"
	else
		headline = "ПОБЕДА: " .. UIKit.upper(CORNER_NAME[winner] or "")
	end
	UIKit.label({ Parent = resultPanel, Position = UDim2.fromOffset(20, 20), Size = UDim2.new(1, -40, 0, 36), Text = headline, TextSize = 32, FontFace = F.Heavy, TextColor3 = if localSlot and localSlot ~= winner and winner ~= "draw" and r.reason ~= "aborted" then T.Muted else color })
	local sub = if r.reason == "aborted" then "На арену выходят пилоты из очереди" else ((r.winnerName or "") .. " · " .. (r.winnerRobot or ""))
	UIKit.label({ Parent = resultPanel, Position = UDim2.fromOffset(20, 58), Size = UDim2.new(1, -40, 0, 26), Text = sub, TextSize = 20 })
	UIKit.label({ Parent = resultPanel, Position = UDim2.fromOffset(20, 86), Size = UDim2.new(1, -40, 0, 22), Text = r.reasonText or "", TextSize = 16, FontFace = F.Medium, TextColor3 = T.Muted })
	local height = 124
	if r.judges then
		local tbl = new("Frame", { Parent = resultPanel, Position = UDim2.fromOffset(20, 118), Size = UDim2.new(1, -40, 0, 150), BackgroundTransparency = 1 })
		local head = new("Frame", { Parent = tbl, Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1 })
		cell(head, "Судья", 0, 110, T.Muted, F.Medium)
		cell(head, "Урон · 5", 110, 130, T.Muted, F.Medium)
		cell(head, "Агрессия · 3", 240, 140, T.Muted, F.Medium)
		cell(head, "Контроль · 3", 380, 140, T.Muted, F.Medium)
		for i, j in r.judges do
			local row = new("Frame", {
				Parent = tbl,
				Position = UDim2.fromOffset(0, 26 + (i - 1) * 28),
				Size = UDim2.new(1, 0, 0, 26),
				BackgroundColor3 = T.Panel2,
				BackgroundTransparency = if i % 2 == 0 then 1 else 0.3,
				BorderSizePixel = 0,
			})
			UIKit.corner(6, row)
			cell(row, "Судья " .. j.judgeIndex, 0, 110)
			for _, pair in { { j.redDamage, j.blueDamage, 110, 130 }, { j.redAggression, j.blueAggression, 240, 140 }, { j.redControl, j.blueControl, 380, 140 } } do
				local x, w = pair[3], pair[4]
				cell(row, tostring(pair[1]), x, w / 2 - 6, T.Red, F.Heavy)
				cell(row, ":", x + w / 2 - 6, 12, T.Muted)
				cell(row, tostring(pair[2]), x + w / 2 + 6, w / 2 - 6, T.Blue, F.Heavy)
			end
		end
		local total = new("Frame", { Parent = tbl, Position = UDim2.fromOffset(0, 26 + #r.judges * 28 + 6), Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1 })
		cell(total, "ИТОГО", 0, 110, T.Text, F.Heavy)
		UIKit.label({ Parent = total, Position = UDim2.fromOffset(110, 0), Size = UDim2.new(1, -110, 1, 0), Text = string.format("%d  :  %d", r.redTotal or 0, r.blueTotal or 0), TextSize = 26, FontFace = F.Mono })
		height = 118 + 26 + #r.judges * 28 + 46
	end
	resultPanel.Size = UDim2.fromOffset(560, height)
	resultPanel.Visible = true
end

-- ── уведомления ──────────────────────────────────────────────────────────────

local toastHolder: Frame

function Hud.toast(text: string, kind: string?)
	local color = if kind == "good" then T.Green elseif kind == "warn" then T.Amber else T.Muted
	local t = UIKit.panel({ Parent = toastHolder, Size = UDim2.fromOffset(460, 40), Radius = 10, LayoutOrder = math.floor(os.clock() * 100) })
	new("Frame", { Parent = t, Size = UDim2.new(0, 5, 1, -14), Position = UDim2.fromOffset(8, 7), BackgroundColor3 = color, BorderSizePixel = 0 })
	UIKit.label({ Parent = t, Position = UDim2.fromOffset(22, 0), Size = UDim2.new(1, -30, 1, 0), Text = text, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, FontFace = F.Bold })
	local items = {}
	for _, c in toastHolder:GetChildren() do
		if c:IsA("Frame") then
			table.insert(items, c)
		end
	end
	table.sort(items, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	while #items > 3 do
		table.remove(items, 1):Destroy()
	end
	if kind == "warn" then
		Sfx.play("Warn")
	end
	task.delay(3.8, function()
		if t.Parent then
			TweenService:Create(t, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
			task.wait(0.3)
			t:Destroy()
		end
	end)
end

-- ── обновление ───────────────────────────────────────────────────────────────

local lastStage = ""
local lastCount = -1

local function fillSide(slot: string, s: any)
	local side = sides[slot]
	local p = s.pilots and s.pilots[slot]
	local tel = s.robots and s.robots[slot]
	if not p then
		return
	end
	side.name.Text = p.name or ""
	side.robot.Text = p.robotName or ""
	local warnings = s.pinWarnings and s.pinWarnings[slot] or 0
	side.warn.Text = if warnings > 0 then ("Предупр.: " .. warnings) else ""
	if tel then
		local hp = math.max(0, math.round(tel.hp or 0))
		side.hp.Text = tostring(hp)
		side.setHp((tel.hp or 0) / math.max(1, tel.maxHp or 100))
	end
end

local function fillIntro(s: any)
	for slot, card in introCards do
		local p = s.pilots and s.pilots[slot]
		if p then
			local sp = spec(p.robotId)
			card.name.Text = p.name or ""
			card.robot.Text = p.robotName or ""
			card.info.Text = if sp then sp.subtitle else ""
		end
	end
end

function Hud.setState(s: any, slot: string?)
	state = s
	localSlot = slot
	local st = s.stage
	local inMatch = st ~= "idle"
	bug.Visible = inMatch
	idlePill.Visible = not inMatch
	if not inMatch then
		local q = s.queueSize or 0
		idleText.Text = if s.available == false then "Роботы Трека А не подключены" elseif q > 0 then ("Готовим бой · в очереди: " .. q) else "Арена свободна — запишись на бой внизу экрана"
	else
		fillSide("red", s)
		fillSide("blue", s)
		arenaLabel.Text = s.arenaName or ""
		local tag = if s.exhibition then "ПОКАЗАТЕЛЬНЫЙ БОЙ БОТОВ" elseif s.mode == "pvp" then "БОЙ ИГРОКОВ" else "БОЙ С БОТОМ"
		statusText.Text = tag .. (if (s.queueSize or 0) > 0 then (" · в очереди: " .. s.queueSize) else "")
	end

	-- представление
	if st == "intro" and lastStage ~= "intro" then
		fillIntro(s)
		intro.Visible = true
		for slot2, card in introCards do
			local x = if slot2 == "red" then 0 else 420
			card.frame.Position = UDim2.fromOffset(x + (if slot2 == "red" then -200 else 200), 10)
			TweenService:Create(card.frame, TweenInfo.new(0.45, Enum.EasingStyle.Quint), { Position = UDim2.fromOffset(x, 10) }):Play()
		end
		Sfx.play("Open")
	elseif st ~= "intro" then
		intro.Visible = false
	end

	-- светофор
	lights.Visible = st == "countdown"
	if st == "countdown" then
		local v = s.countdownValue or 3
		for i, lamp in lamps do
			local on = (i == 1 and v >= 3) or (i == 2 and v < 3)
			lamp.BackgroundColor3 = if on then (if i == 1 then T.Red else T.Amber) else Color3.fromRGB(56, 58, 62)
		end
		lightsText.Text = if v >= 3 then "ПРИГОТОВИТЬСЯ" else ("ВНИМАНИЕ… " .. v)
		if v ~= lastCount then
			lastCount = v
			Sfx.play("Beep")
		end
	else
		lastCount = -1
	end
	if st == "fighting" and lastStage == "countdown" then
		lamps[3].BackgroundColor3 = T.Green
		fightFlash.Visible = true
		fightFlash.TextTransparency = 0
		Sfx.play("Go")
		task.delay(0.8, function()
			TweenService:Create(fightFlash, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
			task.wait(0.4)
			fightFlash.Visible = false
		end)
	end

	-- нокаут
	if st == "fighting" and s.koTarget and s.pilots and s.pilots[s.koTarget] then
		koBanner.Visible = true
		koText.Text = string.format("%s не двигается — %d", s.pilots[s.koTarget].robotName or "", math.ceil(s.koCountdownSec or 0))
	else
		koBanner.Visible = false
	end

	-- итог
	if st == "finished" and s.result then
		if lastStage ~= "finished" then
			showResult(s)
			if slot and s.result.winner == slot then
				Sfx.play("Win")
			end
		end
	else
		resultPanel.Visible = false
	end
	lastStage = st
end

function Hud.start()
	local player = Players.LocalPlayer
	gui = new("ScreenGui", {
		Name = "TrackBHud",
		ResetOnSpawn = false,
		DisplayOrder = 5,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})
	buildBug()
	buildCenter()
	toastHolder = scaled(new("Frame", {
		Parent = gui,
		Name = "Toasts",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -128),
		Size = UDim2.fromOffset(460, 140),
		BackgroundTransparency = 1,
	})) :: Frame
	UIKit.list(toastHolder, Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)
	rescale()
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	-- плавный таймер между пакетами состояния
	RunService.RenderStepped:Connect(function()
		if state and state.stage == "fighting" then
			timerLabel.Text = UIKit.clock(math.max(0, (state.stageEndsAt or 0) - Workspace:GetServerTimeNow()))
		elseif state and state.stage ~= "idle" then
			timerLabel.Text = UIKit.clock(state.remainingSec or 0)
		end
	end)
end

return Hud
