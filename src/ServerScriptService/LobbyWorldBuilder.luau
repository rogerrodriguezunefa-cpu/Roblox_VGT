--!strict
-- ServerScriptService/LobbyWorldBuilder.luau
-- Construye el Lobby 3D caminable "Parada Ruta 66" (separado de las arenas de combate) con:
--   1. SpawnLocation peatonal en la plaza central
--   2. Estación de Clases de Piloto (separada)
--   3. Taller Mecánico de Mejoras de Vehículo + Plataforma Giratoria 3D para cambiar de auto
--   4. Ruleta Física 3D de Desafíos Cronometrados
--   5. Surtidor Radiactivo (Packs de Monedas Rad con Robux)
--   6. 3 Bahías Físicas de Partida (2 a 6 jugadores estilo 99 Noches) con carteles 3D en vivo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ProgressionConfig = require(Shared:WaitForChild("ProgressionConfig"))

local LobbyWorldBuilder = {}

LobbyWorldBuilder.ORIGIN = Vector3.new(0, 360, -3200)
LobbyWorldBuilder.SPAWN_CFRAME = CFrame.new(LobbyWorldBuilder.ORIGIN + Vector3.new(0, 3.5, 58))

export type BayVisualRefs = {
	Index: number,
	Center: Vector3,
	HalfSize: Vector3,
	BorderParts: { Part },
	TitleLabel: TextLabel,
	SubLabel: TextLabel,
	TimerLabel: TextLabel,
}

local bays: { BayVisualRefs } = {}
local wheelModel: Model? = nil
local wheelAngle = 0
local wheelSpinVelocity = 0
local coinDecorations: { { Model: Model, BasePos: Vector3 } } = {}
local builtFolder: Folder? = nil

local function makePart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	Transparency: number?,
	CanCollide: boolean?,
	Parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.Name
	p.Shape = props.Shape or Enum.PartType.Block
	p.Size = props.Size
	p.CFrame = props.CFrame
	p.Color = props.Color
	p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Transparency = props.Transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	p.Parent = props.Parent
	return p
end

local function addSignSurface(part: BasePart, text: string, bgColor: Color3, textColor: Color3, face: Enum.NormalId?)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face or Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(520, 130)
	sg.LightInfluence = 0.2
	sg.Parent = part

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = bgColor
	bg.BorderSizePixel = 0
	bg.Parent = sg

	local st = Instance.new("UIStroke")
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Color = textColor
	st.Thickness = 5
	st.Parent = bg

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -24, 1, -16)
	lbl.Position = UDim2.new(0, 12, 0, 8)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextColor3 = textColor
	lbl.TextScaled = true
	lbl.Text = text
	lbl.Parent = bg
end

local function addStationPrompt(hostPart: BasePart, promptName: string, actionText: string, objectText: string, keyCode: Enum.KeyCode?, dist: number?): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = promptName
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.KeyboardKeyCode = keyCode or Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = dist or 16
	prompt.RequiresLineOfSight = false
	prompt.Parent = hostPart
	return prompt
end

local function addFloatingStationTag(hostPart: BasePart, title: string, subtitle: string, accentColor: Color3)
	local bb = Instance.new("BillboardGui")
	bb.Name = "StationBillboard"
	bb.Size = UDim2.new(0, 220, 0, 54)
	bb.StudsOffset = Vector3.new(0, 6.5, 0)
	bb.MaxDistance = 175
	bb.AlwaysOnTop = false
	bb.Adornee = hostPart
	bb.Parent = hostPart

	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
	card.BackgroundTransparency = 0.12
	card.Parent = bb

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = card

	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = accentColor
	s.Thickness = 2
	s.Parent = card

	local t1 = Instance.new("TextLabel")
	t1.Size = UDim2.new(1, -12, 0, 28)
	t1.Position = UDim2.new(0, 6, 0, 3)
	t1.BackgroundTransparency = 1
	t1.Font = Enum.Font.GothamBlack
	t1.TextColor3 = accentColor
	t1.TextScaled = true
	t1.Text = title
	t1.Parent = card

	local t2 = Instance.new("TextLabel")
	t2.Size = UDim2.new(1, -12, 0, 18)
	t2.Position = UDim2.new(0, 6, 0, 31)
	t2.BackgroundTransparency = 1
	t2.Font = Enum.Font.GothamBold
	t2.TextColor3 = Color3.fromRGB(230, 235, 245)
	t2.TextScaled = true
	t2.Text = subtitle
	t2.Parent = card
