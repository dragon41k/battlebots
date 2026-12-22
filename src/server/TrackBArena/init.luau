--!strict
-- TrackBArena (Трек Б): сборка площадки «Робо-Арена».
-- Зал, трибуны и пит-зона строятся один раз; сама арена (Box) пересобирается при смене
-- арены перед матчем — обе арены из ArenaConfig стоят в центре (0, 0, 0), как требует физика.

local Workspace = game:GetService("Workspace")

local Kit = require(script:WaitForChild("Kit"))
local Hall = require(script:WaitForChild("Hall"))
local Stands = require(script:WaitForChild("Stands"))
local Pits = require(script:WaitForChild("Pits"))
local Box = require(script:WaitForChild("Box"))
local Hazards = require(script:WaitForChild("Hazards"))
local Previews = require(script:WaitForChild("Previews"))

local TrackBArena = {}

TrackBArena.Pits = Pits
TrackBArena.Hazards = Hazards
TrackBArena.Previews = Previews

local root: Model? = nil
local current: Box.BoxInfo? = nil

function TrackBArena.build(defaultArena: string): Box.BoxInfo
	local started = os.clock()
	local old = Workspace:FindFirstChild("TrackBVenue")
	if old then
		old:Destroy()
	end
	local m = Kit.model(Workspace, "TrackBVenue")
	root = m
	Hall.build(m)
	Stands.build(m)
	Pits.build(m)
	local info = TrackBArena.setArena(defaultArena)
	local count = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			count += 1
		end
	end
	print(string.format("[TrackB] Робо-Арена собрана: %d деталей за %.2f с", count, os.clock() - started))
	return info
end

-- пересобрать арену, если выбрана другая
function TrackBArena.setArena(arenaId: string): Box.BoxInfo
	if current and current.arenaId == arenaId and current.model.Parent then
		return current
	end
	if current then
		current.model:Destroy()
	end
	local parent = root or Workspace
	local info = Box.build(parent, arenaId)
	current = info
	Hazards.setup(info.hammers)
	Workspace:SetAttribute("TrackBArena", arenaId)
	return info
end

function TrackBArena.current(): Box.BoxInfo?
	return current
end

return TrackBArena
