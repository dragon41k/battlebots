--!strict
-- Pavilion — тёмный пол павильона, низкое ограждение и силуэты трибун вокруг арены.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaConfig = require(ReplicatedStorage.Shared.ArenaConfig)
local PartFactory = require(script.Parent.Parent.PartFactory)
local Layout = require(script.Parent.Layout)

local P = ArenaConfig.Palette
local A = ArenaConfig.Arena
local make = PartFactory.make

local HALF = Layout.HALF
local SIDES = Layout.SIDES
local sideSize = Layout.sideSize

local Pavilion = {}

function Pavilion.build(parent: Instance)
	local V = ArenaConfig.Pavilion
	make({
		Name = "PavilionFloor",
		Size = Vector3.new(V.FloorSize, 2, V.FloorSize),
		CFrame = CFrame.new(0, V.FloorY, 0),
		Color = P.PavilionFloor,
		Material = Enum.Material.Concrete,
		Parent = parent,
	})

	local floorTop = V.FloorY + 1
	local fenceDistance = HALF + A.KickplateThickness + V.FenceOffset
	for _, side in SIDES do
		local n = side.normal
		make({
			Name = `{side.name}Fence`,
			Size = sideSize(n, fenceDistance * 2, V.FenceHeight, V.FenceThickness),
			CFrame = CFrame.new(n * fenceDistance + Vector3.new(0, floorTop + V.FenceHeight / 2, 0)),
			Color = P.Charcoal,
			Material = Enum.Material.Metal,
			Parent = parent,
		})

		-- Тёмный силуэт трибуны: наклонная плита, дальний край выше ближнего, + 1 приглушённая полоса.
		local center = n * V.StandDistance + Vector3.new(0, V.StandHeight, 0)
		local standCFrame = CFrame.lookAt(center, center + n) * CFrame.Angles(math.rad(V.StandTilt), 0, 0)
		make({
			Name = `{side.name}Stand`,
			Size = V.StandSize,
			CFrame = standCFrame,
			Color = P.Charcoal,
			Material = Enum.Material.Concrete,
			Decor = true,
			Parent = parent,
		})
		make({
			Name = `{side.name}StandStrip`,
			Size = Vector3.new(V.StandSize.X * 0.9, 0.3, 0.6),
			CFrame = standCFrame * CFrame.new(0, V.StandSize.Y / 2 + 0.15, -V.StandSize.Z * 0.36),
			Color = P.StandStrip,
			Material = Enum.Material.Neon,
			CastShadow = false,
			Decor = true,
			Parent = parent,
		})
	end
end

return Pavilion
