--!strict
-- ArenaBuilder — строит BattleBox, ТВ-павильон, световую ферму и настраивает Lighting.
-- Только сервер. Вызывается один раз из init.server.luau. Ловушки строит ArenaHazards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local ArenaConfig = require(ReplicatedStorage.Shared.ArenaConfig)
local PartFactory = require(script.Parent.PartFactory)
local BattleBox = require(script.BattleBox)
local ArenaLighting = require(script.Lighting)
local Pavilion = require(script.Pavilion)
local Truss = require(script.Truss)

export type ArenaRefs = {
	Root: Model,
	Structure: Folder,
	Lights: Folder,
	Hazards: Folder,
	EmergencyLights: { BasePart },
}

-- Убираем на время игры серый Baseplate и SpawnLocation шаблона: они пересекаются с полом арены.
-- Это изменение только в запущенной игре, файл места в Studio не меняется.
local function hideTemplateLeftovers()
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Parent = ServerStorage
	end

	local spawnLocation = Workspace:FindFirstChild("SpawnLocation")
	if spawnLocation and spawnLocation:IsA("SpawnLocation") then
		spawnLocation.Transparency = 1
		spawnLocation.CanCollide = false
		for _, descendant in spawnLocation:GetDescendants() do
			if descendant:IsA("Decal") then
				descendant.Transparency = 1
			end
		end
	end
end

local ArenaBuilder = {}

function ArenaBuilder.build(): ArenaRefs
	local old = Workspace:FindFirstChild("BattleBox")
	if old then
		old:Destroy()
	end

	if ArenaConfig.Dev.HideDefaultBaseplate then
		hideTemplateLeftovers()
	end
	ArenaLighting.configure()

	local root = Instance.new("Model")
	root.Name = "BattleBox"
	local structure = PartFactory.folder("Structure", root)
	local lights = PartFactory.folder("Lights", root)
	local hazards = PartFactory.folder("Hazards", root)

	BattleBox.build(structure)
	Pavilion.build(structure)
	local emergency = Truss.build(structure, lights)

	root.Parent = Workspace

	return {
		Root = root,
		Structure = structure,
		Lights = lights,
		Hazards = hazards,
		EmergencyLights = emergency,
	}
end

return ArenaBuilder
