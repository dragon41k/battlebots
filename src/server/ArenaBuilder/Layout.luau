--!strict
-- Layout — общая геометрия BattleBox: полуразмер, линия стен, 4 стороны.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaConfig = require(ReplicatedStorage.Shared.ArenaConfig)

local A = ArenaConfig.Arena

export type Side = { name: string, normal: Vector3 }

local Layout = {}

Layout.HALF = A.InnerSize / 2
Layout.WALL_CENTER = Layout.HALF + A.KickplateThickness / 2

Layout.SIDES = {
	{ name = "North", normal = Vector3.new(0, 0, 1) },
	{ name = "South", normal = Vector3.new(0, 0, -1) },
	{ name = "East", normal = Vector3.new(1, 0, 0) },
	{ name = "West", normal = Vector3.new(-1, 0, 0) },
} :: { Side }

-- Размер детали вдоль стороны: length — вдоль стены, thickness — поперёк.
function Layout.sideSize(normal: Vector3, length: number, height: number, thickness: number): Vector3
	if normal.X == 0 then
		return Vector3.new(length, height, thickness)
	end
	return Vector3.new(thickness, height, length)
end

return Layout
