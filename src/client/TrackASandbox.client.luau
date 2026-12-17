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
	bar.Size = UDim2.fromOffset(720, 74)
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
	hintsLabel.Text = `WASD: Езда | Z/C: Стрейф | Space/E: Оружие | I: Инверсия | F: Failsafe | [/]: Робот (1–{#allRobots}) | Tab: Камера | R: Рестарт`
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
			updateSelectorHighlight(wrapped)
			selectRemote:FireServer(spec.id)
		end
	end

	for i, spec in allRobots do
		local btn = Instance.new("TextButton")
		btn.Name = spec.id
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
		elseif input.KeyCode == Enum.KeyCode.Tab then
			toggleCameraMode()
		elseif input.KeyCode == Enum.KeyCode.R then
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

	impactRemote.OnClientEvent:Connect(function(ev: any)
		if typeof(ev) ~= "table" or typeof(ev.position) ~= "Vector3" then
			return
		end
		fxPoolCursor = (fxPoolCursor % FX_POOL_SIZE) + 1
		local node = fxPool[fxPoolCursor]
		node.token += 1
		local currentToken = node.token

		node.part.Position = ev.position
		node.light.Enabled = true
		node.emitter:Emit(14)

		task.delay(0.12, function()
			if node.token == currentToken then
				node.light.Enabled = false
			end
		end)
	end)

	RunService.RenderStepped:Connect(function(dt: number)
		local model = findPlayerRobotModel()
		if not model then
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

		InputController.setRobotInverted(invertedAttr)

		local flags = ""
		if invertedAttr then
			flags ..= " | ПЕРЕВЁРНУТ"
		end
		if failsafeAttr then
			flags ..= " | FAILSAFE"
		end

		telemetryLabel.Text = `{tostring(nameAttr or "Bot")} · HP: {math.round(tonumber(hpAttr) or 0)}/{tonumber(maxHpAttr) or 100} · {tonumber(rpmAttr) or 0} RPM ({string.format("%.1f", (tonumber(energyAttr) or 0) / 1000)} кДж){flags}`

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
				local targetCamPos = chassis.Position - flatFwd * 14 + Vector3.new(0, 7.5, 0)
				local targetLook = chassis.Position + flatFwd * 4 + Vector3.new(0, 1, 0)
				local alpha = math.clamp(dt * 8, 0, 1)
				camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(targetCamPos, targetLook), alpha)
			end
		end
	end)
end)
