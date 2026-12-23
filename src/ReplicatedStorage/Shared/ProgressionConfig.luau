--!strict
-- ReplicatedStorage/Shared/ProgressionConfig.luau
-- Catálogo de Monedas Radiactivas, 6 Clases de Piloto (estilo 99 Noches), 4 Mejoras de Taller por vehículo,
-- 6 Desafíos con tiempo de la Ruleta del Lobby, Packs de Robux y generadores visuales 2D/3D del símbolo radiactivo.

local ProgressionConfig = {}

ProgressionConfig.WELCOME_COINS = 25

export type PilotClassDef = {
	Id: string,
	Name: string,
	Tagline: string,
	Description: string,
	CoinCost: number,
	RobuxPrice: number,
	DevProductId: number, -- Reemplazar 0 por el ID real de Developer Product en Roblox Creator Hub
	AccentColor: Color3,
	BonusHP: number,
	SpeedMult: number,
	TurboRegenMult: number,
	MGHeatMult: number,
	DamageMult: number,
	StartRandomWeapon: boolean,
	StartSpecialAmmo: number,
	AutoRepairPerSec: number,
	CoinDropMult: number,
}

ProgressionConfig.CLASS_ORDER = {
	"Drifter",
	"Mechanic",
	"Gunner",
	"NitroRunner",
	"Scavenger",
	"AlienAgent",
}

ProgressionConfig.PILOT_CLASSES = {
	Drifter = {
		Id = "Drifter",
		Name = "Vagabundo Ruta 66",
		Tagline = "CLASE INICIAL",
		Description = "Piloto equilibrado de carretera. Sin penalizaciones y listo para cualquier arena.",
		CoinCost = 0,
		RobuxPrice = 0,
		DevProductId = 0,
		AccentColor = Color3.fromRGB(165, 178, 198),
		BonusHP = 0,
		SpeedMult = 1.0,
		TurboRegenMult = 1.0,
		MGHeatMult = 1.0,
		DamageMult = 1.0,
		StartRandomWeapon = false,
		StartSpecialAmmo = 0,
		AutoRepairPerSec = 0,
		CoinDropMult = 1.0,
	},
	Mechanic = {
		Id = "Mechanic",
		Name = "Mecánico de Ruta",
		Tagline = "SUPERVIVENCIA",
		Description = "+22 HP máximos y autorrepara +2.5 HP/s tras 5s sin recibir daño.",
		CoinCost = 35,
		RobuxPrice = 49,
		DevProductId = 0,
		AccentColor = Color3.fromRGB(82, 215, 118),
		BonusHP = 22,
		SpeedMult = 1.0,
		TurboRegenMult = 1.0,
		MGHeatMult = 1.0,
		DamageMult = 1.0,
		StartRandomWeapon = false,
		StartSpecialAmmo = 0,
		AutoRepairPerSec = 2.5,
		CoinDropMult = 1.0,
	},
	Gunner = {
		Id = "Gunner",
		Name = "Artillero Pesado",
		Tagline = "ARSENAL INICIAL",
		Description = "Aparece siempre con 1 arma estándar cargada y -25% de calor en ametralladora.",
		CoinCost = 50,
		RobuxPrice = 79,
		DevProductId = 0,
		AccentColor = Color3.fromRGB(245, 132, 42),
		BonusHP = 5,
		SpeedMult = 1.0,
		TurboRegenMult = 1.0,
		MGHeatMult = 0.75,
		DamageMult = 1.05,
		StartRandomWeapon = true,
		StartSpecialAmmo = 0,
		AutoRepairPerSec = 0,
		CoinDropMult = 1.0,
	},
	NitroRunner = {
		Id = "NitroRunner",
		Name = "Corredor Nitro",
		Tagline = "ALTA VELOCIDAD",
		Description = "+10% velocidad máxima y +45% velocidad de recarga de Turbo.",
		CoinCost = 55,
		RobuxPrice = 79,
		DevProductId = 0,
		AccentColor = Color3.fromRGB(58, 188, 255),
		BonusHP = 0,
		SpeedMult = 1.10,
		TurboRegenMult = 1.45,
		MGHeatMult = 1.0,
		DamageMult = 1.0,
		StartRandomWeapon = false,
		StartSpecialAmmo = 0,
		AutoRepairPerSec = 0,
		CoinDropMult = 1.0,
	},
	Scavenger = {
		Id = "Scavenger",
		Name = "Chatarrero Radiactivo",
		Tagline = "CAZADOR DE MONEDAS",
		Description = "Inicia con +2 cargas de Arma Especial y DOBLE probabilidad de hallar Monedas Rad al destruir.",
		CoinCost = 70,
		RobuxPrice = 99,
		DevProductId = 0,
		AccentColor = Color3.fromRGB(185, 245, 45),
		BonusHP = 10,
		SpeedMult = 1.03,
		TurboRegenMult = 1.10,
		MGHeatMult = 0.92,
		DamageMult = 1.0,
		StartRandomWeapon = false,
		StartSpecialAmmo = 2,
		AutoRepairPerSec = 0,
		CoinDropMult = 2.0,
	},
	AlienAgent = {
		Id = "AlienAgent",
		Name = "Agente Área 51",
		Tagline = "TECNOLOGÍA OVNI",
		Description = "+25 HP, inicia con +3 cargas de Arma Especial y +15% daño en combate.",
		CoinCost = 115,
		RobuxPrice = 149,
		DevProductId = 0,
		AccentColor = Color3.fromRGB(178, 95, 255),
		BonusHP = 25,
		SpeedMult = 1.05,
		TurboRegenMult = 1.20,
		MGHeatMult = 0.85,
		DamageMult = 1.15,
		StartRandomWeapon = false,
		StartSpecialAmmo = 3,
		AutoRepairPerSec = 1.0,
		CoinDropMult = 1.25,
	},
}

