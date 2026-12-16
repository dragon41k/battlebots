--!strict
-- ArenaConfig — Трек Б: все размеры, цвета, свет и параметры ловушек в одном месте.
-- Система координат: studs, ось Y вверх, центр арены (0, 0, 0), верх боевого пола Y = 0.
-- Меняем цифры здесь — логику в ArenaBuilder / ArenaHazards не трогаем.

local ArenaConfig = {
	-- Каждый цвет имеет одну роль (см. дизайн-документ, раздел 2).
	Palette = {
		Gunmetal = Color3.fromRGB(34, 38, 44), -- боевой пол
		Seam = Color3.fromRGB(24, 27, 32), -- швы стальных листов
		Charcoal = Color3.fromRGB(22, 25, 30), -- несущая сталь, фермы, колонны
		Kickplate = Color3.fromRGB(24, 27, 32), -- нижний отбойник стен
		PavilionFloor = Color3.fromRGB(14, 16, 20), -- пол ТВ-павильона
		Lexan = Color3.fromRGB(185, 210, 225), -- бронестекло
		Hazard = Color3.fromRGB(238, 178, 28), -- сигнальный янтарь (единственный акцент)
		HazardBright = Color3.fromRGB(255, 214, 92), -- пик пульса телеграфа
		HazardDark = Color3.fromRGB(18, 18, 20), -- чёрные полосы ловушек
		RedCorner = Color3.fromRGB(204, 42, 42),
		BlueCorner = Color3.fromRGB(38, 118, 224),
		Telemetry = Color3.fromRGB(240, 244, 248), -- холодный белый
		CornerPlate = Color3.fromRGB(30, 34, 40),
		SawSteel = Color3.fromRGB(168, 174, 182),
		ScrewSteel = Color3.fromRGB(64, 70, 78),
		SlotDark = Color3.fromRGB(10, 11, 13),
		StandStrip = Color3.fromRGB(58, 66, 80), -- приглушённые полосы на трибунах
		EmergencyIdle = Color3.fromRGB(120, 124, 130), -- аварийные LED в обычном режиме
		LampIdle = Color3.fromRGB(60, 50, 24), -- лампа молота без сигнала
		SpotWarm = Color3.fromRGB(255, 246, 232),
		SpotRed = Color3.fromRGB(255, 84, 72),
		SpotBlue = Color3.fromRGB(80, 146, 255),
	},

	Lighting = {
		ClockTime = 0,
		GeographicLatitude = 0,
		Brightness = 0.6,
		-- Подняты после теста в Studio: с (24, 28, 36) стены и углы арены тонули в темноте.
		Ambient = Color3.fromRGB(46, 52, 64),
		OutdoorAmbient = Color3.fromRGB(34, 38, 48),
		ExposureCompensation = 0.35,
		EnvironmentDiffuseScale = 0.35,
		EnvironmentSpecularScale = 0.65,
		ColorCorrection = {
			Contrast = 0.08,
			Saturation = -0.05,
			TintColor = Color3.fromRGB(250, 252, 255),
		},
		Bloom = { Intensity = 0.25, Threshold = 1.6, Size = 16 },
		Atmosphere = {
			Density = 0.1, -- 0.22 давала «молоко» уже на 60 studs
			Color = Color3.fromRGB(14, 18, 24),
			Decay = Color3.fromRGB(10, 12, 16),
		},
		CenterSpot = { Angle = 90, Range = 60, Brightness = 4.5 },
		-- 4 заливочных прожектора на диагоналях: дотягивают свет до углов арены.
		WashSpot = { Angle = 90, Range = 55, Brightness = 3.2 },
		AccentSpot = { Angle = 50, Range = 50, Brightness = 3 },
		-- Тонкий LED-контур по верху отбойника + мягкая подсветка пола у стен.
		WallLed = {
			Height = 3.5,
			Thickness = 0.12,
			LightColor = Color3.fromRGB(220, 232, 255),
			LightAngle = 70,
			LightRange = 12,
			LightBrightness = 1.2,
		},
	},

	Arena = {
		InnerSize = 80, -- внутренний размер 80 x 80
		FloorThickness = 2,
		KickplateHeight = 3.5,
		KickplateThickness = 2,
		HazardStripeY = 2.8,
		GlassTop = 17,
		GlassThickness = 0.6,
		GlassTransparency = 0.82,
		PillarSize = Vector3.new(2.5, 19, 2.5),
		IntermediatePostSize = 1.6,
		IntermediatePostsPerSide = 2,
		TopBeamSize = 2,
		CeilingY = 22, -- невидимый потолок
		SeamInset = 20, -- полуразмер декоративного квадрата швов
		SeamWidth = 0.2,
		SeamThickness = 0.05,
	},

	Pavilion = {
		FloorSize = 260,
		FloorY = -1.5,
		FenceOffset = 10,
		FenceHeight = 3,
		FenceThickness = 0.6,
		StandDistance = 112,
		StandHeight = 12,
		StandSize = Vector3.new(200, 2, 50),
		StandTilt = 28, -- градусы
	},

	Truss = {
		Y = 26,
		RingHalfSize = 30,
		Beam = 1.6,
		CenterSpotOffset = 15,
		WashSpotOffset = 22,
		FixtureSize = Vector3.new(1.6, 1.2, 1.6),
		EmergencySize = Vector3.new(1.2, 0.8, 1.2),
	},

	Corners = {
		SquareSize = 14,
		FrameWidth = 0.25,
		Red = Vector3.new(-28, 0, -28),
		Blue = Vector3.new(28, 0, 28),
	},

	Killsaw = {
		Positions = { Vector3.new(-12, 0, 0), Vector3.new(12, 0, 0) },
		SlotLength = 6, -- слот вытянут вдоль оси Z
		SlotWidth = 1.2,
		FrameMargin = 0.4,
		DiscDiameter = 5,
		DiscThickness = 0.5,
		RiseHeight = 2.2,
		IntervalMin = 14,
		IntervalMax = 18,
		FirstDelayMin = 4,
		FirstDelayMax = 9,
		TelegraphTime = 1.5,
		ActiveTime = 3.5,
		RiseTime = 0.25,
		RetractTime = 0.35,
		SpinSpeed = 40, -- рад/с
		Damage = 12,
		HitCooldown = 0.4,
		-- Без лимита: до floor(3.5 / 0.4) + 1 = 9 ударов за цикл = 108 HP, т.е. KO одной пилой.
		-- С лимитом 2: максимум 24 HP за цикл.
		MaxHitsPerCycle = 2,
		LaunchVelocity = Vector3.new(0, 28, 0),
		LaunchSideways = 6,
	},

	Pulverizer = {
		Positions = { Vector3.new(-32, 0, 32), Vector3.new(32, 0, -32) },
		TriggerZone = Vector3.new(12, 6, 12),
		HitZone = Vector3.new(7, 4, 7),
		PivotHeight = 7,
		ArmLength = 11,
		ArmThickness = 1.4,
		HeadSize = Vector3.new(4.5, 3, 4.5),
		PostSize = 2,
		ZoneOutline = 0.2,
		RaisedAngle = 70, -- градусы над положением удара
		PullbackAngle = 10,
		TelegraphTime = 0.55,
		SlamTime = 0.15,
		HoldTime = 0.35,
		RiseTime = 1.0,
		Cooldown = 6,
		StartGrace = 2,
		Damage = 22,
		PinVelocity = Vector3.new(0, -30, 0),
		TriggerCheckInterval = 0.1,
	},

	WallScrew = {
		-- Центры шнеков у Западной и Восточной стен; ось вдоль Z.
		Positions = { Vector3.new(-38.3, 1.5, 0), Vector3.new(38.3, 1.5, 0) },
		Length = 14,
		Radius = 1.4,
		RingCount = 4,
		FlightCount = 6,
		SpinSpeed = 9, -- рад/с
		ReverseInterval = 20,
		DamageInterval = 0.5,
		Damage = 4,
		ZoneDepth = 4.5, -- от стены внутрь арены
		ZoneHeight = 4,
		PushSpeed = 22,
		PushUp = 6,
	},

	Dev = {
		-- Только в Studio и только пока нет MatchManager (ветка 2):
		HideDefaultBaseplate = true, -- убрать Baseplate/SpawnLocation шаблона на время игры
		HazardsAlwaysOnInStudio = true, -- ловушки работают без матча
		SpawnDummyBotsWhenEmpty = true, -- 2 тестовых бота, если нет ботов Трека А
		DummyMaxHealth = 100,
		DummySpeed = 14,
		DummyHazardTargetChance = 0.4, -- как часто болванка едет прямо в ловушку
		LogHazardHits = true,
	},
}

return ArenaConfig
