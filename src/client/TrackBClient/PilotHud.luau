--!strict
-- PilotHud (Трек Б): приборы пилота во время боя. Данные — атрибуты модели робота,
-- которые выставляет физика Трека А (HP, WeaponRpm, WeaponHeat, BoostCooldown, Inverted …).
--   слева: робот, прочность, потерянные колёса;  справа: оружие (обороты, энергия, нагрев),
--   ускорение и самопереворот; сверху справа: «Камера (V)» и «Сдаться (Q)»; внизу — подсказка клавиш.
-- На телефоне карточки поднимаются наверх: низ экрана занят сенсорным управлением Трека А.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RobotCatalog = require(Shared:WaitForChild("RobotCatalog")) :: any
local Remotes = require(Shared:WaitForChild("Remotes")) :: any
local RobotText = require(Shared:WaitForChild("TrackB"):WaitForChild("RobotText"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local T = UIKit.Theme
local F = UIKit.Font
local new = UIKit.new

local PilotHud = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local left: Frame
local right: Frame
local topButtons: Frame
local hint: TextLabel
local scales: { UIScale } = {}

local nameLabel: TextLabel
local hpLabel: TextLabel
local setHp: (number, Color3?) -> ()
local wheelsLabel: TextLabel
local rpmLabel: TextLabel
local setRpm: (number, Color3?) -> ()
local heatLabel: TextLabel
local setHeat: (number, Color3?) -> ()
local boostLabel: TextLabel
local flipLabel: TextLabel
local camButton: TextButton

local camera: any = nil
local input: any = nil
local slot: string? = nil
local active = false

local function ownModel(): Model?
	if not slot then
		return nil
	end
	local folder = Workspace:FindFirstChild("BattleBotsRobots")
	if not folder then
		return nil
	end
	for _, m in folder:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Slot") == slot then
			return m
		end
	end
	return nil
end

local function scaled(frame: GuiObject)
	table.insert(scales, new("UIScale", { Parent = frame }))
end

local function layout()
	local vp = Workspace.CurrentCamera.ViewportSize
	local k = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.5, 1.1)
	for _, s in scales do
		s.Scale = k
	end
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	if touch then
		left.AnchorPoint = Vector2.new(0, 0)
		left.Position = UDim2.fromOffset(10, 120 * k)
		right.AnchorPoint = Vector2.new(1, 0)
		right.Position = UDim2.new(1, -10, 0, 120 * k)
	else
		left.AnchorPoint = Vector2.new(0, 1)
		left.Position = UDim2.new(0, 14, 1, -40)
		right.AnchorPoint = Vector2.new(1, 1)
		right.Position = UDim2.new(1, -14, 1, -40)
	end
	hint.Visible = not touch
end

local function build()
	gui = new("ScreenGui", { Name = "TrackBPilot", ResetOnSpawn = false, DisplayOrder = 6, Enabled = false, Parent = player:WaitForChild("PlayerGui") })

	left = UIKit.panel({ Parent = gui, Size = UDim2.fromOffset(300, 104), Radius = 12 })
	scaled(left)
	nameLabel = UIKit.label({ Parent = left, Position = UDim2.fromOffset(16, 10), Size = UDim2.fromOffset(200, 24), TextSize = 20, FontFace = F.Heavy, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false })
	hpLabel = UIKit.label({ Parent = left, Position = UDim2.fromOffset(200, 10), Size = UDim2.fromOffset(84, 24), TextSize = 18, FontFace = F.Mono, TextXAlignment = Enum.TextXAlignment.Right })
	setHp = UIKit.bar(left, { Position = UDim2.fromOffset(16, 40), Size = UDim2.fromOffset(268, 14) }, T.Green)
	wheelsLabel = UIKit.label({ Parent = left, Position = UDim2.fromOffset(16, 62), Size = UDim2.fromOffset(268, 20), TextSize = 14, FontFace = F.Medium, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Left })
	flipLabel = UIKit.label({ Parent = left, Position = UDim2.fromOffset(16, 80), Size = UDim2.fromOffset(268, 20), TextSize = 14, TextColor3 = T.Amber, TextXAlignment = Enum.TextXAlignment.Left, Text = "" })

	right = UIKit.panel({ Parent = gui, Size = UDim2.fromOffset(320, 104), Radius = 12 })
	scaled(right)
	UIKit.label({ Parent = right, Position = UDim2.fromOffset(16, 10), Size = UDim2.fromOffset(90, 20), Text = "Оружие", TextSize = 14, FontFace = F.Medium, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Left })
	rpmLabel = UIKit.label({ Parent = right, Position = UDim2.fromOffset(100, 8), Size = UDim2.fromOffset(204, 22), TextSize = 16, FontFace = F.Mono, TextXAlignment = Enum.TextXAlignment.Right })
	setRpm = UIKit.bar(right, { Position = UDim2.fromOffset(16, 34), Size = UDim2.fromOffset(288, 12) }, T.Amber)
	heatLabel = UIKit.label({ Parent = right, Position = UDim2.fromOffset(16, 52), Size = UDim2.fromOffset(110, 18), Text = "Нагрев", TextSize = 13, FontFace = F.Medium, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Left })
	setHeat = UIKit.bar(right, { Position = UDim2.fromOffset(126, 56), Size = UDim2.fromOffset(178, 8) }, T.Muted)
	boostLabel = UIKit.label({ Parent = right, Position = UDim2.fromOffset(16, 76), Size = UDim2.fromOffset(288, 20), TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left })

	topButtons = new("Frame", {
		Parent = gui,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0.3, 0),
		Size = UDim2.fromOffset(250, 76),
		BackgroundTransparency = 1,
	})
	scaled(topButtons)
	camButton = UIKit.button({ Parent = topButtons, Size = UDim2.fromOffset(250, 34), Text = "Камера: За роботом  (V)", TextSize = 15, BackgroundColor3 = T.Panel }, function()
		Sfx.play("Click")
		if camera then
			camera.cycle()
		end
	end)
	UIKit.button({ Parent = topButtons, Position = UDim2.fromOffset(0, 40), Size = UDim2.fromOffset(250, 34), Text = "Сдаться  (Q дважды)", TextSize = 15, BackgroundColor3 = T.Panel, TextColor3 = T.Danger }, function()
		Remotes.getEvent("TapOut"):FireServer()
	end)

	hint = UIKit.label({
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.fromOffset(900, 22),
		TextSize = 14,
		FontFace = F.Medium,
		TextColor3 = T.Muted,
		Text = "WASD — езда  ·  Пробел — оружие  ·  E — оружие вкл/выкл  ·  Ctrl — ускорение  ·  G — перевернуться  ·  V — камера",
	})
	scaled(hint)