export type UpgradeTrackDef = {
	Id: string,
	Name: string,
	Description: string,
	MaxLevel: number,
	Costs: { number },
	BonusPerLevelText: string,
	Color: Color3,
}

ProgressionConfig.UPGRADE_ORDER = { "Armor", "Engine", "Turbo", "Cooling" }

ProgressionConfig.VEHICLE_UPGRADES = {
	Armor = {
		Id = "Armor",
		Name = "Blindaje de Chasis",
		Description = "Incrementa los puntos de vida máximos de este vehículo.",
		MaxLevel = 5,
		Costs = { 12, 22, 35, 50, 70 },
		BonusPerLevelText = "+8% HP por nivel",
		Color = Color3.fromRGB(82, 215, 110),
	},
	Engine = {
		Id = "Engine",
		Name = "Motor Sobremedida",
		Description = "Aumenta el empuje y velocidad punta del vehículo.",
		MaxLevel = 5,
		Costs = { 12, 22, 35, 50, 70 },
		BonusPerLevelText = "+4% Velocidad por nivel",
		Color = Color3.fromRGB(245, 145, 42),
	},
	Turbo = {
		Id = "Turbo",
		Name = "Inyector Nitro",
		Description = "Acelera la regeneración de la barra de Turbo.",
		MaxLevel = 5,
		Costs = { 10, 18, 28, 42, 60 },
		BonusPerLevelText = "+14% Recarga Turbo por nivel",
		Color = Color3.fromRGB(62, 188, 255),
	},
	Cooling = {
		Id = "Cooling",
		Name = "Radiador Criogénico",
		Description = "Reduce el recalentamiento de la ametralladora base.",
		MaxLevel = 5,
		Costs = { 10, 18, 28, 42, 60 },
		BonusPerLevelText = "-10% Calor MG por nivel",
		Color = Color3.fromRGB(168, 125, 255),
	},
}

export type RouletteChallengeDef = {
	Id: string,
	Title: string,
	Description: string,
	Metric: "Kills" | "Pickups" | "Damage" | "SpecialKills" | "FlawlessKill",
	Goal: number,
	TimeLimit: number,
	RewardCoins: number,
	Color: Color3,
}

