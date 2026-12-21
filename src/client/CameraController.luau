--!strict
-- CameraController (Трек Б): камеры матча.
-- Само наличие этого модуля (Client.CameraController) выключает клиентскую песочницу Трека А.
--   Пилот: «За роботом» → «Из будки пилота» → «Сверху» (клавиша V или кнопка на экране).
--   Зритель: по кнопке «ТВ-трансляция» — режиссёр сам переключает планы каждые ~5 с.
--   Представление бойцов и итог боя пилот тоже видит «телевизионно».

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CameraController = {}

local MODES = { "chase", "booth", "overhead" }
CameraController.ModeNames = table.freeze({ chase = "За роботом", booth = "Из будки пилота", overhead = "Сверху" })

local state: any = nil
local pilotSlot: string? = nil
local pilotMode = "chase"
local tv = false
local active = false
local current: CFrame? = nil
local currentFov = 70
local shotName = "wide"
local shotStarted = 0
local shotLen = 5
local shotParams = { corner = Vector2.new(1, -1), dir = Vector3.new(1, 0, 0) }
local lastStage = ""

local function arena(): (number, number, number, number)
	for _, box in CollectionService:GetTagged("TrackBArenaBox") do
		return box:GetAttribute("Half") or 16, box:GetAttribute("Height") or 16, box:GetAttribute("BoothZ") or 23.4, box:GetAttribute("OverheadY") or 30
	end
	return 16, 16, 23.4, 30
end

local function robot(slot: string): BasePart?
	local folder = Workspace:FindFirstChild("BattleBotsRobots")
	if not folder then
		return nil
	end
	for _, m in folder:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Slot") == slot then
			local p = m.PrimaryPart
			if p then
				return p
			end
			local any = m:FindFirstChildWhichIsA("BasePart")
			return any
		end
	end
	return nil
end

local function midpoint(): (Vector3, number)
	local a, b = robot("red"), robot("blue")
	if a and b then
		return (a.Position + b.Position) / 2, (a.Position - b.Position).Magnitude
	elseif a or b then
		return ((a or b) :: BasePart).Position, 0
	end
	return Vector3.zero, 0
end

local function flatForward(part: BasePart): Vector3
	local f = part.CFrame.LookVector
	local flat = Vector3.new(f.X, 0, f.Z)
	if flat.Magnitude < 0.05 then
		return Vector3.new(0, 0, -1)
	end
	return flat.Unit
end

local TV_SHOTS = { "wide", "follow", "overhead", "booth", "low", "follow" }

-- видно ли точку `to` из `from`: стекло, невидимые детали, роботы и персонаж не мешают
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function clearLine(from: Vector3, to: Vector3): boolean
	local ignore: { Instance } = {}
	local robots = Workspace:FindFirstChild("BattleBotsRobots")
	if robots then
		table.insert(ignore, robots)
	end
	local char = Players.LocalPlayer.Character
	if char then
		table.insert(ignore, char)
	end
	for _ = 1, 12 do
		rayParams.FilterDescendantsInstances = ignore
		local hit = Workspace:Raycast(from, to - from, rayParams)
		if not hit then
			return true
		end
		local part = hit.Instance :: BasePart
		if part.Transparency >= 0.5 then
			table.insert(ignore, part)
		else
			return false
		end
	end
	return false
end

-- точка камеры для угловых планов
--   wide: над стеной, сбоку от диагонали (там угловая стойка и молоты), выше перил с запасом
--   low:  «угловая камера» внутри арены у пола — снаружи её закрывали бы отбойники 2.4
local function cornerPos(name: string, c: Vector2): Vector3
	local half, H = arena()
	if name == "wide" then
		return Vector3.new(c.X * (half + 6), H + 12, c.Y * half * 0.55)
	end
	return Vector3.new(c.X * (half - 2), 3, c.Y * (half - 2))
end

local CORNERS = { Vector2.new(1, 1), Vector2.new(-1, 1), Vector2.new(1, -1), Vector2.new(-1, -1) }
local function pickCorner(name: string): Vector2
	local target = midpoint() + Vector3.new(0, 1, 0)
	local order = table.clone(CORNERS)
	for i = #order, 2, -1 do
		local j = math.random(1, i)
		order[i], order[j] = order[j], order[i]
	end
	if name == "wide" then
		-- роботы у дальней стены: луч пересекает ближнюю стену высоко и не цепляет перила
		table.sort(order, function(a: Vector2, b: Vector2): boolean
			return (cornerPos(name, a) - target).Magnitude > (cornerPos(name, b) - target).Magnitude
		end)
	end
	for _, c in order do
		if clearLine(cornerPos(name, c), target) then
			return c
		end
	end
	return order[1]
end

