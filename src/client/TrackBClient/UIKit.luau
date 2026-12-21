--!strict
-- UIKit (Трек Б): тема и строительные блоки интерфейса — тёмный графит, толстая обводка,
-- неоновые акценты, пружинящие кнопки (UIScale), бегущие цифры.

local TweenService = game:GetService("TweenService")

local UIKit = {}

local R = Color3.fromRGB
UIKit.Theme = table.freeze({
	Panel = R(20, 24, 36),
	PanelLight = R(32, 38, 56),
	Stroke = R(8, 10, 16),
	Text = R(240, 244, 252),
	Muted = R(150, 162, 190),
	Cyan = R(0, 225, 255),
	Orange = R(255, 130, 25),
	Acid = R(70, 255, 115),
	Plasma = R(175, 75, 255),
	Gold = R(255, 210, 50),
	Red = R(255, 60, 80),
	Hp = R(70, 230, 110),
	Shield = R(70, 170, 255),
})
local T = UIKit.Theme

export type Props = { [string]: any }

-- ключи оформления UIKit, которых нет у самих GUI-объектов
local CUSTOM = { Parent = true, Radius = true, StrokeColor = true, StrokeThickness = true }

function UIKit.new(className: string, props: Props?, children: { Instance }?): any
	local inst = Instance.new(className)
	if props then
		for k, v in props do
			if not CUSTOM[k] then
				(inst :: any)[k] = v
			end
		end
	end
	if children then
		for _, c in children do
			c.Parent = inst
		end
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end
local new = UIKit.new

function UIKit.corner(r: number): UICorner
	return new("UICorner", { CornerRadius = UDim.new(0, r) })
end

function UIKit.stroke(color: Color3?, thickness: number?): UIStroke
	return new("UIStroke", { Color = color or T.Stroke, Thickness = thickness or 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

function UIKit.textStroke(thickness: number?): UIStroke
	return new("UIStroke", { Color = T.Stroke, Thickness = thickness or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual })
end

function UIKit.padding(px: number): UIPadding
	local u = UDim.new(0, px)
	return new("UIPadding", { PaddingTop = u, PaddingBottom = u, PaddingLeft = u, PaddingRight = u })
end

function UIKit.panel(props: Props): Frame
	local f = new("Frame", props)
	f.BackgroundColor3 = props.BackgroundColor3 or T.Panel
	f.BackgroundTransparency = props.BackgroundTransparency or 0.12
	f.BorderSizePixel = 0
	UIKit.corner(props.Radius or 10).Parent = f
	UIKit.stroke(props.StrokeColor, props.StrokeThickness).Parent = f
	return f
end

function UIKit.label(props: Props): TextLabel
	local l = new("TextLabel", props)
	l.BackgroundTransparency = 1
	l.Font = props.Font or Enum.Font.GothamBlack
	l.TextColor3 = props.TextColor3 or T.Text
	if props.TextScaled == nil then
		l.TextScaled = true
	end
	UIKit.textStroke(props.StrokeThickness).Parent = l
	return l
end

-- пружинящая кнопка: увеличивается при наведении, сжимается при нажатии
function UIKit.button(props: Props, onClick: () -> ()): TextButton
	local b = new("TextButton", props)
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	b.Font = props.Font or Enum.Font.GothamBlack
	b.TextColor3 = props.TextColor3 or T.Text
	if props.TextScaled == nil then
		b.TextScaled = true
	end
	UIKit.corner(props.Radius or 10).Parent = b
	UIKit.stroke(props.StrokeColor, props.StrokeThickness).Parent = b
	UIKit.textStroke(2).Parent = b
	local scale = new("UIScale", { Parent = b })
	local function to(v: number, t: number)
		TweenService:Create(scale, TweenInfo.new(t, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = v }):Play()
	end
	b.MouseEnter:Connect(function()
		to(1.07, 0.18)
	end)
	b.MouseLeave:Connect(function()
		to(1, 0.18)
	end)
	b.MouseButton1Down:Connect(function()
		to(0.92, 0.08)
	end)
	b.MouseButton1Up:Connect(function()
		to(1.07, 0.15)
	end)
	b.Activated:Connect(onClick)
	return b
end

-- плавно бегущее число в подписи
function UIKit.rollNumber(label: TextLabel, format: (number) -> string): (number) -> ()
	local value = Instance.new("NumberValue")
	value.Changed:Connect(function(v: number)
		label.Text = format(v)
	end)
	label.Text = format(0)
	return function(target: number)
		TweenService:Create(value, TweenInfo.new(0.6, Enum.EasingStyle.Quint), { Value = target }):Play()
	end
end

-- string.upper в Luau меняет только латиницу — здесь ещё кириллица (а–я → А–Я, ё → Ё)
function UIKit.upper(s: string): string
	local out = table.create(utf8.len(s) or #s)
	for _, code in utf8.codes(s) do
		if code >= 0x430 and code <= 0x44F then
			code -= 0x20
		elseif code == 0x451 then
			code = 0x401
		elseif code >= 97 and code <= 122 then
			code -= 32
		end
		table.insert(out, utf8.char(code))
	end
	return table.concat(out)
end

function UIKit.short(n: number): string
	n = math.floor(n + 0.5)
	if n >= 1e9 then
		return string.format("%.1fB", n / 1e9)
	elseif n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e4 then
		return string.format("%.1fK", n / 1e3)
	end
	return tostring(n)
end

-- каскадное появление списка детей
function UIKit.cascade(container: Instance)
	local i = 0
	for _, c in container:GetChildren() do
		if c:IsA("GuiObject") then
			i += 1
			local s = c:FindFirstChildOfClass("UIScale") or new("UIScale", { Parent = c })
			s.Scale = 0.6
			task.delay(i * 0.035, function()
				TweenService:Create(s, TweenInfo.new(0.28, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			end)
		end
	end
end

return UIKit
