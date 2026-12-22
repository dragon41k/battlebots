--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ENABLED = true

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RobotCatalog = require(Shared:WaitForChild("RobotCatalog"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local InputController = require(script.Parent:WaitForChild("InputController"))
local CombatEffects = require(script.Parent:WaitForChild("CombatEffects"))

task.defer(function()
	-- Automatically step aside if Track B's CameraController is present
	if not ENABLED or script.Parent:FindFirstChild("CameraController") ~= nil then
		return
	end

	local player = Players.LocalPlayer
	if not player then
		return
	end

	InputController.start()
	InputController.setPilotMode(true)
	CombatEffects.start()

	local selectRemote = Remotes.getEvent("SelectRobot")
	local tapOutRemote = Remotes.getEvent("TapOut")

	local allRobots = RobotCatalog.getAllRobots()
	local chaseCamera = true

	local function findRobotModelBySlot(slotName: string): Model?
		local folder = Workspace:FindFirstChild("BattleBotsRobots")
		if not folder then
			return nil
		end
		for _, child in folder:GetChildren() do
			if child:IsA("Model") and child:GetAttribute("Slot") == slotName then
				return child
			end
		end
		return nil
	end

	local playerGui = player:WaitForChild("PlayerGui")
	local hudGui = Instance.new("ScreenGui")
	hudGui.Name = "BattleBotsSandboxHud"
	hudGui.ResetOnSpawn = false
	hudGui.Parent = playerGui

	-- Top Broadcast VS Banner
	local vsBar = Instance.new("Frame")
	vsBar.Name = "TopVsBar"
	vsBar.AnchorPoint = Vector2.new(0.5, 0)
	vsBar.Position = UDim2.new(0.5, 0, 0, 12)
	vsBar.Size = UDim2.fromOffset(620, 62)
	vsBar.BackgroundTransparency = 1
	vsBar.Parent = hudGui

	local function makeFighterCard(name: string, pos: UDim2, teamColor: Color3, alignRight: boolean)
		local card = Instance.new("Frame")
		card.Name = name
		card.Position = pos
		card.Size = UDim2.fromOffset(278, 56)
		card.BackgroundColor3 = Color3.fromRGB(12, 18, 32)
		card.BackgroundTransparency = 0.14
		card.BorderSizePixel = 0
		card.Parent = vsBar

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 10)
		c.Parent = card

		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Color = ColorSequence.new(Color3.fromRGB(28, 38, 62), Color3.fromRGB(10, 14, 24))
		g.Parent = card

		local st = Instance.new("UIStroke")
		st.Color = teamColor
		st.Thickness = 1.6
		st.Transparency = 0.2
		st.Parent = card

		local topLine = Instance.new("Frame")
		topLine.Size = UDim2.new(1, -16, 0, 2)
		topLine.Position = UDim2.fromOffset(8, 0)
		topLine.BackgroundColor3 = teamColor
		topLine.BorderSizePixel = 0
		topLine.Parent = card

		local nameLabel = Instance.new("TextLabel")
		nameLabel.Size = UDim2.new(1, -96, 0, 20)
		nameLabel.Position = if alignRight then UDim2.fromOffset(84, 6) else UDim2.fromOffset(12, 6)
		nameLabel.BackgroundTransparency = 1
		nameLabel.Font = Enum.Font.GothamBlack
		nameLabel.TextSize = 14
		nameLabel.TextColor3 = Color3.new(1, 1, 1)
		nameLabel.TextXAlignment = if alignRight then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
		nameLabel.Text = "..."
		nameLabel.Parent = card

		local hpLabel = Instance.new("TextLabel")
		hpLabel.Size = UDim2.fromOffset(72, 18)
		hpLabel.Position = if alignRight then UDim2.fromOffset(10, 7) else UDim2.new(1, -82, 0, 7)
		hpLabel.BackgroundTransparency = 1
		hpLabel.Font = Enum.Font.Code
		hpLabel.TextSize = 12
		hpLabel.TextColor3 = Color3.fromRGB(226, 232, 240)
		hpLabel.TextXAlignment = if alignRight then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
		hpLabel.Text = "100/100"
		hpLabel.Parent = card

		local hpBg = Instance.new("Frame")
		hpBg.Size = UDim2.new(1, -24, 0, 12)
		hpBg.Position = UDim2.fromOffset(12, 28)
		hpBg.BackgroundColor3 = Color3.fromRGB(22, 30, 46)
		hpBg.BorderSizePixel = 0
		hpBg.Parent = card
		local hpBgC = Instance.new("UICorner")
		hpBgC.CornerRadius = UDim.new(1, 0)
		hpBgC.Parent = hpBg

		local hpFill = Instance.new("Frame")
		hpFill.AnchorPoint = if alignRight then Vector2.new(1, 0) else Vector2.new(0, 0)
		hpFill.Position = if alignRight then UDim2.fromScale(1, 0) else UDim2.fromScale(0, 0)
		hpFill.Size = UDim2.fromScale(1, 1)
		hpFill.BackgroundColor3 = teamColor
		hpFill.BorderSizePixel = 0
		hpFill.Parent = hpBg
		local hpFillC = Instance.new("UICorner")
		hpFillC.CornerRadius = UDim.new(1, 0)
		hpFillC.Parent = hpFill
		local hpGrad = Instance.new("UIGradient")
		hpGrad.Rotation = 90
		hpGrad.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(175, 175, 175))
		hpGrad.Parent = hpFill

		local subBg = Instance.new("Frame")
		subBg.Size = UDim2.new(1, -24, 0, 4)
		subBg.Position = UDim2.fromOffset(12, 44)
		subBg.BackgroundColor3 = Color3.fromRGB(20, 26, 40)
		subBg.BorderSizePixel = 0
		subBg.Parent = card

		local subFill = Instance.new("Frame")
		subFill.AnchorPoint = if alignRight then Vector2.new(1, 0) else Vector2.new(0, 0)
		subFill.Position = if alignRight then UDim2.fromScale(1, 0) else UDim2.fromScale(0, 0)
		subFill.Size = UDim2.fromScale(0, 1)
		subFill.BackgroundColor3 = Color3.fromRGB(56, 189, 248)
		subFill.BorderSizePixel = 0
		subFill.Parent = subBg

		return nameLabel, hpLabel, hpFill, subFill
	end

	local redNameLbl, redHpLbl, redHpFill, redHeatFill =
		makeFighterCard("RedCard", UDim2.fromOffset(0, 3), Color3.fromRGB(239, 68, 68), false)
	local blueNameLbl, blueHpLbl, blueHpFill, blueHeatFill =
		makeFighterCard("BlueCard", UDim2.fromOffset(342, 3), Color3.fromRGB(59, 130, 246), true)

	local vsBadge = Instance.new("Frame")
	vsBadge.Name = "VsBadge"
	vsBadge.AnchorPoint = Vector2.new(0.5, 0.5)
	vsBadge.Position = UDim2.new(0.5, 0, 0, 31)
	vsBadge.Size = UDim2.fromOffset(50, 40)
	vsBadge.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	vsBadge.BorderSizePixel = 0
	vsBadge.Parent = vsBar
	local vsC = Instance.new("UICorner")
	vsC.CornerRadius = UDim.new(0, 10)
	vsC.Parent = vsBadge
	local vsSt = Instance.new("UIStroke")
	vsSt.Color = Color3.fromRGB(250, 204, 21)
	vsSt.Thickness = 2
	vsSt.Parent = vsBadge
	local vsTxt = Instance.new("TextLabel")
	vsTxt.Size = UDim2.fromScale(1, 1)
	vsTxt.BackgroundTransparency = 1
	vsTxt.Font = Enum.Font.GothamBlack
	vsTxt.TextSize = 18
	vsTxt.TextColor3 = Color3.fromRGB(253, 224, 71)
	vsTxt.Text = "VS"
	vsTxt.Parent = vsBadge

	-- Compact bottom sandbox control dock
	local bar = Instance.new("Frame")
	bar.Name = "BottomBar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -12)
	bar.Size = UDim2.fromOffset(780, 96)
	bar.BackgroundColor3 = Color3.fromRGB(12, 18, 32)
	bar.BackgroundTransparency = 0.14
	bar.BorderSizePixel = 0
	bar.Parent = hudGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = bar

	local barGrad = Instance.new("UIGradient")
	barGrad.Rotation = 90
	barGrad.Color = ColorSequence.new(Color3.fromRGB(26, 36, 58), Color3.fromRGB(10, 14, 24))
	barGrad.Parent = bar

	local topAccent = Instance.new("Frame")
	topAccent.Size = UDim2.new(1, -24, 0, 2)
	topAccent.Position = UDim2.fromOffset(12, 0)
	topAccent.BackgroundColor3 = Color3.fromRGB(56, 189, 248)
	topAccent.BorderSizePixel = 0
	topAccent.Parent = bar

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(71, 85, 105)
	stroke.Thickness = 1.5
	stroke.Parent = bar

	local telemetryLabel = Instance.new("TextLabel")
	telemetryLabel.Name = "Telemetry"
	telemetryLabel.Size = UDim2.new(1, -190, 0, 24)
	telemetryLabel.Position = UDim2.fromOffset(12, 6)
	telemetryLabel.BackgroundTransparency = 1
	telemetryLabel.Font = Enum.Font.GothamBold
	telemetryLabel.TextSize = 14
	telemetryLabel.TextColor3 = Color3.new(1, 1, 1)
	telemetryLabel.TextXAlignment = Enum.TextXAlignment.Left
	telemetryLabel.Text = "Загрузка робота..."
	telemetryLabel.Parent = bar

	local hintsLabel = Instance.new("TextLabel")
	hintsLabel.Name = "Hints"
	hintsLabel.Size = UDim2.new(1, -190, 0, 18)
	hintsLabel.Position = UDim2.fromOffset(12, 28)
	hintsLabel.BackgroundTransparency = 1
	hintsLabel.Font = Enum.Font.Code
	hintsLabel.TextSize = 11
	hintsLabel.TextColor3 = Color3.fromRGB(148, 163, 184)
	hintsLabel.TextXAlignment = Enum.TextXAlignment.Left
	hintsLabel.Text = `WASD | Ctrl: Boost | G: Переворот | Z/C: Стрейф | Space/E: Оружие | [/]: Ты | ,/.: ИИ | Tab: Кам | R: Рестарт`
	hintsLabel.Parent = bar

	local selectedIdx = 1
	local selectorButtons: { TextButton } = {}

	local prevBtn = Instance.new("TextButton")
	prevBtn.Name = "PrevRobot"
	prevBtn.Size = UDim2.fromOffset(22, 20)
	prevBtn.Position = UDim2.fromOffset(12, 47)
	prevBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
	prevBtn.Font = Enum.Font.GothamBold
	prevBtn.TextSize = 11
	prevBtn.TextColor3 = Color3.new(1, 1, 1)
	prevBtn.Text = "◀"
	prevBtn.Parent = bar
	local prevCorner = Instance.new("UICorner")
	prevCorner.CornerRadius = UDim.new(0, 4)
	prevCorner.Parent = prevBtn

	local selectorRow = Instance.new("ScrollingFrame")
	selectorRow.Name = "SelectorRow"
	selectorRow.Size = UDim2.new(1, -252, 0, 24)
	selectorRow.Position = UDim2.fromOffset(38, 46)
	selectorRow.BackgroundTransparency = 1
	selectorRow.BorderSizePixel = 0
	selectorRow.AutomaticCanvasSize = Enum.AutomaticSize.X
	selectorRow.CanvasSize = UDim2.new(0, 0, 0, 0)
	selectorRow.ScrollBarThickness = 3
	selectorRow.ScrollingDirection = Enum.ScrollingDirection.X
	selectorRow.Parent = bar

	local listLayout = Instance.new("UIListLayout")
	listLayout.FillDirection = Enum.FillDirection.Horizontal
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0, 4)
	listLayout.Parent = selectorRow

	local nextBtn = Instance.new("TextButton")
	nextBtn.Name = "NextRobot"
	nextBtn.Size = UDim2.fromOffset(22, 20)
	nextBtn.Position = UDim2.new(1, -210, 0, 47)
	nextBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
	nextBtn.Font = Enum.Font.GothamBold
	nextBtn.TextSize = 11
	nextBtn.TextColor3 = Color3.new(1, 1, 1)
	nextBtn.Text = "▶"
	nextBtn.Parent = bar
	local nextCorner = Instance.new("UICorner")
	nextCorner.CornerRadius = UDim.new(0, 4)
	nextCorner.Parent = nextBtn

	local function updateSelectorHighlight(activeIdx: number): ()
		selectedIdx = activeIdx
		for i, btn in selectorButtons do
			btn.BackgroundColor3 = if i == activeIdx
				then Color3.fromRGB(37, 99, 235)
				else Color3.fromRGB(30, 41, 59)
		end
	end

	local function selectRobotByIndex(idx: number): ()
		local count = #allRobots
		if count == 0 then
			return
		end
		local wrapped = ((idx - 1) % count) + 1
		local spec = allRobots[wrapped]
		if spec then
			InputController.resetToggles()
			updateSelectorHighlight(wrapped)
			selectRemote:FireServer(spec.id)
		end
	end

	for i, spec in allRobots do
		local btn = Instance.new("TextButton")
		btn.Name = spec.id
		btn.LayoutOrder = i
		btn.Size = UDim2.fromOffset(78, 20)
		btn.BackgroundColor3 = if i == 1 then Color3.fromRGB(37, 99, 235) else Color3.fromRGB(30, 41, 59)
		btn.Font = Enum.Font.GothamSemibold
		btn.TextSize = 10
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.Text = `{i}: {spec.name}`
		btn.Parent = selectorRow

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 4)
		c.Parent = btn

		local accentBar = Instance.new("Frame")
		accentBar.Name = "Accent"
		accentBar.Size = UDim2.new(1, 0, 0, 2)
		accentBar.Position = UDim2.new(0, 0, 1, -2)
		accentBar.BackgroundColor3 = spec.accentColor
		accentBar.BorderSizePixel = 0
		accentBar.Parent = btn

		table.insert(selectorButtons, btn)

		btn.Activated:Connect(function()
			selectRobotByIndex(i)
		end)
	end

	prevBtn.Activated:Connect(function()
		selectRobotByIndex(selectedIdx - 1)
	end)
	nextBtn.Activated:Connect(function()
		selectRobotByIndex(selectedIdx + 1)
	end)

	local camBtn = Instance.new("TextButton")
	camBtn.Name = "CameraButton"
	camBtn.Size = UDim2.fromOffset(82, 26)
	camBtn.Position = UDim2.new(1, -172, 0, 8)
	camBtn.BackgroundColor3 = Color3.fromRGB(37, 99, 235)
	camBtn.Font = Enum.Font.GothamBold
	camBtn.TextSize = 11
	camBtn.TextColor3 = Color3.new(1, 1, 1)
	camBtn.Text = "Cam: Chase"
	camBtn.Parent = bar
	local camCorner = Instance.new("UICorner")
	camCorner.CornerRadius = UDim.new(0, 6)
	camCorner.Parent = camBtn

	local resetBtn = Instance.new("TextButton")
	resetBtn.Name = "ResetButton"
	resetBtn.Size = UDim2.fromOffset(78, 26)
	resetBtn.Position = UDim2.new(1, -86, 0, 8)
	resetBtn.BackgroundColor3 = Color3.fromRGB(185, 28, 28)
	resetBtn.Font = Enum.Font.GothamBold
	resetBtn.TextSize = 11
	resetBtn.TextColor3 = Color3.new(1, 1, 1)
	resetBtn.Text = "Рестарт (R)"
	resetBtn.Parent = bar
	local resetCorner = Instance.new("UICorner")
	resetCorner.CornerRadius = UDim.new(0, 6)
	resetCorner.Parent = resetBtn

	local aiRobotIdx = 2
	local aiDifficulties = { "easy", "normal", "pro" }
	local aiDiffIdx = 2
	local diffLabels: { [string]: string } = {
		easy = "Easy",
		normal = "Normal",
		pro = "Pro",
	}

	local aiBotBtn = Instance.new("TextButton")
	aiBotBtn.Name = "AiRobotButton"
	aiBotBtn.Size = UDim2.fromOffset(136, 20)
	aiBotBtn.Position = UDim2.fromOffset(12, 72)
	aiBotBtn.BackgroundColor3 = Color3.fromRGB(30, 58, 138)
	aiBotBtn.Font = Enum.Font.GothamSemibold
	aiBotBtn.TextSize = 10
	aiBotBtn.TextColor3 = Color3.new(1, 1, 1)
	aiBotBtn.Text = `ИИ: {if allRobots[aiRobotIdx] then allRobots[aiRobotIdx].name else "Bot"}`
	aiBotBtn.Parent = bar
	local aiBotCorner = Instance.new("UICorner")
	aiBotCorner.CornerRadius = UDim.new(0, 4)
	aiBotCorner.Parent = aiBotBtn

	local aiDiffBtn = Instance.new("TextButton")
	aiDiffBtn.Name = "AiDiffButton"
	aiDiffBtn.Size = UDim2.fromOffset(132, 20)
	aiDiffBtn.Position = UDim2.fromOffset(154, 72)
	aiDiffBtn.BackgroundColor3 = Color3.fromRGB(71, 85, 105)
	aiDiffBtn.Font = Enum.Font.GothamBold
	aiDiffBtn.TextSize = 10
	aiDiffBtn.TextColor3 = Color3.new(1, 1, 1)
	aiDiffBtn.Text = "Сложность: Normal"
	aiDiffBtn.Parent = bar
	local aiDiffCorner = Instance.new("UICorner")
	aiDiffCorner.CornerRadius = UDim.new(0, 4)
	aiDiffCorner.Parent = aiDiffBtn

	local function selectAiRobotByIndex(idx: number): ()
		local count = #allRobots
		if count == 0 then
			return
		end
		aiRobotIdx = ((idx - 1) % count) + 1
		local spec = allRobots[aiRobotIdx]
		if spec then
			aiBotBtn.Text = `ИИ: {spec.name}`
			selectRemote:FireServer(spec.id, "blue", nil)
		end
	end

	local function cycleAiDifficulty(): ()
		aiDiffIdx = (aiDiffIdx % #aiDifficulties) + 1
		local diff = aiDifficulties[aiDiffIdx]
		aiDiffBtn.Text = `Сложность: {diffLabels[diff] or diff}`
		selectRemote:FireServer(nil, nil, diff)
	end

	aiBotBtn.Activated:Connect(function()
		selectAiRobotByIndex(aiRobotIdx + 1)
	end)
	aiDiffBtn.Activated:Connect(cycleAiDifficulty)

	local function toggleCameraMode(): ()
		chaseCamera = not chaseCamera
		camBtn.Text = if chaseCamera then "Cam: Chase" else "Cam: Оператор"
		local camera = Workspace.CurrentCamera
		if camera and not chaseCamera then
			camera.FieldOfView = 70
			camera.CameraType = Enum.CameraType.Custom
			local char = player.Character
			if char then
				local hum = char:FindFirstChildOfClass("Humanoid")
				if hum then
					camera.CameraSubject = hum
				end
			end
		end
	end

	camBtn.Activated:Connect(toggleCameraMode)
	resetBtn.Activated:Connect(function()
		InputController.resetToggles()
		tapOutRemote:FireServer()
	end)

	local numberKeys: { [Enum.KeyCode]: number } = {
		[Enum.KeyCode.One] = 1,
		[Enum.KeyCode.Two] = 2,
		[Enum.KeyCode.Three] = 3,
		[Enum.KeyCode.Four] = 4,
		[Enum.KeyCode.Five] = 5,
		[Enum.KeyCode.Six] = 6,
		[Enum.KeyCode.Seven] = 7,
		[Enum.KeyCode.Eight] = 8,
		[Enum.KeyCode.Nine] = 9,
		[Enum.KeyCode.Zero] = 10,
	}

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		local idx = numberKeys[input.KeyCode]
		if idx and allRobots[idx] then
			selectRobotByIndex(idx)
		elseif input.KeyCode == Enum.KeyCode.LeftBracket then
			selectRobotByIndex(selectedIdx - 1)
		elseif input.KeyCode == Enum.KeyCode.RightBracket then
			selectRobotByIndex(selectedIdx + 1)
		elseif input.KeyCode == Enum.KeyCode.Comma then
			selectAiRobotByIndex(aiRobotIdx - 1)
		elseif input.KeyCode == Enum.KeyCode.Period then
			selectAiRobotByIndex(aiRobotIdx + 1)
		elseif input.KeyCode == Enum.KeyCode.Tab then
			toggleCameraMode()
		elseif input.KeyCode == Enum.KeyCode.R then
			InputController.resetToggles()
			tapOutRemote:FireServer()
		end
	end)

	local function updateCard(
		model: Model?,
		nameLbl: TextLabel,
		hpLbl: TextLabel,
		hpFill: Frame,
		heatFill: Frame,
		baseColor: Color3,
		tagSuffix: string
	): ()
		if not model then
			nameLbl.Text = "ОЖИДАНИЕ..."
			hpLbl.Text = "0/0"
			hpFill.Size = UDim2.fromScale(0, 1)
			heatFill.Size = UDim2.fromScale(0, 1)
			return
		end
		local hp = math.max(0, tonumber(model:GetAttribute("HP")) or 0)
		local maxHp = math.max(1, tonumber(model:GetAttribute("MaxHP")) or 100)
		local heatPct = math.clamp((tonumber(model:GetAttribute("WeaponHeat")) or 0) / 100, 0, 1)
		local overheated = model:GetAttribute("WeaponOverheated") == true
		local ratio = math.clamp(hp / maxHp, 0, 1)

		nameLbl.Text = `{tostring(model:GetAttribute("RobotName") or "Bot")}{tagSuffix}`
		hpLbl.Text = `{math.round(hp)}/{math.round(maxHp)}`
		hpFill.Size = UDim2.fromScale(ratio, 1)
		if ratio > 0.5 then
			hpFill.BackgroundColor3 = baseColor
		elseif ratio > 0.25 then
			hpFill.BackgroundColor3 = Color3.fromRGB(245, 158, 11)
		else
			hpFill.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
		end

		heatFill.Size = UDim2.fromScale(heatPct, 1)
		heatFill.BackgroundColor3 = if overheated
			then Color3.fromRGB(239, 68, 68)
			elseif heatPct > 0.5 then Color3.fromRGB(245, 158, 11)
			else Color3.fromRGB(56, 189, 248)
	end

	RunService.RenderStepped:Connect(function(dt: number)
		local redModel = findRobotModelBySlot("red")
		local blueModel = findRobotModelBySlot("blue")
		local diffText = diffLabels[aiDifficulties[aiDiffIdx]] or "Normal"

		updateCard(redModel, redNameLbl, redHpLbl, redHpFill, redHeatFill, Color3.fromRGB(239, 68, 68), " (ТЫ)")
		updateCard(blueModel, blueNameLbl, blueHpLbl, blueHpFill, blueHeatFill, Color3.fromRGB(59, 130, 246), ` [{diffText}]`)

		local shakeOffset = CombatEffects.getCameraShakeOffset(dt)
		local impactFov = CombatEffects.getFovBoost(dt)

		if not redModel then
			telemetryLabel.Text = "Ожидание спавна робота..."
			return
		end

		local nameAttr = redModel:GetAttribute("RobotName")
		local hpAttr = redModel:GetAttribute("HP")
		local maxHpAttr = redModel:GetAttribute("MaxHP")
		local rpmAttr = redModel:GetAttribute("WeaponRpm")
		local energyAttr = redModel:GetAttribute("WeaponEnergyJ")
		local invertedAttr = redModel:GetAttribute("Inverted") == true
		local failsafeAttr = redModel:GetAttribute("Failsafe") == true
		local wheelsLost = tonumber(redModel:GetAttribute("WheelsLost")) or 0
		local boostActive = redModel:GetAttribute("BoostActive") == true
		local boostCd = tonumber(redModel:GetAttribute("BoostCooldown")) or 0
		local weaponOverheated = redModel:GetAttribute("WeaponOverheated") == true
		local srimechCd = tonumber(redModel:GetAttribute("SrimechCooldown")) or 0

		InputController.setRobotInverted(invertedAttr)

		local flags = ""
		if boostActive then
			flags ..= " | BOOST!"
		elseif boostCd > 0.1 then
			flags ..= ` | Boost {string.format("%.1f", boostCd)}с`
		else
			flags ..= " | Boost OK"
		end
		if weaponOverheated then
			flags ..= " | ПЕРЕГРЕВ!"
		end
		if wheelsLost > 0 then
			flags ..= ` | -{wheelsLost} кол.`
		end
		if invertedAttr then
			if srimechCd > 0.1 then
				flags ..= ` | Srimech {string.format("%.1f", srimechCd)}с`
			else
				flags ..= " | ПЕРЕВЁРНУТ [G]"
			end
		end
		if failsafeAttr then
			flags ..= " | FAILSAFE"
		end

		telemetryLabel.Text = `{tostring(nameAttr or "Bot")} · HP: {math.round(tonumber(hpAttr) or 0)}/{tonumber(maxHpAttr) or 100} · {tonumber(rpmAttr) or 0} RPM ({string.format("%.1f", (tonumber(energyAttr) or 0) / 1000)} кДж){flags}`

		if chaseCamera then
			local chassis = redModel.PrimaryPart
			local camera = Workspace.CurrentCamera
			if chassis and camera then
				camera.CameraType = Enum.CameraType.Scriptable
				local fwd = chassis.CFrame.LookVector
				local flatFwd = Vector3.new(fwd.X, 0, fwd.Z)
				if flatFwd.Magnitude < 0.05 then
					flatFwd = Vector3.new(0, 0, -1)
				else
					flatFwd = flatFwd.Unit
				end

				local targetCamPos = chassis.Position - flatFwd * 14.5 + Vector3.new(0, 7.6, 0) + shakeOffset
				local targetLook = chassis.Position + flatFwd * 4.2 + Vector3.new(0, 1.0, 0)

				-- Blend look slightly toward nearby opponent for epic combat framing
				if blueModel and blueModel.PrimaryPart then
					local oppPos = blueModel.PrimaryPart.Position
					if (oppPos - chassis.Position).Magnitude < 35 then
						targetLook = targetLook:Lerp(oppPos + Vector3.new(0, 0.8, 0), 0.22)
					end
				end

				local alpha = math.clamp(dt * 8.5, 0, 1)
				camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(targetCamPos, targetLook), alpha)

				local vel = chassis.AssemblyLinearVelocity
				local speed = Vector3.new(vel.X, 0, vel.Z).Magnitude
				local speedFov = math.clamp(speed / 7.5, 0, 5.5)
				local boostFov = if boostActive then 8.0 else 0
				local targetFov = math.clamp(70 + speedFov + boostFov + impactFov, 68, 90)
				camera.FieldOfView = camera.FieldOfView + (targetFov - camera.FieldOfView) * math.clamp(dt * 10, 0, 1)
			end
		end
	end)
end)