end

local function frame()
	if not active then
		return
	end
	if camera then
		camButton.Text = "Камера: " .. ((camera.ModeNames :: any)[camera.getMode()] or "") .. "  (V)"
	end
	local m = ownModel()
	if not m then
		nameLabel.Text = "Робот выбыл"
		return
	end
	local id = m:GetAttribute("RobotId")
	local spec = if typeof(id) == "string" then RobotCatalog.getRobotSpecById(id) else nil
	local hp = tonumber(m:GetAttribute("HP")) or 0
	local maxHp = tonumber(m:GetAttribute("MaxHP")) or 100
	nameLabel.Text = tostring(m:GetAttribute("RobotName") or "")
	hpLabel.Text = math.max(0, math.round(hp)) .. "/" .. maxHp
	local ratio = hp / math.max(1, maxHp)
	setHp(ratio, if ratio > 0.5 then T.Green elseif ratio > 0.25 then T.Amber else T.Danger)
	local wheels = tonumber(m:GetAttribute("WheelsLost")) or 0
	wheelsLabel.Text = if wheels > 0 then ("Потеряно колёс: " .. wheels) else "Колёса целы"

	local inverted = m:GetAttribute("Inverted") == true
	if input then
		input.setRobotInverted(inverted)
	end
	local srimech = tonumber(m:GetAttribute("SrimechCooldown")) or 0
	if inverted then
		flipLabel.Text = if srimech > 0.1 then string.format("Перевёрнут · переворот через %.1f с", srimech) else "Перевёрнут! Нажми G, чтобы встать"
	elseif m:GetAttribute("Failsafe") == true then
		flipLabel.Text = "Аварийный стоп включён (F)"
	else
		flipLabel.Text = ""
	end

	local rpm = tonumber(m:GetAttribute("WeaponRpm")) or 0
	local maxRpm = if spec and spec.weaponMaxRpm > 0 then spec.weaponMaxRpm else 1
	local energy = (tonumber(m:GetAttribute("WeaponEnergyJ")) or 0) / 1000
	local flame = m:GetAttribute("FlameHeat")
	local heat = (tonumber(flame) or tonumber(m:GetAttribute("WeaponHeat")) or 0) / 100
	local overheated = m:GetAttribute("WeaponOverheated") == true
	if spec and spec.weaponMaxRpm > 0 then
		rpmLabel.Text = string.format("%d об/мин · %.1f кДж", rpm, energy)
		setRpm(rpm / maxRpm)
	else
		rpmLabel.Text = if spec then RobotText.weapon(spec.weaponType) else ""
		setRpm(if rpm > 0 then 1 else 0)
	end
	heatLabel.Text = if overheated then "ПЕРЕГРЕВ!" else "Нагрев"
	heatLabel.TextColor3 = if overheated then T.Danger else T.Muted
	setHeat(heat, if overheated then T.Danger elseif heat > 0.6 then T.Amber else T.Muted)

	local boostActive = m:GetAttribute("BoostActive") == true
	local boostCd = tonumber(m:GetAttribute("BoostCooldown")) or 0
	if boostActive then
		boostLabel.Text = "Ускорение!"
		boostLabel.TextColor3 = T.Green
	elseif boostCd > 0.1 then
		boostLabel.Text = string.format("Ускорение через %.1f с", boostCd)
		boostLabel.TextColor3 = T.Muted
	else
		boostLabel.Text = "Ускорение готово (Ctrl)"
		boostLabel.TextColor3 = T.Text
	end
end

function PilotHud.setState(s: any, newSlot: string?)
	slot = newSlot
	active = newSlot ~= nil and (s.stage == "countdown" or s.stage == "fighting")
	gui.Enabled = active
end

function PilotHud.start(cameraController: any, inputController: any)
	camera = cameraController
	input = inputController
	build()
	layout()
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
	RunService.RenderStepped:Connect(frame)
end

return PilotHud
