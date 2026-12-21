--!strict

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local Remotes = require(Shared:WaitForChild("Remotes"))

export type InputConfig = {
	mixer: Types.MixerMode,
	expo: number,
	dualRate: number,
	deadzone: number,
	autoInvertOnFlip: boolean,
}

local DEFAULT_CONFIG: InputConfig = {
	mixer = "arcade",
	expo = 0.25,
	dualRate = 1.0,
	deadzone = 0.08,
	autoInvertOnFlip = false,
}

local SEND_INTERVAL_SEC = 1 / 30

local InputController = {}

local config: InputConfig = table.clone(DEFAULT_CONFIG)
local started = false
local pilotMode = false
local manualInvert = false
local manualFailsafe = false
local weaponLatch = false
local robotIsInverted = false

local latestInput: Types.ControlInput = {
	throttle = 0,
	steer = 0,
	strafe = 0,
	weapon = 0,
	boost = false,
	srimech = false,
	invertDrive = false,
	failsafe = false,
}

local lastSentAt = 0
local lastSentInvert = false
local lastSentFailsafe = false
local lastSentBoost = false
local lastSentSrimech = false

-- Mobile touch state
local touchGui: ScreenGui? = nil
local touchStickVec = Vector2.zero
local touchWeaponHeld = false
local touchBoostHeld = false
local touchSrimechHeld = false
local activeStickTouch: InputObject? = nil
local touchInvButton: TextButton? = nil
local touchFsButton: TextButton? = nil
local touchWeaponButton: TextButton? = nil
local touchBoostButton: TextButton? = nil
local touchSrimechButton: TextButton? = nil

-- Connections
local connections: { RBXScriptConnection } = {}
local savedWalkSpeed = 16
local savedJumpPower = 50
local savedJumpHeight = 7.2

local function shapeAxis(raw: number): number
	local dz = config.deadzone
	if math.abs(raw) < dz then
		return 0
	end
	local norm = (math.abs(raw) - dz) / math.max(0.01, 1 - dz)
	local sign = if raw >= 0 then 1 else -1
	local signed = sign * math.min(1, norm)
	local expo = config.expo
	local curved = (1 - expo) * signed + expo * signed * signed * signed
	return curved * config.dualRate
end

local function updateTouchButtonVisuals(): ()
	if touchInvButton then
		touchInvButton.BackgroundColor3 = if manualInvert
			then Color3.fromRGB(37, 99, 235)
			else Color3.fromRGB(30, 41, 59)
	end
	if touchFsButton then
		touchFsButton.BackgroundColor3 = if manualFailsafe
			then Color3.fromRGB(220, 38, 38)
			else Color3.fromRGB(30, 41, 59)
	end
	if touchWeaponButton then
		touchWeaponButton.BackgroundColor3 = if (touchWeaponHeld or weaponLatch)
			then Color3.fromRGB(234, 88, 12)
			else Color3.fromRGB(185, 28, 28)
	end
	if touchBoostButton then
		touchBoostButton.BackgroundColor3 = if touchBoostHeld
			then Color3.fromRGB(14, 165, 233)
			else Color3.fromRGB(30, 41, 59)
	end
	if touchSrimechButton then
		touchSrimechButton.BackgroundColor3 = if touchSrimechHeld
			then Color3.fromRGB(234, 179, 8)
			else Color3.fromRGB(30, 41, 59)
	end
end

local function applyCharacterPilotState(character: Model): ()
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if pilotMode then
		if humanoid.WalkSpeed > 0 then
			savedWalkSpeed = humanoid.WalkSpeed
		end
		if humanoid.JumpPower > 0 then
			savedJumpPower = humanoid.JumpPower
		end
		if humanoid.JumpHeight > 0 then
			savedJumpHeight = humanoid.JumpHeight
		end
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
	else
		humanoid.WalkSpeed = savedWalkSpeed
		humanoid.JumpPower = savedJumpPower
		humanoid.JumpHeight = savedJumpHeight
	end
end

local SINK_ACTION_NAME = "BattleBotsSinkMove"
local movementBound = false

