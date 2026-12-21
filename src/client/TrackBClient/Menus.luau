--!strict
-- Menus (Трек Б): окна левого дока — Гараж, Капсулы (открытые шансы), Кузница 3→1, Квесты, Награды за время,
-- Индекс, Дуэль, Настройки — и окно Перерождения (портал в Хабе). Окна открываются из дока и из ProximityPrompt
-- с атрибутом OpenWindow. Данные берутся из атрибутов игрока; действия уходят на сервер (TrackBRemotes.UIRequest),
-- клиент ничего не начисляет сам.

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local TrackB = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TrackB")
local GameData = require(TrackB:WaitForChild("GameData"))
local Net = require(TrackB:WaitForChild("Net"))

local UIKit = require(script.Parent.UIKit)
local Sfx = require(script.Parent.Sfx)
local Shake = require(script.Parent.Shake)
local WorldFx = require(script.Parent.WorldFx)

local T = UIKit.Theme
local new = UIKit.new
local R = Color3.fromRGB
local BLUE = R(48, 62, 88)

export type WindowDef = { id: string, icon: string, title: string, color: Color3 }
type Builder = (body: ScrollingFrame, arg: any) -> (() -> ())?

local Menus = {}

Menus.Dock = table.freeze({
	{ id = "Garage", icon = "🤖", title = "Гараж", color = T.Cyan } :: WindowDef,
	{ id = "Capsules", icon = "📦", title = "Капсулы", color = T.Gold } :: WindowDef,
	{ id = "Forge", icon = "🔨", title = "Кузница", color = T.Orange } :: WindowDef,
	{ id = "Quests", icon = "📜", title = "Квесты", color = T.Acid } :: WindowDef,
	{ id = "Rewards", icon = "🎁", title = "Награды", color = T.Plasma } :: WindowDef,
	{ id = "Index", icon = "📖", title = "Индекс", color = T.Shield } :: WindowDef,
	{ id = "Duel", icon = "⚔", title = "Дуэль", color = T.Red } :: WindowDef,
	{ id = "Settings", icon = "⚙", title = "Настройки", color = T.Muted } :: WindowDef,
})
local REBIRTH: WindowDef = { id = "Rebirth", icon = "⭐", title = "Перерождение", color = T.Gold }

local player = Players.LocalPlayer
local joinedAt = os.clock()

local layer: Frame
local dim: TextButton
local blur: BlurEffect
local current: Frame? = nil
local currentId: string? = nil
local currentArg: any = nil
local currentBody: ScrollingFrame? = nil
local currentTick: (() -> ())? = nil
local builders: { [string]: Builder } = {}
local defs: { [string]: WindowDef } = {}

-- ===== данные =====
local function attr(name: string, default: number): number
	local v = player:GetAttribute(name)
	if typeof(v) == "number" then
		return v
	end
	local ls = player:FindFirstChild("leaderstats")
	local s = ls and ls:FindFirstChild(name)
	if s and (s:IsA("IntValue") or s:IsA("NumberValue")) then
		return s.Value
	end
	return default
end

local function attrText(name: string): string?
	local v = player:GetAttribute(name)
	return if typeof(v) == "string" and v ~= "" then v else nil
end

local function flag(name: string): boolean
	return player:GetAttribute(name) == true
end

local function rarityColor(id: string?): Color3
	for _, r in GameData.Rarities do
		if r.id == id then
			return r.color
		end
	end
	return T.Text
end

local function currencyIcon(id: string): string
	for _, c in GameData.Currencies do
		if c.id == id then
			return c.icon
		end
	end
	return ""
end

local function pct(p: number): string
	return if p % 1 == 0 then `{p}%` else string.format("%.1f%%", p)
end

local function clock(sec: number): string
	sec = math.max(0, math.floor(sec))
	local h = sec // 3600
	local m = (sec % 3600) // 60
	local s = sec % 60
	return if h > 0 then string.format("%d:%02d:%02d", h, m, s) else string.format("%02d:%02d", m, s)
end

local function request(action: string, arg: any)
	Sfx.play("Click")
	Net.event("UIRequest"):FireServer(action, arg)
end

-- ===== строительные блоки =====
local order = 0
local function nextOrder(): number
	order += 1
	return order
