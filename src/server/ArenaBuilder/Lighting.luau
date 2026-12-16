--!strict
-- Lighting — свет и атмосфера закрытого ТВ-павильона (дизайн-документ, раздел 3).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaConfig = require(ReplicatedStorage.Shared.ArenaConfig)

local function colorCorrection(): ColorCorrectionEffect
	local existing = Lighting:FindFirstChild("BB_ColorCorrection")
	if existing and existing:IsA("ColorCorrectionEffect") then
		return existing
	end
	local created = Instance.new("ColorCorrectionEffect")
	created.Name = "BB_ColorCorrection"
	created.Parent = Lighting
	return created
end

local function bloom(): BloomEffect
	local existing = Lighting:FindFirstChild("BB_Bloom")
	if existing and existing:IsA("BloomEffect") then
		return existing
	end
	local created = Instance.new("BloomEffect")
	created.Name = "BB_Bloom"
	created.Parent = Lighting
	return created
end

local function atmosphere(): Atmosphere
	local existing = Lighting:FindFirstChildOfClass("Atmosphere")
	if existing and existing:IsA("Atmosphere") then
		return existing
	end
	local created = Instance.new("Atmosphere")
	created.Parent = Lighting
	return created
end

local function sky(): Sky
	local existing = Lighting:FindFirstChildOfClass("Sky")
	if existing and existing:IsA("Sky") then
		return existing
	end
	local created = Instance.new("Sky")
	created.Parent = Lighting
	return created
end

local ArenaLighting = {}

function ArenaLighting.configure()
	local L = ArenaConfig.Lighting
	Lighting.ClockTime = L.ClockTime
	Lighting.GeographicLatitude = L.GeographicLatitude
	Lighting.Brightness = L.Brightness
	Lighting.Ambient = L.Ambient
	Lighting.OutdoorAmbient = L.OutdoorAmbient
	Lighting.ExposureCompensation = L.ExposureCompensation
	Lighting.EnvironmentDiffuseScale = L.EnvironmentDiffuseScale
	Lighting.EnvironmentSpecularScale = L.EnvironmentSpecularScale
	Lighting.GlobalShadows = true

	-- Гасим «дневные» эффекты шаблона (SunRays, DepthOfField, Blur...). Наши — с префиксом BB_.
	for _, child in Lighting:GetChildren() do
		if child:IsA("PostEffect") and string.sub(child.Name, 1, 3) ~= "BB_" then
			child.Enabled = false
		end
	end

	local cc = colorCorrection()
	cc.Enabled = true
	cc.Contrast = L.ColorCorrection.Contrast
	cc.Saturation = L.ColorCorrection.Saturation
	cc.TintColor = L.ColorCorrection.TintColor
	cc.Brightness = 0

	local bl = bloom()
	bl.Enabled = true
	bl.Intensity = L.Bloom.Intensity
	bl.Threshold = L.Bloom.Threshold
	bl.Size = L.Bloom.Size

	local atm = atmosphere()
	atm.Density = L.Atmosphere.Density
	atm.Offset = 0
	atm.Color = L.Atmosphere.Color
	atm.Decay = L.Atmosphere.Decay
	atm.Glare = 0
	atm.Haze = 0

	-- Закрытый павильон: никаких солнца, луны и звёзд.
	local s = sky()
	s.CelestialBodiesShown = false
	s.StarCount = 0
end

return ArenaLighting