local function sinkMovementAction(): Enum.ContextActionResult
	if not pilotMode or UserInputService:GetFocusedTextBox() ~= nil then
		return Enum.ContextActionResult.Pass
	end
	return Enum.ContextActionResult.Sink
end

local function setMovementSinkEnabled(sink: boolean): ()
	if sink and not movementBound then
		movementBound = true
		ContextActionService:BindActionAtPriority(
			SINK_ACTION_NAME,
			sinkMovementAction,
			false,
			Enum.ContextActionPriority.High.Value,
			Enum.KeyCode.W,
			Enum.KeyCode.A,
			Enum.KeyCode.S,
			Enum.KeyCode.D,
			Enum.KeyCode.Up,
			Enum.KeyCode.Down,
			Enum.KeyCode.Left,
			Enum.KeyCode.Right,
			Enum.KeyCode.Space,
			Enum.KeyCode.Thumbstick1
		)
	elseif not sink and movementBound then
		movementBound = false
		ContextActionService:UnbindAction(SINK_ACTION_NAME)
	end
end

local function ensureTouchGui(): ()
	if not UserInputService.TouchEnabled then
		return
	end
	if touchGui and touchGui.Parent then
		touchGui.Enabled = pilotMode
		return
	end

	local player = Players.LocalPlayer
	if not player then
		return
	end
	local playerGui = player:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "BattleBotsTouchControls"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Enabled = pilotMode
	gui.Parent = playerGui
	touchGui = gui

	-- Left virtual thumbstick
	local stickBase = Instance.new("Frame")
	stickBase.Name = "ThumbstickBase"
	stickBase.Size = UDim2.fromOffset(148, 148)
	stickBase.Position = UDim2.new(0, 28, 1, -182)
	stickBase.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	stickBase.BackgroundTransparency = 0.35
	stickBase.BorderSizePixel = 0
	stickBase.Active = true
	stickBase.Parent = gui

	local baseCorner = Instance.new("UICorner")
	baseCorner.CornerRadius = UDim.new(1, 0)
	baseCorner.Parent = stickBase

	local baseStroke = Instance.new("UIStroke")
	baseStroke.Color = Color3.fromRGB(148, 163, 184)
	baseStroke.Thickness = 2
	baseStroke.Transparency = 0.35
	baseStroke.Parent = stickBase

	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.Size = UDim2.fromOffset(62, 62)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.fromScale(0.5, 0.5)
	knob.BackgroundColor3 = Color3.fromRGB(226, 232, 240)
	knob.BackgroundTransparency = 0.15
	knob.BorderSizePixel = 0
	knob.Parent = stickBase

	local knobCorner = Instance.new("UICorner")
	knobCorner.CornerRadius = UDim.new(1, 0)
	knobCorner.Parent = knob

	local maxRadius = 48

	local function updateStickFromPos(screenPos: Vector3): ()
		local center = stickBase.AbsolutePosition + stickBase.AbsoluteSize * 0.5
		local delta = Vector2.new(screenPos.X, screenPos.Y) - center
		local mag = delta.Magnitude
		local clamped = if mag > maxRadius then delta.Unit * maxRadius else delta
		knob.Position = UDim2.new(0.5, clamped.X, 0.5, clamped.Y)
		-- X = steer (+right), -Y = forward throttle (+up on screen)
		touchStickVec = Vector2.new(clamped.X / maxRadius, -clamped.Y / maxRadius)
	end

	local function resetStick(): ()
		activeStickTouch = nil
		touchStickVec = Vector2.zero
		knob.Position = UDim2.fromScale(0.5, 0.5)
	end

	stickBase.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch and activeStickTouch == nil then
			activeStickTouch = input
			updateStickFromPos(input.Position)
		end
	end)

	table.insert(
		connections,
		UserInputService.InputChanged:Connect(function(input: InputObject)
			if input == activeStickTouch then
				updateStickFromPos(input.Position)
			end
		end)
	)

	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if input == activeStickTouch then
				resetStick()
			end
		end)
	)

	-- Right side action buttons
	local function makeTouchButton(
		name: string,
		label: string,
		size: UDim2,
		pos: UDim2,
		bgColor: Color3
	): TextButton
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.Size = size
		btn.Position = pos
		btn.BackgroundColor3 = bgColor
		btn.BackgroundTransparency = 0.2
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 15
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.Text = label
		btn.AutoButtonColor = true
		btn.Parent = gui

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 14)
		c.Parent = btn

		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(226, 232, 240)
		st.Thickness = 1.5
		st.Transparency = 0.45
		st.Parent = btn

		return btn
	end

	local weaponBtn = makeTouchButton(
		"WeaponButton",
		"WEAPON",
		UDim2.fromOffset(118, 86),
		UDim2.new(1, -146, 1, -124),
		Color3.fromRGB(185, 28, 28)
	)
	touchWeaponButton = weaponBtn

	weaponBtn.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			touchWeaponHeld = true
			updateTouchButtonVisuals()
		end
	end)
	weaponBtn.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			touchWeaponHeld = false
			updateTouchButtonVisuals()
		end
	end)

	local invBtn = makeTouchButton(
		"InvertButton",
		"INV",
		UDim2.fromOffset(66, 52),
		UDim2.new(1, -146, 1, -188),
		Color3.fromRGB(30, 41, 59)
	)
	touchInvButton = invBtn
	invBtn.Activated:Connect(function()
		manualInvert = not manualInvert
		updateTouchButtonVisuals()
	end)

	local fsBtn = makeTouchButton(
		"FailsafeButton",
		"FS",
		UDim2.fromOffset(66, 52),
		UDim2.new(1, -72, 1, -188),
		Color3.fromRGB(30, 41, 59)
	)
	touchFsButton = fsBtn
	fsBtn.Activated:Connect(function()
		manualFailsafe = not manualFailsafe
		updateTouchButtonVisuals()
	end)

	local boostBtn = makeTouchButton(
		"BoostButton",
		"BOOST",
		UDim2.fromOffset(140, 46),
		UDim2.new(1, -146, 1, -242),
		Color3.fromRGB(30, 41, 59)
	)
	touchBoostButton = boostBtn
	boostBtn.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			touchBoostHeld = true
			updateTouchButtonVisuals()
		end
	end)
	boostBtn.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			touchBoostHeld = false
			updateTouchButtonVisuals()
		end
	end)

	local srimechBtn = makeTouchButton(
		"SrimechButton",
		"SRIMECH",
		UDim2.fromOffset(140, 40),
		UDim2.new(1, -146, 1, -290),
		Color3.fromRGB(30, 41, 59)
	)
	touchSrimechButton = srimechBtn
	srimechBtn.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			touchSrimechHeld = true
			updateTouchButtonVisuals()
		end
	end)
	srimechBtn.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			touchSrimechHeld = false
			updateTouchButtonVisuals()
		end
	end)

	updateTouchButtonVisuals()