local function newShot(name: string?)
	local pick = name
	if not pick then
		repeat
			pick = TV_SHOTS[math.random(1, #TV_SHOTS)]
		until pick ~= shotName
	end
	shotName = pick :: string
	shotStarted = os.clock()
	shotLen = 4.5 + math.random() * 2.5
	shotParams.corner = if shotName == "wide" or shotName == "low" then pickCorner(shotName) else CORNERS[math.random(1, #CORNERS)]
	local a = math.random() * math.pi * 2
	shotParams.dir = Vector3.new(math.cos(a), 0, math.sin(a))
	current = nil -- монтажная склейка: без плавного перелёта
end

local function tvShot(t: number): (CFrame, number)
	local half, H, bz, overY = arena()
	local mid, sep = midpoint()
	local look = mid + Vector3.new(0, 1, 0)
	-- камера внутри коробки арены: стены и стойки не лезут в кадр
	local function inside(pos: Vector3): Vector3
		local m = half - 1.5
		return Vector3.new(math.clamp(pos.X, -m, m), math.clamp(pos.Y, 2, H - 1.5), math.clamp(pos.Z, -m, m))
	end
	if shotName == "orbit" then
		-- облёт над стенами: на высоте H+11 луч к центру проходит выше перил на обеих аренах
		local a = t * 0.16
		local r = half * 1.5
		local pos = Vector3.new(math.cos(a) * r, H + 11, math.sin(a) * r)
		return CFrame.lookAt(pos, Vector3.new(0, 1, 0)), 55
	elseif shotName == "winner" then
		local a = t * 0.25
		local pos = inside(mid + Vector3.new(math.cos(a) * 12, 6, math.sin(a) * 12))
		return CFrame.lookAt(pos, look), 50
	elseif shotName == "wide" then
		return CFrame.lookAt(cornerPos("wide", shotParams.corner), look), 48
	elseif shotName == "follow" then
		local d = shotParams.dir:Lerp(Vector3.new(math.cos(t * 0.1), 0, math.sin(t * 0.1)), 0.3).Unit
		local pos = inside(mid + d * (11 + sep * 0.7) + Vector3.new(0, 5 + sep * 0.25, 0))
		return CFrame.lookAt(pos, look), 58
	elseif shotName == "overhead" then
		local center = Vector3.new(mid.X * 0.35, 0, mid.Z * 0.35)
		return CFrame.lookAt(center + Vector3.new(0, overY, 0), center, Vector3.new(0, 0, -1)), 58
	elseif shotName == "booth" then
		return CFrame.lookAt(Vector3.new(0, 8, bz + 6), look), 42
	else -- low: с пола снаружи стекла
		return CFrame.lookAt(cornerPos("low", shotParams.corner), look), 55
	end
end

local function pilotShot(): (CFrame?, number)
	if not pilotSlot then
		return nil, 70
	end
	local me = robot(pilotSlot)
	local half, H, bz, overY = arena()
	if not me then
		return nil, 70
	end
	if pilotMode == "booth" then
		local x = if pilotSlot == "red" then -5 else 5
		return CFrame.lookAt(Vector3.new(x, 7, bz + 0.6), me.Position), 48
	elseif pilotMode == "overhead" then
		local center = Vector3.new(me.Position.X * 0.3, 0, me.Position.Z * 0.3)
		return CFrame.lookAt(center + Vector3.new(0, overY * 0.85, 0), center, Vector3.new(0, 0, -1)), 60
	end
	local fwd = flatForward(me)
	local raw = me.Position - fwd * 13 + Vector3.new(0, 7, 0)
	local m = half - 1.2
	local pos = Vector3.new(math.clamp(raw.X, -m, m), math.clamp(raw.Y, 2, H - 1.2), math.clamp(raw.Z, -m, m))
	return CFrame.lookAt(pos, me.Position + fwd * 4 + Vector3.new(0, 1, 0)), 66
end

local function wanted(): string?
	if not state or state.stage == "idle" then
		return nil
	end
	local st = state.stage
	if pilotSlot then
		if st == "countdown" or st == "fighting" then
			return "pilot"
		end
		return "tv"
	end
	return if tv then "tv" else nil
end

local function restore()
	local cam = Workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	cam.FieldOfView = 70
	local char = Players.LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		cam.CameraSubject = hum
	end
	current = nil
end

local function render(dt: number)
	local w = wanted()
	local cam = Workspace.CurrentCamera
	if not w then
		if active then
			active = false
			restore()
		end
		return
	end
	if not active then
		active = true
		current = nil
	end
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	-- режиссёр: какой план сейчас
	local st = state.stage
	if st ~= lastStage then
		lastStage = st
		if st == "intro" then
			newShot("orbit")
		elseif st == "finished" then
			newShot("winner")
		elseif st == "fighting" or st == "countdown" then
			newShot("wide")
		end
	elseif (st == "fighting" or st == "countdown") and os.clock() - shotStarted > shotLen then
		newShot(nil)
	end

	local target: CFrame? = nil
	local fov = 70
	if w == "pilot" then
		target, fov = pilotShot()
	end
	if not target then
		target, fov = tvShot(os.clock() - shotStarted)
	end
	local goal = target :: CFrame
	if current == nil then
		current = goal
		currentFov = fov
	else
		local alpha = math.clamp(dt * (if w == "pilot" then 8 else 3), 0, 1)
		current = (current :: CFrame):Lerp(goal, alpha)
		currentFov += (fov - currentFov) * alpha
	end
	cam.CFrame = current :: CFrame
	cam.FieldOfView = currentFov
end

function CameraController.setState(s: any)
	state = s
	if s and s.stage == "idle" then
		lastStage = "idle"
	end
end

function CameraController.setPilotSlot(slot: string?)
	if slot ~= pilotSlot then
		pilotSlot = slot
		current = nil
	end
end

function CameraController.cycle(): string
	local i = table.find(MODES, pilotMode) or 1
	pilotMode = MODES[i % #MODES + 1]
	current = nil
	return pilotMode
end

function CameraController.getMode(): string
	return pilotMode
end

function CameraController.setTv(on: boolean)
	tv = on
	if on then
		current = nil
	end
end

function CameraController.isTv(): boolean
	return tv
end

function CameraController.start()
	RunService:BindToRenderStep("TrackBCamera", Enum.RenderPriority.Camera.Value, render)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.V and pilotSlot then
			CameraController.cycle()
		end
	end)
end

return CameraController