end

local function text(parent: Instance, str: string, size: number, color: Color3?, font: Enum.Font?): TextLabel
	return UIKit.label({
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextScaled = false,
		TextSize = size,
		TextWrapped = true,
		RichText = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = font or Enum.Font.GothamBold,
		TextColor3 = color or T.Text,
		Text = str,
		StrokeThickness = 1.5,
		LayoutOrder = nextOrder(),
		Parent = parent,
	})
end

local function line(parent: Instance, str: string, height: number, color: Color3?, font: Enum.Font?): TextLabel
	return UIKit.label({
		Size = UDim2.new(1, 0, 0, height),
		TextWrapped = true,
		Font = font or Enum.Font.GothamBlack,
		TextColor3 = color or T.Text,
		Text = str,
		LayoutOrder = nextOrder(),
		Parent = parent,
	})
end

local function grid(parent: Instance, cell: Vector2, pad: number): Frame
	local f = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
		Parent = parent,
	})
	new("UIGridLayout", {
		CellSize = UDim2.fromOffset(cell.X, cell.Y),
		CellPadding = UDim2.fromOffset(pad, pad),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Parent = f,
	})
	return f
end

local function card(parent: Instance, color: Color3, thickness: number?): Frame
	local c = UIKit.panel({
		BackgroundColor3 = T.PanelLight,
		BackgroundTransparency = 0.05,
		StrokeColor = color,
		StrokeThickness = thickness or 3,
		Radius = 12,
		LayoutOrder = nextOrder(),
		Parent = parent,
	})
	UIKit.padding(8).Parent = c
	new("UIListLayout", {
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Parent = c,
	})
	return c
end

local function row(parent: Instance, height: number, color: Color3): Frame
	return UIKit.panel({
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = T.PanelLight,
		BackgroundTransparency = 0.05,
		StrokeColor = color,
		Radius = 12,
		LayoutOrder = nextOrder(),
		Parent = parent,
	})
end

type Progress = { set: (frac: number, label: string) -> () }
local function progress(parent: Instance, pos: UDim2, size: UDim2, color: Color3, order: number?): Progress
	local f = new("Frame", {
		Position = pos,
		Size = size,
		BackgroundColor3 = R(10, 12, 20),
		BorderSizePixel = 0,
		LayoutOrder = order or 0,
		Parent = parent,
	}, { UIKit.corner(8), UIKit.stroke(nil, 2) })
	local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = color, BorderSizePixel = 0, Parent = f }, {
		UIKit.corner(8),
		new("UIGradient", { Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.3), color), Rotation = 90 }),
	})
	local label = UIKit.label({ Size = UDim2.fromScale(1, 0.78), Position = UDim2.fromScale(0, 0.11), ZIndex = 2, Text = "", Parent = f })
	return {
		set = function(frac: number, str: string)
			fill.Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1)
			label.Text = str
		end,
	}
end

local function button(parent: Instance, str: string, color: Color3, size: UDim2, onClick: () -> (), props: { [string]: any }?): TextButton
	local p: { [string]: any } = {
		Size = size,
		Text = str,
		BackgroundColor3 = color,
		LayoutOrder = nextOrder(),
		Parent = parent,
	}
	if props then
		for k, v in props do
			p[k] = v
		end
	end
	return UIKit.button(p, onClick)
end

-- ===== окна =====
builders.Garage = function(body: ScrollingFrame): (() -> ())?
	text(body, `<font color="#00E1FF">⚡ МОЩЬ МЕХА:</font> {UIKit.short(attr("MechPower", 0))}`, 24, T.Text, Enum.Font.GothamBlack)
	text(body, "Мех собирается из 6 модулей. Новые модули — из капсул, улучшения — в Кузнице.", 15, T.Muted)
	local g = grid(body, Vector2.new(190, 128), 10)
	for _, s in GameData.MechSlots do
		local equipped = attrText("Equip_" .. s.id)
		local rc = rarityColor(attrText("EquipRarity_" .. s.id))
		local c = card(g, if equipped then rc else BLUE)
		line(c, UIKit.upper(s.name), 20, T.Cyan)
		line(c, s.hint, 26, T.Muted, Enum.Font.GothamBold)
		line(c, equipped or "— пусто —", 20, if equipped then rc else T.Muted)
		button(c, "СМЕНИТЬ", BLUE, UDim2.new(1, 0, 0, 28), function()
			request("Equip", s.id)
		end, { StrokeThickness = 2 })
	end
	return nil
