--!strict
-- Lobby (Трек Б): всё, что игрок делает вне арены.
--   • нижняя панель: мой робот (3D-превью), выбор арены, сложность бота, «БОЙ С БОТОМ» / «БОЙ С ИГРОКОМ»,
--     а в очереди — место в очереди и «Выйти»
--   • окно «Гараж»: все роботы Трека А с фильтром по весу, вращающаяся модель, характеристики, «ВЫБРАТЬ»
--   • терминалы в пит-зоне (ProximityPrompt с атрибутом TrackBOpen) открывают гараж / подсвечивают панель

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RobotCatalog = require(Shared:WaitForChild("RobotCatalog")) :: any
local Remotes = require(Shared:WaitForChild("Remotes")) :: any
local TB = Shared:WaitForChild("TrackB")
local Net = require(TB:WaitForChild("Net"))
local Venue = require(TB:WaitForChild("Venue"))
local Rules = require(TB:WaitForChild("MatchRules"))
local RobotText = require(TB:WaitForChild("RobotText"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local T = UIKit.Theme
local F = UIKit.Font
local new = UIKit.new

local Lobby = {}

local WEAPON_NAMES = RobotText.Weapon
local WEIGHT_NAMES = RobotText.Weight

local player = Players.LocalPlayer
local gui: ScreenGui
local menuGui: ScreenGui
local bar: Frame
local barStroke: UIStroke
local barScale: UIScale
local garage: Frame
local garageScale: UIScale
local dim: Frame

local state: any = nil
local localSlot: string? = nil
local camera: any = nil
local tvButton: TextButton
local tvScale: UIScale
local arenaChoice = "kstu_official"
local difficultyChoice = "normal"

-- ── превью роботов ───────────────────────────────────────────────────────────

local previewEvent = Net.event("Preview")

local function previewModel(robotId: string, timeout: number): Model?
	local folder = ReplicatedStorage:FindFirstChild("TrackBPreviews")
	local existing = folder and folder:FindFirstChild(robotId)
	if existing and existing:IsA("Model") then
		return existing
	end
	previewEvent:FireServer(robotId)
	local f = ReplicatedStorage:WaitForChild("TrackBPreviews", timeout)
	local m = f and f:WaitForChild(robotId, timeout)
	return if m and m:IsA("Model") then m else nil
end

type Viewer = { frame: ViewportFrame, cam: Camera, model: Model?, center: Vector3, dist: number, angle: number, token: number }
local viewers: { Viewer } = {}

local function makeViewer(parent: Instance, props: UIKit.Props): Viewer
	local vf = new("ViewportFrame", props)
	vf.BackgroundColor3 = props.BackgroundColor3 or T.Panel2
	vf.BackgroundTransparency = props.BackgroundTransparency or 0
	vf.Ambient = Color3.fromRGB(150, 154, 164)
	vf.LightColor = Color3.fromRGB(255, 246, 232)
	vf.LightDirection = Vector3.new(-0.5, -1, -0.4)
	vf.Parent = parent
	UIKit.corner(props.Radius or 8, vf)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	cam.Parent = vf
	vf.CurrentCamera = cam
	local v: Viewer = { frame = vf, cam = cam, model = nil, center = Vector3.zero, dist = 8, angle = 0.6, token = 0 }
	table.insert(viewers, v)
	return v
end

local function showRobot(v: Viewer, robotId: string)
	v.token += 1
	local token = v.token
	task.spawn(function()
		local src = previewModel(robotId, 6)
		if token ~= v.token then
			return
		end
		if v.model then
			v.model:Destroy()
			v.model = nil
		end
		if not src then
			return
		end
		local m = src:Clone()
		m.Parent = v.frame
		local cf, size = m:GetBoundingBox()
		v.model = m
		v.center = cf.Position
		v.dist = math.max(size.X, size.Y, size.Z) * 1.9 + 1
	end)
end

local function spinViewers(dt: number)
	for _, v in viewers do
		if v.frame.Visible and v.model then
			v.angle += dt * 0.6
			local dir = Vector3.new(math.cos(v.angle), 0.55, math.sin(v.angle)).Unit
			v.cam.CFrame = CFrame.lookAt(v.center + dir * v.dist, v.center)
		end
	end
end

-- ── мелкие элементы ──────────────────────────────────────────────────────────

local function chip(parent: Instance, text: string, size: UDim2, onClick: () -> ()): TextButton
	return UIKit.button({ Parent = parent, Size = size, Text = text, TextSize = 14, Radius = 7, BackgroundColor3 = T.Panel2 }, onClick)
end

local function setChip(b: TextButton, on: boolean)
	b:SetAttribute("BaseColor", if on then T.Amber else T.Panel2)
	b.TextColor3 = if on then T.AmberText else T.Text
end

-- ── нижняя панель ────────────────────────────────────────────────────────────

local barViewer: Viewer
local robotNameLabel: TextLabel
local robotInfoLabel: TextLabel
local arenaChips: { [string]: TextButton } = {}
local diffChips: { [string]: TextButton } = {}
local actions: Frame
local queuedBox: Frame
local queuedText: TextLabel

local function sendJoin(m: string)
	Sfx.play("Click")
	Net.event("Queue"):FireServer({ action = "join", mode = m, arena = arenaChoice, difficulty = difficultyChoice })
end

local function refreshChips()
	for id, b in arenaChips do
		setChip(b, id == arenaChoice)
	end
	for id, b in diffChips do
		setChip(b, id == difficultyChoice)
	end
end

local function refreshRobot()
	local id = player:GetAttribute("TrackBRobot")
	if typeof(id) ~= "string" then
		return
	end
	local spec = RobotCatalog.getRobotSpecById(id)
	robotNameLabel.Text = spec.name
	robotInfoLabel.Text = (WEAPON_NAMES[spec.weaponType] or spec.weaponType) .. " · " .. spec.massKg .. " кг"
	showRobot(barViewer, id)
end

local function refreshQueue()
	local queued = player:GetAttribute("TrackBQueued")
	local pos = player:GetAttribute("TrackBQueuePos")
	local inQueue = typeof(queued) == "string"
	actions.Visible = not inQueue
	queuedBox.Visible = inQueue
	if inQueue then
		local what = if queued == "pvp" then "Бой с игроком" else "Бой с ботом"
		local line = what .. " · ты " .. tostring(pos or 1) .. "-й в очереди"
		if queued == "pvp" and state and (state.queueSize or 0) < 2 then
			line ..= "\nЖдём второго пилота…"
		end
		queuedText.Text = line
	end
end

local openGarage: (() -> ())? = nil

-- ── «Смотреть бой»: ТВ-камера для зрителей ───────────────────────────────────

local function refreshTv()
	if not tvButton then
		return
	end
	local live = state ~= nil and state.stage ~= "idle" and localSlot == nil
	tvButton.Visible = live and camera ~= nil
	local on = camera ~= nil and camera.isTv()
	tvButton.Text = if on then "Обычная камера  (T)" else "Смотреть бой  (T)"
	tvButton:SetAttribute("BaseColor", if on then T.Panel2 else T.Amber)
	tvButton.TextColor3 = if on then T.Text else T.AmberText
end

local function toggleTv()
	if not camera or not tvButton.Visible then
		return
	end
	Sfx.play("Click")
	camera.setTv(not camera.isTv())
	refreshTv()
end

local function buildTvButton()
	local holder = new("Frame", {
		Parent = gui,
		Name = "TvHolder",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0.3, 0),
		Size = UDim2.fromOffset(220, 38),
		BackgroundTransparency = 1,
	})
	tvScale = new("UIScale", { Parent = holder })
	tvButton = UIKit.button({
		Parent = holder,
		Name = "TvButton",
		Size = UDim2.fromScale(1, 1),
		Text = "Смотреть бой  (T)",
		TextSize = 16,
		FontFace = F.Bold,
		BackgroundColor3 = T.Amber,
		TextColor3 = T.AmberText,
		NoStroke = true,
		Visible = false,
	}, toggleTv)
end

local function buildBar()
	bar = UIKit.panel({
		Parent = gui,
		Name = "LobbyBar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromOffset(880, 100),
		Radius = 14,
	})
	barStroke = bar:FindFirstChildOfClass("UIStroke") :: UIStroke
	barScale = new("UIScale", { Parent = bar })

	-- робот
	barViewer = makeViewer(bar, { Size = UDim2.fromOffset(84, 84), Position = UDim2.fromOffset(8, 8), Radius = 10 })
	robotNameLabel = UIKit.label({ Parent = bar, Position = UDim2.fromOffset(102, 12), Size = UDim2.fromOffset(170, 24), TextSize = 20, FontFace = F.Heavy, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false })
	robotInfoLabel = UIKit.label({ Parent = bar, Position = UDim2.fromOffset(102, 36), Size = UDim2.fromOffset(170, 32), TextSize = 13, FontFace = F.Medium, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
	UIKit.button({ Parent = bar, Position = UDim2.fromOffset(102, 66), Size = UDim2.fromOffset(120, 26), Text = "Гараж", TextSize = 14 }, function()
		if openGarage then
			openGarage()
		end
	end)

	local function divider(x: number)
		new("Frame", { Parent = bar, Position = UDim2.fromOffset(x, 14), Size = UDim2.new(0, 1, 1, -28), BackgroundColor3 = T.Stroke, BackgroundTransparency = 0.88, BorderSizePixel = 0 })
	end
	divider(282)

	-- арена
	UIKit.label({ Parent = bar, Position = UDim2.fromOffset(296, 8), Size = UDim2.fromOffset(170, 18), Text = "Арена", TextSize = 13, FontFace = F.Medium, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Left })
	for i, id in Venue.ArenaOrder do
		local label = if id == "kstu_official" then "КГТУ · 8×8 м" else "С ловушками · 12×12 м"
		local b = chip(bar, label, UDim2.fromOffset(176, 28), function()
			arenaChoice = id
			Sfx.play("Click")
			refreshChips()
		end)
		b.Position = UDim2.fromOffset(296, 28 + (i - 1) * 34)
		arenaChips[id] = b
	end
	divider(484)

	-- сложность бота
	UIKit.label({ Parent = bar, Position = UDim2.fromOffset(498, 8), Size = UDim2.fromOffset(160, 18), Text = "Сложность бота", TextSize = 13, FontFace = F.Medium, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Left })
	for i, id in Rules.Difficulties do
		local b = chip(bar, (Rules.DifficultyNames :: any)[id], UDim2.fromOffset(52, 28), function()
			difficultyChoice = id
			Sfx.play("Click")
			refreshChips()
			Remotes.getEvent("SelectRobot"):FireServer(nil, nil, id)
		end)
		b.Position = UDim2.fromOffset(498 + (i - 1) * 56, 28)
		b.TextSize = 13
		diffChips[id] = b
	end
	UIKit.label({ Parent = bar, Position = UDim2.fromOffset(498, 62), Size = UDim2.fromOffset(164, 30), Text = "Профи блокирует и\nобходит колонны", TextSize = 12, FontFace = F.Medium, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
	divider(676)

	-- кнопки боя
	actions = new("Frame", { Parent = bar, Position = UDim2.fromOffset(690, 10), Size = UDim2.fromOffset(178, 80), BackgroundTransparency = 1 })
	UIKit.button({ Parent = actions, Size = UDim2.fromOffset(178, 42), Text = "БОЙ С БОТОМ", TextSize = 18, FontFace = F.Heavy, BackgroundColor3 = T.Amber, TextColor3 = T.AmberText, NoStroke = true }, function()
		sendJoin("ai")
	end)
	UIKit.button({ Parent = actions, Position = UDim2.fromOffset(0, 48), Size = UDim2.fromOffset(178, 32), Text = "БОЙ С ИГРОКОМ", TextSize = 15 }, function()
		sendJoin("pvp")
	end)

	queuedBox = new("Frame", { Parent = bar, Position = UDim2.fromOffset(690, 10), Size = UDim2.fromOffset(178, 80), BackgroundTransparency = 1, Visible = false })
	queuedText = UIKit.label({ Parent = queuedBox, Size = UDim2.fromOffset(178, 44), TextSize = 14, Text = "" })
	UIKit.button({ Parent = queuedBox, Position = UDim2.fromOffset(0, 48), Size = UDim2.fromOffset(178, 32), Text = "Выйти из очереди", TextSize = 14 }, function()
		Sfx.play("Click")
		Net.event("Queue"):FireServer({ action = "leave" })
	end)
end

local function flashBar()
	if not barStroke then
		return
	end
	barStroke.Color = T.Amber
	barStroke.Transparency = 0
	barStroke.Thickness = 3
	TweenService:Create(barStroke, TweenInfo.new(1.6, Enum.EasingStyle.Quad), { Transparency = 0.88, Thickness = 1 }):Play()
	task.delay(1.6, function()
		barStroke.Color = T.Stroke
	end)
end

-- ── гараж ────────────────────────────────────────────────────────────────────

local garageViewer: Viewer
local detailName: TextLabel
local detailSub: TextLabel
local detailWeapon: TextLabel
local statBars: { [string]: { set: (number, Color3?) -> (), value: TextLabel } } = {}
local pickButton: TextButton
local grid: ScrollingFrame
local selectedId: string? = nil
local filter = "all"
local filterChips: { [string]: TextButton } = {}
local cards: { [string]: TextButton } = {}

local function energyKj(spec: any): number
	return RobotCatalog.computeWeaponEnergyJ(spec.weaponInertiaKgM2, spec.weaponMaxRpm) / 1000
end

local function selectCard(id: string)
	selectedId = id
	local spec = RobotCatalog.getRobotSpecById(id)
	for cid, c in cards do
		local st = c:FindFirstChildOfClass("UIStroke")
		if st then
			st.Color = if cid == id then T.Amber else T.Stroke
			st.Transparency = if cid == id then 0 else 0.88
			st.Thickness = if cid == id then 2 else 1
		end
	end
	detailName.Text = spec.name
	detailSub.Text = spec.subtitle
	detailWeapon.Text = (WEAPON_NAMES[spec.weaponType] or spec.weaponType) .. " · " .. (WEIGHT_NAMES[spec.weightClass or "medium"] or "")
	statBars.hp.set(spec.maxHp / 170)
	statBars.hp.value.Text = tostring(spec.maxHp)
	statBars.speed.set(spec.maxSpeedMps / 8)
	statBars.speed.value.Text = string.format("%.1f м/с", spec.maxSpeedMps)
	local kj = energyKj(spec)
	statBars.energy.set(kj / 24)
	statBars.energy.value.Text = if kj > 0.05 then string.format("%.1f кДж", kj) else "—"
	statBars.mass.set(spec.massKg / 120)
	statBars.mass.value.Text = spec.massKg .. " кг"
	local current = player:GetAttribute("TrackBRobot") == id
	pickButton.Text = if current then "ВЫБРАН" else "ВЫБРАТЬ"
	pickButton:SetAttribute("BaseColor", if current then T.Panel3 else T.Amber)
	pickButton.TextColor3 = if current then T.Muted else T.AmberText
	showRobot(garageViewer, id)
end

local function rebuildGrid()
	for _, c in grid:GetChildren() do
		if c:IsA("TextButton") then
			c:Destroy()
		end
	end
	table.clear(cards)
	for i, spec in RobotCatalog.getAllRobots() do
		local wc = spec.weightClass or "medium"
		if filter ~= "all" and wc ~= filter then
			continue
		end
		local card = UIKit.button({ Parent = grid, Text = "", LayoutOrder = i, BackgroundColor3 = T.Panel2, Radius = 8 }, function()
			Sfx.play("Click")
			selectCard(spec.id)
		end)
		new("Frame", { Parent = card, Size = UDim2.new(0, 5, 1, -14), Position = UDim2.fromOffset(7, 7), BackgroundColor3 = spec.accentColor, BorderSizePixel = 0 })
		UIKit.label({ Parent = card, Position = UDim2.fromOffset(18, 8), Size = UDim2.new(1, -24, 0, 22), Text = spec.name, TextSize = 17, FontFace = F.Heavy, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false })
		UIKit.label({ Parent = card, Position = UDim2.fromOffset(18, 30), Size = UDim2.new(1, -24, 0, 18), Text = WEAPON_NAMES[spec.weaponType] or spec.weaponType, TextSize = 13, FontFace = F.Medium, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false })
		UIKit.label({ Parent = card, Position = UDim2.fromOffset(18, 48), Size = UDim2.new(1, -24, 0, 16), Text = (WEIGHT_NAMES[wc] or "") .. " · " .. spec.massKg .. " кг", TextSize = 12, FontFace = F.Medium, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Left })
		cards[spec.id] = card
	end
	if selectedId and cards[selectedId] then
		selectCard(selectedId)
	end
end

local function closeGarage()
	if garage.Visible then
		Sfx.play("Close")
	end
	garage.Visible = false
	dim.Visible = false
end

local function buildGarage()
	dim = new("Frame", { Parent = menuGui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, Visible = false, Active = true })
	garage = UIKit.panel({
		Parent = menuGui,
		Name = "Garage",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(900, 560),
		Radius = 16,
		Visible = false,
		BackgroundTransparency = 0,
	})
	garageScale = new("UIScale", { Parent = garage })
	UIKit.label({ Parent = garage, Position = UDim2.fromOffset(24, 16), Size = UDim2.fromOffset(500, 32), Text = "ГАРАЖ · ВЫБОР РОБОТА", TextSize = 26, FontFace = F.Heavy, TextXAlignment = Enum.TextXAlignment.Left })
	UIKit.button({ Parent = garage, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 14), Size = UDim2.fromOffset(38, 38), Text = "X", TextSize = 18, Radius = 10 }, closeGarage)

	-- фильтры
	local filters = { { "all", "Все" }, { "light", "Лёгкие" }, { "medium", "Средние" }, { "heavy", "Тяжёлые" } }
	for i, f in filters do
		local b = chip(garage, f[2], UDim2.fromOffset(100, 30), function()
			filter = f[1]
			Sfx.play("Click")
			for id, c in filterChips do
				setChip(c, id == filter)
			end
			rebuildGrid()
		end)
		b.Position = UDim2.fromOffset(24 + (i - 1) * 106, 60)
		filterChips[f[1]] = b
	end
	setChip(filterChips.all, true)

	grid = new("ScrollingFrame", {
		Parent = garage,
		Position = UDim2.fromOffset(24, 100),
		Size = UDim2.fromOffset(474, 440),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = T.Muted,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	})
	new("UIGridLayout", { Parent = grid, CellSize = UDim2.fromOffset(150, 72), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder })
	new("UIPadding", { Parent = grid, PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2) })

	-- карточка робота справа
	local right = new("Frame", { Parent = garage, Position = UDim2.fromOffset(514, 60), Size = UDim2.fromOffset(362, 480), BackgroundTransparency = 1 })
	garageViewer = makeViewer(right, { Size = UDim2.fromOffset(362, 196), Radius = 12, BackgroundColor3 = Color3.fromRGB(44, 50, 60) })
	detailName = UIKit.label({ Parent = right, Position = UDim2.fromOffset(0, 204), Size = UDim2.fromOffset(362, 30), TextSize = 26, FontFace = F.Heavy, TextXAlignment = Enum.TextXAlignment.Left })
	detailWeapon = UIKit.label({ Parent = right, Position = UDim2.fromOffset(0, 234), Size = UDim2.fromOffset(362, 20), TextSize = 15, TextColor3 = T.Amber, TextXAlignment = Enum.TextXAlignment.Left })
	detailSub = UIKit.label({ Parent = right, Position = UDim2.fromOffset(0, 256), Size = UDim2.fromOffset(362, 36), TextSize = 13, FontFace = F.Medium, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
	for i, s in { { "hp", "Прочность", T.Green }, { "speed", "Скорость", T.Blue }, { "energy", "Энергия оружия", T.Amber }, { "mass", "Масса", T.Muted } } do
		local y = 296 + (i - 1) * 32
		UIKit.label({ Parent = right, Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(130, 20), Text = s[2] :: string, TextSize = 14, FontFace = F.Medium, TextXAlignment = Enum.TextXAlignment.Left })
		local set = UIKit.bar(right, { Position = UDim2.fromOffset(132, y + 5), Size = UDim2.fromOffset(140, 10) }, s[3] :: Color3)
		local value = UIKit.label({ Parent = right, Position = UDim2.fromOffset(276, y), Size = UDim2.fromOffset(86, 20), TextSize = 14, FontFace = F.Mono, TextXAlignment = Enum.TextXAlignment.Right })
		statBars[s[1] :: string] = { set = set, value = value }
	end
	pickButton = UIKit.button({ Parent = right, Position = UDim2.fromOffset(0, 430), Size = UDim2.fromOffset(362, 46), Text = "ВЫБРАТЬ", TextSize = 20, FontFace = F.Heavy, BackgroundColor3 = T.Amber, TextColor3 = T.AmberText, NoStroke = true }, function()
		if selectedId and player:GetAttribute("TrackBRobot") ~= selectedId then
			Sfx.play("Click")
			Remotes.getEvent("SelectRobot"):FireServer(selectedId)
		end
	end)
	rebuildGrid()

	openGarage = function()
		Sfx.play("Open")
		dim.Visible = true
		garage.Visible = true
		local id = player:GetAttribute("TrackBRobot")
		selectCard(if typeof(id) == "string" then id else RobotCatalog.getAllRobots()[1].id)
	end
end

-- ── обновление ───────────────────────────────────────────────────────────────

local function rescale()
	local vp = Workspace.CurrentCamera.ViewportSize
	local k = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.5, 1.1)
	barScale.Scale = math.min(k, (vp.X - 20) / 880)
	tvScale.Scale = k
	garageScale.Scale = math.min(k * 1.05, (vp.X - 20) / 900, (vp.Y - 20) / 560)
end

function Lobby.setState(s: any, slot: string?)
	state = s
	localSlot = slot
	local piloting = slot ~= nil and s.stage ~= "idle"
	bar.Visible = not piloting
	if piloting then
		closeGarage()
	end
	refreshQueue()
	refreshTv()
end

function Lobby.isOpen(): boolean
	return garage ~= nil and garage.Visible
end

function Lobby.start(cameraController: any)
	camera = cameraController
	gui = new("ScreenGui", { Name = "TrackBLobby", ResetOnSpawn = false, DisplayOrder = 4, Parent = player:WaitForChild("PlayerGui") })
	menuGui = new("ScreenGui", { Name = "TrackBMenus", ResetOnSpawn = false, DisplayOrder = 10, Parent = player:WaitForChild("PlayerGui") })
	buildBar()
	buildGarage()
	buildTvButton()
	local a = player:GetAttribute("TrackBArena")
	if typeof(a) == "string" then
		arenaChoice = a
	end
	local d = player:GetAttribute("TrackBDifficulty")
	if typeof(d) == "string" then
		difficultyChoice = d
	end
	refreshChips()
	refreshRobot()
	refreshQueue()
	player.AttributeChanged:Connect(function(name: string)
		if name == "TrackBRobot" then
			refreshRobot()
			if garage.Visible and selectedId then
				selectCard(selectedId)
			end
		elseif name == "TrackBQueued" or name == "TrackBQueuePos" then
			refreshQueue()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local open = prompt:GetAttribute("TrackBOpen")
		if open == "robots" and openGarage then
			openGarage()
		elseif open == "queue" then
			flashBar()
			Sfx.play("Open")
		end
	end)
	UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
		if not processed and io.KeyCode == Enum.KeyCode.T then
			toggleTv()
		end
	end)
	rescale()
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	RunService.RenderStepped:Connect(spinViewers)
end

return Lobby
