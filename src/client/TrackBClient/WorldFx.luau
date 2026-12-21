--!strict
-- WorldFx (Трек Б): «жизнь на карте» на клиенте — вращение турбин/колец/голограмм, пульсация неона,
-- мигание маячков, качание прожекторов в небе; VFX высадки (Hero Landing) и взрывов энерго-бочек.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")

local Shake = require(script.Parent.Shake)

local WorldFx = {}

type Spin = { part: BasePart, center: CFrame, rel: CFrame, speed: number, angle: number }
type Pulse = { part: BasePart, speed: number, min: number, max: number, phase: number }
type Blink = { part: BasePart, speed: number, phase: number }
type Bob = { model: Model, base: CFrame, amp: number, speed: number, phase: number }
type Beam = { part: BasePart, pivot: CFrame, tilt: number, speed: number, phase: number, len: number }

local spins: { [BasePart]: Spin } = {}
local pulses: { [BasePart]: Pulse } = {}
local blinks: { [BasePart]: Blink } = {}
local bobs: { [Model]: Bob } = {}
local beams: { [BasePart]: Beam } = {}

local function num(inst: Instance, name: string, default: number): number
	local v = inst:GetAttribute(name)
	return if typeof(v) == "number" then v else default
end

local function track(tag: string, add: (Instance) -> (), remove: (Instance) -> ())
	for _, inst in CollectionService:GetTagged(tag) do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
end

local function registerAll()
	track("Spinner", function(inst)
		if inst:IsA("BasePart") then
			local center = inst:GetAttribute("Center")
			local c = if typeof(center) == "CFrame" then center else inst.CFrame
			spins[inst] = { part = inst, center = c, rel = c:ToObjectSpace(inst.CFrame), speed = num(inst, "Speed", 1), angle = 0 }
		end
	end, function(inst)
		spins[inst :: any] = nil
	end)
	track("Pulse", function(inst)
		if inst:IsA("BasePart") then
			pulses[inst] = { part = inst, speed = num(inst, "Speed", 1), min = num(inst, "Min", 0), max = num(inst, "Max", 0.5), phase = math.random() * 6.28 }
		end
	end, function(inst)
		pulses[inst :: any] = nil
	end)
	track("Blink", function(inst)
		if inst:IsA("BasePart") then
			blinks[inst] = { part = inst, speed = num(inst, "Speed", 1), phase = math.random() * 6.28 }
		end
	end, function(inst)
		blinks[inst :: any] = nil
	end)
	track("Bob", function(inst)
		if inst:IsA("Model") then
			bobs[inst] = { model = inst, base = inst:GetPivot(), amp = num(inst, "Amp", 0.2), speed = num(inst, "Speed", 1), phase = math.random() * 6.28 }
		end
	end, function(inst)
		bobs[inst :: any] = nil
	end)
	track("SkyBeam", function(inst)
		if inst:IsA("BasePart") then
			local pivot = inst:GetAttribute("Pivot")
			if typeof(pivot) == "CFrame" then
				beams[inst] = { part = inst, pivot = pivot, tilt = num(inst, "Tilt", 0), speed = num(inst, "Speed", 0.2), phase = num(inst, "Phase", 0), len = inst.Size.X }
			end
		end
	end, function(inst)
		beams[inst :: any] = nil
	end)
end

local animate = true

-- «Анимации карты» в настройках (для слабых устройств)
function WorldFx.setEnabled(on: boolean)
	animate = on
end

local function step(dt: number)
	if not animate then
		return
	end
	local t = os.clock()
	for _, s in spins do
		s.angle += s.speed * dt
		s.part.CFrame = s.center * CFrame.Angles(0, s.angle, 0) * s.rel
	end
	for _, p in pulses do
		local k = 0.5 + 0.5 * math.sin(t * p.speed * math.pi * 2 + p.phase)
		p.part.Transparency = p.min + (p.max - p.min) * k
	end
	for _, b in blinks do
		b.part.Transparency = if math.sin(t * b.speed * math.pi * 2 + b.phase) > 0 then 0 else 0.85
	end
	for _, b in bobs do
		if b.model.Parent then
			b.model:PivotTo(b.base * CFrame.new(0, math.sin(t * b.speed + b.phase) * b.amp, 0))
		end
	end
	for _, b in beams do
		local a = t * b.speed + b.phase
		local cf = b.pivot * CFrame.Angles(math.rad(b.tilt + math.sin(a) * 16), a * 0.6, math.rad(math.cos(a * 0.8) * 14))
		b.part.CFrame = cf * CFrame.new(0, b.len / 2, 0) * CFrame.Angles(0, 0, math.rad(90))
	end