end

builders.Capsules = function(body: ScrollingFrame, arg: any): (() -> ())?
	text(body, "Честные шансы: все вероятности показаны заранее и не меняются.", 16, T.Muted)
	local g = grid(body, Vector2.new(140, 240), 10)
	for _, cap in GameData.Capsules do
		local hl = arg == cap.id
		local c = card(g, if hl then T.Gold else cap.color, if hl then 5 else 3)
		line(c, "📦", 40)
		line(c, UIKit.upper(cap.name), 20, cap.color)
		line(c, `{UIKit.short(cap.price)} {currencyIcon(cap.currency)}`, 22, T.Gold)
		for _, r in GameData.Rarities do
			local p = cap.odds[r.id]
			if p then
				line(c, `{r.name} · {pct(p)}`, 17, r.color, Enum.Font.GothamBold)
			end
		end
		button(c, "ОТКРЫТЬ", if hl then T.Orange else BLUE, UDim2.new(1, 0, 0, 34), function()
			request("OpenCapsule", cap.id)
		end)
	end
	return nil
end

builders.Forge = function(body: ScrollingFrame): (() -> ())?
	text(body, "3 одинаковых модуля одного уровня → 1 модуль следующего уровня.", 18, T.Text, Enum.Font.GothamBlack)
	local rowFrame = new("Frame", { Size = UDim2.new(1, 0, 0, 140), BackgroundTransparency = 1, LayoutOrder = nextOrder(), Parent = body })
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = rowFrame,
	})
	for i, e in GameData.Evolutions do
		if i > 1 then
			UIKit.label({ Size = UDim2.fromOffset(22, 40), Text = "▶", TextColor3 = T.Orange, LayoutOrder = nextOrder(), Parent = rowFrame })
		end
		local c = card(rowFrame, e.color)
		c.Size = UDim2.fromOffset(124, 132)
		line(c, UIKit.upper(e.name), 20, e.color)
		line(c, `×{e.mult}`, 44, T.Gold)
		line(c, if i == 1 then "из капсулы" else `{GameData.CraftCount} × {GameData.Evolutions[i - 1].name}`, 30, T.Muted, Enum.Font.GothamBold)
	end
	text(body, "Множитель усиливает мощь модуля. Космический модуль сильнее обычного в 8 раз.", 15, T.Muted)
	button(body, "⚒  СКРАФТИТЬ ВСЁ ВОЗМОЖНОЕ", T.Orange, UDim2.new(0.7, 0, 0, 48), function()
		request("CraftAll", nil)
	end)
	return nil
end

builders.Quests = function(body: ScrollingFrame): (() -> ())?
	local reset = text(body, "", 16, T.Muted)
	for _, q in GameData.DailyQuests do
		local prog = attr("Quest_" .. q.id, 0)
		local claimed = flag("QuestClaimed_" .. q.id)
		local r = row(body, 78, if claimed then BLUE else T.Acid)
		UIKit.label({ Position = UDim2.fromOffset(14, 8), Size = UDim2.new(0.62, 0, 0, 26), Text = q.text, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
		local bar = progress(r, UDim2.fromOffset(14, 42), UDim2.new(0.62, 0, 0, 24), T.Acid)
		bar.set(prog / q.goal, `{UIKit.short(math.min(prog, q.goal))} / {UIKit.short(q.goal)}`)
		local label = if claimed then "✅ ПОЛУЧЕНО" elseif prog >= q.goal then "ЗАБРАТЬ " .. q.reward else q.reward
		local color = if claimed then BLUE elseif prog >= q.goal then T.Acid else R(26, 30, 44)
		button(r, label, color, UDim2.fromOffset(170, 48), function()
			if not claimed and prog >= q.goal then
				request("ClaimQuest", q.id)
			end
		end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0) })
	end
	return function()
		reset.Text = "🔄 Новые задания через " .. clock(86400 - os.time() % 86400)
	end
end

