--!strict
-- BotRegistry — как сервер Трека Б находит ботов и наносит им урон (см. MatchContract).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ArenaConfig = require(ReplicatedStorage.Shared.ArenaConfig)
local MatchContract = require(ReplicatedStorage.Shared.MatchContract)

local ATTR = MatchContract.Attributes

local hazardHitEvent = Instance.new("BindableEvent")

local BotRegistry = {}

-- Трек А может подписаться, чтобы применить импульс на клиенте-владельце или проиграть свою реакцию:
-- BotRegistry.HazardHit:Connect(function(bot: Model, damage: number, velocityChange: Vector3, source: string) end)
BotRegistry.HazardHit = hazardHitEvent.Event

function BotRegistry.getBots(): { Model }
	local bots: { Model } = {}
	for _, instance in CollectionService:GetTagged(MatchContract.BotTag) do
		if instance:IsA("Model") and instance:IsDescendantOf(Workspace) then
			table.insert(bots, instance)
		end
	end
	return bots
end

function BotRegistry.findBotFromPart(part: Instance): Model?
	local current: Instance? = part
	while current ~= nil do
		if current:IsA("Model") and CollectionService:HasTag(current, MatchContract.BotTag) then
			return current
		end
		current = current.Parent
	end
	return nil
end

-- Возвращает (Health, MaxHealth). Если атрибутов нет — считаем бота полностью целым.
function BotRegistry.getHealth(bot: Model): (number, number)
	local rawMax = bot:GetAttribute(ATTR.MaxHealth)
	local rawHealth = bot:GetAttribute(ATTR.Health)
	local maxHealth = if typeof(rawMax) == "number" and rawMax > 0 then rawMax else 100
	local health = if typeof(rawHealth) == "number" then rawHealth else maxHealth
	return health, maxHealth
end

function BotRegistry.applyHazardHit(bot: Model, damage: number, velocityChange: Vector3, source: string)
	local health, maxHealth = BotRegistry.getHealth(bot)
	local newHealth = math.clamp(health - damage, 0, maxHealth)
	bot:SetAttribute(ATTR.Health, newHealth)

	-- Импульс = масса * изменение скорости, чтобы лёгкие и тяжёлые боты летели одинаково.
	local root = bot.PrimaryPart
	if root and not root.Anchored then
		root:ApplyImpulse(velocityChange * root.AssemblyMass)
	end

	hazardHitEvent:Fire(bot, damage, velocityChange, source)

	if ArenaConfig.Dev.LogHazardHits then
		print(`[Hazards] {source} -> {bot.Name}: -{damage} HP ({newHealth}/{maxHealth})`)
	end
end

return BotRegistry
