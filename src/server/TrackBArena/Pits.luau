--!strict
-- Pits (Трек Б): пит-зона за пультом пилотов. Точка появления, терминал «Гараж» (выбор робота),
-- стойка регистрации на бой, пьедестал чемпиона, табло очереди и лучших пилотов, правила,
-- шесть боксов с верстаками и роботами на подставках.
-- Терминалы открывают окна интерфейса через атрибут ProximityPrompt «TrackBOpen».

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Venue = require(Shared:WaitForChild("TrackB"):WaitForChild("Venue"))
local RobotCatalog = require(Shared:WaitForChild("RobotCatalog")) :: any
local Kit = require(script.Parent:WaitForChild("Kit"))
local Previews = require(script.Parent:WaitForChild("Previews"))

local P = Venue.Palette
local PITS = Venue.Pits
local HALL = Venue.Hall

local Pits = {}

type Board = { rows: { TextLabel }, title: TextLabel }
local boards: { [string]: Board } = {}
local champion: { model: Model?, label: TextLabel?, stand: BasePart? } = {}

local function prompt(part: BasePart, action: string, object: string, open: string)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = 0
	p.MaxActivationDistance = 11
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p:SetAttribute("TrackBOpen", open)
	p.Parent = part
end

local function board(parent: Instance, name: string, title: string, cf: CFrame, size: Vector2, rowsCount: number): Board
	local part = Kit.part(parent, { Name = name, Size = Vector3.new(size.X, size.Y, 0.4), CFrame = cf, Color = P.Screen })
	Kit.part(parent, { Name = name .. "Frame", Size = Vector3.new(size.X + 0.8, size.Y + 0.8, 0.3), CFrame = cf * CFrame.new(0, 0, 0.3), Color = P.Trim, Material = Enum.Material.Metal })
	local gui = Kit.screen(part, Enum.NormalId.Front, "Board", 26)
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(26, 30, 38)
	bg.BorderSizePixel = 0
	bg.Parent = gui
	local head = Instance.new("TextLabel")
	head.Name = "Title"
	head.Size = UDim2.fromScale(1, 0.16)
	head.BackgroundColor3 = P.Amber
	head.BorderSizePixel = 0
	head.FontFace = Kit.FontHeavy
	head.TextScaled = true
	head.TextColor3 = Color3.fromRGB(34, 30, 24)
	head.Text = title
	head.Parent = bg
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.02, 0)
	pad.PaddingBottom = UDim.new(0.02, 0)
	pad.Parent = head
	local list = Instance.new("Frame")
	list.Name = "Rows"
	list.Position = UDim2.fromScale(0.04, 0.2)
	list.Size = UDim2.fromScale(0.92, 0.77)
	list.BackgroundTransparency = 1
	list.Parent = bg
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0.012, 0)
	layout.Parent = list
	local rows: { TextLabel } = {}
	for i = 1, rowsCount do
		local r = Instance.new("TextLabel")
		r.Name = "Row" .. i
		r.LayoutOrder = i
		r.Size = UDim2.fromScale(1, 1 / rowsCount - 0.014)
		r.BackgroundColor3 = if i % 2 == 0 then Color3.fromRGB(34, 39, 48) else Color3.fromRGB(30, 34, 42)
		r.BorderSizePixel = 0
		r.FontFace = Kit.FontBold
		r.TextScaled = true
		r.TextXAlignment = Enum.TextXAlignment.Left
		r.TextColor3 = Color3.fromRGB(226, 230, 236)
		r.Text = ""
		r.Parent = list
		local rp = Instance.new("UIPadding")
		rp.PaddingLeft = UDim.new(0.03, 0)
		rp.PaddingTop = UDim.new(0.12, 0)
		rp.PaddingBottom = UDim.new(0.12, 0)
		rp.Parent = r
		table.insert(rows, r)
	end
	local b = { rows = rows, title = head }
	boards[name] = b
	return b
end