end

function LobbyWorldBuilder.Build(): Folder
	if builtFolder and builtFolder.Parent then
		return builtFolder
	end

	local existing = Workspace:FindFirstChild("Route66Lobby")
	if existing then
		existing:Destroy()
	end
	table.clear(bays)
	table.clear(coinDecorations)

	local O = LobbyWorldBuilder.ORIGIN
	local root = Instance.new("Folder")
	root.Name = "Route66Lobby"
	root.Parent = Workspace
	builtFolder = root

	-- 1. Suelo desértico Ruta 66, explanada de asfalto y barandales seguros
	makePart({
		Name = "DesertGround",
		Size = Vector3.new(320, 4, 280),
		CFrame = CFrame.new(O + Vector3.new(0, -2, 0)),
		Color = Color3.fromRGB(186, 144, 96),
		Material = Enum.Material.Sandstone,
		Parent = root,
	})
	makePart({
		Name = "MainAsphaltPlaza",
		Size = Vector3.new(190, 0.5, 175),
		CFrame = CFrame.new(O + Vector3.new(0, 0.2, -4)),
		Color = Color3.fromRGB(58, 60, 68),
		Material = Enum.Material.Asphalt,
		Parent = root,
	})
	-- Franjas viales amarillas estilo Ruta 66
	for z = -50, 62, 16 do
		makePart({
			Name = "RoadDash",
			Size = Vector3.new(1.2, 0.1, 8.5),
			CFrame = CFrame.new(O + Vector3.new(0, 0.48, z)),
			Color = Color3.fromRGB(242, 196, 52),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Parent = root,
		})
	end

	-- Muros invisibles + formaciones rocosas bajas y vallas de madera para que nadie caiga al vacío
	local wallSpecs = {
		{ Pos = Vector3.new(0, 14, -125), Size = Vector3.new(300, 32, 8) },
		{ Pos = Vector3.new(0, 14, 120), Size = Vector3.new(300, 32, 8) },
		{ Pos = Vector3.new(-145, 14, 0), Size = Vector3.new(8, 32, 260) },
		{ Pos = Vector3.new(145, 14, 0), Size = Vector3.new(8, 32, 260) },
	}
	for i, ws in ipairs(wallSpecs) do
		makePart({
			Name = "SafetyBound_" .. i,
			Size = ws.Size,
			CFrame = CFrame.new(O + ws.Pos),
			Color = Color3.fromRGB(0, 0, 0),
			Transparency = 1,
			CanCollide = true,
			Parent = root,
		})
	end
	for i = 1, 20 do
		local ang = (i / 20) * math.pi * 2
		local rx = math.cos(ang) * 138
		local rz = math.sin(ang) * 116
		local h = 18 + (i % 4) * 6
		makePart({
			Name = "MesaRim_" .. i,
			Size = Vector3.new(46, h, 24),
			CFrame = CFrame.lookAt(O + Vector3.new(rx, h * 0.5 - 1, rz), O + Vector3.new(0, h * 0.5 - 1, 0)),
			Color = if i % 2 == 0 then Color3.fromRGB(164, 108, 72) else Color3.fromRGB(178, 124, 82),
			Material = Enum.Material.Sandstone,
			Parent = root,
		})
	end

	-- SpawnLocation oficial en la entrada sur mirando hacia las bahías y estaciones
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "Route66Spawn"
	spawnLoc.Size = Vector3.new(18, 1, 18)
	spawnLoc.CFrame = CFrame.new(O + Vector3.new(0, 0.5, 58))
	spawnLoc.Anchored = true
	spawnLoc.Neutral = true
	spawnLoc.Enabled = true
	spawnLoc.Duration = 0
	spawnLoc.Color = Color3.fromRGB(78, 82, 92)
	spawnLoc.Material = Enum.Material.Concrete
	spawnLoc.TopSurface = Enum.SurfaceType.Smooth
	spawnLoc.Parent = root

	-- Letrero monumental de bienvenida RUTA 66
	makePart({ Name = "BillboardPoleL", Size = Vector3.new(1.8, 24, 1.8), CFrame = CFrame.new(O + Vector3.new(-14, 12, -98)), Color = Color3.fromRGB(95, 72, 52), Material = Enum.Material.Wood, Parent = root })
	makePart({ Name = "BillboardPoleR", Size = Vector3.new(1.8, 24, 1.8), CFrame = CFrame.new(O + Vector3.new(14, 12, -98)), Color = Color3.fromRGB(95, 72, 52), Material = Enum.Material.Wood, Parent = root })
	local mainSign = makePart({ Name = "Route66MainSign", Size = Vector3.new(38, 9.5, 1.8), CFrame = CFrame.new(O + Vector3.new(0, 23, -98)), Color = Color3.fromRGB(28, 24, 20), Material = Enum.Material.Metal, Parent = root })
	addSignSurface(mainSign, "PARADA RUTA 66  •  VIGILANTE 8", Color3.fromRGB(32, 24, 18), Color3.fromRGB(255, 205, 65), Enum.NormalId.Back)

	-- Farolas cálidas en la plaza para excelente iluminación a cualquier hora
	for i, lPos in ipairs({
		Vector3.new(-32, 0, 36),
		Vector3.new(32, 0, 36),
		Vector3.new(-32, 0, -14),
		Vector3.new(32, 0, -14),
		Vector3.new(-62, 0, -48),
		Vector3.new(62, 0, -48),
	}) do
		makePart({ Name = "PlazaLampPole_" .. i, Size = Vector3.new(1.1, 18, 1.1), CFrame = CFrame.new(O + lPos + Vector3.new(0, 9, 0)), Color = Color3.fromRGB(65, 68, 74), Material = Enum.Material.Metal, Parent = root })
		local head = makePart({ Name = "PlazaLampHead_" .. i, Size = Vector3.new(2.6, 1.0, 2.6), CFrame = CFrame.new(O + lPos + Vector3.new(0, 18.2, 0)), Color = Color3.fromRGB(255, 235, 185), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = root })
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(255, 232, 185)
		pl.Range = 56
		pl.Brightness = 1.6
		pl.Shadows = false
		pl.Parent = head
	end

	-- =====================================================================
	-- ESTACIÓN 1 (IZQUIERDA SUR): PUESTO DE CLASES DE PILOTO (SEPARADO)
	-- =====================================================================
	local classCenter = O + Vector3.new(-66, 0, 26)
	local classFace = CFrame.lookAt(classCenter, O + Vector3.new(0, 0, 26))
	makePart({ Name = "ClassBoothFloor", Size = Vector3.new(30, 0.8, 22), CFrame = classFace * CFrame.new(0, 0.4, 0), Color = Color3.fromRGB(215, 206, 186), Material = Enum.Material.Marble, Parent = root })
	makePart({ Name = "ClassBoothBody", Size = Vector3.new(26, 12, 12), CFrame = classFace * CFrame.new(0, 6.4, -4), Color = Color3.fromRGB(54, 138, 152), Material = Enum.Material.Metal, Parent = root })
	makePart({ Name = "ClassBoothStripe", Size = Vector3.new(26.4, 2.2, 12.4), CFrame = classFace * CFrame.new(0, 5.2, -4), Color = Color3.fromRGB(245, 236, 210), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = root })
	makePart({ Name = "ClassBoothAwning", Size = Vector3.new(28, 1.2, 10), CFrame = classFace * CFrame.new(0, 11.8, 2.5) * CFrame.Angles(math.rad(10), 0, 0), Color = Color3.fromRGB(218, 92, 42), Material = Enum.Material.SmoothPlastic, Parent = root })
	local classSign = makePart({ Name = "ClassSignBoard", Size = Vector3.new(24, 4.4, 1.2), CFrame = classFace * CFrame.new(0, 15.2, -2), Color = Color3.fromRGB(24, 28, 36), Material = Enum.Material.Metal, Parent = root })
	addSignSurface(classSign, "CLASES DE PILOTO", Color3.fromRGB(22, 34, 44), Color3.fromRGB(95, 235, 255), Enum.NormalId.Back)

	local classCounter = makePart({ Name = "ClassCounter", Size = Vector3.new(16, 3.8, 3.2), CFrame = classFace * CFrame.new(0, 2.3, 3.5), Color = Color3.fromRGB(232, 220, 195), Material = Enum.Material.WoodPlanks, Parent = root })
	addStationPrompt(classCounter, "Prompt_Classes", "Tienda de Clases", "Clases de Piloto (Ventajas de Inicio)", Enum.KeyCode.E, 17)
	addFloatingStationTag(classCounter, "CLASES DE PILOTO", "[E] Ventajas al iniciar partida", Color3.fromRGB(85, 225, 255))

	-- =====================================================================
	-- ESTACIÓN 2 (IZQUIERDA NORTE): TALLER MECÁNICO + PLATAFORMA GIRATORIA 3D
	-- =====================================================================
	local garageCenter = O + Vector3.new(-66, 0, -22)
	local garageFace = CFrame.lookAt(garageCenter, O + Vector3.new(0, 0, -22))
	makePart({ Name = "GarageSlab", Size = Vector3.new(38, 0.8, 36), CFrame = garageFace * CFrame.new(0, 0.4, 2), Color = Color3.fromRGB(128, 130, 136), Material = Enum.Material.Concrete, Parent = root })
	makePart({ Name = "GarageBackWall", Size = Vector3.new(38, 16, 3), CFrame = garageFace * CFrame.new(0, 8.4, -14), Color = Color3.fromRGB(154, 72, 54), Material = Enum.Material.Brick, Parent = root })
	makePart({ Name = "GarageSideL", Size = Vector3.new(3, 16, 24), CFrame = garageFace * CFrame.new(-17.5, 8.4, -3.5), Color = Color3.fromRGB(154, 72, 54), Material = Enum.Material.Brick, Parent = root })
	makePart({ Name = "GarageSideR", Size = Vector3.new(3, 16, 24), CFrame = garageFace * CFrame.new(17.5, 8.4, -3.5), Color = Color3.fromRGB(154, 72, 54), Material = Enum.Material.Brick, Parent = root })
	makePart({ Name = "GarageRoof", Size = Vector3.new(40, 1.8, 28), CFrame = garageFace * CFrame.new(0, 17, -2.5), Color = Color3.fromRGB(82, 88, 96), Material = Enum.Material.CorrugatedMetal, Parent = root })
	local garageSign = makePart({ Name = "GarageSignBoard", Size = Vector3.new(34, 4.8, 1.2), CFrame = garageFace * CFrame.new(0, 20.4, 10), Color = Color3.fromRGB(28, 24, 22), Material = Enum.Material.Metal, Parent = root })
	addSignSurface(garageSign, "TALLER  •  AUTOS Y MEJORAS", Color3.fromRGB(34, 24, 18), Color3.fromRGB(255, 168, 52), Enum.NormalId.Back)

	-- Plataforma giratoria para mostrar el auto 3D seleccionado del jugador
	local turntablePos = (garageFace * CFrame.new(-7, 0.95, 6)).Position
	local turntable = makePart({
		Name = "VehicleTurntable",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.8, 18, 18),
		CFrame = CFrame.new(turntablePos) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(48, 54, 64),
		Material = Enum.Material.DiamondPlate,
		Parent = root,
	})
	makePart({
		Name = "TurntableRim",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.5, 19.2, 19.2),
		CFrame = CFrame.new(turntablePos - Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(240, 152, 42),
		Material = Enum.Material.SmoothPlastic,
		Parent = root,
	})
	local selectorPedestal = makePart({
		Name = "VehicleSelectPedestal",
		Size = Vector3.new(3.2, 3.8, 2.2),
		CFrame = garageFace * CFrame.new(-7, 2.3, 16.5),
		Color = Color3.fromRGB(40, 46, 58),
		Material = Enum.Material.Metal,
		Parent = root,
	})
	addStationPrompt(selectorPedestal, "Prompt_VehicleSelect", "Cambiar Vehículo", "Podio de Autos 3D", Enum.KeyCode.E, 18)
	addFloatingStationTag(selectorPedestal, "PODIO DE VEHÍCULOS", "[E] Elegir tu auto 3D", Color3.fromRGB(255, 205, 65))

	-- Estación separada de Mejoras Mecánicas (Banco de herramientas rojo a la derecha del taller)
	local upgradeBench = makePart({
		Name = "UpgradeWorkbench",
		Size = Vector3.new(11, 4.2, 4.2),
		CFrame = garageFace * CFrame.new(10.5, 2.6, 3.5),
		Color = Color3.fromRGB(192, 44, 38),
		Material = Enum.Material.Metal,
		Parent = root,
	})
	makePart({
		Name = "ToolPegboard",
		Size = Vector3.new(10.5, 5.5, 0.6),
		CFrame = garageFace * CFrame.new(10.5, 7.2, 1.8),
		Color = Color3.fromRGB(52, 56, 64),
		Material = Enum.Material.DiamondPlate,
		Parent = root,
	})
	addStationPrompt(upgradeBench, "Prompt_Upgrades", "Mejorar Vehículo", "Taller de Mejoras (Motor / Blindaje / Turbo)", Enum.KeyCode.E, 17)
	addFloatingStationTag(upgradeBench, "MEJORAS DE VEHÍCULO", "[E] Subir niveles con Monedas Rad", Color3.fromRGB(95, 235, 115))

	-- =====================================================================
	-- ESTACIÓN 3 (DERECHA NORTE): RULETA RADIACTIVA DE DESAFÍOS
	-- =====================================================================
	local rouletteCenter = O + Vector3.new(66, 0, -20)
	local rouletteFace = CFrame.lookAt(rouletteCenter, O + Vector3.new(0, 0, -20))
	makePart({ Name = "RouletteStage", Size = Vector3.new(28, 1.0, 24), CFrame = rouletteFace * CFrame.new(0, 0.5, 0), Color = Color3.fromRGB(62, 48, 38), Material = Enum.Material.WoodPlanks, Parent = root })
	makePart({ Name = "RouletteFrameL", Size = Vector3.new(1.8, 18, 1.8), CFrame = rouletteFace * CFrame.new(-8.5, 9.5, -3), Color = Color3.fromRGB(218, 165, 48), Material = Enum.Material.Metal, Parent = root })
	makePart({ Name = "RouletteFrameR", Size = Vector3.new(1.8, 18, 1.8), CFrame = rouletteFace * CFrame.new(8.5, 9.5, -3), Color = Color3.fromRGB(218, 165, 48), Material = Enum.Material.Metal, Parent = root })
	local rSign = makePart({ Name = "RouletteSign", Size = Vector3.new(24, 4.2, 1.2), CFrame = rouletteFace * CFrame.new(0, 19.5, -3), Color = Color3.fromRGB(28, 22, 34), Material = Enum.Material.Metal, Parent = root })
	addSignSurface(rSign, "RULETA DE DESAFÍOS", Color3.fromRGB(28, 20, 38), Color3.fromRGB(195, 255, 55), Enum.NormalId.Back)

	-- Rueda 3D física de 6 sectores de colores
	local wModel = Instance.new("Model")
	wModel.Name = "RouletteWheel3D"
	local wheelCenterPos = (rouletteFace * CFrame.new(0, 10.2, -2.2)).Position
	local wheelBaseCF = CFrame.lookAt(wheelCenterPos, (rouletteFace * CFrame.new(0, 10.2, 8)).Position)
	local wheelPivot = makePart({
		Name = "WheelPivot",
		Size = Vector3.new(1, 1, 1),
		CFrame = wheelBaseCF,
		Color = Color3.fromRGB(245, 205, 55),
		Transparency = 1,
		CanCollide = false,
		Parent = wModel,
	})
	wModel.PrimaryPart = wheelPivot

	makePart({
		Name = "WheelBacking",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.0, 13.4, 13.4),
		CFrame = wheelBaseCF * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(36, 32, 44),
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = wModel,
	})
	makePart({
		Name = "WheelHub",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.6, 2.8, 2.8),
		CFrame = wheelBaseCF * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(195, 248, 48),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = wModel,
	})
	for idx, ch in ipairs(ProgressionConfig.CHALLENGES) do
		local ang = math.rad((idx - 1) * 60)
		local spokeCF = wheelBaseCF * CFrame.Angles(0, 0, ang) * CFrame.new(0, 3.4, 0.15)
		makePart({
			Name = "WheelSlice_" .. idx,
			Size = Vector3.new(2.8, 5.2, 1.15),
			CFrame = spokeCF,
			Color = ch.Color,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Parent = wModel,
		})
	end
	wModel.Parent = root
	wheelModel = wModel

	-- Puntero fijo superior
	makePart({
		Name = "RoulettePointer",
		Size = Vector3.new(1.4, 2.4, 1.6),
		CFrame = wheelBaseCF * CFrame.new(0, 7.1, 0.8),
		Color = Color3.fromRGB(245, 55, 55),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = root,
	})

	local roulettePodium = makePart({
		Name = "RouletteTriggerPodium",
		Size = Vector3.new(5.0, 3.8, 3.2),
		CFrame = rouletteFace * CFrame.new(0, 2.4, 5.8),
		Color = Color3.fromRGB(145, 52, 185),
		Material = Enum.Material.Metal,
		Parent = root,
	})
	addStationPrompt(roulettePodium, "Prompt_Roulette", "Girar Ruleta", "Desafíos por Monedas Radiactivas", Enum.KeyCode.E, 17)
	addFloatingStationTag(roulettePodium, "RULETA DE DESAFÍOS", "[E] Activa un reto para ganar Monedas Rad", Color3.fromRGB(195, 255, 55))

	-- Monedas radiactivas 3D decorativas flotando junto a la ruleta y al surtidor
	for _, cPos in ipairs({
		(rouletteFace * CFrame.new(-10.5, 5.0, 3)).Position,
		(rouletteFace * CFrame.new(10.5, 5.0, 3)).Position,
	}) do
		local cModel = ProgressionConfig.Build3DRadCoinModel(cPos, 1.05)
		cModel.Parent = root
		table.insert(coinDecorations, { Model = cModel, BasePos = cPos })
	end

	-- =====================================================================
	-- ESTACIÓN 4 (DERECHA SUR): SURTIDOR RADIACTIVO (TIENDA DE ROBUX)
	-- =====================================================================
	local shopCenter = O + Vector3.new(66, 0, 26)
	local shopFace = CFrame.lookAt(shopCenter, O + Vector3.new(0, 0, 26))
	makePart({ Name = "PumpIsland", Size = Vector3.new(26, 1.0, 18), CFrame = shopFace * CFrame.new(0, 0.5, 0), Color = Color3.fromRGB(185, 182, 174), Material = Enum.Material.Concrete, Parent = root })
	makePart({ Name = "PumpCanopyCol1", Size = Vector3.new(1.8, 15, 1.8), CFrame = shopFace * CFrame.new(-9, 8, 0), Color = Color3.fromRGB(228, 224, 212), Material = Enum.Material.Metal, Parent = root })
	makePart({ Name = "PumpCanopyCol2", Size = Vector3.new(1.8, 15, 1.8), CFrame = shopFace * CFrame.new(9, 8, 0), Color = Color3.fromRGB(228, 224, 212), Material = Enum.Material.Metal, Parent = root })
	makePart({ Name = "PumpCanopyRoof", Size = Vector3.new(28, 2.0, 18), CFrame = shopFace * CFrame.new(0, 16, 0), Color = Color3.fromRGB(235, 185, 38), Material = Enum.Material.SmoothPlastic, Parent = root })
	local shopSign = makePart({ Name = "ShopSign", Size = Vector3.new(24, 3.8, 1.2), CFrame = shopFace * CFrame.new(0, 19.0, 7.5), Color = Color3.fromRGB(24, 30, 22), Material = Enum.Material.Metal, Parent = root })
	addSignSurface(shopSign, "SUMINISTRO RADIACTIVO", Color3.fromRGB(22, 32, 20), Color3.fromRGB(195, 255, 55), Enum.NormalId.Back)

	local radPump = makePart({ Name = "RadFuelPump", Size = Vector3.new(5.2, 7.6, 3.4), CFrame = shopFace * CFrame.new(0, 4.3, 1.5), Color = Color3.fromRGB(48, 145, 58), Material = Enum.Material.Metal, Parent = root })
	local bigCoinPos = (shopFace * CFrame.new(0, 11.2, 1.5)).Position
	local bigCoin = ProgressionConfig.Build3DRadCoinModel(bigCoinPos, 1.25)
	bigCoin.Parent = root
	table.insert(coinDecorations, { Model = bigCoin, BasePos = bigCoinPos })

	addStationPrompt(radPump, "Prompt_RobuxShop", "Obtener Monedas Rad", "Surtidor Radiactivo (Packs R$)", Enum.KeyCode.E, 17)
	addFloatingStationTag(radPump, "MONEDAS RADIACTIVAS", "[E] Packs de Monedas con Robux", Color3.fromRGB(245, 208, 52))

	-- =====================================================================
	-- ESTACIÓN 5 (NORTE CENTRAL): 3 BAHÍAS FÍSICAS DE PARTIDA (2-6 JUGADORES)
	-- =====================================================================
	local bayOffsetsX = { -46, 0, 46 }
	local bayW = 28
	local bayD = 22
	for idx, bx in ipairs(bayOffsetsX) do
		local bCenter = O + Vector3.new(bx, 0, -64)
		makePart({
			Name = "BayPad_" .. idx,
			Size = Vector3.new(bayW, 0.35, bayD),
			CFrame = CFrame.new(bCenter + Vector3.new(0, 0.35, 0)),
			Color = Color3.fromRGB(36, 42, 54),
			Material = Enum.Material.Concrete,
			Parent = root,
		})

		-- Bordes luminosos de estado de la bahía
		local borderColor = Color3.fromRGB(65, 215, 105)
		local borders: { Part } = {}
		table.insert(borders, makePart({ Name = "BayBorderN_" .. idx, Size = Vector3.new(bayW, 0.65, 1.1), CFrame = CFrame.new(bCenter + Vector3.new(0, 0.55, -bayD * 0.5)), Color = borderColor, Material = Enum.Material.Neon, CanCollide = false, Parent = root }))
		table.insert(borders, makePart({ Name = "BayBorderS_" .. idx, Size = Vector3.new(bayW, 0.65, 1.1), CFrame = CFrame.new(bCenter + Vector3.new(0, 0.55, bayD * 0.5)), Color = borderColor, Material = Enum.Material.Neon, CanCollide = false, Parent = root }))
		table.insert(borders, makePart({ Name = "BayBorderW_" .. idx, Size = Vector3.new(1.1, 0.65, bayD), CFrame = CFrame.new(bCenter + Vector3.new(-bayW * 0.5, 0.55, 0)), Color = borderColor, Material = Enum.Material.Neon, CanCollide = false, Parent = root }))
		table.insert(borders, makePart({ Name = "BayBorderE_" .. idx, Size = Vector3.new(1.1, 0.65, bayD), CFrame = CFrame.new(bCenter + Vector3.new(bayW * 0.5, 0.55, 0)), Color = borderColor, Material = Enum.Material.Neon, CanCollide = false, Parent = root }))

		-- Pórtico metálico superior de la bahía
		makePart({ Name = "BayPillarL_" .. idx, Size = Vector3.new(2.2, 16, 2.2), CFrame = CFrame.new(bCenter + Vector3.new(-bayW * 0.5 + 1.2, 8, -bayD * 0.5 + 1.2)), Color = Color3.fromRGB(72, 78, 92), Material = Enum.Material.Metal, Parent = root })
		makePart({ Name = "BayPillarR_" .. idx, Size = Vector3.new(2.2, 16, 2.2), CFrame = CFrame.new(bCenter + Vector3.new(bayW * 0.5 - 1.2, 8, -bayD * 0.5 + 1.2)), Color = Color3.fromRGB(72, 78, 92), Material = Enum.Material.Metal, Parent = root })
		local gantry = makePart({ Name = "BayGantry_" .. idx, Size = Vector3.new(bayW + 2, 3.6, 2.6), CFrame = CFrame.new(bCenter + Vector3.new(0, 16.5, -bayD * 0.5 + 1.2)), Color = Color3.fromRGB(26, 30, 42), Material = Enum.Material.Metal, Parent = root })

		-- Cartel flotante 3D de estado en tiempo real (estilo 99 Noches)
		local bb = Instance.new("BillboardGui")
		bb.Name = "BayStatusGui_" .. idx
		bb.Size = UDim2.new(0, 310, 0, 96)
		bb.StudsOffset = Vector3.new(0, 6.2, 0)
		bb.MaxDistance = 240
		bb.AlwaysOnTop = false
		bb.Adornee = gantry
		bb.Parent = gantry

		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = Color3.fromRGB(14, 18, 26)
		frame.BackgroundTransparency = 0.08
		frame.Parent = bb
		local fc = Instance.new("UICorner")
		fc.CornerRadius = UDim.new(0, 10)
		fc.Parent = frame
		local fs = Instance.new("UIStroke")
		fs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		fs.Color = Color3.fromRGB(240, 145, 42)
		fs.Thickness = 2.2
		fs.Parent = frame

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Size = UDim2.new(1, -16, 0, 30)
		titleLbl.Position = UDim2.new(0, 8, 0, 5)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.GothamBlack
		titleLbl.TextColor3 = Color3.fromRGB(255, 210, 72)
		titleLbl.TextScaled = true
		titleLbl.Text = string.format("BAHÍA %d — LIBRE (2 A 6)", idx)
		titleLbl.Parent = frame

		local subLbl = Instance.new("TextLabel")
		subLbl.Size = UDim2.new(1, -16, 0, 24)
		subLbl.Position = UDim2.new(0, 8, 0, 36)
		subLbl.BackgroundTransparency = 1
		subLbl.Font = Enum.Font.GothamBold
		subLbl.TextColor3 = Color3.fromRGB(195, 208, 230)
		subLbl.TextScaled = true
		subLbl.Text = "Entra caminando al recuadro para crear sala"
		subLbl.Parent = frame

		local timerLbl = Instance.new("TextLabel")
		timerLbl.Size = UDim2.new(1, -16, 0, 26)
		timerLbl.Position = UDim2.new(0, 8, 0, 64)
		timerLbl.BackgroundTransparency = 1
		timerLbl.Font = Enum.Font.GothamBlack
		timerLbl.TextColor3 = Color3.fromRGB(85, 235, 125)
		timerLbl.TextScaled = true
		timerLbl.Text = "DISPONIBLE"
		timerLbl.Parent = frame

		table.insert(bays, {
			Index = idx,
			Center = bCenter,
			HalfSize = Vector3.new(bayW * 0.5, 14, bayD * 0.5),
			BorderParts = borders,
			TitleLabel = titleLbl,
			SubLabel = subLbl,
			TimerLabel = timerLbl,
		})
	end

	return root
