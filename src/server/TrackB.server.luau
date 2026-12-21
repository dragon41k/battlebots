--!strict
-- Трек Б, сервер: строим «Робо-Арену» (зал, трибуны, пит-зона, арена) и запускаем MatchManager.
-- Файлы Трека А не меняются: их песочница сама отключается, когда видит Server.MatchManager.

local MatchManager = require(script.Parent:WaitForChild("MatchManager"))
local TrackBArena = require(script.Parent:WaitForChild("TrackBArena"))

TrackBArena.build("kstu_official")
MatchManager.start()
print("[TrackB] Сервер Трека Б запущен: очередь, матчи, судьи")