builders.Rewards = function(body: ScrollingFrame): (() -> ())?
	text(body, "Награды за время в игре — заходи и забирай подарки.", 16, T.Muted)
	local updaters: { () -> () } = {}
	for _, rw in GameData.PlaytimeRewards do
		local key = "PlaytimeClaimed_" .. rw.minutes
		local r = row(body, 70, T.Plasma)
		UIKit.label({ Position = UDim2.fromOffset(14, 8), Size = UDim2.new(0.6, 0, 0, 24), Text = `⏱ {rw.minutes} мин — {rw.text}`, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
		local bar = progress(r, UDim2.fromOffset(14, 38), UDim2.new(0.6, 0, 0, 22), T.Plasma)
		local btn = button(r, "", BLUE, UDim2.fromOffset(170, 46), function()
			if not flag(key) and os.clock() - joinedAt >= rw.minutes * 60 then
				request("ClaimPlaytime", rw.minutes)
			end
		end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0) })
		table.insert(updaters, function()
			local need = rw.minutes * 60
			local have = os.clock() - joinedAt
			bar.set(have / need, if have >= need then "ГОТОВО!" else clock(need - have))
			if flag(key) then
				btn.Text = "✅ ПОЛУЧЕНО"
				btn.BackgroundColor3 = BLUE
			elseif have >= need then
				btn.Text = "ЗАБРАТЬ"
				btn.BackgroundColor3 = T.Acid
			else
				btn.Text = "ЖДЁМ…"
				btn.BackgroundColor3 = R(26, 30, 44)
			end
		end)
	end
	return function()
		for _, u in updaters do
			u()
		end
	end
end

builders.Index = function(body: ScrollingFrame): (() -> ())?
	local got, total = 0, 0
	for _, r in GameData.Rarities do
		got += attr("Index_" .. r.id, 0)
		total += attr("IndexTotal_" .. r.id, 0)
	end
	text(body, "Коллекция модулей: найди все и получи значок «Мастер Ангара».", 16, T.Muted)
	local all = progress(body, UDim2.new(), UDim2.new(1, 0, 0, 30), T.Shield, nextOrder())
	all.set(if total > 0 then got / total else 0, if total > 0 then `Собрано {got} / {total}` else `Собрано {got}`)
	local g = grid(body, Vector2.new(190, 98), 10)
	for _, r in GameData.Rarities do
		local have = attr("Index_" .. r.id, 0)
		local of = attr("IndexTotal_" .. r.id, 0)
		local c = card(g, r.color)
		line(c, UIKit.upper(r.name), 24, r.color)
		line(c, if of > 0 then `{have} / {of}` else tostring(have), 22, T.Text, Enum.Font.GothamBold)
		local holder = new("Frame", { Size = UDim2.new(1, 0, 0, 14), BackgroundTransparency = 1, LayoutOrder = nextOrder(), Parent = c })
		progress(holder, UDim2.new(), UDim2.fromScale(1, 1), r.color).set(if of > 0 then have / of else 0, "")
	end
	return nil
end

builders.Duel = function(body: ScrollingFrame): (() -> ())?
	text(body, "⚔ КУПОЛ ДУЭЛЕЙ 1v1", 26, T.Gold, Enum.Font.GothamBlack)
	text(body, "Золотой купол стоит на арене слева от балкона Хаба. Честный бой один на один — без дронов и бочек. Победы попадают на доску «ПОБЕДЫ 1v1» в Хабе.", 16, T.Text)
	text(body, `<font color="#FFD232">🏆 Твои победы:</font> {UIKit.short(attr("DuelWins", 0))}`, 22, T.Text, Enum.Font.GothamBlack)
	local queued = flag("DuelQueued")
	button(body, if queued then "ПОКИНУТЬ ОЧЕРЕДЬ" else "⚔  ВСТАТЬ В ОЧЕРЕДЬ", if queued then T.Red else T.Gold, UDim2.new(0.7, 0, 0, 52), function()
		request(if queued then "DuelLeave" else "DuelQueue", nil)
	end)
	if queued then
		text(body, "Ищем соперника…", 16, T.Muted)
	end
	return nil
end

