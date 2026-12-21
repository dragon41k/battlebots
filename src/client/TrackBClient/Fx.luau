--!strict
-- Fx (Трек Б): эффекты арены на клиенте.
--   • удары (ImpactFX от физики Трека А и молотов): искры, короткая вспышка, звук, тряска камеры
--   • светофоры старта (тег TrackBSignal) и аварийные огни (TrackBAlarm) по состоянию матча
--   • вращение пил в полу (TrackBSaw) и витрины чемпиона (TrackBTurntable)
--   • анимация молотов (TrackBHammerHead / TrackBHammerZone) по атрибутам State / At

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shake = require(script.Parent:WaitForChild("Shake"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Fx = {}

local LAMP_ON: { [string]: Color3 } = {
	red = Color3.fromRGB(232, 70, 60),
	yellow = Color3.fromRGB(240, 186, 60),
	green = Color3.fromRGB(80, 210, 110),
}
local LAMP_OFF = Color3.fromRGB(58, 58, 60)

local state: any = nil

-- ── искры ────────────────────────────────────────────────────────────────────

type Node = { part: Part, light: PointLight, emitter: ParticleEmitter, token: number }
local pool: { Node } = {}
local cursor = 0

local function buildPool()
	local folder = Instance.new("Folder")
	folder.Name = "TrackBImpactFx"
	folder.Parent = Workspace
	for i = 1, 10 do
		local p = Instance.new("Part")
		p.Name = "Spark" .. i
		p.Size = Vector3.new(0.3, 0.3, 0.3)
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Transparency = 1
		p.Parent = folder
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 196, 110)
		light.Enabled = false
		light.Shadows = false
		light.Parent = p
		local e = Instance.new("ParticleEmitter")
		e.Enabled = false
		e.Rate = 0
		e.Lifetime = NumberRange.new(0.15, 0.4)
		e.Speed = NumberRange.new(10, 24)
		e.SpreadAngle = Vector2.new(80, 80)
		e.Acceleration = Vector3.new(0, -60, 0)
		e.LightEmission = 0.8
		e.Color = ColorSequence.new(Color3.fromRGB(255, 236, 150), Color3.fromRGB(255, 130, 40))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0.02) })
		e.Parent = p
		table.insert(pool, { part = p, light = light, emitter = e, token = 0 })
	end
end

function Fx.impact(ev: any)
	if typeof(ev) ~= "table" or typeof(ev.position) ~= "Vector3" then
		return
	end
	local energy = if typeof(ev.energyJ) == "number" then ev.energyJ else 1000
	local ratio = math.clamp(energy / 16000, 0.12, 1.4)
	cursor = cursor % #pool + 1
	local n = pool[cursor]
	n.token += 1
	local token = n.token
	n.part.Position = ev.position
	n.light.Brightness = 1.5 + ratio * 4
	n.light.Range = 6 + ratio * 10
	n.light.Enabled = true
	n.emitter:Emit(math.clamp(math.round(6 + ratio * 26), 6, 40))
	task.delay(0.08 + ratio * 0.06, function()
		if n.token == token then
			n.light.Enabled = false
		end
	end)
	local cam = Workspace.CurrentCamera
	local dist = (cam.CFrame.Position - ev.position).Magnitude
	local near = math.clamp(1 - dist / 70, 0.1, 1)
	Shake.add(ratio * 0.35 * near)
	if ev.attacker == "hazard" and energy >= 5000 then
		Sfx.playAt("Slam", ev.position)
	elseif energy > 7000 then
		Sfx.playAt("HeavyHit", ev.position)
	else
		Sfx.playAt("Hit", ev.position)
	end
end

-- ── огни арены ───────────────────────────────────────────────────────────────

local function setLamp(part: BasePart, on: boolean)
	local name = part:GetAttribute("Lamp")
	local color = if on and typeof(name) == "string" then LAMP_ON[name] else LAMP_OFF
	part.Color = color or LAMP_OFF
	part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local light = part:FindFirstChildOfClass("PointLight")
	if on and not light then
		light = Instance.new("PointLight")
		light.Range = 10
		light.Brightness = 1.2
		light.Shadows = false
		light.Parent = part
	end
	if light then
		light.Color = color or LAMP_OFF
		light.Enabled = on
	end
end

