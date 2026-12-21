--!strict
-- Hud (Трек Б): боевой интерфейс (раздел 9 промта).
--   верх-центр — таймер события и HP босса; справа сверху — лента убийств;
--   низ-центр — щит + HP, 4 слота способностей (ЛКМ, ПКМ/E, Q, R с кольцом заряда ульты), «🏠 В ХАБ»;
--   слева снизу — валюты; слева — док меню (8 окон); в Хабе — большая кнопка «⚔ В БОЙ!».
-- Масштаб: UIScale по размеру экрана (база 1280×720) и PreferredInput (на тач-устройствах крупнее).
-- Контракты данных (атрибуты) описаны в PROGRESS.md.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local TrackB = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TrackB")
local MapConfig = require(TrackB:WaitForChild("MapConfig"))
local GameData = require(TrackB:WaitForChild("GameData"))
local Net = require(TrackB:WaitForChild("Net"))

local UIKit = require(script.Parent.UIKit)
local Sfx = require(script.Parent.Sfx)
local Shake = require(script.Parent.Shake)
local Movement = require(script.Parent.Movement)
local Menus = require(script.Parent.Menus)

local T = UIKit.Theme
local new = UIKit.new
local R = Color3.fromRGB
local BLUE = R(48, 62, 88)
local DARK_SEG = R(40, 46, 64)

local Hud = {}

local player = Players.LocalPlayer
local joinedAt = os.clock()
local REF = Vector2.new(1280, 720)

local hud: ScreenGui
local scales: { UIScale } = {}
local keyBadges: { GuiObject } = {}

local function registerScale(s: UIScale)
	table.insert(scales, s)
end

local function group(name: string, anchor: Vector2, pos: UDim2, size: Vector2): Frame
	local f = new("Frame", {
		Name = name,
		AnchorPoint = anchor,
		Position = pos,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		Parent = hud,
	})
	registerScale(new("UIScale", { Parent = f }))
	return f
end

local function isTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function rescale()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	local s = math.min(vp.X / REF.X, vp.Y / REF.Y)
	if isTouch() then
		s *= 1.12
	end
	s = math.clamp(s, 0.5, 1.5)
	for _, u in scales do
		u.Scale = s
	end
	local keys = not isTouch()
	for _, b in keyBadges do
		b.Visible = keys
	end
end

local function num(inst: Instance?, name: string): number?
	if not inst then
		return nil
	end
	local v = inst:GetAttribute(name)
	return if typeof(v) == "number" then v else nil
end

local function esc(s: string): string
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function mmss(sec: number): string
	sec = math.max(0, math.floor(sec))
	return string.format("%02d:%02d", sec // 60, sec % 60)
end

-- ===== полосы HP / щита =====
type Bar = { fill: Frame, ghost: Frame, label: TextLabel, value: number }

local function makeBar(parent: Instance, pos: UDim2, size: Vector2, color: Color3): Bar
	local frame = new("Frame", {
		Position = pos,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = R(10, 12, 20),
		BorderSizePixel = 0,
		Parent = parent,
	}, { UIKit.corner(8), UIKit.stroke(nil, 3) })
	local ghost = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = R(255, 236, 214), BorderSizePixel = 0, Parent = frame }, { UIKit.corner(8) })
	local fill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = frame }, {
		UIKit.corner(8),
		new("UIGradient", { Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.35), color), Rotation = 90 }),
	})
	local label = UIKit.label({ Size = UDim2.fromScale(1, 0.84), Position = UDim2.fromScale(0, 0.08), ZIndex = 2, Text = "", Parent = frame })
	return { fill = fill, ghost = ghost, label = label, value = 1 }
end

local function setBar(b: Bar, frac: number)
	frac = math.clamp(frac, 0, 1)
	if math.abs(frac - b.value) < 0.002 then
		return
	end
	local prev = b.value
	b.value = frac
	TweenService:Create(b.fill, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(frac, 1) }):Play()
	if frac < prev then
		task.delay(0.35, function()
			TweenService:Create(b.ghost, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(b.value, 1) }):Play()
		end)
	else
		b.ghost.Size = UDim2.fromScale(frac, 1)
	end
