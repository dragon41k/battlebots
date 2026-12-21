--!strict
-- TrackB (клиент): точка входа клиентской части Трека Б — «жизнь» карты, перемещение (катапульты,
-- джамп-пады, плазма, лёд, зиплайны), VFX/звук высадки и взрывов, боевой HUD и меню.
-- Отдельный LocalScript, чтобы не трогать общий init.client.luau (Трек А).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TrackB"):WaitForChild("Net"))

local Folder = script.Parent:WaitForChild("TrackBClient")
local Shake = require(Folder:WaitForChild("Shake"))
local WorldFx = require(Folder:WaitForChild("WorldFx"))
local Movement = require(Folder:WaitForChild("Movement"))
local Sfx = require(Folder:WaitForChild("Sfx"))
local Hud = require(Folder:WaitForChild("Hud"))

Shake.start()
WorldFx.start()
Movement.start()
Hud.start()

Net.event("LaunchApproved").OnClientEvent:Connect(function()
	Sfx.play("Launch")
end)
Net.event("HeroLanding").OnClientEvent:Connect(function(pos: Vector3, color: Color3)
	WorldFx.heroLanding(pos, color)
	Sfx.playAt("Land", pos)
end)
Net.event("BarrelBlast").OnClientEvent:Connect(function(pos: Vector3)
	WorldFx.barrelBlast(pos)
	Sfx.playAt("Blast", pos)
end)

print("[TrackB] Клиент Трека Б запущен")
