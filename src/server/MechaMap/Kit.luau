--!strict
-- Kit (Трек Б): строительные примитивы карты в стиле «Neo-Blocky Mecha».
-- Все детали анкерные, мелочь без теней, неон только для энергии.

local CollectionService = game:GetService("CollectionService")

local Kit = {}

local SP = Enum.Material.SmoothPlastic
local NE = Enum.Material.Neon
local V = Vector3.new

export type Props = { [string]: any }

local function apply(p: Instance, props: Props?)
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
end

function Kit.part(parent: Instance, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material?, props: Props?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or SP
	p.CastShadow = size.X * size.Y * size.Z > 60
	apply(p, props)
	p.Parent = parent
	return p
end

-- Пластик с классическими стадами сверху (полы платформ)
function Kit.studs(parent: Instance, cf: CFrame, size: Vector3, color: Color3, props: Props?): Part
	local p = Kit.part(parent, cf, size, color, Enum.Material.Plastic, props)
	p.TopSurface = Enum.SurfaceType.Studs
	return p
end

function Kit.neon(parent: Instance, cf: CFrame, size: Vector3, color: Color3, props: Props?): Part
	local p = Kit.part(parent, cf, size, color, NE, props)
	p.CastShadow = false
	if not (props and props.CanCollide ~= nil) then
		p.CanCollide = false
	end
	p.CanQuery = false
	return p
end

function Kit.wedge(parent: Instance, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material?, props: Props?): WedgePart
	local p = Instance.new("WedgePart")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or SP
	p.CastShadow = size.Magnitude > 8
	apply(p, props)
	p.Parent = parent
	return p
end

-- Вертикальный цилиндр (ось Y), pos — центр
function Kit.cyl(parent: Instance, pos: Vector3, diameter: number, height: number, color: Color3, material: Enum.Material?, props: Props?): Part
	local p = Kit.part(parent, CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), V(height, diameter, diameter), color, material, props)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- Цилиндр между двумя точками (трубы, тросы, балки)
function Kit.rod(parent: Instance, a: Vector3, b: Vector3, diameter: number, color: Color3, material: Enum.Material?, props: Props?): Part
	local mid = (a + b) / 2
	local p = Kit.part(parent, CFrame.lookAt(mid, b) * CFrame.Angles(0, math.rad(90), 0), V((b - a).Magnitude, diameter, diameter), color, material, props)
	p.Shape = Enum.PartType.Cylinder
	return p
end

function Kit.ball(parent: Instance, pos: Vector3, d: number, color: Color3, material: Enum.Material?, props: Props?): Part
	local p = Kit.part(parent, CFrame.new(pos), V(d, d, d), color, material, props)
	p.Shape = Enum.PartType.Ball
	return p
end

-- Бронеблок с фаской: корпус + верхняя бронеплита + неоновая жила по периметру
function Kit.armor(parent: Instance, cf: CFrame, size: Vector3, body: Color3, plate: Color3, glow: Color3?): Model
	local m = Instance.new("Model")
	m.Name = "ArmorBlock"
	local core = Kit.part(m, cf, size, body)
	m.PrimaryPart = core
	local inset = math.min(size.X, size.Z) * 0.12
	Kit.part(m, cf * CFrame.new(0, size.Y / 2 + 0.2, 0), V(size.X - inset * 2, 0.4, size.Z - inset * 2), plate)
	-- фаски по верхним рёбрам
	local hx, hz = size.X / 2, size.Z / 2
	local w = inset
	-- низкий край клина (лицевая сторона -Z) смотрит наружу
	Kit.wedge(m, cf * CFrame.new(0, size.Y / 2 + 0.2, hz - w / 2) * CFrame.Angles(0, math.pi, 0), V(size.X - inset * 2, 0.4, w), plate, nil, nil)
	Kit.wedge(m, cf * CFrame.new(0, size.Y / 2 + 0.2, -hz + w / 2), V(size.X - inset * 2, 0.4, w), plate, nil, nil)
	Kit.wedge(m, cf * CFrame.new(hx - w / 2, size.Y / 2 + 0.2, 0) * CFrame.Angles(0, -math.pi / 2, 0), V(size.Z - inset * 2, 0.4, w), plate, nil, nil)
	Kit.wedge(m, cf * CFrame.new(-hx + w / 2, size.Y / 2 + 0.2, 0) * CFrame.Angles(0, math.pi / 2, 0), V(size.Z - inset * 2, 0.4, w), plate, nil, nil)
	if glow then
		local y = size.Y * 0.18
		Kit.neon(m, cf * CFrame.new(0, y, hz + 0.06), V(size.X * 0.82, 0.35, 0.12), glow)
		Kit.neon(m, cf * CFrame.new(0, y, -hz - 0.06), V(size.X * 0.82, 0.35, 0.12), glow)
		Kit.neon(m, cf * CFrame.new(hx + 0.06, y, 0), V(0.12, 0.35, size.Z * 0.82), glow)
		Kit.neon(m, cf * CFrame.new(-hx - 0.06, y, 0), V(0.12, 0.35, size.Z * 0.82), glow)
	end
	m.Parent = parent
	return m
