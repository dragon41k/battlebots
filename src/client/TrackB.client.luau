--!strict
-- Трек Б, клиент: ТВ-графика матча, лобби и гараж, камеры, эффекты арены, большие экраны.
-- Управление роботом — InputController Трека А: мы только включаем «режим пилота», когда игрок
-- стоит в будке, и выключаем после боя. Клиентская песочница Трека А отключается сама,
-- потому что рядом лежит модуль CameraController.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Client = script.Parent
local TBC = Client:WaitForChild("TrackBClient")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes")) :: any
local Net = require(Shared:WaitForChild("TrackB"):WaitForChild("Net"))

local CameraController = require(Client:WaitForChild("CameraController"))
local Shake = require(TBC:WaitForChild("Shake"))
local Fx = require(TBC:WaitForChild("Fx"))
local Hud = require(TBC:WaitForChild("Hud"))
local Lobby = require(TBC:WaitForChild("Lobby"))
local PilotHud = require(TBC:WaitForChild("PilotHud"))
local Jumbo = require(TBC:WaitForChild("Jumbo"))

local player = Players.LocalPlayer

for _, name in { "SFX", "UI" } do
	if not SoundService:FindFirstChild(name) then
		local g = Instance.new("SoundGroup")
		g.Name = name
		g.Volume = if name == "SFX" then 0.8 else 0.6
		g.Parent = SoundService
	end
end

-- управление роботом (Трек А), если модуль есть в этой сборке
local input: any = nil
local inputModule = Client:FindFirstChild("InputController")
if inputModule then
	local ok, result = pcall(require, inputModule)
	if ok then
		input = result
		input.start()
		input.setPilotMode(false)
	else
		warn("[TrackB] InputController не загрузился:", result)
	end
end

Shake.start()
Fx.start()
Hud.start()
Lobby.start(CameraController)
PilotHud.start(CameraController, input)
Jumbo.start()
CameraController.start()

local pilotMode = false

local function mySlot(s: any): string?
	if not s.pilots then
		return nil
	end
	for slot, p in s.pilots do
		if p.userId == player.UserId then
			return slot
		end
	end
	return nil
end

Remotes.getEvent("MatchState").OnClientEvent:Connect(function(s: any)
	if typeof(s) ~= "table" then
		return
	end
	local slot = if s.stage ~= "idle" then mySlot(s) else nil
	local wantPilot = slot ~= nil and (s.stage == "intro" or s.stage == "countdown" or s.stage == "fighting")
	if input and wantPilot ~= pilotMode then
		pilotMode = wantPilot
		input.setPilotMode(wantPilot)
		if wantPilot then
			input.resetToggles()
		end
	end
	CameraController.setState(s)
	CameraController.setPilotSlot(slot)
	Hud.setState(s, slot)
	Fx.setState(s)
	Lobby.setState(s, slot)
	PilotHud.setState(s, slot)
	Jumbo.setState(s)
end)

Remotes.getEvent("ImpactFX").OnClientEvent:Connect(Fx.impact)
Net.event("Notify").OnClientEvent:Connect(function(text: any, kind: any)
	if typeof(text) == "string" then
		Hud.toast(text, if typeof(kind) == "string" then kind else nil)
	end
end)

print("[TrackB] Клиент Трека Б запущен")
