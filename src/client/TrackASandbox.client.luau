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

	local selectRemote = Remotes.getEvent("SelectRobot")
	local tapOutRemote = Remotes.getEvent("TapOut")
	local impactRemote = Remotes.getEvent("ImpactFX")

	local allRobots = RobotCatalog.getAllRobots()
	local chaseCamera = true

	local function findPlayerRobotModel(): Model?
		local folder = Workspace:FindFirstChild("BattleBotsRobots")
		if not folder then
			return nil
		end
		for _, child in folder:GetChildren() do
			if child:IsA("Model") and child:GetAttribute("Slot") == "red" then
				return child
			end
		end
		return nil
	end

	-- Compact bottom sandbox HUD bar
	local playerGui = player:WaitForChild("PlayerGui")
	local hudGui = Instance.new("ScreenGui")
	hudGui.Name = "BattleBotsSandboxHud"
	hudGui.ResetOnSpawn = false
	hudGui.Parent = playerGui

	local bar = Instance.new("Frame")
	bar.Name = "BottomBar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -12)
	bar.Size = UDim2.fromOffset(780, 96)
	bar.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	bar.BackgroundTransparency = 0.2
	bar.BorderSizePixel = 0
	bar.Parent = hudGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = bar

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

	-- Scrollable robot selector row (1..N) + prev/next buttons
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

	-- AI opponent switcher & difficulty controls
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

	-- Pooled spark/light emitters on impact when EffectsController is not installed
	local FX_POOL_SIZE = 8
	local fxPoolFolder = Instance.new("Folder")
	fxPoolFolder.Name = "SandboxImpactFxPool"
	fxPoolFolder.Parent = Workspace

	type FxNode = {
		part: Part,
		light: PointLight,
		emitter: ParticleEmitter,
		token: number,
	}
	local fxPool: { FxNode } = {}
	for i = 1, FX_POOL_SIZE do
		local p = Instance.new("Part")
		p.Name = `SparkNode{i}`
		p.Size = Vector3.new(0.4, 0.4, 0.4)
		p.Anchored = true
		p.CanCollide = false
		p.Transparency = 1
		p.Parent = fxPoolFolder

		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 190, 90)
		light.Brightness = 3
		light.Range = 10
		light.Enabled = false
		light.Parent = p

		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Rate = 0
		emitter.Lifetime = NumberRange.new(0.15, 0.35)
		emitter.Speed = NumberRange.new(10, 22)
		emitter.SpreadAngle = Vector2.new(75, 75)
		emitter.LightEmission = 1
		emitter.Color = ColorSequence.new(Color3.fromRGB(255, 235, 130), Color3.fromRGB(255, 110, 20))
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(1, 0.02),
		})
		emitter.Parent = p

		table.insert(fxPool, { part = p, light = light, emitter = emitter, token = 0 })
	end
	local fxPoolCursor = 0

	local shakeAmount = 0

	impactRemote.OnClientEvent:Connect(function(ev: any)
		if typeof(ev) ~= "table" or typeof(ev.position) ~= "Vector3" then
			return
		end
		local energyJ = if typeof(ev.energyJ) == "number" then ev.energyJ else 1000
		local ratio = math.clamp(energyJ / 16000, 0.15, 1.5)

		fxPoolCursor = (fxPoolCursor % FX_POOL_SIZE) + 1
		local node = fxPool[fxPoolCursor]
		node.token += 1
		local currentToken = node.token

		node.part.Position = ev.position
		node.light.Brightness = 2 + ratio * 6
		node.light.Range = 8 + ratio * 10
		node.light.Color = if energyJ > 10000
			then Color3.fromRGB(255, 245, 200)
			else Color3.fromRGB(255, 185, 80)
		node.light.Enabled = true
		node.emitter.Speed = NumberRange.new(10 + ratio * 10, 18 + ratio * 22)
		node.emitter:Emit(math.clamp(math.round(8 + ratio * 28), 8, 45))

		-- Trigger energy-scaled camera shake based on distance to player's robot
		local model = findPlayerRobotModel()
		if model and model.PrimaryPart then
			local dist = (model.PrimaryPart.Position - ev.position).Magnitude
			local proximity = math.clamp(1 - dist / 45, 0.15, 1.0)
			shakeAmount = math.min(1.8, math.max(shakeAmount, ratio * 0.9 * proximity))
		end

		task.delay(0.10 + ratio * 0.06, function()
			if node.token == currentToken then
				node.light.Enabled = false
			end
		end)
	end)

	RunService.RenderStepped:Connect(function(dt: number)
		local model = findPlayerRobotModel()
		if not model then
			shakeAmount = 0
			telemetryLabel.Text = "Ожидание спавна робота..."
			return
		end

		local nameAttr = model:GetAttribute("RobotName")
		local hpAttr = model:GetAttribute("HP")
		local maxHpAttr = model:GetAttribute("MaxHP")
		local rpmAttr = model:GetAttribute("WeaponRpm")
		local energyAttr = model:GetAttribute("WeaponEnergyJ")
		local invertedAttr = model:GetAttribute("Inverted") == true
		local failsafeAttr = model:GetAttribute("Failsafe") == true
		local wheelsLost = tonumber(model:GetAttribute("WheelsLost")) or 0
		local boostActive = model:GetAttribute("BoostActive") == true
		local boostCd = tonumber(model:GetAttribute("BoostCooldown")) or 0
		local weaponOverheated = model:GetAttribute("WeaponOverheated") == true
		local srimechCd = tonumber(model:GetAttribute("SrimechCooldown")) or 0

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

		if shakeAmount > 0.01 then
			shakeAmount = math.max(0, shakeAmount - dt * 3.8)
		else
			shakeAmount = 0
		end

		if chaseCamera then
			local chassis = model.PrimaryPart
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
				local shakeOffset = if shakeAmount > 0
					then Vector3.new(
						(math.random() - 0.5) * shakeAmount,
						(math.random() - 0.5) * shakeAmount,
						(math.random() - 0.5) * shakeAmount
					)
					else Vector3.zero
				local targetCamPos = chassis.Position - flatFwd * 14 + Vector3.new(0, 7.5, 0) + shakeOffset
				local targetLook = chassis.Position + flatFwd * 4 + Vector3.new(0, 1, 0)
				local alpha = math.clamp(dt * 8, 0, 1)
				camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(targetCamPos, targetLook), alpha)
			end
		end
	end)
end)