end

local function pollGamepad(): (number, number, number, number, boolean, boolean)
	if not UserInputService:GetGamepadConnected(Enum.UserInputType.Gamepad1) then
		return 0, 0, 0, 0, false, false
	end

	local state = UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1)
	local leftStick = Vector2.zero
	local rightStick = Vector2.zero
	local weaponVal = 0
	local boostVal = false

	for _, obj in state do
		if obj.KeyCode == Enum.KeyCode.Thumbstick1 then
			leftStick = Vector2.new(obj.Position.X, obj.Position.Y)
		elseif obj.KeyCode == Enum.KeyCode.Thumbstick2 then
			rightStick = Vector2.new(obj.Position.X, obj.Position.Y)
		elseif obj.KeyCode == Enum.KeyCode.ButtonR2 then
			weaponVal = math.max(weaponVal, obj.Position.Z)
		elseif obj.KeyCode == Enum.KeyCode.ButtonL2 and obj.Position.Z > 0.5 then
			boostVal = true
		elseif obj.KeyCode == Enum.KeyCode.ButtonA and obj.UserInputState == Enum.UserInputState.Begin then
			weaponVal = 1
		end
	end

	if UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonA) then
		weaponVal = 1
	end
	if UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonB) then
		boostVal = true
	end
	local srimechVal = UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonY)

	local throttle = 0
	local steer = 0
	local strafe = 0
	if config.mixer == "tank" then
		local leftY = shapeAxis(leftStick.Y)
		local rightY = shapeAxis(rightStick.Y)
		throttle = (leftY + rightY) * 0.5
		steer = (leftY - rightY) * 0.85
	else
		throttle = shapeAxis(leftStick.Y)
		steer = shapeAxis(leftStick.X)
		strafe = shapeAxis(rightStick.X)
	end

	return throttle, steer, strafe, weaponVal, boostVal, srimechVal