local function floorAndLights(m: Model)
	Kit.box(m, "PitFloor", Vector3.new(-HALL.halfX, -0.05, PITS.minZ), Vector3.new(HALL.halfX, 0.02, PITS.maxZ + 2), P.Epoxy, Enum.Material.SmoothPlastic)
	-- полоса входа в пит-зону и надпись на полу
	Kit.hazardStripe(m, Vector3.new(-HALL.halfX + 1, 0.03, PITS.minZ), Vector3.new(HALL.halfX - 1, 0.03, PITS.minZ), 1, 3, P.Amber, P.Epoxy)
	local word = Kit.part(m, {
		Name = "PitWord",
		Size = Vector3.new(26, 0.02, 5),
		CFrame = CFrame.new(0, 0.035, PITS.minZ + 4) * CFrame.Angles(0, math.rad(180), 0),
		Color = P.Epoxy,
		CanCollide = false,
		CastShadow = false,
	})
	Kit.sign(word, Enum.NormalId.Top, "ПИТ-ЗОНА", P.Amber, 20, true)
	-- дорожка от точки появления к арене
	for _, sx in { -1, 1 } do
		Kit.part(m, {
			Name = "LaneLine",
			Size = Vector3.new(0.4, 0.02, 40),
			CFrame = CFrame.new(sx * 6, 0.035, PITS.minZ + 26),
			Color = P.Line,
			Transparency = 0.4,
			CanCollide = false,
			CastShadow = false,
		})
	end
	-- подвесные светильники
	for _, x in { -34, 0, 34 } do
		for _, z in { 60, 90 } do
			local bar = Kit.part(m, { Name = "PitLamp", Size = Vector3.new(18, 0.7, 1.4), CFrame = CFrame.new(x, 17, z), Color = P.Trim, Material = Enum.Material.Metal, CanCollide = false })
			Kit.surfaceLight(bar, Enum.NormalId.Bottom, P.Warm, 1.3, 24, 120)
			Kit.part(m, { Name = "PitLampGlow", Size = Vector3.new(17, 0.1, 0.9), CFrame = CFrame.new(x, 16.6, z), Color = P.Warm, Material = Enum.Material.Neon, Transparency = 0.3, CanCollide = false, CastShadow = false })
			for _, dx in { -7, 7 } do
				Kit.box(m, "PitLampCable", Vector3.new(x + dx - 0.1, 17.3, z - 0.1), Vector3.new(x + dx + 0.1, HALL.height, z + 0.1), P.Trim, Enum.Material.Metal)
			end
		end
	end
end

local function spawnPad(m: Model)
	local sp = Kit.part(m, {
		Name = "PitSpawn",
		Class = "SpawnLocation",
		Size = Vector3.new(12, 0.4, 8),
		CFrame = CFrame.new(PITS.spawn + Vector3.new(0, 0.2, 0)),
		Color = Color3.fromRGB(96, 104, 116),
		Material = Enum.Material.SmoothPlastic,
	}) :: SpawnLocation
	sp.Neutral = true
	sp.Duration = 0
	sp.AllowTeamChangeOnTouch = false
	Kit.sign(sp, Enum.NormalId.Top, "СТАРТ", P.Line, 16, true)
end

local function terminal(m: Model, pos: Vector3, title: string, action: string, object: string, open: string, accent: Color3)
	local t = Kit.model(m, "Terminal_" .. open)
	local base = Kit.part(t, { Name = "Base", Size = Vector3.new(7, 3.4, 3), CFrame = CFrame.new(pos + Vector3.new(0, 1.7, 0)), Color = P.Trim, Material = Enum.Material.Metal })
	Kit.part(t, { Name = "Accent", Size = Vector3.new(7.05, 0.35, 3.05), CFrame = CFrame.new(pos + Vector3.new(0, 3.2, 0)), Color = accent, CanCollide = false })
	local screen = Kit.part(t, {
		Name = "Screen",
		Size = Vector3.new(6.4, 3.6, 0.3),
		CFrame = CFrame.new(pos + Vector3.new(0, 5.6, 0.6)) * CFrame.Angles(math.rad(-12), 0, 0),
		Color = P.Screen,
	})
	-- экран смотрит к точке появления (+Z)
	Kit.sign(screen, Enum.NormalId.Back, title, accent, 40, true)
	Kit.surfaceLight(screen, Enum.NormalId.Back, accent, 0.5, 8)
	prompt(base, action, object, open)
end