end

-- ===== слоты способностей =====
type SlotDef = { id: string, icon: string, name: string, key: string, color: Color3 }
type Slot = { def: SlotDef, button: TextButton, stroke: UIStroke, scale: UIScale, cd: Frame, cdText: TextLabel, ring: { Frame }, ready: boolean }

local SLOT_DEFS: { SlotDef } = {
	{ id = "LMB", icon = "🔫", name = "ОРУЖИЕ", key = "ЛКМ", color = T.Cyan },
	{ id = "RMB", icon = "🚀", name = "СПЕЦ", key = "ПКМ·E", color = T.Orange },
	{ id = "Q", icon = "💨", name = "РЫВОК", key = "Q", color = T.Acid },
	{ id = "R", icon = "☢", name = "УЛЬТА", key = "R", color = T.Plasma },
}
local slots: { [string]: Slot } = {}
local abilityPressed: BindableEvent

local function flashSlot(id: string)
	local s = slots[id]
	if not s then
		return
	end
	s.scale.Scale = 0.84
	TweenService:Create(s.scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local function buildSlot(parent: Instance, def: SlotDef, x: number): Slot
	local stroke = UIKit.stroke(def.color, 3)
	local b = new("TextButton", {
		Name = "Slot_" .. def.id,
		Position = UDim2.fromOffset(x, 0),
		Size = UDim2.fromOffset(66, 66),
		BackgroundColor3 = T.Panel,
		BackgroundTransparency = 0.08,
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
		Parent = parent,
	}, { UIKit.corner(14), stroke, new("UIAspectRatioConstraint", { AspectRatio = 1 }) })
	local scale = new("UIScale", { Parent = b })
	UIKit.label({ Text = def.icon, Size = UDim2.fromScale(0.56, 0.56), Position = UDim2.fromScale(0.22, 0.08), Parent = b })
	UIKit.label({ Text = def.name, Size = UDim2.new(1, -6, 0, 14), Position = UDim2.new(0, 3, 1, -18), TextColor3 = def.color, Parent = b })
	local badge = new("Frame", {
		Position = UDim2.fromOffset(-8, -10),
		Size = UDim2.fromOffset(if #def.key > 2 then 44 else 24, 20),
		BackgroundColor3 = T.Stroke,
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = b,
	}, { UIKit.corner(6), UIKit.stroke(def.color, 2) })
	UIKit.label({ Text = def.key, Size = UDim2.fromScale(1, 0.8), Position = UDim2.fromScale(0, 0.1), ZIndex = 6, Font = Enum.Font.GothamBold, Parent = badge })
	table.insert(keyBadges, badge)
	local cd = new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = R(4, 6, 12),
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = b,
	}, { UIKit.corner(14) })
	local cdText = UIKit.label({ Text = "", Size = UDim2.fromScale(0.8, 0.4), Position = UDim2.fromScale(0.1, 0.3), ZIndex = 4, Parent = b })
	local ring: { Frame } = {}
	if def.id == "R" then
		for i = 1, 20 do
			local a = (i - 1) / 20 * math.pi * 2
			table.insert(ring, new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, math.sin(a) * 42, 0.5, -math.cos(a) * 42),
				Size = UDim2.fromOffset(4, 9),
				Rotation = math.deg(a),
				BackgroundColor3 = DARK_SEG,
				BorderSizePixel = 0,
				Parent = b,
			}, { UIKit.corner(2) }))
		end
	end
	b.Activated:Connect(function()
		flashSlot(def.id)
		abilityPressed:Fire(def.id)
	end)
	return { def = def, button = b, stroke = stroke, scale = scale, cd = cd, cdText = cdText, ring = ring, ready = false }
end

