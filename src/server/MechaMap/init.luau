--!strict
-- MechaMap (Трек Б): сборка всей карты «MECHA CLASH» в Workspace.MechaMap по шагам (с паузами,
-- чтобы сервер не подвисал). Повторный вызов пересобирает карту с нуля.

local Workspace = game:GetService("Workspace")

local Lighting = require(script.Lighting)
local Arena = require(script.Arena)
local Reactor = require(script.Reactor)
local Sectors = require(script.Sectors)
local Hub = require(script.Hub)
local Skyline = require(script.Skyline)

local MechaMap = {}

function MechaMap.build(): Model
	local old = Workspace:FindFirstChild("MechaMap")
	if old then
		old:Destroy()
	end
	-- дефолтные плита/спавн шаблона мешают карте
	for _, c in Workspace:GetChildren() do
		if (c:IsA("SpawnLocation") or (c:IsA("BasePart") and c.Name == "Baseplate")) and c.Parent == Workspace then
			c:Destroy()
		end
	end
	local map = Instance.new("Model")
	map.Name = "MechaMap"
	map.Parent = Workspace

	local t0 = os.clock()
	Lighting.apply()
	Arena.build(map)
	Reactor.build(map)
	Sectors.build(map)
	Hub.build(map)
	Skyline.build(map)
	Lighting.startCycle()

	local count = 0
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") then
			count += 1
		end
	end
	map:SetAttribute("Built", true)
	print(string.format("[TrackB] Карта MECHA CLASH собрана: %d деталей за %.2f с", count, os.clock() - t0))
	return map
end

return MechaMap