local function turntable(m: Model)
	local pos = PITS.turntable
	local flat = CFrame.Angles(0, 0, math.rad(90))
	Kit.part(m, { Name = "Pedestal", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.4, 14, 14), CFrame = CFrame.new(pos + Vector3.new(0, 0.7, 0)) * flat, Color = P.SteelDark, Material = Enum.Material.Metal })
	local ring = Kit.part(m, { Name = "PedestalRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 14.4, 14.4), CFrame = CFrame.new(pos + Vector3.new(0, 1.25, 0)) * flat, Color = P.Amber, CanCollide = false })
	Kit.point(ring, P.Amber, 0.8, 12)
	local stand = Kit.part(m, { Name = "PedestalTop", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 12, 12), CFrame = CFrame.new(pos + Vector3.new(0, 1.5, 0)) * flat, Color = P.Steel, Material = Enum.Material.DiamondPlate })
	champion.stand = stand
	-- вывеска над пьедесталом (двусторонняя)
	local sign = Kit.part(m, { Name = "ChampionSign", Size = Vector3.new(12, 2.2, 0.4), CFrame = CFrame.new(pos + Vector3.new(0, 17, 0)), Color = P.Screen })
	for _, sx in { -1, 1 } do
		Kit.box(m, "ChampionCable", pos + Vector3.new(sx * 5 - 0.1, 18.1, -0.1), pos + Vector3.new(sx * 5 + 0.1, HALL.height, 0.1), P.Trim, Enum.Material.Metal)
	end
	Kit.sign(sign, Enum.NormalId.Front, "ЧЕМПИОН АРЕНЫ", P.Amber, 30, true)
	champion.label = Kit.sign(sign, Enum.NormalId.Back, "ЧЕМПИОН АРЕНЫ", P.Amber, 30, true)
end

local function bays(m: Model)
	local robots = RobotCatalog.getAllRobots()
	local index = 0
	for _, sx in { -1, 1 } do
		for _, z in { 58, 80, 102 } do
			index += 1
			local bay = Kit.model(m, "Bay" .. index)
			local wallX = sx * (HALL.halfX - 0.3)
			local inward = -sx
			-- разметка бокса
			local x0 = wallX
			local x1 = wallX + inward * 20
			for _, seg in {
				{ Vector3.new(x0, 0.035, z - 9), Vector3.new(x1, 0.035, z - 9) },
				{ Vector3.new(x0, 0.035, z + 9), Vector3.new(x1, 0.035, z + 9) },
				{ Vector3.new(x1, 0.035, z - 9), Vector3.new(x1, 0.035, z + 9) },
			} do
				local a, b = seg[1], seg[2]
				Kit.part(bay, {
					Name = "BayLine",
					Size = Vector3.new(math.max(0.35, math.abs(b.X - a.X)), 0.02, math.max(0.35, math.abs(b.Z - a.Z))),
					CFrame = CFrame.new((a + b) / 2),
					Color = P.Amber,
					CanCollide = false,
					CastShadow = false,
				})
			end
			-- верстак, перфопанель с инструментами, ящик, шины
			local benchX = wallX + inward * 1.6
			Kit.part(bay, { Name = "BenchBody", Size = Vector3.new(2.6, 3, 10), CFrame = CFrame.new(benchX, 1.5, z), Color = P.Trim, Material = Enum.Material.Metal })
			Kit.part(bay, { Name = "BenchTop", Size = Vector3.new(3, 0.4, 10.4), CFrame = CFrame.new(benchX, 3.2, z), Color = P.Wood, Material = Enum.Material.Wood })
			Kit.part(bay, { Name = "Vise", Size = Vector3.new(1, 0.8, 1.2), CFrame = CFrame.new(benchX, 3.8, z - 3.5), Color = P.SteelDark, Material = Enum.Material.Metal })
			Kit.part(bay, { Name = "Case", Size = Vector3.new(1.4, 0.9, 2.2), CFrame = CFrame.new(benchX, 3.85, z + 2.5), Color = P.ToolRed })
			Kit.part(bay, { Name = "Pegboard", Size = Vector3.new(0.3, 6, 10), CFrame = CFrame.new(wallX + inward * 0.2, 7.5, z), Color = Color3.fromRGB(170, 150, 120), Material = Enum.Material.Wood })
			for k = 0, 5 do
				local toolLen = 1.2 + (k % 3) * 0.7
				Kit.part(bay, {
					Name = "Tool",
					Size = Vector3.new(0.2, toolLen, 0.35),
					CFrame = CFrame.new(wallX + inward * 0.45, 8.2 - (k % 2) * 1.4, z - 3.8 + k * 1.5) * CFrame.Angles(math.rad((k % 2) * 20 - 10), 0, 0),
					Color = if k % 3 == 0 then P.ToolRed else P.SteelDark,
					Material = Enum.Material.Metal,
					CanCollide = false,
				})
			end
			local bayNo = Kit.part(bay, { Name = "BaySign", Size = Vector3.new(0.3, 2, 8), CFrame = CFrame.new(wallX + inward * 0.2, 11.8, z), Color = P.Screen })
			Kit.sign(bayNo, if sx < 0 then Enum.NormalId.Right else Enum.NormalId.Left, "БОКС " .. index, P.Amber, 30, true)
			Kit.part(bay, { Name = "ToolChest", Size = Vector3.new(3, 4, 4), CFrame = CFrame.new(wallX + inward * 1.8, 2, z + 7), Color = P.ToolRed, Material = Enum.Material.Metal })
			for k = 0, 2 do
				Kit.part(bay, {
					Name = "Tire",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(0.9, 2.6, 2.6),
					CFrame = CFrame.new(wallX + inward * 2.2, 0.45 + k * 0.9, z - 7) * CFrame.Angles(0, 0, math.rad(90)),
					Color = P.Rubber,
				})
			end
			-- подставка с роботом
			local standPos = Vector3.new(wallX + inward * 12, 0, z)
			Kit.part(bay, { Name = "RobotStand", Size = Vector3.new(7, 1.4, 7), CFrame = CFrame.new(standPos + Vector3.new(0, 0.7, 0)), Color = P.Steel, Material = Enum.Material.DiamondPlate })
			local spec = robots[index]
			if spec then
				local top = standPos + Vector3.new(0, 1.4, 0)
				local base = CFrame.lookAt(top, top + Vector3.new(inward, 0, 0))
				local robot = Previews.place(spec.id, bay, base, 1.5)
				if robot then
					local tagPos = standPos + Vector3.new(inward * 3.62, 0.7, 0)
					local tag = Kit.part(bay, { Name = "RobotTag", Size = Vector3.new(6, 1.1, 0.2), CFrame = CFrame.lookAt(tagPos, tagPos + Vector3.new(inward, 0, 0)), Color = P.Screen, CanCollide = false })
					Kit.sign(tag, Enum.NormalId.Front, spec.name, P.Line, 30, true)
				end
			end
			local lamp = Kit.part(bay, { Name = "BayLamp", Size = Vector3.new(8, 0.5, 1), CFrame = CFrame.new(wallX + inward * 9, 14, z), Color = P.Trim, CanCollide = false })
			Kit.surfaceLight(lamp, Enum.NormalId.Bottom, P.Warm, 1, 16, 100)
		end
	end
end

local function wallBoards(m: Model)
	local z = HALL.maxZ - 0.6
	board(m, "QueueBoard", "ОЧЕРЕДЬ НА БОЙ", CFrame.new(-30, 11, z) * CFrame.Angles(0, 0, 0), Vector2.new(24, 13), 7)
	board(m, "LeadersBoard", "ЛУЧШИЕ ПИЛОТЫ", CFrame.new(30, 11, z), Vector2.new(24, 13), 7)
	local rules = board(m, "RulesBoard", "ПРАВИЛА БОЯ", CFrame.new(0, 13, z), Vector2.new(26, 15), 6)
	local text = {
		"Бой — 3 минуты, светофор: красный, жёлтый, ЗЕЛЁНЫЙ",
		"10 секунд без движения — нокаут",
		"Прижимать соперника дольше 10 секунд нельзя",
		"Не добили — решают 3 судьи (33 очка)",
		"Урон 5 · агрессия 3 · контроль 3 у каждого судьи",
		"Q дважды — сдаться",
	}
	for i, t in text do
		rules.rows[i].Text = t
	end
end

function Pits.build(parent: Instance): Model
	local m = Kit.model(parent, "Pits")
	floorAndLights(m)
	spawnPad(m)
	terminal(m, PITS.robotTerminal, "ГАРАЖ\nвыбор робота", "Выбрать робота", "Гараж", "robots", P.Blue)
	terminal(m, PITS.queueDesk, "НА АРЕНУ\nзапись на бой", "Записаться на бой", "Регистрация", "queue", P.Amber)
	turntable(m)
	bays(m)
	wallBoards(m)
	return m
end

function Pits.setRows(boardName: string, lines: { string })
	local b = boards[boardName]
	if not b then
		return
	end
	for i, row in b.rows do
		row.Text = lines[i] or ""
	end
end

-- поставить на пьедестал робота последнего победителя
function Pits.setChampion(robotId: string, robotName: string, pilotName: string)
	if champion.model then
		champion.model:Destroy()
		champion.model = nil
	end
	local stand = champion.stand
	if stand then
		local base = CFrame.new(stand.Position + Vector3.new(0, 0.1, 0))
		local model = Previews.place(robotId, stand.Parent :: Instance, base, 2.2)
		if model then
			CollectionService:AddTag(model, "TrackBTurntable")
			champion.model = model
		end
	end
	if champion.label then
		champion.label.Text = robotName .. " · " .. pilotName
	end
end

return Pits