local function updateSlots()
	local now = Workspace:GetServerTimeNow()
	for id, s in slots do
		if id == "R" then
			local charge = math.clamp(num(player, "UltCharge") or 0, 0, 100)
			local lit = math.floor(charge / 100 * #s.ring + 0.5)
			for i, seg in s.ring do
				seg.BackgroundColor3 = if i <= lit then s.def.color else DARK_SEG
			end
			s.cd.Size = UDim2.fromScale(1, 1 - charge / 100)
			s.cdText.Text = if charge >= 100 then "" else `{math.floor(charge)}%`
			local ready = charge >= 100
			if ready and not s.ready then
				Sfx.play("Coin")
				s.scale.Scale = 1.25
				TweenService:Create(s.scale, TweenInfo.new(0.4, Enum.EasingStyle.Elastic), { Scale = 1 }):Play()
			end
			s.ready = ready
			s.stroke.Color = if ready then (if math.sin(os.clock() * 8) > 0 then T.Gold else s.def.color) else s.def.color
		else
			local readyAt = num(player, "Cooldown_" .. id) or 0
			local maxCd = math.max(num(player, "CooldownMax_" .. id) or 1, 0.1)
			local left = readyAt - now
			if left > 0 then
				s.cd.Size = UDim2.fromScale(1, math.clamp(left / maxCd, 0, 1))
				s.cdText.Text = if left >= 10 then tostring(math.ceil(left)) else string.format("%.1f", left)
			else
				s.cd.Size = UDim2.fromScale(1, 0)
				s.cdText.Text = ""
			end
		end
	end
end

-- ===== уведомления =====
local toasts: Frame

local function toast(str: string, color: Color3)
	local g = new("CanvasGroup", {
		Size = UDim2.fromOffset(0, 42),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = T.Panel,
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
		Parent = toasts,
	}, {
		UIKit.corner(12),
		UIKit.stroke(color, 3),
		new("UISizeConstraint", { MaxSize = Vector2.new(560, 42) }),
		new("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16) }),
	})
	UIKit.label({
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		TextScaled = false,
		TextSize = 20,
		TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.45),
		Text = str,
		Parent = g,
	})
	local s = new("UIScale", { Scale = 0.6, Parent = g })
	TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(3.2, function()
		TweenService:Create(g, TweenInfo.new(0.4), { GroupTransparency = 1 }):Play()
		task.wait(0.45)
		g:Destroy()
	end)
	local list = {}
	for _, c in toasts:GetChildren() do
		if c:IsA("CanvasGroup") then
			table.insert(list, c)
		end
	end
	if #list > 4 then
		list[1]:Destroy()
	end
end

local KIND_COLOR: { [string]: Color3 } = { info = T.Cyan, warn = T.Orange, good = T.Acid, error = T.Red }

-- ===== лента убийств =====
local feed: Frame
local feedOrder = 0

local function addKill(killer: string, victim: string, hex: string)
	local ok, color = pcall(Color3.fromHex, hex)
	local c: Color3 = if ok then color else T.Orange
	local mine = killer == player.Name or killer == player.DisplayName
	feedOrder -= 1
	local row = new("CanvasGroup", {
		Size = UDim2.fromOffset(0, 32),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = T.Panel,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		LayoutOrder = feedOrder,
		Parent = feed,
	}, {
		UIKit.corner(10),
		UIKit.stroke(if mine then T.Gold else T.Stroke, if mine then 3 else 2),
		new("UISizeConstraint", { MaxSize = Vector2.new(320, 32) }),
		new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }),
	})
	UIKit.label({
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		TextScaled = false,
		TextSize = 17,
		RichText = true,
		Text = `<font color="#{c:ToHex()}">{esc(killer)}</font>  💥  {esc(victim)}`,
		Parent = row,
	})
	local count = 0
	for _, ch in feed:GetChildren() do
		if ch:IsA("CanvasGroup") then
			count += 1
		end
	end
	if count > 5 then
		local oldest: CanvasGroup? = nil
		for _, ch in feed:GetChildren() do
			if ch:IsA("CanvasGroup") and (not oldest or ch.LayoutOrder > oldest.LayoutOrder) then
				oldest = ch
			end
		end
		if oldest then
			oldest:Destroy()
		end
	end
	task.delay(7, function()
		if row.Parent then
			TweenService:Create(row, TweenInfo.new(0.5), { GroupTransparency = 1 }):Play()
			task.wait(0.55)
			row:Destroy()
		end
	end)
end

