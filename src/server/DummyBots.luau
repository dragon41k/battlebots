--!strict
-- DummyBots — 2 простых тестовых бота (RedDummy / BlueDummy) по контракту MatchContract,
-- чтобы весь Трек Б можно было проверять по F5 без ботов Трека А.
-- Болванки ездят по арене и иногда специально заезжают в ловушки. Когда Health = 0 — глохнут.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ArenaConfig = require(ReplicatedStorage.Shared.ArenaConfig)
local MatchContract = require(ReplicatedStorage.Shared.MatchContract)
local BotRegistry = require(script.Parent.BotRegistry)
local PartFactory = require(script.Parent.PartFactory)

local ATTR = MatchContract.Attributes
local D = ArenaConfig.Dev
local P = ArenaConfig.Palette
local make = PartFactory.make

local DRIVE_INTERVAL = 0.1
local STUN_TIME = 0.8

type Driver = {
	bot: Model,
	root: BasePart,
	align: AlignOrientation,
	target: Vector3,
	retargetAt: number,
	stunnedUntil: number,
}

local rng = Random.new()
local drivers: { Driver } = {}
local loopStarted = false
local nextDriveAt = 0

-- Точки интереса: центры ловушек (чтобы тест их реально задевал).
local hazardTargets: { Vector3 } = {}
for _, position in ArenaConfig.Killsaw.Positions do
	table.insert(hazardTargets, position)
end
for _, position in ArenaConfig.Pulverizer.Positions do
	table.insert(hazardTargets, position)
end
for _, position in ArenaConfig.WallScrew.Positions do
	table.insert(hazardTargets, Vector3.new(position.X * 0.92, 0, position.Z))
end

local function pickTarget(): Vector3
	if rng:NextNumber() < D.DummyHazardTargetChance then
		return hazardTargets[rng:NextInteger(1, #hazardTargets)]
	end
	local limit = ArenaConfig.Arena.InnerSize / 2 - 6
	return Vector3.new(rng:NextNumber(-limit, limit), 0, rng:NextNumber(-limit, limit))
end

local function createDummy(name: string, team: MatchContract.Team, corner: Vector3, teamColor: Color3): Driver
	local model = Instance.new("Model")
	model.Name = name

	local spawnPosition = corner + Vector3.new(0, 1.2, 0)
	local facing = CFrame.lookAt(spawnPosition, Vector3.new(0, spawnPosition.Y, 0))

	local chassis = make({
		Name = "Chassis",
		Size = Vector3.new(6, 2, 7),
		CFrame = facing,
		Color = Color3.fromRGB(44, 48, 56),
		Material = Enum.Material.Metal,
		Anchored = false,
		Parent = model,
	})
	local armor = make({
		Name = "Armor",
		Size = Vector3.new(5.4, 0.3, 6),
		CFrame = facing * CFrame.new(0, 1.15, 0),
		Color = teamColor,
		Material = Enum.Material.Metal,
		Anchored = false,
		Parent = model,
	})
	local scoop = make({
		Name = "Scoop",
		Size = Vector3.new(6, 0.4, 2.4),
		CFrame = facing * CFrame.new(0, -0.4, -4.2) * CFrame.Angles(math.rad(-20), 0, 0),
		Color = P.Charcoal,
		Material = Enum.Material.Metal,
		Anchored = false,
		Parent = model,
	})
	PartFactory.weld(chassis, armor)
	PartFactory.weld(chassis, scoop)

	-- Держит болванку «колёсами вниз» и разворачивает по ходу движения (не бесконечно жёстко,
	-- чтобы ловушки всё равно могли её подбросить и закрутить).
	local attachment = Instance.new("Attachment")
	attachment.Parent = chassis
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.MaxTorque = 1e6
	align.Responsiveness = 8
	align.CFrame = facing.Rotation
	align.Parent = chassis

	model.PrimaryPart = chassis
	model:SetAttribute(ATTR.OwnerUserId, 0)
	model:SetAttribute(ATTR.Team, team)
	model:SetAttribute(ATTR.MaxHealth, D.DummyMaxHealth)
	model:SetAttribute(ATTR.Health, D.DummyMaxHealth)
	model:SetAttribute(ATTR.IsImmobilized, false)
	CollectionService:AddTag(model, MatchContract.BotTag)
	model.Parent = Workspace

	pcall(function()
		chassis:SetNetworkOwner(nil)
	end)

	return {
		bot = model,
		root = chassis,
		align = align,
		target = pickTarget(),
		retargetAt = 0,
		stunnedUntil = 0,
	}
end

local function drive(driver: Driver, now: number)
	local root = driver.root
	if root.Parent == nil then
		return
	end
	local health = BotRegistry.getHealth(driver.bot)
	if health <= 0 or now < driver.stunnedUntil then
		return
	end

	local position = root.Position
	local flat = (driver.target - position) * Vector3.new(1, 0, 1)
	if flat.Magnitude < 4 or now >= driver.retargetAt then
		driver.target = pickTarget()
		driver.retargetAt = now + rng:NextNumber(2.5, 5)
		flat = (driver.target - position) * Vector3.new(1, 0, 1)
	end
	if flat.Magnitude < 0.01 then
		return
	end

	local direction = flat.Unit
	driver.align.CFrame = CFrame.lookAt(Vector3.zero, direction)
	-- «Колёса» работают только на земле: в полёте после ловушки скорость не трогаем.
	local velocity = root.AssemblyLinearVelocity
	if math.abs(velocity.Y) < 3 then
		root.AssemblyLinearVelocity = Vector3.new(direction.X * D.DummySpeed, velocity.Y, direction.Z * D.DummySpeed)
	end
end

local function startLoop()
	if loopStarted then
		return
	end
	loopStarted = true

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now < nextDriveAt then
			return
		end
		nextDriveAt = now + DRIVE_INTERVAL
		for _, driver in drivers do
			drive(driver, now)
		end
	end)

	BotRegistry.HazardHit:Connect(function(bot: Model)
		for _, driver in drivers do
			if driver.bot == bot then
				driver.stunnedUntil = os.clock() + STUN_TIME
			end
		end
	end)
end

local DummyBots = {}

-- Спавнит пару болванок, только если в арене нет ни одного бота (например, от Трека А).
function DummyBots.spawnPairIfEmpty(): boolean
	if #BotRegistry.getBots() > 0 then
		return false
	end
	DummyBots.clear()
	local C = ArenaConfig.Corners
	table.insert(drivers, createDummy("RedDummy", "Red", C.Red, P.RedCorner))
	table.insert(drivers, createDummy("BlueDummy", "Blue", C.Blue, P.BlueCorner))
	startLoop()
	print("[DummyBots] spawned RedDummy + BlueDummy")
	return true
end

function DummyBots.clear()
	for _, driver in drivers do
		driver.bot:Destroy()
	end
	table.clear(drivers)
end

return DummyBots
