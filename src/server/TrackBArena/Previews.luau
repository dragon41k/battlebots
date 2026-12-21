--!strict
-- Previews (Трек Б): «витринные» копии роботов для пит-зоны, пьедестала чемпиона и окна выбора робота.
-- Модель строит RobotModelBuilder Трека А (его публичная функция buildProcedural), мы только
-- снимаем с неё всё «живое» (частицы, свет, табличку HP), закрепляем детали и кладём в
-- ReplicatedStorage.TrackBPreviews, откуда её берёт ViewportFrame на клиенте.
-- Если модулей Трека А нет (ветка без роботов), витрины просто пустые.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RobotCatalog = require(Shared:WaitForChild("RobotCatalog")) :: any

local Previews = {}

local folder: Folder? = nil
local builder: any = nil

local function getFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = ReplicatedStorage:FindFirstChild("TrackBPreviews")
	if not f then
		f = Instance.new("Folder")
		f.Name = "TrackBPreviews"
		f.Parent = ReplicatedStorage
	end
	folder = f :: Folder
	return f :: Folder
end

local function getBuilder(): any
	if builder ~= nil then
		return builder or nil
	end
	builder = false
	local server = ServerScriptService:FindFirstChild("Server")
	local mod = server and server:FindFirstChild("RobotModelBuilder")
	if mod and mod:IsA("ModuleScript") then
		local ok, result = pcall(require, mod)
		if ok then
			builder = result
		else
			warn("[TrackB] RobotModelBuilder не загрузился:", result)
		end
	end
	return builder or nil
end

function Previews.isAvailable(): boolean
	return getBuilder() ~= nil
end

function Previews.isValidRobot(robotId: any): boolean
	if typeof(robotId) ~= "string" then
		return false
	end
	for _, spec in RobotCatalog.getAllRobots() do
		if spec.id == robotId then
			return true
		end
	end
	return false
end

local function strip(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("BillboardGui") or d:IsA("Sound") or d:IsA("Trail") or d:IsA("Beam") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
		end
	end
end

-- готовая модель витрины (общая, не трогать — клонировать)
function Previews.get(robotId: string): Model?
	if not Previews.isValidRobot(robotId) then
		return nil
	end
	local f = getFolder()
	local existing = f:FindFirstChild(robotId)
	if existing and existing:IsA("Model") then
		return existing
	end
	local b = getBuilder()
	if not b then
		return nil
	end
	local spec = RobotCatalog.getRobotSpecById(robotId)
	local model = Instance.new("Model")
	model.Name = robotId
	local ok, result = pcall(b.buildProcedural, model, "red", spec)
	if not ok then
		warn("[TrackB] не удалось собрать витрину", robotId, result)
		model:Destroy()
		return nil
	end
	local chassis = (result :: any).chassis
	if chassis then
		model.PrimaryPart = chassis
	end
	strip(model)
	model:PivotTo(CFrame.new())
	model:SetAttribute("RobotName", spec.name)
	model.Parent = f
	return model
end

-- копия для мира, поставленная нижней гранью на точку base
function Previews.place(robotId: string, parent: Instance, base: CFrame, scale: number?): Model?
	local src = Previews.get(robotId)
	if not src then
		return nil
	end
	local m = src:Clone()
	if scale and scale ~= 1 then
		m:ScaleTo(scale)
	end
	local cf, size = m:GetBoundingBox()
	local pivot = m:GetPivot()
	local bottomOffset = (cf.Position.Y - size.Y / 2) - pivot.Position.Y
	m:PivotTo(base * CFrame.new(0, -bottomOffset, 0))
	m.Parent = parent
	return m
end

return Previews