end

function Kit.tag(inst: Instance, tagName: string, attrs: Props?)
	if attrs then
		for k, v in attrs do
			inst:SetAttribute(k, v)
		end
	end
	CollectionService:AddTag(inst, tagName)
end

function Kit.light(parent: Instance, color: Color3, range: number, brightness: number): PointLight
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
	return l
end

function Kit.spot(parent: Instance, face: Enum.NormalId, color: Color3, range: number, angle: number, brightness: number): SpotLight
	local l = Instance.new("SpotLight")
	l.Face = face
	l.Color = color
	l.Range = range
	l.Angle = angle
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
	return l
end

-- Табличка/экран на передней грани детали
function Kit.screen(part: BasePart, text: string, textColor: Color3, bg: Color3?, face: Enum.NormalId?, font: Enum.Font?): TextLabel
	local sg = Instance.new("SurfaceGui")
	sg.Face = face or Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 30
	sg.LightInfluence = 0
	sg.Brightness = 1.4
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundColor3 = bg or Color3.new(0, 0, 0)
	t.BackgroundTransparency = if bg then 0 else 1
	t.Font = font or Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = textColor
	t.Text = text
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.Parent = t
	local st = Instance.new("UIStroke")
	st.Thickness = 2
	st.Color = Color3.fromRGB(10, 12, 20)
	st.Parent = t
	t.Parent = sg
	sg.Parent = part
	return t
end

-- Парящая голограмма-вывеска (видна издалека)
function Kit.holo(adornee: BasePart, text: string, color: Color3, sizeStuds: Vector2, offsetY: number, maxDistance: number?): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Name = "Holo"
	bb.Size = UDim2.new(sizeStuds.X, 0, sizeStuds.Y, 0)
	bb.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	bb.LightInfluence = 0
	bb.Brightness = 1.6
	bb.MaxDistance = maxDistance or 260
	bb.AlwaysOnTop = false
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = color
	t.Text = text
	local st = Instance.new("UIStroke")
	st.Thickness = 3
	st.Color = Color3.fromRGB(8, 10, 18)
	st.Parent = t
	t.Parent = bb
	bb.Adornee = adornee
	bb.Parent = adornee
	return bb
end

-- Предупреждающие полосы (жёлто-чёрная «зебра»)
function Kit.hazardStripes(parent: Instance, cf: CFrame, length: number, width: number, count: number, a: Color3, b: Color3)
	local step = length / count
	for i = 0, count - 1 do
		Kit.part(parent, cf * CFrame.new(-length / 2 + step * (i + 0.5), 0, 0), V(step, 0.12, width), if i % 2 == 0 then a else b, SP, { CanCollide = false, CastShadow = false })
	end
end

function Kit.model(name: string, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = name
	if parent then
		m.Parent = parent
	end
	return m
end

function Kit.folder(name: string, parent: Instance): Folder
	local f = parent:FindFirstChild(name)
	if f and f:IsA("Folder") then
		return f
	end
	local nf = Instance.new("Folder")
	nf.Name = name
	nf.Parent = parent
	return nf
end

return Kit
