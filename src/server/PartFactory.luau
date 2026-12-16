--!strict
-- PartFactory — единая фабрика Part для арены и ловушек (меньше повторов, одинаковые настройки).

export type PartSpec = {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material,
	Parent: Instance,
	Shape: Enum.PartType?,
	Transparency: number?,
	Anchored: boolean?, -- по умолчанию true
	CanCollide: boolean?, -- по умолчанию true
	CanQuery: boolean?, -- по умолчанию true
	CastShadow: boolean?, -- по умолчанию true
	Decor: boolean?, -- чисто визуальная деталь: без коллизий, запросов и касаний
}

local PartFactory = {}

function PartFactory.make(spec: PartSpec): Part
	local part = Instance.new("Part")
	part.Name = spec.Name
	part.Shape = spec.Shape or Enum.PartType.Block
	part.Size = spec.Size
	part.CFrame = spec.CFrame
	part.Color = spec.Color
	part.Material = spec.Material
	part.Transparency = spec.Transparency or 0
	part.Anchored = spec.Anchored ~= false
	part.CastShadow = spec.CastShadow ~= false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth

	if spec.Decor then
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
	else
		part.CanCollide = spec.CanCollide ~= false
		part.CanQuery = spec.CanQuery ~= false
	end

	part.Parent = spec.Parent
	return part
end

function PartFactory.weld(part0: BasePart, part1: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = part0
	weld.Part1 = part1
	weld.Parent = part1
end

function PartFactory.folder(name: string, parent: Instance): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

return PartFactory