end

function LobbyWorldBuilder.SpinPhysicalWheel()
	wheelSpinVelocity = 16.5
end

function LobbyWorldBuilder.GetBayIndexAtPosition(worldPos: Vector3): number?
	for _, bay in ipairs(bays) do
		local dx = math.abs(worldPos.X - bay.Center.X)
		local dy = worldPos.Y - bay.Center.Y
		local dz = math.abs(worldPos.Z - bay.Center.Z)
		if dx <= bay.HalfSize.X and dz <= bay.HalfSize.Z and dy >= -3 and dy <= 22 then
			return bay.Index
		end
	end
	return nil
end

function LobbyWorldBuilder.UpdateBayVisual(
	bayIndex: number,
	occupiedCount: number,
	maxPlayers: number,
	hostName: string?,
	summaryLine: string?,
	statusLine: string?,
	borderColor: Color3?
)
	local bay = bays[bayIndex]
	if not bay then
		return
	end
	local col = borderColor or Color3.fromRGB(65, 215, 105)
	for _, bp in ipairs(bay.BorderParts) do
		if bp.Parent then
			bp.Color = col
		end
	end
	if occupiedCount <= 0 or not hostName then
		bay.TitleLabel.Text = string.format("BAHÍA %d — LIBRE (2 A 6)", bayIndex)
		bay.SubLabel.Text = "Entra caminando al recuadro para crear sala"
		bay.TimerLabel.Text = "DISPONIBLE"
		bay.TimerLabel.TextColor3 = Color3.fromRGB(85, 235, 125)
	else
		bay.TitleLabel.Text = string.format("BAHÍA %d — %s (%d/%d)", bayIndex, hostName, occupiedCount, maxPlayers)
		bay.SubLabel.Text = summaryLine or "Todos contra todos • Ghost Town"
		bay.TimerLabel.Text = statusLine or "CONFIGURANDO..."
		bay.TimerLabel.TextColor3 = col
	end
end

-- Animación continua de la Ruleta 3D y de las Monedas Radiactivas del Lobby
RunService.Heartbeat:Connect(function(dt: number)
	local t = os.clock()
	if wheelSpinVelocity > 0.05 then
		wheelAngle += wheelSpinVelocity * dt
		wheelSpinVelocity = math.max(0, wheelSpinVelocity - dt * 5.2)
	else
		wheelAngle += dt * 0.35
	end
	if wheelModel and wheelModel.PrimaryPart then
		local basePos = wheelModel.PrimaryPart.Position
		local lookVec = wheelModel.PrimaryPart.CFrame.LookVector
		local baseCF = CFrame.lookAt(basePos, basePos + lookVec)
		wheelModel:PivotTo(baseCF * CFrame.Angles(0, 0, wheelAngle))
	end

	for i, item in ipairs(coinDecorations) do
		if item.Model.Parent then
			local bob = math.sin(t * 2.4 + i) * 0.45
			item.Model:PivotTo(CFrame.new(item.BasePos + Vector3.new(0, bob, 0)) * CFrame.Angles(0, t * 1.9 + i, 0))
		end
	end
end)

return LobbyWorldBuilder
