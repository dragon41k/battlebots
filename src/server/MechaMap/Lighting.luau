--!strict
-- Lighting (Трек Б): киношный свет арены + цикл из 2 фаз (Кибер-Закат → Неоновая Ночь), 12 минут.
-- Lighting.Technology не трогаем (скрыт/недоступен скриптам) — используется движок по умолчанию.

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MapConfig = require(Shared:WaitForChild("TrackB"):WaitForChild("MapConfig"))

local LightingSetup = {}

local atmosphere: Atmosphere
local colorFx: ColorCorrectionEffect
local sunRays: SunRaysEffect

local function getOrMake<T>(className: string, name: string, parent: Instance): T
	local existing = parent:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return (existing :: any) :: T
	end
	if existing then
		existing:Destroy()
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = parent
	return (inst :: any) :: T
end

function LightingSetup.apply()
	-- убираем чужие пост-эффекты от старых сборок карты, чтобы не было пересвета
	for _, c in Lighting:GetChildren() do
		if c:IsA("PostEffect") or c:IsA("Atmosphere") or c:IsA("Sky") then
			c:Destroy()
		end
	end
	local phase = MapConfig.LightPhases[1]
	Lighting.Brightness = phase.brightness
	Lighting.Ambient = phase.ambient
	Lighting.OutdoorAmbient = phase.outdoorAmbient
	Lighting.EnvironmentDiffuseScale = 0.9
	Lighting.EnvironmentSpecularScale = 0.65
	Lighting.ShadowSoftness = 0.35
	Lighting.GlobalShadows = true
	Lighting.GeographicLatitude = 28
	Lighting.ClockTime = phase.clockFrom
	Lighting.ExposureCompensation = 0

	local sky = getOrMake("Sky", "MechaSky", Lighting) :: Sky
	sky.StarCount = 5000
	sky.SunAngularSize = 14
	sky.MoonAngularSize = 9
	sky.CelestialBodiesShown = true

	atmosphere = getOrMake("Atmosphere", "MechaAtmosphere", Lighting) :: Atmosphere
	atmosphere.Density = 0.24
	atmosphere.Offset = 0.2
	atmosphere.Color = phase.atmosphereColor
	atmosphere.Decay = phase.atmosphereDecay
	atmosphere.Glare = 0.25
	atmosphere.Haze = 0.8

	local bloom = getOrMake("BloomEffect", "MechaBloom", Lighting) :: BloomEffect
	bloom.Intensity = 0.48
	bloom.Size = 24
	bloom.Threshold = 1.45

	colorFx = getOrMake("ColorCorrectionEffect", "MechaColor", Lighting) :: ColorCorrectionEffect
	colorFx.Saturation = 0.22
	colorFx.Contrast = 0.12
	colorFx.Brightness = 0.02
	colorFx.TintColor = phase.tint

	sunRays = getOrMake("SunRaysEffect", "MechaSunRays", Lighting) :: SunRaysEffect
	sunRays.Intensity = phase.sunRays
	sunRays.Spread = 0.55

	local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.45
	clouds.Density = 0.6
	clouds.Color = Color3.fromRGB(235, 225, 255)
	clouds.Parent = Workspace.Terrain
end

-- Плавный переход в фазу (свойства света твинятся, ClockTime ведём вручную)
local function blendTo(phase: MapConfig.LightPhase, seconds: number)
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	TweenService:Create(Lighting, info, {
		Brightness = phase.brightness,
		Ambient = phase.ambient,
		OutdoorAmbient = phase.outdoorAmbient,
	}):Play()
	TweenService:Create(atmosphere, info, { Color = phase.atmosphereColor, Decay = phase.atmosphereDecay }):Play()
	TweenService:Create(colorFx, info, { TintColor = phase.tint }):Play()
	TweenService:Create(sunRays, info, { Intensity = phase.sunRays }):Play()
end

local function runClock(from: number, to: number, seconds: number)
	local t0 = os.clock()
	while true do
		local a = math.clamp((os.clock() - t0) / seconds, 0, 1)
		-- сглаживание по синусу, чтобы солнце не «дёргалось» на стыках
		local s = if seconds > 60 then a else (1 - math.cos(a * math.pi)) / 2
		Lighting.ClockTime = from + (to - from) * s
		if a >= 1 then
			break
		end
		task.wait(0.2)
	end
end

function LightingSetup.startCycle()
	task.spawn(function()
		local phases = MapConfig.LightPhases
		local i = 1
		while true do
			local phase = phases[i]
			runClock(phase.clockFrom, phase.clockTo, phase.duration)
			local nextPhase = phases[i % #phases + 1]
			Workspace:SetAttribute("LightPhase", if i == 1 then "Night" else "Sunset")
			blendTo(nextPhase, MapConfig.LightTransitionSeconds)
			runClock(phase.clockTo, nextPhase.clockFrom, MapConfig.LightTransitionSeconds)
			i = i % #phases + 1
		end
	end)
	Workspace:SetAttribute("LightPhase", "Sunset")
end

return LightingSetup