type Setting = { id: string, label: string, on: boolean, apply: (boolean) -> () }
local settings: { Setting } = {
	{ id = "Music", label = "🎵  Музыка", on = true, apply = function(on: boolean)
		Sfx.setGroupLevel("Music", if on then 1 else 0)
	end },
	{ id = "SFX", label = "🔊  Звуки боя и мира", on = true, apply = function(on: boolean)
		Sfx.setGroupLevel("SFX", if on then 1 else 0)
	end },
	{ id = "UI", label = "🖱  Звуки меню", on = true, apply = function(on: boolean)
		Sfx.setGroupLevel("UI", if on then 1 else 0)
	end },
	{ id = "Shake", label = "📳  Тряска камеры", on = true, apply = function(on: boolean)
		Shake.setEnabled(on)
	end },
	{ id = "MapFx", label = "✨  Анимации карты (выкл. для слабых устройств)", on = true, apply = function(on: boolean)
		WorldFx.setEnabled(on)
	end },
}

local function toggle(parent: Instance, s: Setting)
	local sw = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(74, 34),
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
		Parent = parent,
	}, { UIKit.corner(17), UIKit.stroke(nil, 3) })
	local knob = new("Frame", { Size = UDim2.fromOffset(26, 26), AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = T.Text, BorderSizePixel = 0, Parent = sw }, { UIKit.corner(13) })
	local function paint(animated: boolean)
		local goal = { Position = if s.on then UDim2.new(1, -30, 0.5, 0) else UDim2.new(0, 4, 0.5, 0) }
		sw.BackgroundColor3 = if s.on then T.Acid else R(40, 46, 64)
		if animated then
			TweenService:Create(knob, TweenInfo.new(0.18, Enum.EasingStyle.Back), goal):Play()
		else
			knob.Position = goal.Position
		end
	end
	paint(false)
	sw.Activated:Connect(function()
		s.on = not s.on
		s.apply(s.on)
		Sfx.play("Click")
		paint(true)
	end)
end

builders.Settings = function(body: ScrollingFrame): (() -> ())?
	for _, s in settings do
		local r = row(body, 56, BLUE)
		UIKit.label({ Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -120, 0, 30), Text = s.label, TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBold, Parent = r })
		toggle(r, s)
	end
	text(body, "Настройки действуют на этом устройстве до выхода из игры.", 14, T.Muted)
	return nil
end

builders.Rebirth = function(body: ScrollingFrame): (() -> ())?
	local n = attr("Rebirths", 0)
	local cost = attr("RebirthCost", 0)
	local credits = attr("Credits", 0)
	text(body, "⭐ ПЕРЕРОЖДЕНИЕ", 28, T.Gold, Enum.Font.GothamBlack)
	text(body, `Сбрасывает кредиты, но навсегда даёт +{math.floor(GameData.RebirthBonus * 100)}% к доходу за каждое перерождение.`, 17, T.Text)
	text(body, `Сейчас: <font color="#FFD232">{n} ⭐</font> · множитель дохода <font color="#46FF73">×{1 + n * GameData.RebirthBonus}</font>`, 20, T.Text, Enum.Font.GothamBlack)
	if cost > 0 then
		local bar = progress(body, UDim2.new(), UDim2.new(1, 0, 0, 32), T.Gold, nextOrder())
		bar.set(credits / cost, `{UIKit.short(credits)} / {UIKit.short(cost)} 💰`)
	end
	button(body, "⭐  ПЕРЕРОДИТЬСЯ", if cost > 0 and credits >= cost then T.Gold else BLUE, UDim2.new(0.7, 0, 0, 52), function()
		request("Rebirth", nil)
	end)
	return nil
end