ProgressionConfig.CHALLENGES = {
	{
		Id = "RapidHunter",
		Title = "Caza Relámpago",
		Description = "Destruye 2 rivales en menos de 90s",
		Metric = "Kills",
		Goal = 2,
		TimeLimit = 90,
		RewardCoins = 18,
		Color = Color3.fromRGB(245, 95, 55),
	},
	{
		Id = "CrateRunner",
		Title = "Saqueador de Ruta",
		Description = "Recoge 4 cajas o reparaciones en 75s",
		Metric = "Pickups",
		Goal = 4,
		TimeLimit = 75,
		RewardCoins = 12,
		Color = Color3.fromRGB(65, 195, 255),
	},
	{
		Id = "HeavyDamage",
		Title = "Demolición Pesada",
		Description = "Inflige 200 de daño en menos de 110s",
		Metric = "Damage",
		Goal = 200,
		TimeLimit = 110,
		RewardCoins = 16,
		Color = Color3.fromRGB(245, 175, 45),
	},
	{
		Id = "SpecialAce",
		Title = "As Especial",
		Description = "Destruye 1 rival usando tu Arma Especial en 95s",
		Metric = "SpecialKills",
		Goal = 1,
		TimeLimit = 95,
		RewardCoins = 22,
		Color = Color3.fromRGB(95, 235, 120),
	},
	{
		Id = "TripleWreck",
		Title = "Furia del Desierto",
		Description = "Consigue 3 eliminaciones en 135s",
		Metric = "Kills",
		Goal = 3,
		TimeLimit = 135,
		RewardCoins = 26,
		Color = Color3.fromRGB(215, 75, 245),
	},
	{
		Id = "IronSurvivor",
		Title = "Chasis Intacto",
		Description = "Logra 1 baja sin ser destruido en 75s",
		Metric = "FlawlessKill",
		Goal = 1,
		TimeLimit = 75,
		RewardCoins = 18,
		Color = Color3.fromRGB(185, 245, 55),
	},
}

export type RobuxCoinPackDef = {
	Id: string,
	Name: string,
	Coins: number,
	RobuxPrice: number,
	DevProductId: number, -- Reemplazar 0 por el ID real de Developer Product en Roblox Creator Hub
	BonusTag: string,
}

ProgressionConfig.ROBUX_COIN_PACKS = {
	{
		Id = "Pack_50",
		Name = "Caja de Uranio",
		Coins = 50,
		RobuxPrice = 39,
		DevProductId = 0,
		BonusTag = "INICIAL",
	},
	{
		Id = "Pack_160",
		Name = "Barril Radiactivo",
		Coins = 160,
		RobuxPrice = 99,
		DevProductId = 0,
		BonusTag = "+20% EXTRA",
	},
	{
		Id = "Pack_450",
		Name = "Reactor V8",
		Coins = 450,
		RobuxPrice = 249,
		DevProductId = 0,
		BonusTag = "MEJOR VALOR",
	},
}

function ProgressionConfig.GetChallengeById(challengeId: string?): RouletteChallengeDef?
	if not challengeId then
		return nil
	end
	for _, ch in ipairs(ProgressionConfig.CHALLENGES) do
		if ch.Id == challengeId then
			return ch
		end
	end
	return nil
end