local function updateSignals()
	local lit = "none"
	if state then
		if state.stage == "countdown" or state.stage == "fighting" then
			lit = state.signalLight
		elseif state.stage == "intro" or state.stage == "finished" then
			lit = "red"
		end
	end
	for _, p in CollectionService:GetTagged("TrackBSignal") do
		if p:IsA("BasePart") then
			setLamp(p, p:GetAttribute("Lamp") == lit)
		end
	end
end

local function updateAlarms(t: number)
	local mode = "off"
	if state then
		if state.koTarget then
			mode = "ko"
		elseif state.stage == "finished" and state.result and state.result.reason ~= "decision" and state.result.reason ~= "aborted" then
			mode = "done"
		end
	end
	local on = mode ~= "off" and (t * 2.5) % 1 < 0.55
	for _, p in CollectionService:GetTagged("TrackBAlarm") do
		if p:IsA("BasePart") then
			p.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
			p.Color = if on then (if mode == "ko" then Color3.fromRGB(240, 170, 60) else Color3.fromRGB(230, 80, 66)) else Color3.fromRGB(90, 70, 50)
		end
	end
end

-- ── молоты ───────────────────────────────────────────────────────────────────

local function hammerFrame(head: BasePart, now: number)
	local model = head.Parent
	if not model then
		return
	end
	local stateName = model:GetAttribute("State")
	local at = model:GetAttribute("At")
	local restY = head:GetAttribute("RestY")
	local topY = head:GetAttribute("TopY")
	if typeof(restY) ~= "number" or typeof(topY) ~= "number" then
		return
	end
	local since = if typeof(at) == "number" then now - at else 99
	local y = restY
	if stateName == "warn" then
		y = restY + math.min(1, since / 1.1) * (topY - restY) -- замах вверх
	elseif stateName == "slam" then
		if since < 0.12 then
			y = topY + (1.0 - topY) * (since / 0.12)
		elseif since < 0.6 then
			y = 1.0
		else
			y = 1.0 + math.min(1, (since - 0.6) / 0.8) * (restY - 1.0)
		end
	end
	local p = head.Position
	head.CFrame = CFrame.new(p.X, y, p.Z)
	local zone = model:FindFirstChild("Zone")
	if zone and zone:IsA("BasePart") then
		if stateName == "warn" then
			zone.Transparency = if (since * 6) % 1 < 0.5 then 0.05 else 0.6
			zone.Material = Enum.Material.Neon
		else
			zone.Transparency = 0.55
			zone.Material = Enum.Material.SmoothPlastic
		end
	end
end

local lastSlam: { [Instance]: number } = {}

-- ── общий кадр ───────────────────────────────────────────────────────────────

local function frame(dt: number)
	local t = os.clock()
	local serverNow = Workspace:GetServerTimeNow()
	updateAlarms(t)
	for _, blade in CollectionService:GetTagged("TrackBSaw") do
		if blade:IsA("BasePart") then
			blade.CFrame *= CFrame.Angles(dt * 14, 0, 0)
		end
	end
	for _, m in CollectionService:GetTagged("TrackBTurntable") do
		if m:IsA("Model") and m.Parent then
			m:PivotTo(m:GetPivot() * CFrame.Angles(0, dt * 0.5, 0))
		end
	end
	for _, head in CollectionService:GetTagged("TrackBHammerHead") do
		if head:IsA("BasePart") then
			hammerFrame(head, serverNow)
			local model = head.Parent
			local at = model and model:GetAttribute("At")
			if model and model:GetAttribute("State") == "slam" and typeof(at) == "number" and lastSlam[model] ~= at then
				lastSlam[model] = at
				task.delay(0.12, function()
					Shake.add(0.3)
				end)
			end
		end
	end
end

function Fx.setState(s: any)
	local prev = state
	state = s
	updateSignals()
	-- нокаут: тяжёлый звук один раз
	if s and s.stage == "finished" and (not prev or prev.stage ~= "finished") and s.result then
		local reason = s.result.reason
		if reason == "ko" or reason == "immobile" or reason == "out" then
			Sfx.play("Ko")
			Shake.add(0.4)
		end
	end
end

function Fx.start()
	buildPool()
	RunService.RenderStepped:Connect(frame)
	CollectionService:GetInstanceAddedSignal("TrackBSignal"):Connect(function()
		updateSignals()
	end)
end

return Fx