end

local function pollCurrentInput(): Types.ControlInput
	local typingInChat = UserInputService:GetFocusedTextBox() ~= nil
	local kbThrottle = 0
	local kbSteer = 0
	local kbStrafe = 0
	if not typingInChat then
		if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
			kbThrottle += 1
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
			kbThrottle -= 1
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
			kbSteer += 1
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
			kbSteer -= 1
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.C) then
			kbStrafe += 1
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.Z) then
			kbStrafe -= 1
		end
	end

	local kbWeapon = if weaponLatch
		or (
			not typingInChat
			and (
				UserInputService:IsKeyDown(Enum.KeyCode.Space)
				or UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
				or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
			)
		)
		then 1
		else 0

	local gpThrottle, gpSteer, gpStrafe, gpWeapon, gpBoost, gpSrimech = pollGamepad()

	local kbBoost = not typingInChat
		and (
			UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
			or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
		)
	local boost = kbBoost or gpBoost or touchBoostHeld

	local kbSrimech = not typingInChat and UserInputService:IsKeyDown(Enum.KeyCode.G)
	local srimech = kbSrimech or gpSrimech or touchSrimechHeld

	local touchThrottle = shapeAxis(touchStickVec.Y)
	local touchSteer = shapeAxis(touchStickVec.X)
	local touchWeapon = if touchWeaponHeld then 1 else 0

	local throttle = kbThrottle * config.dualRate
	if math.abs(gpThrottle) > 0.02 then
		throttle = gpThrottle
	elseif math.abs(touchThrottle) > 0.02 then
		throttle = touchThrottle
	end

	local steer = kbSteer * config.dualRate
	if math.abs(gpSteer) > 0.02 then
		steer = gpSteer
	elseif math.abs(touchSteer) > 0.02 then
		steer = touchSteer
	end

	local strafe = kbStrafe * config.dualRate
	if math.abs(gpStrafe) > 0.02 then
		strafe = gpStrafe
	end

	local weapon = math.max(kbWeapon, gpWeapon, touchWeapon)

	local effectiveInvert = if config.autoInvertOnFlip
		then (robotIsInverted ~= manualInvert)
		else manualInvert

	return {
		throttle = math.clamp(throttle, -1, 1),
		steer = math.clamp(steer, -1, 1),
		strafe = math.clamp(strafe, -1, 1),
		weapon = math.clamp(weapon, 0, 1),
		boost = boost,
		srimech = srimech,
		invertDrive = effectiveInvert,
		failsafe = manualFailsafe,
	}
end

function InputController.setPilotMode(enabled: boolean): ()
	local wasPilot = pilotMode
	pilotMode = enabled
	setMovementSinkEnabled(enabled)
	if not enabled then
		weaponLatch = false
		touchWeaponHeld = false
		touchBoostHeld = false
		touchSrimechHeld = false
		touchStickVec = Vector2.zero
		updateTouchButtonVisuals()
		latestInput = {
			throttle = 0,
			steer = 0,
			strafe = 0,
			weapon = 0,
			boost = false,
			srimech = false,
			invertDrive = manualInvert,
			failsafe = manualFailsafe,
		}
		if started and wasPilot then
			lastSentAt = os.clock()
			lastSentInvert = manualInvert
			lastSentFailsafe = manualFailsafe
			lastSentBoost = false
			lastSentSrimech = false
			Remotes.getEvent("ControlInput"):FireServer(latestInput)
		end
	end
	local player = Players.LocalPlayer
	if player and player.Character then
		applyCharacterPilotState(player.Character)
	end
	ensureTouchGui()