-- =========================================================================
-- ICONO VECTORIAL 2D DE MONEDA RADIACTIVA (100% UI nativa, sin glifos faltantes)
-- =========================================================================
function ProgressionConfig.CreateRadCoinIcon(parent: Instance, size: UDim2, position: UDim2, anchorPoint: Vector2?): Frame
	local coin = Instance.new("Frame")
	coin.Name = "RadCoinIcon"
	coin.Size = size
	coin.Position = position
	if anchorPoint then
		coin.AnchorPoint = anchorPoint
	end
	coin.BackgroundColor3 = Color3.fromRGB(195, 245, 42)
	coin.BorderSizePixel = 0
	coin.Parent = parent

	local cCorner = Instance.new("UICorner")
	cCorner.CornerRadius = UDim.new(1, 0)
	cCorner.Parent = coin

	local rim = Instance.new("UIStroke")
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Color = Color3.fromRGB(245, 198, 38)
	rim.Thickness = 2
	rim.Parent = coin

	local innerDisc = Instance.new("Frame")
	innerDisc.Size = UDim2.fromScale(0.78, 0.78)
	innerDisc.AnchorPoint = Vector2.new(0.5, 0.5)
	innerDisc.Position = UDim2.fromScale(0.5, 0.5)
	innerDisc.BackgroundColor3 = Color3.fromRGB(235, 215, 35)
	innerDisc.BorderSizePixel = 0
	innerDisc.Parent = coin
	local ic = Instance.new("UICorner")
	ic.CornerRadius = UDim.new(1, 0)
	ic.Parent = innerDisc

	-- 3 aspas del trébol radiactivo a 0°, 120° y 240°
	for idx = 0, 2 do
		local angDeg = idx * 120 - 90
		local angRad = math.rad(angDeg)
		local r = 0.23
		local blade = Instance.new("Frame")
		blade.Name = "Blade" .. idx
		blade.Size = UDim2.fromScale(0.28, 0.24)
		blade.AnchorPoint = Vector2.new(0.5, 0.5)
		blade.Position = UDim2.fromScale(0.5 + math.cos(angRad) * r, 0.5 + math.sin(angRad) * r)
		blade.Rotation = angDeg + 90
		blade.BackgroundColor3 = Color3.fromRGB(18, 22, 18)
		blade.BorderSizePixel = 0
		blade.Parent = innerDisc
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0.28, 0)
		bc.Parent = blade
	end

	-- Anillo separador y punto central del símbolo radiactivo
	local ringGap = Instance.new("Frame")
	ringGap.Size = UDim2.fromScale(0.32, 0.32)
	ringGap.AnchorPoint = Vector2.new(0.5, 0.5)
	ringGap.Position = UDim2.fromScale(0.5, 0.5)
	ringGap.BackgroundColor3 = Color3.fromRGB(235, 215, 35)
	ringGap.BorderSizePixel = 0
	ringGap.ZIndex = coin.ZIndex + 1
	ringGap.Parent = innerDisc
	local rgc = Instance.new("UICorner")
	rgc.CornerRadius = UDim.new(1, 0)
	rgc.Parent = ringGap

	local centerDot = Instance.new("Frame")
	centerDot.Size = UDim2.fromScale(0.52, 0.52)
	centerDot.AnchorPoint = Vector2.new(0.5, 0.5)
	centerDot.Position = UDim2.fromScale(0.5, 0.5)
	centerDot.BackgroundColor3 = Color3.fromRGB(18, 22, 18)
	centerDot.BorderSizePixel = 0
	centerDot.ZIndex = coin.ZIndex + 2
	centerDot.Parent = ringGap
	local cdc = Instance.new("UICorner")
	cdc.CornerRadius = UDim.new(1, 0)
	cdc.Parent = centerDot

	return coin
end

-- =========================================================================
-- MODELO 3D DE MONEDA RADIACTIVA (para drops raros en Arena y decoración de Lobby)
-- =========================================================================
function ProgressionConfig.Build3DRadCoinModel(centerPos: Vector3, scale: number?): Model
	local sc = scale or 1.0
	local model = Instance.new("Model")
	model.Name = "RadCoin3D"

	local function addPart(name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape
		p.Size = size * sc
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Parent = model
		return p
	end

	local base = CFrame.new(centerPos)
	local root = addPart("Pivot", Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), base, Color3.fromRGB(255, 215, 40), Enum.Material.SmoothPlastic)
	root.Transparency = 1
	model.PrimaryPart = root

	-- Disco metálico dorado-radiactivo vertical (el eje X del cilindro es el grosor de la moneda)
	local coinOuter = addPart("CoinRim", Enum.PartType.Cylinder, Vector3.new(0.55, 3.6, 3.6), base * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(245, 196, 35), Enum.Material.Metal)
	addPart("CoinFaceGlow", Enum.PartType.Cylinder, Vector3.new(0.62, 3.0, 3.0), base * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(185, 248, 45), Enum.Material.Neon)
	addPart("CoinInner", Enum.PartType.Cylinder, Vector3.new(0.68, 2.55, 2.55), base * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(242, 208, 36), Enum.Material.SmoothPlastic)

	-- Núcleo negro central + 3 aspas negras del símbolo radiactivo visibles por ambas caras
	addPart("TrefoilCore", Enum.PartType.Cylinder, Vector3.new(0.78, 0.56, 0.56), base * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(18, 22, 18), Enum.Material.SmoothPlastic)
	for b = 0, 2 do
		local ang = math.rad(b * 120 + 90)
		local ox = math.cos(ang) * 0.72 * sc
		local oy = math.sin(ang) * 0.72 * sc
		local bladeCF = base * CFrame.new(ox, oy, 0) * CFrame.Angles(0, 0, ang - math.rad(90))
		addPart("TrefoilBlade_" .. b, Enum.PartType.Block, Vector3.new(0.66, 0.62, 0.76), bladeCF, Color3.fromRGB(18, 22, 18), Enum.Material.SmoothPlastic)
	end

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(180, 255, 55)
	light.Range = 14 * sc
	light.Brightness = 1.6
	light.Shadows = false
	light.Parent = coinOuter

	return model
end

return ProgressionConfig
