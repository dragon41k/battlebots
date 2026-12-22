--!strict
-- Sfx (Трек Б): звуки интерфейса и арены через группы SoundService (SFX / UI).
-- Используются встроенные звуки клиента Roblox (rbxasset://), без внешних ассетов.

local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")

export type SoundName = "Click" | "Open" | "Close" | "Beep" | "Go" | "Hit" | "HeavyHit" | "Ko" | "Win" | "Warn" | "Slam"
type SoundDef = { id: string, group: string, volume: number, speed: number }

local SOUNDS: { [string]: SoundDef } = {
	Click = { id = "rbxasset://sounds/volume_slider.ogg", group = "UI", volume = 0.5, speed = 1.5 },
	Open = { id = "rbxasset://sounds/volume_slider.ogg", group = "UI", volume = 0.6, speed = 0.9 },
	Close = { id = "rbxasset://sounds/volume_slider.ogg", group = "UI", volume = 0.45, speed = 0.7 },
	Beep = { id = "rbxasset://sounds/volume_slider.ogg", group = "UI", volume = 0.9, speed = 0.6 },
	Go = { id = "rbxasset://sounds/action_get_up.mp3", group = "UI", volume = 0.9, speed = 1.25 },
	Warn = { id = "rbxasset://sounds/action_get_up.mp3", group = "UI", volume = 0.5, speed = 0.8 },
	Win = { id = "rbxasset://sounds/action_get_up.mp3", group = "UI", volume = 0.8, speed = 1.5 },
	Hit = { id = "rbxasset://sounds/action_jump_land.mp3", group = "SFX", volume = 0.9, speed = 1.4 },
	HeavyHit = { id = "rbxasset://sounds/impact_explosion_03.mp3", group = "SFX", volume = 0.45, speed = 1.6 },
	Slam = { id = "rbxasset://sounds/impact_explosion_03.mp3", group = "SFX", volume = 0.6, speed = 1.1 },
	Ko = { id = "rbxasset://sounds/impact_explosion_03.mp3", group = "SFX", volume = 0.7, speed = 0.75 },
}

local Sfx = {}

local function group(name: string): SoundGroup?
	local g = SoundService:FindFirstChild(name)
	return if g and g:IsA("SoundGroup") then g else nil
end

local function make(name: SoundName, parent: Instance): Sound
	local d = SOUNDS[name]
	local s = Instance.new("Sound")
	s.SoundId = d.id
	s.Volume = d.volume
	s.PlaybackSpeed = d.speed * (0.95 + math.random() * 0.1)
	s.SoundGroup = group(d.group)
	s.Parent = parent
	return s
end

-- 2D-звук (интерфейс)
function Sfx.play(name: SoundName)
	local s = make(name, SoundService)
	s:Play()
	Debris:AddItem(s, 4)
end

-- 3D-звук в точке мира
function Sfx.playAt(name: SoundName, pos: Vector3)
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = Workspace.Terrain
	local s = make(name, a)
	s.RollOffMaxDistance = 260
	s.RollOffMinDistance = 16
	s:Play()
	Debris:AddItem(a, 5)
end

-- громкость группы на этом клиенте (0..1 от базовой)
local base: { [string]: number } = {}
function Sfx.setGroupLevel(groupName: string, level: number)
	local g = group(groupName)
	if not g then
		return
	end
	if base[groupName] == nil then
		base[groupName] = g.Volume
	end
	g.Volume = base[groupName] * math.clamp(level, 0, 1)
end

return Sfx
