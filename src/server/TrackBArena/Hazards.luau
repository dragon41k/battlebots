--!strict
-- Hazards (Трек Б): молоты арены с препятствиями. Честная ловушка с предупреждением:
-- робот простоял в жёлтом круге 0.5 с → круг мигает 1.2 с (телеграф) → удар → пауза.
-- Удар подбрасывает и закручивает робота импульсом (как пилы в полу у Трека А); урон от
-- приземления и ударов считает физика Трека А — здесь мы HP роботов не трогаем.
-- Клиент анимирует молот по атрибутам модели: State = idle | warn | slam, At = время сервера.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any

local Hazards = {}

local DWELL = 0.5
local WARN = 1.2
local SLAM_HOLD = 1.4
local COOLDOWN = 3.5

type Hammer = {
	model: Model,
	zone: Vector3,
	radius: number,
	state: string,
	stateAt: number,
	dwell: number,
	cooldownUntil: number,
}

local hammers: { Hammer } = {}

function Hazards.setup(models: { Model })
	table.clear(hammers)
	for _, m in models do
		local zone = m:GetAttribute("Zone")
		local radius = m:GetAttribute("Radius")
		if typeof(zone) == "Vector3" and typeof(radius) == "number" then
			table.insert(hammers, {
				model = m,
				zone = zone,
				radius = radius,
				state = "idle",
				stateAt = 0,
				dwell = 0,
				cooldownUntil = 0,
			})
		end
	end
end

local function setState(h: Hammer, state: string, now: number)
	h.state = state
	h.stateAt = now
	if h.model.Parent then
		h.model:SetAttribute("State", state)
		h.model:SetAttribute("At", Workspace:GetServerTimeNow())
	end
end

local function inZone(h: Hammer, part: BasePart): (boolean, Vector3)
	local p = part.Position
	local d = Vector3.new(p.X - h.zone.X, 0, p.Z - h.zone.Z)
	return d.Magnitude <= h.radius and p.Y < 4, d
end

local function slam(h: Hammer, robots: { any }, onImpact: (Vector3, number, string) -> ())
	local scale = Config.MetersToStuds or 4
	local gravityScale = math.sqrt(scale * Workspace.Gravity / 9.81)
	for _, r in robots do
		local chassis = r.chassis :: BasePart?
		if chassis and chassis.Parent and r.hp > 0 then
			local hit, d = inZone(h, chassis)
			if hit then
				local out = if d.Magnitude > 0.05 then d.Unit else Vector3.new(1, 0, 0)
				local massScale = chassis.AssemblyMass / math.max(1, r.spec.massKg)
				-- ≈ 4 м/с вверх и 2.5 м/с наружу для 100-кг робота: заметный подброс ~0.8 м, шанс перевернуться
				chassis:ApplyImpulse(Vector3.new(out.X * 250 * scale, 400 * gravityScale, out.Z * 250 * scale) * massScale)
				chassis:ApplyAngularImpulse(Vector3.new((math.random() - 0.5) * 220, 30, (math.random() - 0.5) * 220) * massScale)
				onImpact(chassis.Position, 6000, r.id)
			end
		end
	end
end

-- вызывать каждый кадр боя; robots — список PhysicsRobot из RobotPhysics:getAllRobots()
function Hazards.update(dt: number, robots: { any }, active: boolean, onImpact: (Vector3, number, string) -> ())
	local now = os.clock()
	for _, h in hammers do
		if h.state == "idle" then
			local anyone = false
			if active and now >= h.cooldownUntil then
				for _, r in robots do
					local chassis = r.chassis :: BasePart?
					if chassis and chassis.Parent and r.hp > 0 and inZone(h, chassis) then
						anyone = true
						break
					end
				end
			end
			h.dwell = if anyone then h.dwell + dt else 0
			if h.dwell >= DWELL then
				h.dwell = 0
				setState(h, "warn", now)
			end
		elseif h.state == "warn" then
			if now - h.stateAt >= WARN then
				setState(h, "slam", now)
				slam(h, robots, onImpact)
			end
		elseif h.state == "slam" then
			if now - h.stateAt >= SLAM_HOLD then
				h.cooldownUntil = now + COOLDOWN
				setState(h, "idle", now)
			end
		end
	end
end

function Hazards.reset()
	local now = os.clock()
	for _, h in hammers do
		h.dwell = 0
		h.cooldownUntil = now
		if h.state ~= "idle" then
			setState(h, "idle", now)
		end
	end
end

return Hazards