-- ===== сборка =====
function Hud.start()
	hud = new("ScreenGui", {
		Name = "TrackBHud",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 5,
		Parent = player:WaitForChild("PlayerGui"),
	})
	abilityPressed = new("BindableEvent", { Name = "AbilityPressed", Parent = hud })

	-- виньетка низкого HP (отдельный слой на весь экран)
	local vigGui = new("ScreenGui", { Name = "TrackBVignette", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 4, Parent = hud.Parent })
	-- края экрана — обычные Frame с градиентом (CanvasGroup на части устройств игнорирует GroupTransparency)
	local vigEdges: { Frame } = {}
	local vigT = 1
	local function setVignette(t: number)
		vigT = math.clamp(t, 0, 1)
		for _, f in vigEdges do
			f.BackgroundTransparency = vigT
		end
	end
	for _, e in {
		{ UDim2.fromScale(1, 0.2), UDim2.fromScale(0, 0), 90 },
		{ UDim2.fromScale(1, 0.2), UDim2.fromScale(0, 0.8), 270 },
		{ UDim2.fromScale(0.14, 1), UDim2.fromScale(0, 0), 0 },
		{ UDim2.fromScale(0.14, 1), UDim2.fromScale(0.86, 0), 180 },
	} do
		table.insert(vigEdges, new("Frame", { Size = e[1], Position = e[2], BackgroundColor3 = T.Red, BackgroundTransparency = 1, BorderSizePixel = 0, Parent = vigGui }, {
			new("UIGradient", { Rotation = e[3], Transparency = NumberSequence.new(0.15, 1) }),
		}))
	end

	-- --- верх: событие и босс ---
	local top = group("Event", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 8), Vector2.new(440, 116))
	local evPanel = UIKit.panel({ Size = UDim2.fromOffset(440, 60), StrokeThickness = 3, Radius = 14, Parent = top })
	local evStroke = evPanel:FindFirstChildOfClass("UIStroke") :: UIStroke
	local evTitle = UIKit.label({ Position = UDim2.fromOffset(12, 5), Size = UDim2.new(1, -24, 0, 28), Text = "", Parent = evPanel })
	local evSub = UIKit.label({ Position = UDim2.fromOffset(12, 34), Size = UDim2.new(1, -24, 0, 20), Text = "", TextColor3 = T.Muted, Font = Enum.Font.GothamBold, Parent = evPanel })
	local boss = new("Frame", { Position = UDim2.fromOffset(0, 66), Size = UDim2.fromOffset(440, 48), BackgroundTransparency = 1, Visible = false, Parent = top })
	local bossName = UIKit.label({ Size = UDim2.new(1, 0, 0, 18), Text = "", TextColor3 = T.Red, Parent = boss })
	local bossBar = makeBar(boss, UDim2.fromOffset(0, 22), Vector2.new(440, 24), T.Red)

	-- --- справа: лента убийств ---
	feed = group("KillFeed", Vector2.new(1, 0), UDim2.new(1, -10, 0, 8), Vector2.new(320, 220))
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = feed })

	-- --- уведомления ---
	-- уведомления — поверх окон меню
	local toastGui = new("ScreenGui", { Name = "TrackBToasts", ResetOnSpawn = false, DisplayOrder = 20, Parent = hud.Parent })
	toasts = group("Toasts", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 132), Vector2.new(560, 240))
	toasts.Parent = toastGui
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = toasts })

	-- --- низ-центр: щит, HP, слоты, «В ХАБ» ---
	local combat = group("Combat", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -12), Vector2.new(560, 146))
	local shieldBar = makeBar(combat, UDim2.fromOffset(80, 0), Vector2.new(400, 16), T.Shield)
	local shieldFrame = shieldBar.fill.Parent :: Frame
	local hpBar = makeBar(combat, UDim2.fromOffset(80, 20), Vector2.new(400, 30), T.Hp)
	local slotRow = new("Frame", { Position = UDim2.fromOffset(127, 72), Size = UDim2.fromOffset(306, 66), BackgroundTransparency = 1, Parent = combat })
	for i, d in SLOT_DEFS do
		slots[d.id] = buildSlot(slotRow, d, (i - 1) * 80)
	end
	local hubBtn = UIKit.button({
		Name = "HubButton",
		Position = UDim2.fromOffset(452, 80),
		Size = UDim2.fromOffset(106, 52),
		Text = "🏠 В ХАБ",
		BackgroundColor3 = BLUE,
		StrokeColor = T.Cyan,
		Parent = combat,
	}, function()
		Sfx.play("Click")
		Net.event("RequestHub"):FireServer()
	end)

	-- --- большая кнопка «В БОЙ!» (видна в Хабе) ---
	local battle = group("Battle", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -170), Vector2.new(300, 70))
	local battleBtn = UIKit.button({
		Size = UDim2.fromScale(1, 1),
		Text = "⚔  В БОЙ!",
		BackgroundColor3 = Color3.new(1, 1, 1),
		StrokeColor = T.Stroke,
		StrokeThickness = 4,
		Radius = 18,
		Parent = battle,
	}, function()
		Sfx.play("Click")
		Movement.requestBattle()
	end)
	new("UIGradient", { Color = ColorSequence.new(R(255, 170, 60), T.Orange), Rotation = 90, Parent = battleBtn })

	-- --- центр: отсчёт возврата в Хаб ---
	local center = group("HubCountdown", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.34), Vector2.new(520, 140))
	center.Visible = false
	UIKit.label({ Size = UDim2.new(1, 0, 0, 40), Text = "🏠 ВОЗВРАТ В ХАБ", TextColor3 = T.Cyan, StrokeThickness = 3, Parent = center })
	local bigNum = UIKit.label({ Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 80), Text = "3", StrokeThickness = 4, Parent = center })
	local numScale = new("UIScale", { Parent = bigNum })
	UIKit.label({ Position = UDim2.fromOffset(0, 118), Size = UDim2.new(1, 0, 0, 20), Text = "не двигайся", TextColor3 = T.Muted, Font = Enum.Font.GothamBold, Parent = center })

	-- --- слева снизу: валюты ---
	local wallet = group("Wallet", Vector2.new(0, 1), UDim2.new(0, 10, 1, -12), Vector2.new(340, 88))
	new("UIGridLayout", { CellSize = UDim2.fromOffset(164, 40), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = wallet })
	type Pill = { id: string, roll: (number) -> (), scale: UIScale, value: number }
	local pills: { Pill } = {}
	for i, c in GameData.Currencies do
		local p = UIKit.panel({ LayoutOrder = i, StrokeColor = c.color, StrokeThickness = 3, Radius = 20, Parent = wallet })
		UIKit.label({ Position = UDim2.fromOffset(6, 4), Size = UDim2.fromOffset(32, 32), Text = c.icon, Parent = p })
		local v = UIKit.label({ Position = UDim2.fromOffset(42, 7), Size = UDim2.new(1, -52, 0, 26), Text = "0", TextColor3 = c.color, TextXAlignment = Enum.TextXAlignment.Left, Parent = p })
		table.insert(pills, { id = c.id, roll = UIKit.rollNumber(v, UIKit.short), scale = new("UIScale", { Parent = p }), value = 0 })
	end

	-- --- слева: док меню 2×4 ---
	local dock = group("Dock", Vector2.new(0, 0.5), UDim2.new(0, 10, 0.5, -30), Vector2.new(140, 300))
	new("UIGridLayout", { CellSize = UDim2.fromOffset(64, 68), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = dock })
	local badges: { [string]: Frame } = {}
	for i, d in Menus.Dock do
		local b = UIKit.button({ LayoutOrder = i, Text = "", BackgroundColor3 = T.Panel, StrokeColor = d.color, StrokeThickness = 3, Radius = 14, Parent = dock }, function()
			Menus.open(d.id, nil)
		end)
		UIKit.label({ Position = UDim2.fromOffset(12, 4), Size = UDim2.fromOffset(40, 40), Text = d.icon, Parent = b })
		UIKit.label({ Position = UDim2.new(0, 2, 1, -20), Size = UDim2.new(1, -4, 0, 16), Text = d.title, TextColor3 = d.color, Parent = b })
		badges[d.id] = new("Frame", {
			Position = UDim2.new(1, -14, 0, -6),
			Size = UDim2.fromOffset(20, 20),
			BackgroundColor3 = T.Red,
			Visible = false,
			ZIndex = 5,
			Parent = b,
		}, { UIKit.corner(10), UIKit.stroke(nil, 2) })
		UIKit.label({ Size = UDim2.fromScale(1, 1), Text = "!", ZIndex = 6, Parent = badges[d.id] })
	end

	-- окна меню — отдельный слой поверх HUD
	local menuGui = new("ScreenGui", { Name = "TrackBMenus", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 10, Parent = hud.Parent })
	Menus.init(menuGui, registerScale)

	rescale()
	local function watchCamera()
		local cam = Workspace.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
		end
		rescale()
	end
	watchCamera()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(rescale)

	-- отклик слотов на нажатия (сама механика способностей — Трек А)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			flashSlot("LMB")
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.E then
			flashSlot("RMB")
		elseif input.KeyCode == Enum.KeyCode.Q then
			flashSlot("Q")
		elseif input.KeyCode == Enum.KeyCode.R then
			flashSlot("R")
		end
	end)

	-- --- события сервера ---
	Net.event("Notify").OnClientEvent:Connect(function(str: string, kind: string?)
		if typeof(str) ~= "string" then
			return
		end
		toast(str, KIND_COLOR[kind or "info"] or T.Cyan)
		if kind == "warn" or kind == "error" then
			Sfx.play("Warn")
		end
	end)
	Net.event("KillFeed").OnClientEvent:Connect(function(killer: string, victim: string, hex: string)
		addKill(killer, victim, hex)
	end)
	local countdown = 0
	Net.event("HubReturnState").OnClientEvent:Connect(function(sec: number)
		countdown += 1
		local token = countdown
		if sec > 0 then
			center.Visible = true
			task.spawn(function()
				for i = sec, 1, -1 do
					if countdown ~= token then
						return
					end
					bigNum.Text = tostring(i)
					numScale.Scale = 1.5
					TweenService:Create(numScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
					Sfx.play("Click")
					task.wait(1)
				end
			end)
		elseif sec < 0 then
			center.Visible = false
			toast("Возврат отменён — ты сдвинулся с места", T.Orange)
		else
			center.Visible = false
			toast("🏠 Добро пожаловать в Ангар!", T.Cyan)
		end
	end)

	-- --- обновление раз в 0.1 с ---
	local cachedBot: Instance? = nil
	local lastHp = -1
	local slow, fast = 0, 0
	RunService.Heartbeat:Connect(function(dt: number)
		fast += dt
		slow += dt
		if slow >= 1 then
			slow = 0
			cachedBot = nil
			for _, b in CollectionService:GetTagged("BattleBot") do
				if b:GetAttribute("OwnerUserId") == player.UserId then
					cachedBot = b
					break
				end
			end
			-- значки «!» на доке: готовые награды и выполненные квесты
			local elapsed = os.clock() - joinedAt
			local rewards = false
			for _, rw in GameData.PlaytimeRewards do
				if elapsed >= rw.minutes * 60 and player:GetAttribute("PlaytimeClaimed_" .. rw.minutes) ~= true then
					rewards = true
				end
			end
			local quests = false
			for _, q in GameData.DailyQuests do
				if (num(player, "Quest_" .. q.id) or 0) >= q.goal and player:GetAttribute("QuestClaimed_" .. q.id) ~= true then
					quests = true
				end
			end
			badges.Rewards.Visible = rewards
			badges.Quests.Visible = quests
		end
		if fast < 0.1 then
			return
		end
		fast = 0

		-- HP / щит: бот игрока (контракт BattleBot) или персонаж
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local hp, maxHp = 0, 100
		local bot = if cachedBot and cachedBot.Parent then cachedBot else nil
		if bot then
			hp = num(bot, "Health") or 0
			maxHp = num(bot, "MaxHealth") or 100
		elseif hum then
			hp = hum.Health
			maxHp = hum.MaxHealth
		end
		maxHp = math.max(maxHp, 1)
		local src: Instance? = bot or char
		local shield = num(src, "Shield") or 0
		local maxShield = num(src, "MaxShield") or 0
		local landing = char ~= nil and char:FindFirstChild("LandingShield") ~= nil
		setBar(hpBar, hp / maxHp)
		hpBar.label.Text = `❤ {math.ceil(hp)} / {math.ceil(maxHp)}`
		shieldFrame.Visible = landing or maxShield > 0
		if landing then
			setBar(shieldBar, 1)
			shieldBar.label.Text = "ЩИТ ВЫСАДКИ"
		else
			setBar(shieldBar, if maxShield > 0 then shield / maxShield else 0)
			shieldBar.label.Text = if maxShield > 0 then `🛡 {math.ceil(shield)}` else ""
		end
		if lastHp >= 0 and hp < lastHp - 0.5 then
			Shake.add(math.clamp((lastHp - hp) / maxHp * 2, 0.1, 0.5))
			setVignette(0.2)
		end
		lastHp = hp
		local danger = math.clamp((0.35 - hp / maxHp) / 0.35, 0, 1)
		local goal = if hp <= 0 then 1 else 1 - danger * (0.55 + 0.25 * math.sin(os.clock() * 6))
		if math.abs(goal - vigT) > 0.005 then
			setVignette(vigT + (goal - vigT) * 0.25)
		end

		-- Хаб: «В БОЙ!» вместо «В ХАБ»
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local inHub = root ~= nil and root:IsA("BasePart") and MapConfig.isInHub(root.Position)
		battle.Visible = inHub and not Movement.isBusy()
		hubBtn.Visible = not inHub
		battleBtn.Rotation = math.sin(os.clock() * 3) * 1.5

		-- событие и босс (атрибуты Workspace от сервера событий)
		local now = Workspace:GetServerTimeNow()
		local evName = Workspace:GetAttribute("EventName")
		local evColor = Workspace:GetAttribute("EventColor")
		local accent: Color3 = if typeof(evColor) == "Color3" then evColor else T.Cyan
		if typeof(evName) == "string" and evName ~= "" then
			local ends = num(Workspace, "EventEndsAt") or now
			local info = Workspace:GetAttribute("EventInfo")
			evTitle.Text = `{evName} · {mmss(ends - now)}`
			evTitle.TextColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.25)
			evSub.Text = if typeof(info) == "string" then info else ""
			evStroke.Color = accent
		else
			local nextAt = num(Workspace, "EventNextAt")
			local nextName = Workspace:GetAttribute("EventNextName")
			local phase = Workspace:GetAttribute("LightPhase")
			evTitle.Text = "⚔ СВОБОДНЫЙ БОЙ · " .. (if phase == "Night" then "НОЧЬ" else "ЗАКАТ")
			evTitle.TextColor3 = T.Text
			evSub.Text = if nextAt and typeof(nextName) == "string" then `Скоро: {nextName} через {mmss(nextAt - now)}` else "Арена открыта"
			evStroke.Color = T.Stroke
		end
		local bHp = num(Workspace, "BossHealth") or 0
		local bMax = num(Workspace, "BossMaxHealth") or 0
		boss.Visible = bMax > 0 and bHp > 0
		if boss.Visible then
			local bn = Workspace:GetAttribute("BossName")
			bossName.Text = `☠ {if typeof(bn) == "string" then bn else "БОСС"}`
			setBar(bossBar, bHp / bMax)
			bossBar.label.Text = `{UIKit.short(bHp)} / {UIKit.short(bMax)}`
		end

		-- валюты: атрибуты игрока (или leaderstats)
		local ls = player:FindFirstChild("leaderstats")
		for _, p in pills do
			local v = num(player, p.id)
			if v == nil and ls then
				local s = ls:FindFirstChild(p.id)
				if s and (s:IsA("IntValue") or s:IsA("NumberValue")) then
					v = s.Value
				end
			end
			local value = v or 0
			if value ~= p.value then
				if value > p.value then
					p.scale.Scale = 1.15
					TweenService:Create(p.scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
				end
				p.value = value
				p.roll(value)
			end
		end

		updateSlots()
	end)
end

return Hud
