--!strict
-- Net (Трек Б): RemoteEvents карты и интерфейса. Отдельная папка "TrackBRemotes",
-- чтобы не пересекаться с общим модулем Remotes (Трек А).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

export type EventName =
	"RequestLaunch" -- клиент → сервер: прыжок в катапульту (id катапульты)
	| "LaunchApproved" -- сервер → клиент: старт полёта (from, to, flightTime)
	| "HeroLanding" -- сервер → все: удар о землю после высадки (позиция, цвет)
	| "RequestHub" -- клиент → сервер: «🏠 В ХАБ»
	| "HubReturnState" -- сервер → клиент: отсчёт возврата / отмена
	| "BarrelBlast" -- сервер → все: взрыв энерго-бочки (позиция)
	| "Notify" -- сервер → клиент: короткое уведомление (текст, вид)
	| "KillFeed" -- сервер → все: строка ленты убийств (убийца, жертва, цвет)
	| "UIRequest" -- клиент → сервер: действие из меню (действие, аргумент) — проверяет сервер

local ALL: { EventName } = {
	"RequestLaunch",
	"LaunchApproved",
	"HeroLanding",
	"RequestHub",
	"HubReturnState",
	"BarrelBlast",
	"Notify",
	"KillFeed",
	"UIRequest",
}

local FOLDER = "TrackBRemotes"

local Net = {}

function Net.init(): Folder
	assert(RunService:IsServer(), "Net.init только на сервере")
	local folder = ReplicatedStorage:FindFirstChild(FOLDER)
	if not folder then
		local f = Instance.new("Folder")
		f.Name = FOLDER
		f.Parent = ReplicatedStorage
		folder = f
	end
	for _, name in ALL do
		if not (folder :: Folder):FindFirstChild(name) then
			local e = Instance.new("RemoteEvent")
			e.Name = name
			e.Parent = folder
		end
	end
	return folder :: Folder
end

function Net.event(name: EventName): RemoteEvent
	if RunService:IsServer() then
		local e = Net.init():FindFirstChild(name)
		assert(e and e:IsA("RemoteEvent"), `TrackB remote {name} missing`)
		return e
	end
	local folder = ReplicatedStorage:WaitForChild(FOLDER)
	local e = folder:WaitForChild(name)
	assert(e:IsA("RemoteEvent"), `TrackB remote {name} is not RemoteEvent`)
	return e
end

-- Простой ограничитель частоты запросов от клиента (сек между вызовами)
local lastCall: { [Player]: { [string]: number } } = {}
function Net.allow(player: Player, key: string, interval: number): boolean
	local now = os.clock()
	local map = lastCall[player]
	if not map then
		map = {}
		lastCall[player] = map
	end
	local prev = map[key]
	if prev and now - prev < interval then
		return false
	end
	map[key] = now
	return true
end

function Net.forget(player: Player)
	lastCall[player] = nil
end

return Net
