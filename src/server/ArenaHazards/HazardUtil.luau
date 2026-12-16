--!strict
-- HazardUtil — общее для всех ловушек: интерфейс, поиск ботов в зоне, FX-события, аварийные лампы, easing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ArenaConfig = require(ReplicatedStorage.Shared.ArenaConfig)
local MatchContract = require(ReplicatedStorage.Shared.MatchContract)
local ArenaBuilder = require(script.Parent.Parent.ArenaBuilder)
local BotRegistry = require(script.Parent.Parent.BotRegistry)
local Remotes = require(script.Parent.Parent.Remotes)

-- Единый цикл каждой ловушки: Idle -> Telegraph -> Active -> Cooldown (внутри update).
export type Hazard = {
	start: (now: number) -> (),
	stop: () -> (),
	update: (dt: number, now: number) -> (),
}

local HazardUtil = {}

local emergencyLights: { BasePart } = {}
local flashToken = 0

function HazardUtil.setArena(arena: ArenaBuilder.ArenaRefs)
	emergencyLights = arena.EmergencyLights
end

-- Все боты, у которых хотя бы одна деталь пересекает коробку (без дублей).
function HazardUtil.botsInBox(cframe: CFrame, size: Vector3): { Model }
	local bots = BotRegistry.getBots()
	if #bots == 0 then
		return {}
	end

	local include: { Instance } = {}
	for _, bot in bots do
		table.insert(include, bot)
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = include

	local found: { Model } = {}
	local seen: { [Model]: boolean } = {}
	for _, part in Workspace:GetPartBoundsInBox(cframe, size, params) do
		local bot = BotRegistry.findBotFromPart(part)
		if bot and not seen[bot] then
			seen[bot] = true
			table.insert(found, bot)
		end
	end
	return found
end

function HazardUtil.fx(event: MatchContract.FxEvent)
	Remotes.BattleFx:FireAllClients(event)
end

-- Мигание аварийных LED на ферме. Новый вызов перебивает предыдущий.
function HazardUtil.flashEmergency(color: Color3, duration: number)
	flashToken += 1
	local token = flashToken
	local idle = ArenaConfig.Palette.EmergencyIdle

	task.spawn(function()
		local elapsed = 0
		local lit = false
		while elapsed < duration and token == flashToken do
			lit = not lit
			for _, led in emergencyLights do
				led.Color = if lit then color else idle
			end
			elapsed += task.wait(0.12)
		end
		if token == flashToken then
			for _, led in emergencyLights do
				led.Color = idle
			end
		end
	end)
end

function HazardUtil.lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function HazardUtil.easeInQuad(t: number): number
	return t * t
end

function HazardUtil.easeOutQuad(t: number): number
	return 1 - (1 - t) * (1 - t)
end

function HazardUtil.smoothstep(t: number): number
	return t * t * (3 - 2 * t)
end

-- Спиннер на физике: незаякоренная деталь крутится мотором вокруг своей оси X
-- относительно заякоренного хаба. Клиенты получают плавное вращение без потока CFrame по сети.
function HazardUtil.attachSpinner(hub: BasePart, spinner: BasePart, angularVelocity: number): HingeConstraint
	local a0 = Instance.new("Attachment")
	a0.Name = "SpinAxis"
	a0.Parent = hub
	local a1 = Instance.new("Attachment")
	a1.Name = "SpinAxis"
	a1.Parent = spinner

	local hinge = Instance.new("HingeConstraint")
	hinge.Attachment0 = a0
	hinge.Attachment1 = a1
	hinge.ActuatorType = Enum.ActuatorType.Motor
	hinge.MotorMaxTorque = math.huge
	hinge.MotorMaxAcceleration = math.huge
	hinge.AngularVelocity = angularVelocity
	hinge.Parent = spinner

	-- Физику спиннера считает сервер, а не ближайший игрок.
	pcall(function()
		spinner:SetNetworkOwner(nil)
	end)
	return hinge
end

return HazardUtil
