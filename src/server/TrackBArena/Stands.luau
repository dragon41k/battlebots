--!strict
-- Stands (Трек Б): трибуны с трёх сторон арены (-Z, -X, +X). Ряды поднимаются наружу,
-- в проходах — полуступени, чтобы персонаж заходил наверх без прыжков. Сторона +Z — пульт и пит-зона.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Venue = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TrackB"):WaitForChild("Venue"))
local Kit = require(script.Parent:WaitForChild("Kit"))

local P = Venue.Palette
local ST = Venue.Stands

local Stands = {}

-- одна трибуна в локальных координатах: «вперёд» = к арене (-Z локально), ширина по X
-- origin: середина переднего края первого ряда на полу, look — направление ОТ арены
local function block(parent: Instance, origin: CFrame, width: number, aisles: { number })
	local m = Kit.model(parent, "Stand")
	for row = 0, ST.rows - 1 do
		local top = (row + 1) * ST.rowRise
		local d0 = row * ST.rowDepth
		local d1 = d0 + ST.rowDepth
		-- ступень-ряд: от пола до верха ряда
		Kit.part(m, {
			Name = "Tier",
			Size = Vector3.new(width, top + 0.05, ST.rowDepth),
			CFrame = origin * CFrame.new(0, (top - 0.05) / 2, -(d0 + d1) / 2),
			Color = if row % 2 == 0 then P.HallWallLow else P.Trim,
			Material = Enum.Material.Concrete,
		})
		-- скамьи с разрывами под проходы
		local edges = { -width / 2 + 1 }
		for _, a in aisles do
			table.insert(edges, a - 2.2)
			table.insert(edges, a + 2.2)
		end
		table.insert(edges, width / 2 - 1)
		for i = 1, #edges - 1, 2 do
			local a, b = edges[i], edges[i + 1]
			if b - a > 1 then
				Kit.part(m, {
					Name = "Bench",
					Size = Vector3.new(b - a, 0.7, 1.5),
					CFrame = origin * CFrame.new((a + b) / 2, top + 0.35, -(d1 - 1.1)),
					Color = if row % 2 == 0 then P.SeatA else P.SeatB,
					Material = Enum.Material.SmoothPlastic,
				})
			end
		end
		-- полуступени в проходах
		for _, a in aisles do
			Kit.part(m, {
				Name = "AisleStep",
				Size = Vector3.new(3.6, ST.rowRise / 2, ST.rowDepth / 2),
				CFrame = origin * CFrame.new(a, row * ST.rowRise + ST.rowRise / 4, -(d0 + ST.rowDepth / 4)),
				Color = P.Amber,
				Material = Enum.Material.Concrete,
			})
		end
	end
	-- стеклянный барьер перед первым рядом и стенка за последним
	Kit.part(m, {
		Name = "FrontGlass",
		Size = Vector3.new(width, 3, 0.3),
		CFrame = origin * CFrame.new(0, 1.5, 0.3),
		Color = P.Lexan,
		Material = Enum.Material.Glass,
		Transparency = 0.7,
		CastShadow = false,
	})
	Kit.part(m, { Name = "FrontRail", Size = Vector3.new(width, 0.3, 0.5), CFrame = origin * CFrame.new(0, 3.1, 0.3), Color = P.Steel, Material = Enum.Material.Metal })
	local depth = ST.rows * ST.rowDepth
	local topY = ST.rows * ST.rowRise
	Kit.part(m, {
		Name = "BackWall",
		Size = Vector3.new(width, topY + 4, 0.8),
		CFrame = origin * CFrame.new(0, (topY + 4) / 2, -(depth + 0.4)),
		Color = P.Trim,
		Material = Enum.Material.Concrete,
	})
	return m
end

function Stands.build(parent: Instance): Model
	local m = Kit.model(parent, "Stands")
	local inner = ST.inner
	-- дальняя трибуна (-Z): смотрит на арену (+Z), «наружу» = -Z
	local backW = ST.backHalfX * 2
	block(m, CFrame.lookAt(Vector3.new(0, 0, -inner), Vector3.new(0, 0, -inner - 1)), backW, { -18, 18 })
	-- боковые трибуны (±X)
	local sideW = ST.sideMaxZ - ST.sideMinZ
	local midZ = (ST.sideMaxZ + ST.sideMinZ) / 2
	for _, sx in { -1, 1 } do
		local o = Vector3.new(sx * inner, 0, midZ)
		-- локальный X трибуны идёт вдоль мировой оси Z
		block(m, CFrame.lookAt(o, o + Vector3.new(sx, 0, 0)), sideW, { -sideW / 2 + 6, sideW / 2 - 6 })
	end
	return m
end

return Stands
