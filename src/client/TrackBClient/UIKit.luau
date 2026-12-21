--!strict
-- UIKit (Трек Б): спокойная ТВ-графика для широкой аудитории — тёмно-графитовые панели,
-- мягкие скругления, тонкие светлые обводки, один тёплый акцент (янтарь) и цвета углов.
-- Без кислотного неона и без мигающих эффектов — глаза не устают.

local TweenService = game:GetService("TweenService")

local UIKit = {}

local R = Color3.fromRGB
UIKit.Theme = table.freeze({
	Panel = R(26, 30, 37),
	Panel2 = R(38, 43, 52),
	Panel3 = R(52, 58, 68),
	Stroke = R(255, 255, 255),
	Text = R(238, 240, 244),
	Muted = R(160, 168, 182),
	Amber = R(232, 176, 72),
	AmberText = R(38, 32, 22),
	Red = R(214, 86, 78),
	Blue = R(76, 134, 222),
	Green = R(104, 186, 120),
	Danger = R(226, 98, 86),
})
local T = UIKit.Theme

UIKit.Font = table.freeze({
	Medium = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium),
	Bold = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold),
	Heavy = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold),
	Mono = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold),
})
local F = UIKit.Font

export type Props = { [string]: any }

-- ключи оформления UIKit, которых нет у самих GUI-объектов
local CUSTOM = { Parent = true, Radius = true, StrokeColor = true, StrokeTransparency = true, NoStroke = true }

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

function UIKit.corner(r: number, parent: Instance?): UICorner
	return new("UICorner", { CornerRadius = UDim.new(0, r), Parent = parent })
end

function UIKit.stroke(parent: Instance?, color: Color3?, transparency: number?, thickness: number?): UIStroke
	return new("UIStroke", {
		Color = color or T.Stroke,
		Transparency = transparency or 0.88,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

function UIKit.padding(px: number, parent: Instance?): UIPadding
	local u = UDim.new(0, px)
	return new("UIPadding", { PaddingTop = u, PaddingBottom = u, PaddingLeft = u, PaddingRight = u, Parent = parent })
end

function UIKit.list(parent: Instance, dir: Enum.FillDirection, gap: number, align: Enum.HorizontalAlignment?, valign: Enum.VerticalAlignment?): UIListLayout
	return new("UIListLayout", {
		FillDirection = dir,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
		VerticalAlignment = valign or Enum.VerticalAlignment.Top,
		Parent = parent,
	})
end

function UIKit.panel(props: Props): Frame
	local f = new("Frame", props)
	f.BackgroundColor3 = props.BackgroundColor3 or T.Panel
	f.BackgroundTransparency = props.BackgroundTransparency or 0.06
	f.BorderSizePixel = 0
	UIKit.corner(props.Radius or 10, f)
	if not props.NoStroke then
		UIKit.stroke(f, props.StrokeColor, props.StrokeTransparency)
	end
	return f
end

function UIKit.label(props: Props): TextLabel
	local l = new("TextLabel", props)
	l.BackgroundTransparency = if props.BackgroundTransparency ~= nil then props.BackgroundTransparency else 1
	l.FontFace = props.FontFace or F.Bold
	l.TextColor3 = props.TextColor3 or T.Text
	l.TextSize = props.TextSize or 16
	l.TextWrapped = if props.TextWrapped == nil then true else props.TextWrapped
	return l
end

-- кнопка: мягкое осветление при наведении, лёгкое сжатие при нажатии.
-- Сменить цвет снаружи: button:SetAttribute("BaseColor", цвет)
function UIKit.button(props: Props, onClick: () -> ()): TextButton
	local b = new("TextButton", props)
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	b.BackgroundColor3 = props.BackgroundColor3 or T.Panel2
	b.FontFace = props.FontFace or F.Bold
	b.TextColor3 = props.TextColor3 or T.Text
	b.TextSize = props.TextSize or 16
	UIKit.corner(props.Radius or 8, b)
	if not props.NoStroke then
		UIKit.stroke(b, props.StrokeColor, props.StrokeTransparency)
	end
	local scale = new("UIScale", { Parent = b })
	local base = b.BackgroundColor3
	local function tween(obj: Instance, t: number, goal: { [string]: any })
		TweenService:Create(obj, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
	end
	b.MouseEnter:Connect(function()
		tween(b, 0.12, { BackgroundColor3 = base:Lerp(Color3.new(1, 1, 1), 0.1) })
	end)
	b.MouseLeave:Connect(function()
		tween(b, 0.12, { BackgroundColor3 = base })
		tween(scale, 0.1, { Scale = 1 })
	end)
	b.MouseButton1Down:Connect(function()
		tween(scale, 0.06, { Scale = 0.96 })
	end)
	b.MouseButton1Up:Connect(function()
		tween(scale, 0.1, { Scale = 1 })
	end)
	b.Activated:Connect(onClick)
	b.AttributeChanged:Connect(function(name: string)
		if name == "BaseColor" then
			local c = b:GetAttribute("BaseColor")
			if typeof(c) == "Color3" then
				base = c
				b.BackgroundColor3 = c
			end
		end
	end)
	return b
end

-- полоска прогресса: возвращает функцию set(0..1, цвет?)
function UIKit.bar(parent: Instance, props: Props, color: Color3): (number, Color3?) -> ()
	local bg = new("Frame", props)
	bg.BackgroundColor3 = props.BackgroundColor3 or R(14, 16, 20)
	bg.BackgroundTransparency = props.BackgroundTransparency or 0.15
	bg.BorderSizePixel = 0
	bg.Parent = parent
	UIKit.corner(props.Radius or 4, bg)
	local fill = new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = bg,
	})
	UIKit.corner(props.Radius or 4, fill)
	local last = -1
	return function(v: number, c: Color3?)
		v = math.clamp(v, 0, 1)
		if c then
			fill.BackgroundColor3 = c
		end
		if math.abs(v - last) > 0.001 then
			last = v
			TweenService:Create(fill, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(v, 1) }):Play()
		end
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

function UIKit.clock(sec: number): string
	sec = math.max(0, math.ceil(sec))
	return string.format("%d:%02d", sec // 60, sec % 60)
end

-- плавное появление/скрытие CanvasGroup
function UIKit.show(group: CanvasGroup, visible: boolean, t: number?)
	if visible then
		if not group.Visible then
			group.GroupTransparency = 1
			group.Visible = true
		end
		TweenService:Create(group, TweenInfo.new(t or 0.2, Enum.EasingStyle.Quad), { GroupTransparency = 0 }):Play()
	elseif group.Visible then
		local tw = TweenService:Create(group, TweenInfo.new(t or 0.2, Enum.EasingStyle.Quad), { GroupTransparency = 1 })
		tw:Play()
		tw.Completed:Once(function()
			if group.GroupTransparency >= 0.99 then
				group.Visible = false
			end
		end)
	end
end

return UIKit
