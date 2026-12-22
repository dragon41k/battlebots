--!strict
-- Kit (Трек Б): помощники для постройки — детали, вывески, свет.
-- По умолчанию деталь закреплена и CanTouch = false: декор не должен давать роботам
-- ложные «удары о стену» (физика Трека А слушает Touched у корпуса).

local CollectionService = game:GetService("CollectionService")

local Kit = {}

export type PartProps = {
	Name: string?,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3?,
	Material: Enum.Material?,
	Transparency: number?,
	Shape: Enum.PartType?,
	CanCollide: boolean?,
	CanTouch: boolean?,
	CastShadow: boolean?,
	Reflectance: number?,
	Class: string?, -- "Part" | "WedgePart" | "CornerWedgePart" | "Seat" | "SpawnLocation"
	Tags: { string }?,
}

function Kit.part(parent: Instance, p: PartProps): BasePart
	local part = Instance.new(p.Class or "Part") :: BasePart
	part.Name = p.Name or "Part"
	part.Anchored = true
	if p.Shape and part:IsA("Part") then
		part.Shape = p.Shape
	end
	part.Size = p.Size
	part.CFrame = p.CFrame
	part.Color = p.Color or Color3.fromRGB(120, 120, 120)
	part.Material = p.Material or Enum.Material.SmoothPlastic
	part.Transparency = p.Transparency or 0
	part.Reflectance = p.Reflectance or 0
	part.CanCollide = if p.CanCollide == nil then true else p.CanCollide
	part.CanTouch = p.CanTouch == true
	part.CanQuery = part.CanCollide
	part.CastShadow = if p.CastShadow == nil then true else p.CastShadow
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if p.Tags then
		for _, tag in p.Tags do
			CollectionService:AddTag(part, tag)
		end
	end
	part.Parent = parent
	return part
end

-- коробка по двум углам (удобно для стен и плит)
function Kit.box(parent: Instance, name: string, a: Vector3, b: Vector3, color: Color3, material: Enum.Material?): BasePart
	local lo = a:Min(b)
	local hi = a:Max(b)
	return Kit.part(parent, {
		Name = name,
		Size = hi - lo,
		CFrame = CFrame.new((lo + hi) / 2),
		Color = color,
		Material = material,
	})
end

function Kit.model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

function Kit.folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local FONT_BOLD = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local FONT_HEAVY = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
Kit.FontBold = FONT_BOLD
Kit.FontHeavy = FONT_HEAVY

-- надпись на грани детали (SurfaceGui с одной строкой текста)
function Kit.sign(
	part: BasePart,
	face: Enum.NormalId,
	text: string,
	color: Color3?,
	pixelsPerStud: number?,
	heavy: boolean?
): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sign" .. face.Name
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud or 40
	gui.LightInfluence = 0.15
	gui.Brightness = 1.4
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = if heavy then FONT_HEAVY else FONT_BOLD
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = color or Color3.fromRGB(236, 238, 242)
	label.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.PaddingTop = UDim.new(0.1, 0)
	pad.PaddingBottom = UDim.new(0.1, 0)
	pad.Parent = label
	return label
end

-- пустой SurfaceGui для табло, которые заполняются кодом
function Kit.screen(part: BasePart, face: Enum.NormalId, name: string, pixelsPerStud: number?): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = name
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud or 24
	gui.LightInfluence = 0
	gui.Brightness = 1.2
	gui.Parent = part
	return gui
end

function Kit.spot(part: BasePart, face: Enum.NormalId, color: Color3, brightness: number, range: number, angle: number): SpotLight
	local l = Instance.new("SpotLight")
	l.Face = face
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Angle = angle
	l.Shadows = false
	l.Parent = part
	return l
end

function Kit.surfaceLight(part: BasePart, face: Enum.NormalId, color: Color3, brightness: number, range: number, angle: number?): SurfaceLight
	local l = Instance.new("SurfaceLight")
	l.Face = face
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Angle = angle or 90
	l.Parent = part
	return l
end

function Kit.point(part: BasePart, color: Color3, brightness: number, range: number): PointLight
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Shadows = false
	l.Parent = part
	return l
end

-- полосатая «опасная» лента из сегментов (янтарь/графит) вдоль отрезка a → b на высоте y
function Kit.hazardStripe(parent: Instance, a: Vector3, b: Vector3, width: number, segment: number, colorA: Color3, colorB: Color3)
	local dir = b - a
	local len = dir.Magnitude
	local n = math.max(1, math.floor(len / segment))
	local step = len / n
	local unit = dir.Unit
	local cf = CFrame.lookAt(a, b)
	for i = 0, n - 1 do
		local mid = a + unit * (step * (i + 0.5))
		Kit.part(parent, {
			Name = "Stripe",
			Size = Vector3.new(width, 0.04, step),
			CFrame = CFrame.new(mid) * cf.Rotation,
			Color = if i % 2 == 0 then colorA else colorB,
			CanCollide = false,
			CastShadow = false,
		})
	end
end

return Kit