end

-- ===== VFX =====
local function fxFolder(): Folder
	local f = Workspace:FindFirstChild("TrackBFx")
	if f and f:IsA("Folder") then
		return f
	end
	local nf = Instance.new("Folder")
	nf.Name = "TrackBFx"
	nf.Parent = Workspace
	return nf
end

local function ring(pos: Vector3, color: Color3, from: number, to: number, time: number, thick: number)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(thick, from, from)
	p.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	p.Transparency = 0.1
	p.Parent = fxFolder()
	TweenService:Create(p, TweenInfo.new(time, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(thick * 0.3, to, to), Transparency = 1 }):Play()
	Debris:AddItem(p, time + 0.1)
end

local function burst(pos: Vector3, color: Color3, count: number, speed: number, texture: string?, size: number?)
	local a = Instance.new("Part")
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.Transparency = 1
	a.Size = Vector3.new(1, 1, 1)
	a.CFrame = CFrame.new(pos)
	a.Parent = fxFolder()
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture or "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size or 1), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.4, 0.9)
	e.Speed = NumberRange.new(speed * 0.6, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -40, 0)
	e.Drag = 3
	e.Rate = 0
	e.Parent = a
	e:Emit(count)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = 30
	l.Brightness = 6
	l.Parent = a
	TweenService:Create(l, TweenInfo.new(0.4), { Brightness = 0 }):Play()
	Debris:AddItem(a, 1.5)
end

local function nearShake(pos: Vector3, radius: number, power: number)
	local cam = Workspace.CurrentCamera
	local d = (cam.CFrame.Position - pos).Magnitude
	if d < radius then
		Shake.add(power * (1 - d / radius))
	end
end

function WorldFx.heroLanding(pos: Vector3, color: Color3)
	ring(pos + Vector3.new(0, 0.3, 0), color, 4, 46, 0.55, 0.6)
	ring(pos + Vector3.new(0, 0.4, 0), Color3.new(1, 1, 1), 2, 26, 0.35, 0.4)
	burst(pos + Vector3.new(0, 1, 0), color, 40, 60, nil, 1.2)
	burst(pos + Vector3.new(0, 0.5, 0), Color3.fromRGB(180, 190, 210), 18, 25, "rbxasset://textures/particles/smoke_main.dds", 4)
	nearShake(pos, 90, 0.75)
end

function WorldFx.barrelBlast(pos: Vector3)
	local orange = Color3.fromRGB(255, 130, 25)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = false
	p.Shape = Enum.PartType.Ball
	p.Material = Enum.Material.Neon
	p.Color = orange
	p.Size = Vector3.new(4, 4, 4)
	p.CFrame = CFrame.new(pos + Vector3.new(0, 2, 0))
	p.Parent = fxFolder()
	TweenService:Create(p, TweenInfo.new(0.45, Enum.EasingStyle.Quint), { Size = Vector3.new(28, 28, 28), Transparency = 1, Color = Color3.fromRGB(175, 75, 255) }):Play()
	Debris:AddItem(p, 0.6)
	ring(pos + Vector3.new(0, 0.3, 0), orange, 4, 36, 0.5, 0.5)
	burst(pos + Vector3.new(0, 2, 0), orange, 60, 80, nil, 1.4)
	burst(pos + Vector3.new(0, 2, 0), Color3.fromRGB(60, 50, 70), 16, 20, "rbxasset://textures/particles/smoke_main.dds", 6)
	nearShake(pos, 110, 0.9)
end

function WorldFx.start()
	registerAll()
	RunService.RenderStepped:Connect(step)
end

return WorldFx