end

function InputController.resetToggles(): ()
	weaponLatch = false
	manualInvert = false
	manualFailsafe = false
	updateTouchButtonVisuals()
	if started and pilotMode then
		latestInput = {
			throttle = latestInput.throttle,
			steer = latestInput.steer,
			strafe = latestInput.strafe,
			weapon = 0,
			boost = latestInput.boost,
			srimech = latestInput.srimech,
			invertDrive = false,
			failsafe = false,
		}
		lastSentAt = os.clock()
		lastSentInvert = false
		lastSentFailsafe = false
		Remotes.getEvent("ControlInput"):FireServer(latestInput)
	end
end

function InputController.setRobotInverted(inverted: boolean): ()
	robotIsInverted = inverted
end

function InputController.setAutoInvert(enabled: boolean): ()
	config.autoInvertOnFlip = enabled
end

function InputController.setConfig(nextConfig: InputConfig): ()
	config = table.clone(nextConfig)
end

function InputController.getConfig(): InputConfig
	return table.clone(config)
end

function InputController.getLatestInput(): Types.ControlInput
	return latestInput
end

function InputController.start(): ()
	if started then
		return
	end
	started = true

	local controlRemote = Remotes.getEvent("ControlInput")
	local tapOutRemote = Remotes.getEvent("TapOut")

	local player = Players.LocalPlayer
	if player then
		if player.Character then
			applyCharacterPilotState(player.Character)
		end
		table.insert(
			connections,
			player.CharacterAdded:Connect(function(char: Model)
				task.defer(function()
					applyCharacterPilotState(char)
				end)
			end)
		)
	end

	ensureTouchGui()

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or not pilotMode then
				return
			end
			if input.KeyCode == Enum.KeyCode.E then
				weaponLatch = not weaponLatch
				updateTouchButtonVisuals()
			elseif input.KeyCode == Enum.KeyCode.I or input.KeyCode == Enum.KeyCode.ButtonL1 then
				manualInvert = not manualInvert
				updateTouchButtonVisuals()
			elseif input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonR1 then
				manualFailsafe = not manualFailsafe
				updateTouchButtonVisuals()
			elseif input.KeyCode == Enum.KeyCode.Q then
				tapOutRemote:FireServer()
			end
		end)
	)

	table.insert(
		connections,
		RunService.Heartbeat:Connect(function()
			if not pilotMode then
				return
			end
			local input = pollCurrentInput()
			latestInput = input

			local now = os.clock()
			local currentBoost = input.boost == true
			local currentSrimech = input.srimech == true
			local toggleChanged = input.invertDrive ~= lastSentInvert
				or input.failsafe ~= lastSentFailsafe
				or currentBoost ~= lastSentBoost
				or currentSrimech ~= lastSentSrimech
			if toggleChanged or (now - lastSentAt) >= SEND_INTERVAL_SEC then
				lastSentAt = now
				lastSentInvert = input.invertDrive
				lastSentFailsafe = input.failsafe
				lastSentBoost = currentBoost
				lastSentSrimech = currentSrimech
				controlRemote:FireServer(input)
			end
		end)
	)
end

function InputController.stop(): ()
	if not started then
		return
	end
	started = false

	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)

	if touchGui then
		touchGui:Destroy()
		touchGui = nil
	end
	activeStickTouch = nil
	touchStickVec = Vector2.zero
	touchWeaponHeld = false
	touchBoostHeld = false
	touchSrimechHeld = false
	touchInvButton = nil
	touchFsButton = nil
	touchWeaponButton = nil
	touchBoostButton = nil
	touchSrimechButton = nil
	manualInvert = false
	manualFailsafe = false
	weaponLatch = false
	robotIsInverted = false
	lastSentAt = 0
	lastSentInvert = false
	lastSentFailsafe = false
	lastSentBoost = false
	lastSentSrimech = false

	InputController.setPilotMode(false)
end

return table.freeze(InputController)