-- ===== каркас окна =====
local function chrome(def: WindowDef): (Frame, ScrollingFrame)
	local w = UIKit.panel({
		Name = "Window_" .. def.id,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(640, 440),
		BackgroundColor3 = T.Panel,
		BackgroundTransparency = 0,
		StrokeThickness = 4,
		Radius = 16,
		Parent = layer,
	})
	local grad = ColorSequence.new(def.color, def.color:Lerp(Color3.new(0, 0, 0), 0.5))
	local head = new("Frame", { Size = UDim2.new(1, 0, 0, 58), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = w }, {
		UIKit.corner(16),
		new("UIGradient", { Color = grad }),
	})
	new("Frame", { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0, 0, 1, -16), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = head }, {
		new("UIGradient", { Color = grad }),
	})
	UIKit.label({
		Text = def.icon .. "  " .. UIKit.upper(def.title),
		Position = UDim2.fromOffset(18, 10),
		Size = UDim2.new(1, -100, 0, 38),
		TextXAlignment = Enum.TextXAlignment.Left,
		StrokeThickness = 3,
		Parent = head,
	})
	UIKit.button({
		Text = "X",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = T.Red,
		Parent = head,
	}, function()
		Menus.close()
	end)
	local body = new("ScrollingFrame", {
		Name = "Body",
		Position = UDim2.fromOffset(14, 70),
		Size = UDim2.new(1, -28, 1, -84),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = def.color,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = w,
	})
	return w, body
end

local function fill(body: ScrollingFrame)
	for _, c in body:GetChildren() do
		c:Destroy()
	end
	new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = body })
	new("UIPadding", { PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8), Parent = body })
	order = 0
	local id = currentId
	local b = if id then builders[id] else nil
	currentTick = if b then b(body, currentArg) else nil
	if currentTick then
		currentTick()
	end
end

function Menus.close()
	local w = current
	if not w then
		return
	end
	current, currentId, currentBody, currentTick = nil, nil, nil, nil
	Sfx.play("Close")
	local s = w:FindFirstChild("OpenScale")
	if s and s:IsA("UIScale") then
		TweenService:Create(s, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.6 }):Play()
	end
	TweenService:Create(blur, TweenInfo.new(0.2), { Size = 0 }):Play()
	TweenService:Create(dim, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
	dim.Active = false
	dim.Visible = false
	task.delay(0.17, function()
		w:Destroy()
	end)
end

function Menus.open(id: string, arg: any, force: boolean?)
	local def = defs[id]
	if not def then
		return
	end
	if currentId == id and not force then
		Menus.close()
		return
	end
	if current then
		current:Destroy()
		current = nil
	end
	currentId, currentArg = id, arg
	local w, body = chrome(def)
	current, currentBody = w, body
	fill(body)
	local s = new("UIScale", { Name = "OpenScale", Scale = 0.7, Parent = w })
	TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	dim.Visible = true
	dim.Active = true
	TweenService:Create(dim, TweenInfo.new(0.2), { BackgroundTransparency = 0.55 }):Play()
	TweenService:Create(blur, TweenInfo.new(0.25), { Size = 14 }):Play()
	Sfx.play("Open")
	UIKit.cascade(body)
end

function Menus.isOpen(): boolean
	return current ~= nil
end

-- gui — отдельный ScreenGui для окон; registerScale — адаптивный масштаб из Hud
function Menus.init(gui: ScreenGui, registerScale: (UIScale) -> ())
	for _, d in Menus.Dock do
		defs[d.id] = d
	end
	defs[REBIRTH.id] = REBIRTH

	local existing = Lighting:FindFirstChild("TrackBMenuBlur")
	if existing and existing:IsA("BlurEffect") then
		blur = existing
	else
		blur = new("BlurEffect", { Name = "TrackBMenuBlur", Size = 0, Parent = Lighting })
	end
	dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = R(4, 6, 12),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Visible = false,
		Parent = gui,
	})
	dim.Activated:Connect(function()
		Menus.close()
	end)
	layer = new("Frame", {
		Name = "Windows",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(640, 440),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	registerScale(new("UIScale", { Parent = layer }))

	-- окна из ProximityPrompt в Хабе (Гараж, Капсулы, Кузница, Перерождение)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local w = prompt:GetAttribute("OpenWindow")
		if typeof(w) == "string" then
			Menus.open(w, prompt:GetAttribute("Tier"), true)
		end
	end)

	-- живое обновление: атрибуты игрока → перестроить окно; таймеры → раз в секунду
	local pending = false
	player.AttributeChanged:Connect(function()
		if not currentBody or pending then
			return
		end
		pending = true
		task.delay(0.25, function()
			pending = false
			local body = currentBody
			if body then
				local pos = body.CanvasPosition
				fill(body)
				body.CanvasPosition = pos
			end
		end)
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local tick = currentTick
			if tick then
				tick()
			end
		end
	end)
end

return Menus
