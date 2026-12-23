--!strict
-- StarterPlayer/StarterPlayerScripts/LobbyClient.client.luau
-- Lobby UI estilo Roblox (2 pestañas: Crear Partida / Salas Activas, podio 3D centrado con GetBoundingBox,
-- configuraciones claras numeradas, Sala de Espera con chips editables para el Host y Modo Espectador).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local I18n = require(Shared:WaitForChild("I18n"))
local CampaignData = require(Shared:WaitForChild("CampaignData"))
local VehicleFactory = require(Shared:WaitForChild("VehicleFactory"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local lobbyActionRemote = Remotes:WaitForChild("LobbyAction") :: RemoteEvent
local matchNotificationRemote = Remotes:WaitForChild("MatchNotification") :: RemoteEvent

local matchState = ReplicatedStorage:WaitForChild("MatchState")
local phaseVal = matchState:WaitForChild("Phase") :: StringValue
local timeLeftVal = matchState:WaitForChild("TimeLeft") :: IntValue
local activeRoomJsonVal = matchState:WaitForChild("ActiveRoomJson") :: StringValue

-- Esperar brevemente la carpeta VehicleMeshes para filtrar solo vehículos con modelo 3D importado
local vehicleMeshesFolder = ReplicatedStorage:WaitForChild("VehicleMeshes", 3)

-- Listas ordenadas de vehículos (solo con modelo 3D disponible) y arenas
local VEHICLE_IDS: { string } = VehicleFactory.GetAvailableVehicleIds()

local ARENA_IDS: { string } = {}
for id in pairs(Config.ARENAS) do
	table.insert(ARENA_IDS, id)
end
table.sort(ARENA_IDS)

local MODE_ORDER = { "FFA", "TeamDeathmatch", "LastCarStanding" }
local DIFF_ORDER = { "Easy", "Medium", "Hard" }

-- Paleta visual limpia (contraste alto, estilo retro-moderno)
local PALETTE = {
	BgDark = Color3.fromRGB(13, 16, 23),
	Panel = Color3.fromRGB(20, 25, 35),
	Card = Color3.fromRGB(26, 32, 45),
	Inset = Color3.fromRGB(14, 18, 26),
	Control = Color3.fromRGB(36, 44, 62),
	Border = Color3.fromRGB(76, 90, 122),
	Accent = Color3.fromRGB(240, 118, 30),
	Gold = Color3.fromRGB(255, 208, 72),
	Blue = Color3.fromRGB(58, 152, 248),
	Green = Color3.fromRGB(46, 170, 82),
	Red = Color3.fromRGB(165, 52, 52),
	Amber = Color3.fromRGB(212, 148, 34),
	TextMain = Color3.fromRGB(245, 248, 255),
	TextSub = Color3.fromRGB(172, 185, 210),
	TextDim = Color3.fromRGB(122, 134, 158),
}

-- Estado local del Lobby y Creación de Sala
local selectedVehicleIdx = math.max(1, table.find(VEHICLE_IDS, "Rattler") or 1)
local draftMode = "FFA"
local draftArenaIdx = math.max(1, table.find(ARENA_IDS, "GhostTown") or 1)
local draftMaxPlayers = 6
local draftFillBots = true
local draftDifficulty = "Medium"
local activeTab: "Create" | "Rooms" = "Create"

type RoomMember = {
	UserId: number,
	Name: string,
	VehicleId: string,
	Team: string,
	Ready: boolean,
}

type RoomData = {
	Id: string,
	HostUserId: number,
	HostName: string,
	Mode: string,
	ArenaId: string,
	MaxPlayers: number,
	FillBots: boolean,
	BotDifficulty: string,
	State: string,
	Members: { RoomMember },
}

local currentRooms: { RoomData } = {}

local function getMyRoom(): (RoomData?, RoomMember?)
	for _, r in ipairs(currentRooms) do
		for _, m in ipairs(r.Members) do
			if m.UserId == player.UserId then
				return r, m
			end
		end
	end
	return nil, nil
end

local function makeCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function makeStroke(parent: Instance, color: Color3, thickness: number?, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = color
	s.Thickness = thickness or 1.4
	s.Transparency = transparency or 0.4
	s.Parent = parent
	return s
end

local function addPadding(parent: Instance, padX: number, padY: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, padX)
	p.PaddingRight = UDim.new(0, padX)
	p.PaddingTop = UDim.new(0, padY)
	p.PaddingBottom = UDim.new(0, padY)
	p.Parent = parent
end

local function styleTextBounds(labelOrBtn: GuiObject, minSize: number, maxSize: number)
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = minSize
	constraint.MaxTextSize = maxSize
	constraint.Parent = labelOrBtn
end

local function styleButton(btn: TextButton, maxTextSize: number?)
	btn.AutoButtonColor = true
	btn.TextScaled = true
	addPadding(btn, 8, 3)
	styleTextBounds(btn, 10, maxTextSize or 14)
end

local function getModeLabel(modeId: string): string
	return I18n.T("MODE_" .. modeId)
end

local function getDiffLabel(diffId: string): string
	return I18n.T("DIFF_" .. diffId)
end

local function getArenaDisplayName(arenaId: string): string
	local a = Config.ARENAS[arenaId]
	return if a then a.DisplayName else arenaId
end

local function countRoomTeams(room: RoomData): (number, number)
	local vig = 0
	local coy = 0
	for _, m in ipairs(room.Members) do
		if m.Team == "Coyotes" then
			coy += 1
		else
			vig += 1
		end
	end
	return vig, coy
end

-- ==========================================
-- SCREENGUI DEL LOBBY (V8_LobbyUI)
-- ==========================================
local lobbyGui = Instance.new("ScreenGui")
lobbyGui.Name = "V8_LobbyUI"
lobbyGui.ResetOnSpawn = false
lobbyGui.DisplayOrder = 10
lobbyGui.IgnoreGuiInset = true
lobbyGui.Enabled = (phaseVal.Value == "Lobby" or phaseVal.Value == "Countdown")
lobbyGui.Parent = playerGui

local backdrop = Instance.new("Frame")
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.BackgroundColor3 = Color3.fromRGB(8, 10, 16)
backdrop.BackgroundTransparency = 0.22
backdrop.Parent = lobbyGui

local modalBtn = Instance.new("TextButton")
modalBtn.Size = UDim2.new(0, 0, 0, 0)
modalBtn.BackgroundTransparency = 1
modalBtn.Text = ""
modalBtn.Modal = true
modalBtn.Parent = backdrop

local mainCard = Instance.new("Frame")
mainCard.Name = "MainLobbyCard"
mainCard.AnchorPoint = Vector2.new(0.5, 0.5)
mainCard.Position = UDim2.fromScale(0.5, 0.52)
mainCard.Size = UDim2.fromScale(0.94, 0.88)
mainCard.BackgroundColor3 = PALETTE.BgDark
mainCard.BackgroundTransparency = 0.03
mainCard.Parent = backdrop
makeCorner(mainCard, 14)
makeStroke(mainCard, PALETTE.Accent, 2, 0.2)

local sizeConstraint = Instance.new("UISizeConstraint")
sizeConstraint.MaxSize = Vector2.new(1020, 600)
sizeConstraint.Parent = mainCard

-- Encabezado limpio con título, subtítulo e idioma
local header = Instance.new("Frame")
header.Size = UDim2.new(1, -28, 0, 48)
header.Position = UDim2.new(0, 14, 0, 10)
header.BackgroundTransparency = 1
header.Parent = mainCard

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, -80, 0, 28)
titleLbl.BackgroundTransparency = 1
titleLbl.Font = Enum.Font.GothamBlack
titleLbl.TextColor3 = PALETTE.Gold
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.TextSize = 24
titleLbl.Text = I18n.T("LOBBY_TITLE")
titleLbl.Parent = header

local subtitleLbl = Instance.new("TextLabel")
subtitleLbl.Size = UDim2.new(1, -80, 0, 16)
subtitleLbl.Position = UDim2.new(0, 0, 0, 29)
subtitleLbl.BackgroundTransparency = 1
subtitleLbl.Font = Enum.Font.GothamBold
subtitleLbl.TextColor3 = PALETTE.TextSub
subtitleLbl.TextXAlignment = Enum.TextXAlignment.Left
subtitleLbl.TextSize = 11
subtitleLbl.Text = I18n.T("LOBBY_SUBTITLE")
subtitleLbl.Parent = header

local langBtn = Instance.new("TextButton")
langBtn.Size = UDim2.new(0, 64, 0, 34)
langBtn.Position = UDim2.new(1, -64, 0, 6)
langBtn.BackgroundColor3 = PALETTE.Control
langBtn.Font = Enum.Font.GothamBlack
langBtn.TextColor3 = PALETTE.Gold
langBtn.Text = string.upper(I18n.Lang)
langBtn.Parent = header
makeCorner(langBtn, 8)
makeStroke(langBtn, PALETTE.Border, 1.2, 0.35)
styleButton(langBtn, 13)

-- ==========================================
-- PANEL IZQUIERDO (38%): PODIO 3D DEL VEHÍCULO
-- ==========================================
local leftPanel = Instance.new("Frame")
leftPanel.Name = "VehiclePanel"
leftPanel.Size = UDim2.new(0.38, -16, 1, -76)
leftPanel.Position = UDim2.new(0, 14, 0, 64)
leftPanel.BackgroundColor3 = PALETTE.Panel
leftPanel.Parent = mainCard
makeCorner(leftPanel, 12)
makeStroke(leftPanel, PALETTE.Border, 1.2, 0.5)

local viewport = Instance.new("ViewportFrame")
viewport.Size = UDim2.new(1, -20, 0.46, 0)
viewport.Position = UDim2.new(0, 10, 0, 10)
viewport.BackgroundColor3 = PALETTE.Inset
viewport.Ambient = Color3.fromRGB(195, 205, 225)
viewport.LightColor = Color3.fromRGB(255, 250, 235)
viewport.LightDirection = Vector3.new(-1, -1.2, -1)
viewport.Parent = leftPanel
makeCorner(viewport, 10)
makeStroke(viewport, PALETTE.Border, 1, 0.65)

local worldModel = Instance.new("WorldModel")
worldModel.Parent = viewport

local vpCam = Instance.new("Camera")
vpCam.FieldOfView = 45
vpCam.Parent = viewport
viewport.CurrentCamera = vpCam

local vehCounterBadge = Instance.new("TextLabel")
vehCounterBadge.Size = UDim2.new(0, 62, 0, 20)
vehCounterBadge.Position = UDim2.new(1, -70, 1, -26)
vehCounterBadge.BackgroundColor3 = Color3.fromRGB(10, 13, 20)
vehCounterBadge.BackgroundTransparency = 0.25
vehCounterBadge.Font = Enum.Font.GothamBold
vehCounterBadge.TextColor3 = PALETTE.TextSub
vehCounterBadge.TextSize = 11
vehCounterBadge.Text = "1 / " .. tostring(#VEHICLE_IDS)
vehCounterBadge.Parent = viewport
makeCorner(vehCounterBadge, 5)

local previewCar: Model? = nil
local previewAngle = 0
local previewCenter = Vector3.new(0, 1.0, 0)
local previewDist = 22

-- Insignia de facción con alto contraste (fondo oscuro + borde/texto de color)
local factionBadge = Instance.new("TextLabel")
factionBadge.Size = UDim2.new(1, -20, 0, 22)
factionBadge.Position = UDim2.new(0, 10, 0.48, 8)
factionBadge.BackgroundColor3 = PALETTE.Inset
factionBadge.Font = Enum.Font.GothamBlack
factionBadge.TextColor3 = PALETTE.Blue
factionBadge.TextScaled = true
factionBadge.Text = "THE VIGILANTES"
factionBadge.Parent = leftPanel
makeCorner(factionBadge, 6)
local factionStroke = makeStroke(factionBadge, PALETTE.Blue, 1.4, 0.2)
styleTextBounds(factionBadge, 10, 12)

local vehNavRow = Instance.new("Frame")
vehNavRow.Size = UDim2.new(1, -20, 0, 36)
vehNavRow.Position = UDim2.new(0, 10, 0.54, 8)
vehNavRow.BackgroundTransparency = 1
vehNavRow.Parent = leftPanel

local prevVehBtn = Instance.new("TextButton")
prevVehBtn.Size = UDim2.new(0, 38, 1, 0)
prevVehBtn.BackgroundColor3 = PALETTE.Control
prevVehBtn.Font = Enum.Font.GothamBlack
prevVehBtn.TextColor3 = PALETTE.Gold
prevVehBtn.Text = "<"
prevVehBtn.Parent = vehNavRow
makeCorner(prevVehBtn, 8)
makeStroke(prevVehBtn, PALETTE.Border, 1, 0.5)
styleButton(prevVehBtn, 16)

local vehNameLbl = Instance.new("TextLabel")
vehNameLbl.Size = UDim2.new(1, -88, 1, 0)
vehNameLbl.Position = UDim2.new(0, 44, 0, 0)
vehNameLbl.BackgroundTransparency = 1
vehNameLbl.Font = Enum.Font.GothamBlack
vehNameLbl.TextColor3 = PALETTE.TextMain
vehNameLbl.TextScaled = true
vehNameLbl.Text = "RATTLER"
vehNameLbl.Parent = vehNavRow
styleTextBounds(vehNameLbl, 14, 21)

local nextVehBtn = Instance.new("TextButton")
nextVehBtn.Size = UDim2.new(0, 38, 1, 0)
nextVehBtn.Position = UDim2.new(1, -38, 0, 0)
nextVehBtn.BackgroundColor3 = PALETTE.Control
nextVehBtn.Font = Enum.Font.GothamBlack
nextVehBtn.TextColor3 = PALETTE.Gold
nextVehBtn.Text = ">"
nextVehBtn.Parent = vehNavRow
makeCorner(nextVehBtn, 8)
makeStroke(nextVehBtn, PALETTE.Border, 1, 0.5)
styleButton(nextVehBtn, 16)

local specialLbl = Instance.new("TextLabel")
specialLbl.Size = UDim2.new(1, -20, 0, 18)
specialLbl.Position = UDim2.new(0, 10, 0.63, 6)
specialLbl.BackgroundTransparency = 1
specialLbl.Font = Enum.Font.GothamBlack
specialLbl.TextColor3 = Color3.fromRGB(110, 240, 128)
specialLbl.TextScaled = true
specialLbl.Text = "★ ESPECIAL"
specialLbl.Parent = leftPanel
styleTextBounds(specialLbl, 10, 13)

local specialDescLbl = Instance.new("TextLabel")
specialDescLbl.Size = UDim2.new(1, -20, 0, 26)
specialDescLbl.Position = UDim2.new(0, 10, 0.68, 4)
specialDescLbl.BackgroundTransparency = 1
specialDescLbl.Font = Enum.Font.Gotham
specialDescLbl.TextColor3 = PALETTE.TextSub
specialDescLbl.TextWrapped = true
specialDescLbl.TextScaled = true
specialDescLbl.Text = ""
specialDescLbl.Parent = leftPanel
styleTextBounds(specialDescLbl, 9, 11)

local statLabels: { { Label: TextLabel, Key: string } } = {}
local function createStatRow(yScale: number, key: string, barColor: Color3): Frame
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -20, 0, 18)
	row.Position = UDim2.new(0, 10, yScale, 0)
	row.BackgroundTransparency = 1
	row.Parent = leftPanel

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.36, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextColor3 = PALETTE.TextSub
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextScaled = true
	lbl.Text = I18n.T(key)
	lbl.Parent = row
	styleTextBounds(lbl, 9, 12)
	table.insert(statLabels, { Label = lbl, Key = key })

	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(0.62, 0, 0.62, 0)
	bg.Position = UDim2.new(0.38, 0, 0.19, 0)
	bg.BackgroundColor3 = PALETTE.Inset
	bg.BorderSizePixel = 0
	bg.Parent = row
	makeCorner(bg, 4)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0.5, 1)
	fill.BackgroundColor3 = barColor
	fill.BorderSizePixel = 0
	fill.Parent = bg
	makeCorner(fill, 4)
	return fill
end

local spdFill = createStatRow(0.76, "STAT_SPEED", Color3.fromRGB(65, 195, 255))
local armFill = createStatRow(0.83, "STAT_ARMOR", Color3.fromRGB(90, 225, 115))
local spcFill = createStatRow(0.90, "STAT_SPECIAL", Color3.fromRGB(255, 165, 50))

local function refreshVehiclePreview()
	local vId = VEHICLE_IDS[selectedVehicleIdx]
	local vCfg = Config.VEHICLE_TYPES[vId]
	if not vCfg then
		return
	end
	local faction = CampaignData.GetFactionForVehicle(vId)
	factionBadge.Text = string.upper(faction.Name)
	factionBadge.TextColor3 = faction.Color
	factionStroke.Color = faction.Color
	vehCounterBadge.Text = string.format("%d / %d", selectedVehicleIdx, #VEHICLE_IDS)
	vehNameLbl.Text = string.upper(vCfg.DisplayName)
	specialLbl.Text = "★ " .. string.upper(vCfg.SpecialName)
	specialDescLbl.Text = I18n.T("DESC_" .. vId)
	spdFill.Size = UDim2.fromScale(math.clamp((vCfg.MaxSpeed or 60) / 85, 0.15, 1), 1)
	armFill.Size = UDim2.fromScale(math.clamp((vCfg.MaxHealth or 100) / 160, 0.15, 1), 1)
	spcFill.Size = UDim2.fromScale(math.clamp((vCfg.SpecialDamage or 35) / 60, 0.15, 1), 1)

	if previewCar then
		previewCar:Destroy()
		previewCar = nil
	end
	local ok, car = pcall(function()
		return VehicleFactory.CreateCar({
			Name = "LobbyPreview_" .. vId,
			CFrame = CFrame.new(0, 0, 0),
			IsBot = false,
			VehicleType = vId,
		})
	end)
	if ok and car then
		for _, desc in ipairs(car:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.Anchored = true
				desc.CanCollide = false
			elseif desc:IsA("ProximityPrompt") then
				desc.Enabled = false
			end
		end
		car.Parent = worldModel
		previewCar = car
		local boxCF, boxSize = car:GetBoundingBox()
		previewCenter = boxCF.Position
		previewDist = math.max(14, boxSize.Magnitude * 0.92)
	end
end

prevVehBtn.MouseButton1Click:Connect(function()
	selectedVehicleIdx = ((selectedVehicleIdx - 2) % #VEHICLE_IDS) + 1
	refreshVehiclePreview()
	lobbyActionRemote:FireServer("SetVehicle", { VehicleId = VEHICLE_IDS[selectedVehicleIdx] })
end)

nextVehBtn.MouseButton1Click:Connect(function()
	selectedVehicleIdx = (selectedVehicleIdx % #VEHICLE_IDS) + 1
	refreshVehiclePreview()
	lobbyActionRemote:FireServer("SetVehicle", { VehicleId = VEHICLE_IDS[selectedVehicleIdx] })
end)

-- ==========================================
-- PANEL DERECHO (62%): 2 PESTAÑAS + SALA DE ESPERA
-- ==========================================
local rightPanel = Instance.new("Frame")
rightPanel.Name = "RoomsPanel"
rightPanel.Size = UDim2.new(0.62, -18, 1, -76)
rightPanel.Position = UDim2.new(0.38, 4, 0, 64)
rightPanel.BackgroundColor3 = PALETTE.Panel
rightPanel.Parent = mainCard
makeCorner(rightPanel, 12)
makeStroke(rightPanel, PALETTE.Border, 1.2, 0.5)

-- Vista 1: Browser con 2 pestañas claras (CREAR PARTIDA | SALAS ACTIVAS)
local browserView = Instance.new("Frame")
browserView.Size = UDim2.fromScale(1, 1)
browserView.BackgroundTransparency = 1
browserView.Parent = rightPanel

local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, -24, 0, 38)
tabBar.Position = UDim2.new(0, 12, 0, 12)
tabBar.BackgroundColor3 = PALETTE.Inset
tabBar.Parent = browserView
makeCorner(tabBar, 8)
addPadding(tabBar, 4, 4)

local tabCreateBtn = Instance.new("TextButton")
tabCreateBtn.Size = UDim2.new(0.5, -3, 1, 0)
tabCreateBtn.BackgroundColor3 = PALETTE.Accent
tabCreateBtn.Font = Enum.Font.GothamBlack
tabCreateBtn.TextColor3 = PALETTE.TextMain
tabCreateBtn.Text = I18n.T("CREATE_MATCH")
tabCreateBtn.Parent = tabBar
makeCorner(tabCreateBtn, 6)
styleButton(tabCreateBtn, 13)

local tabRoomsBtn = Instance.new("TextButton")
tabRoomsBtn.Size = UDim2.new(0.5, -3, 1, 0)
tabRoomsBtn.Position = UDim2.new(0.5, 3, 0, 0)
tabRoomsBtn.BackgroundColor3 = PALETTE.Control
tabRoomsBtn.Font = Enum.Font.GothamBlack
tabRoomsBtn.TextColor3 = PALETTE.TextSub
tabRoomsBtn.Text = I18n.T("ACTIVE_ROOMS") .. " (0)"
tabRoomsBtn.Parent = tabBar
makeCorner(tabRoomsBtn, 6)
styleButton(tabRoomsBtn, 13)

-- Contenido Pestaña 1: CREAR PARTIDA (espacioso, numerado 1–4 con explicaciones)
local createTabFrame = Instance.new("Frame")
createTabFrame.Size = UDim2.new(1, -24, 1, -118)
createTabFrame.Position = UDim2.new(0, 12, 0, 60)
createTabFrame.BackgroundTransparency = 1
createTabFrame.Parent = browserView

local createStack = Instance.new("UIListLayout")
createStack.Padding = UDim.new(0, 10)
createStack.SortOrder = Enum.SortOrder.LayoutOrder
createStack.Parent = createTabFrame

local function makeSection(order: number, height: number, titleKey: string): (Frame, TextLabel)
	local sec = Instance.new("Frame")
	sec.Size = UDim2.new(1, 0, 0, height)
	sec.BackgroundColor3 = PALETTE.Card
	sec.LayoutOrder = order
	sec.Parent = createTabFrame
	makeCorner(sec, 8)
	makeStroke(sec, PALETTE.Border, 1, 0.68)
	addPadding(sec, 10, 8)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 0, 16)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextColor3 = PALETTE.Gold
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextSize = 11
	lbl.Text = I18n.T(titleKey)
	lbl.Parent = sec
	return sec, lbl
end

-- Sección 1: Modo de Juego
local secMode, lblMode = makeSection(1, 86, "LBL_MODE")
local modeRow = Instance.new("Frame")
modeRow.Size = UDim2.new(1, 0, 0, 32)
modeRow.Position = UDim2.new(0, 0, 0, 20)
modeRow.BackgroundTransparency = 1
modeRow.Parent = secMode

local modeBtns: { [string]: TextButton } = {}
local modeStrokes: { [string]: UIStroke } = {}
for i, mId in ipairs(MODE_ORDER) do
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0.32, 0, 1, 0)
	btn.Position = UDim2.new((i - 1) * 0.34, 0, 0, 0)
	btn.BackgroundColor3 = PALETTE.Control
	btn.Font = Enum.Font.GothamBold
	btn.TextColor3 = PALETTE.TextMain
	btn.Text = getModeLabel(mId)
	btn.Parent = modeRow
	makeCorner(btn, 6)
	modeStrokes[mId] = makeStroke(btn, PALETTE.Gold, 1.4, 1)
	styleButton(btn, 12)
	modeBtns[mId] = btn
end

local modeDescLbl = Instance.new("TextLabel")
modeDescLbl.Size = UDim2.new(1, 0, 0, 18)
modeDescLbl.Position = UDim2.new(0, 0, 0, 56)
modeDescLbl.BackgroundTransparency = 1
modeDescLbl.Font = Enum.Font.Gotham
modeDescLbl.TextColor3 = PALETTE.TextSub
modeDescLbl.TextXAlignment = Enum.TextXAlignment.Left
modeDescLbl.TextScaled = true
modeDescLbl.Text = I18n.T("MODE_DESC_FFA")
modeDescLbl.Parent = secMode
styleTextBounds(modeDescLbl, 9, 12)

-- Sección 2: Mapa / Arena
local secArena, lblArena = makeSection(2, 86, "LBL_ARENA")
local arenaSelector = Instance.new("Frame")
arenaSelector.Size = UDim2.new(1, 0, 0, 32)
arenaSelector.Position = UDim2.new(0, 0, 0, 20)
arenaSelector.BackgroundColor3 = PALETTE.Inset
arenaSelector.Parent = secArena
makeCorner(arenaSelector, 6)

local prevArenaBtn = Instance.new("TextButton")
prevArenaBtn.Size = UDim2.new(0, 38, 1, 0)
prevArenaBtn.BackgroundColor3 = PALETTE.Control
prevArenaBtn.Font = Enum.Font.GothamBlack
prevArenaBtn.TextColor3 = PALETTE.Gold
prevArenaBtn.Text = "<"
prevArenaBtn.Parent = arenaSelector
makeCorner(prevArenaBtn, 6)
styleButton(prevArenaBtn, 15)

local arenaNameLbl = Instance.new("TextLabel")
arenaNameLbl.Size = UDim2.new(1, -86, 1, 0)
arenaNameLbl.Position = UDim2.new(0, 43, 0, 0)
arenaNameLbl.BackgroundTransparency = 1
arenaNameLbl.Font = Enum.Font.GothamBold
arenaNameLbl.TextColor3 = PALETTE.TextMain
arenaNameLbl.TextScaled = true
arenaNameLbl.Text = ""
arenaNameLbl.Parent = arenaSelector
styleTextBounds(arenaNameLbl, 11, 14)

local nextArenaBtn = Instance.new("TextButton")
nextArenaBtn.Size = UDim2.new(0, 38, 1, 0)
nextArenaBtn.Position = UDim2.new(1, -38, 0, 0)
nextArenaBtn.BackgroundColor3 = PALETTE.Control
nextArenaBtn.Font = Enum.Font.GothamBlack
nextArenaBtn.TextColor3 = PALETTE.Gold
nextArenaBtn.Text = ">"
nextArenaBtn.Parent = arenaSelector
makeCorner(nextArenaBtn, 6)
styleButton(nextArenaBtn, 15)

local arenaDescLbl = Instance.new("TextLabel")
arenaDescLbl.Size = UDim2.new(1, 0, 0, 18)
arenaDescLbl.Position = UDim2.new(0, 0, 0, 56)
arenaDescLbl.BackgroundTransparency = 1
arenaDescLbl.Font = Enum.Font.Gotham
arenaDescLbl.TextColor3 = PALETTE.TextSub
arenaDescLbl.TextXAlignment = Enum.TextXAlignment.Left
arenaDescLbl.TextScaled = true
arenaDescLbl.Text = ""
arenaDescLbl.Parent = secArena
styleTextBounds(arenaDescLbl, 9, 12)

-- Sección 3: Cantidad de Jugadores (2 - 6)
local secCap, lblCap = makeSection(3, 68, "LBL_PLAYERS")
local capRow = Instance.new("Frame")
capRow.Size = UDim2.new(1, 0, 0, 32)
capRow.Position = UDim2.new(0, 0, 0, 20)
capRow.BackgroundTransparency = 1
capRow.Parent = secCap

local capBtns: { [number]: TextButton } = {}
for n = 2, 6 do
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0.184, 0, 1, 0)
	btn.Position = UDim2.new((n - 2) * 0.204, 0, 0, 0)
	btn.BackgroundColor3 = PALETTE.Control
	btn.Font = Enum.Font.GothamBlack
	btn.TextColor3 = PALETTE.TextMain
	btn.Text = tostring(n)
	btn.Parent = capRow
	makeCorner(btn, 6)
	styleButton(btn, 14)
	capBtns[n] = btn
end

-- Sección 4: Bots opcionales y Dificultad
local secBots, lblBots = makeSection(4, 68, "LBL_BOTS")
local botsRow = Instance.new("Frame")
botsRow.Size = UDim2.new(1, 0, 0, 32)
botsRow.Position = UDim2.new(0, 0, 0, 20)
botsRow.BackgroundTransparency = 1
botsRow.Parent = secBots

local botsToggleBtn = Instance.new("TextButton")
botsToggleBtn.Size = UDim2.new(0.28, 0, 1, 0)
botsToggleBtn.BackgroundColor3 = PALETTE.Green
botsToggleBtn.Font = Enum.Font.GothamBlack
botsToggleBtn.TextColor3 = PALETTE.TextMain
botsToggleBtn.Text = I18n.T("BOTS_ON")
botsToggleBtn.Parent = botsRow
makeCorner(botsToggleBtn, 6)
styleButton(botsToggleBtn, 12)

local diffBtns: { [string]: TextButton } = {}
for i, dId in ipairs(DIFF_ORDER) do
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0.21, 0, 1, 0)
	btn.Position = UDim2.new(0.32 + (i - 1) * 0.23, 0, 0, 0)
	btn.BackgroundColor3 = PALETTE.Control
	btn.Font = Enum.Font.GothamBold
	btn.TextColor3 = PALETTE.TextMain
	btn.Text = getDiffLabel(dId)
	btn.Parent = botsRow
	makeCorner(btn, 6)
	styleButton(btn, 12)
	diffBtns[dId] = btn
end

-- Botón principal CREAR SALA (fijo abajo en pestaña Crear)
local createRoomBtn = Instance.new("TextButton")
createRoomBtn.Size = UDim2.new(1, -24, 0, 44)
createRoomBtn.Position = UDim2.new(0, 12, 1, -54)
createRoomBtn.BackgroundColor3 = PALETTE.Accent
createRoomBtn.Font = Enum.Font.GothamBlack
createRoomBtn.TextColor3 = PALETTE.TextMain
createRoomBtn.Text = I18n.T("CREATE_ROOM")
createRoomBtn.Parent = browserView
makeCorner(createRoomBtn, 8)
makeStroke(createRoomBtn, PALETTE.Gold, 1.4, 0.45)
styleButton(createRoomBtn, 16)

-- Contenido Pestaña 2: SALAS ACTIVAS
local roomsTabFrame = Instance.new("ScrollingFrame")
roomsTabFrame.Size = UDim2.new(1, -24, 1, -72)
roomsTabFrame.Position = UDim2.new(0, 12, 0, 60)
roomsTabFrame.BackgroundColor3 = PALETTE.Inset
roomsTabFrame.BorderSizePixel = 0
roomsTabFrame.ScrollBarThickness = 6
roomsTabFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
roomsTabFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
roomsTabFrame.Visible = false
roomsTabFrame.Parent = browserView
makeCorner(roomsTabFrame, 8)
addPadding(roomsTabFrame, 10, 10)

local roomsListLayout = Instance.new("UIListLayout")
roomsListLayout.Padding = UDim.new(0, 8)
roomsListLayout.Parent = roomsTabFrame

local function updateTabsUI()
	local isCreate = (activeTab == "Create")
	createTabFrame.Visible = isCreate
	createRoomBtn.Visible = isCreate
	roomsTabFrame.Visible = not isCreate
	tabCreateBtn.BackgroundColor3 = if isCreate then PALETTE.Accent else PALETTE.Control
	tabCreateBtn.TextColor3 = if isCreate then PALETTE.TextMain else PALETTE.TextSub
	tabRoomsBtn.BackgroundColor3 = if not isCreate then PALETTE.Blue else PALETTE.Control
	tabRoomsBtn.TextColor3 = if not isCreate then PALETTE.TextMain else PALETTE.TextSub
end

tabCreateBtn.MouseButton1Click:Connect(function()
	activeTab = "Create"
	updateTabsUI()
end)

tabRoomsBtn.MouseButton1Click:Connect(function()
	activeTab = "Rooms"
	updateTabsUI()
end)

local function refreshDraftControls()
	for mId, btn in pairs(modeBtns) do
		local selected = (mId == draftMode)
		btn.BackgroundColor3 = if selected then PALETTE.Accent else PALETTE.Control
		btn.TextColor3 = if selected then PALETTE.TextMain else PALETTE.TextSub
		modeStrokes[mId].Transparency = if selected then 0.15 else 1
	end
	modeDescLbl.Text = I18n.T("MODE_DESC_" .. draftMode)

	local arenaId = ARENA_IDS[draftArenaIdx]
	local aCfg = Config.ARENAS[arenaId]
	arenaNameLbl.Text = if aCfg
		then string.format("%s — %s  (%d/%d)", aCfg.DisplayName, aCfg.Location, draftArenaIdx, #ARENA_IDS)
		else arenaId
	arenaDescLbl.Text = I18n.T("ARENA_" .. arenaId)

	for n, btn in pairs(capBtns) do
		btn.BackgroundColor3 = if n == draftMaxPlayers then PALETTE.Blue else PALETTE.Control
		btn.TextColor3 = if n == draftMaxPlayers then PALETTE.TextMain else PALETTE.TextSub
	end

	botsToggleBtn.Text = if draftFillBots then I18n.T("BOTS_ON") else I18n.T("BOTS_OFF")
	botsToggleBtn.BackgroundColor3 = if draftFillBots then PALETTE.Green else PALETTE.Red
	for dId, btn in pairs(diffBtns) do
		local selected = (dId == draftDifficulty)
		btn.BackgroundColor3 = if selected then PALETTE.Amber else PALETTE.Control
		btn.TextColor3 = if selected then PALETTE.TextMain else PALETTE.TextSub
		btn.TextTransparency = if draftFillBots then 0 else 0.55
		btn.BackgroundTransparency = if draftFillBots then 0 else 0.45
	end
end

for mId, btn in pairs(modeBtns) do
	btn.MouseButton1Click:Connect(function()
		draftMode = mId
		refreshDraftControls()
	end)
end

prevArenaBtn.MouseButton1Click:Connect(function()
	draftArenaIdx = ((draftArenaIdx - 2) % #ARENA_IDS) + 1
	refreshDraftControls()
end)

nextArenaBtn.MouseButton1Click:Connect(function()
	draftArenaIdx = (draftArenaIdx % #ARENA_IDS) + 1
	refreshDraftControls()
end)

for n, btn in pairs(capBtns) do
	btn.MouseButton1Click:Connect(function()
		draftMaxPlayers = n
		refreshDraftControls()
	end)
end

botsToggleBtn.MouseButton1Click:Connect(function()
	draftFillBots = not draftFillBots
	refreshDraftControls()
end)

for dId, btn in pairs(diffBtns) do
	btn.MouseButton1Click:Connect(function()
		draftDifficulty = dId
		refreshDraftControls()
	end)
end

createRoomBtn.MouseButton1Click:Connect(function()
	lobbyActionRemote:FireServer("CreateRoom", {
		Mode = draftMode,
		ArenaId = ARENA_IDS[draftArenaIdx],
		MaxPlayers = draftMaxPlayers,
		FillBots = draftFillBots,
		BotDifficulty = draftDifficulty,
		VehicleId = VEHICLE_IDS[selectedVehicleIdx],
	})
end)

-- ==========================================
-- VISTA 2: SALA DE ESPERA (Chips etiquetados claros)
-- ==========================================
local waitingView = Instance.new("Frame")
waitingView.Size = UDim2.fromScale(1, 1)
waitingView.BackgroundTransparency = 1
waitingView.Visible = false
waitingView.Parent = rightPanel

local waitTitle = Instance.new("TextLabel")
waitTitle.Size = UDim2.new(1, -24, 0, 26)
waitTitle.Position = UDim2.new(0, 12, 0, 10)
waitTitle.BackgroundTransparency = 1
waitTitle.Font = Enum.Font.GothamBlack
waitTitle.TextColor3 = PALETTE.Gold
waitTitle.TextXAlignment = Enum.TextXAlignment.Left
waitTitle.TextScaled = true
waitTitle.Text = I18n.T("WAITING_ROOM")
waitTitle.Parent = waitingView
styleTextBounds(waitTitle, 13, 20)

local hostHintLbl = Instance.new("TextLabel")
hostHintLbl.Size = UDim2.new(1, -24, 0, 16)
hostHintLbl.Position = UDim2.new(0, 12, 0, 36)
hostHintLbl.BackgroundTransparency = 1
hostHintLbl.Font = Enum.Font.Gotham
hostHintLbl.TextColor3 = PALETTE.TextSub
hostHintLbl.TextXAlignment = Enum.TextXAlignment.Left
hostHintLbl.TextSize = 11
hostHintLbl.Text = I18n.T("HOST_HINT")
hostHintLbl.Parent = waitingView

-- Cuadrícula ordenada de 2 filas con chips etiquetados
local configGrid = Instance.new("Frame")
configGrid.Size = UDim2.new(1, -24, 0, 72)
configGrid.Position = UDim2.new(0, 12, 0, 56)
configGrid.BackgroundTransparency = 1
configGrid.Parent = waitingView

local function makeChip(pos: UDim2, size: UDim2, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Position = pos
	b.Size = size
	b.BackgroundColor3 = color
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = PALETTE.TextMain
	b.Parent = configGrid
	makeCorner(b, 6)
	makeStroke(b, PALETTE.Border, 1, 0.55)
	styleButton(b, 12)
	return b
end

local hostModeBtn = makeChip(UDim2.new(0, 0, 0, 0), UDim2.new(0.49, 0, 0, 32), PALETTE.Control)
local hostArenaBtn = makeChip(UDim2.new(0.51, 0, 0, 0), UDim2.new(0.49, 0, 0, 32), PALETTE.Control)
local hostCapBtn = makeChip(UDim2.new(0, 0, 0, 38), UDim2.new(0.28, 0, 0, 32), Color3.fromRGB(36, 78, 138))
local hostBotsBtn = makeChip(UDim2.new(0.30, 0, 0, 38), UDim2.new(0.32, 0, 0, 32), PALETTE.Green)
local hostDiffBtn = makeChip(UDim2.new(0.64, 0, 0, 38), UDim2.new(0.36, 0, 0, 32), Color3.fromRGB(165, 118, 28))

hostModeBtn.MouseButton1Click:Connect(function()
	local room = getMyRoom()
	if not room or room.HostUserId ~= player.UserId then return end
	local idx = table.find(MODE_ORDER, room.Mode) or 1
	lobbyActionRemote:FireServer("UpdateRoom", { Mode = MODE_ORDER[(idx % #MODE_ORDER) + 1] })
end)

hostArenaBtn.MouseButton1Click:Connect(function()
	local room = getMyRoom()
	if not room or room.HostUserId ~= player.UserId then return end
	local idx = table.find(ARENA_IDS, room.ArenaId) or 1
	lobbyActionRemote:FireServer("UpdateRoom", { ArenaId = ARENA_IDS[(idx % #ARENA_IDS) + 1] })
end)

hostCapBtn.MouseButton1Click:Connect(function()
	local room = getMyRoom()
	if not room or room.HostUserId ~= player.UserId then return end
	local nextCap = room.MaxPlayers + 1
	if nextCap > 6 then
		nextCap = math.max(2, #room.Members)
	end
	lobbyActionRemote:FireServer("UpdateRoom", { MaxPlayers = nextCap })
end)

hostBotsBtn.MouseButton1Click:Connect(function()
	local room = getMyRoom()
	if not room or room.HostUserId ~= player.UserId then return end
	lobbyActionRemote:FireServer("UpdateRoom", { FillBots = not room.FillBots })
end)

hostDiffBtn.MouseButton1Click:Connect(function()
	local room = getMyRoom()
	if not room or room.HostUserId ~= player.UserId then return end
	local idx = table.find(DIFF_ORDER, room.BotDifficulty) or 2
	lobbyActionRemote:FireServer("UpdateRoom", { BotDifficulty = DIFF_ORDER[(idx % #DIFF_ORDER) + 1] })
end)

local membersScroll = Instance.new("ScrollingFrame")
membersScroll.Size = UDim2.new(1, -24, 1, -234)
membersScroll.Position = UDim2.new(0, 12, 0, 136)
membersScroll.BackgroundColor3 = PALETTE.Inset
membersScroll.BorderSizePixel = 0
membersScroll.ScrollBarThickness = 5
membersScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
membersScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
membersScroll.Parent = waitingView
makeCorner(membersScroll, 8)
addPadding(membersScroll, 8, 8)

local membersLayout = Instance.new("UIListLayout")
membersLayout.Padding = UDim.new(0, 6)
membersLayout.Parent = membersScroll

local teamRow = Instance.new("Frame")
teamRow.Size = UDim2.new(1, -24, 0, 34)
teamRow.Position = UDim2.new(0, 12, 1, -92)
teamRow.BackgroundTransparency = 1
teamRow.Visible = false
teamRow.Parent = waitingView

local joinVigBtn = Instance.new("TextButton")
joinVigBtn.Size = UDim2.new(0.49, 0, 1, 0)
joinVigBtn.BackgroundColor3 = Color3.fromRGB(28, 114, 214)
joinVigBtn.Font = Enum.Font.GothamBlack
joinVigBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
joinVigBtn.TextStrokeColor3 = Color3.fromRGB(10, 16, 28)
joinVigBtn.TextStrokeTransparency = 0.6
joinVigBtn.Text = string.upper(I18n.T("TEAM_Vigilantes"))
joinVigBtn.Parent = teamRow
makeCorner(joinVigBtn, 6)
local vigStroke = makeStroke(joinVigBtn, Color3.fromRGB(255, 255, 255), 2, 1)
styleButton(joinVigBtn, 13)

local joinCoyBtn = Instance.new("TextButton")
joinCoyBtn.Size = UDim2.new(0.49, 0, 1, 0)
joinCoyBtn.Position = UDim2.new(0.51, 0, 0, 0)
joinCoyBtn.BackgroundColor3 = Color3.fromRGB(218, 94, 28)
joinCoyBtn.Font = Enum.Font.GothamBlack
joinCoyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
joinCoyBtn.TextStrokeColor3 = Color3.fromRGB(10, 16, 28)
joinCoyBtn.TextStrokeTransparency = 0.6
joinCoyBtn.Text = string.upper(I18n.T("TEAM_Coyotes"))
joinCoyBtn.Parent = teamRow
makeCorner(joinCoyBtn, 6)
local coyStroke = makeStroke(joinCoyBtn, Color3.fromRGB(255, 255, 255), 2, 1)
styleButton(joinCoyBtn, 13)

joinVigBtn.MouseButton1Click:Connect(function()
	lobbyActionRemote:FireServer("SetTeam", { Team = "Vigilantes" })
end)

joinCoyBtn.MouseButton1Click:Connect(function()
	lobbyActionRemote:FireServer("SetTeam", { Team = "Coyotes" })
end)

local leaveBtn = Instance.new("TextButton")
leaveBtn.Size = UDim2.new(0.28, 0, 0, 42)
leaveBtn.Position = UDim2.new(0, 12, 1, -52)
leaveBtn.BackgroundColor3 = PALETTE.Red
leaveBtn.Font = Enum.Font.GothamBlack
leaveBtn.TextColor3 = PALETTE.TextMain
leaveBtn.Text = I18n.T("LEAVE_ROOM")
leaveBtn.Parent = waitingView
makeCorner(leaveBtn, 8)
styleButton(leaveBtn, 14)

local primaryActionBtn = Instance.new("TextButton")
primaryActionBtn.Size = UDim2.new(0.68, -12, 0, 42)
primaryActionBtn.Position = UDim2.new(0.32, 0, 1, -52)
primaryActionBtn.BackgroundColor3 = PALETTE.Green
primaryActionBtn.Font = Enum.Font.GothamBlack
primaryActionBtn.TextColor3 = PALETTE.TextMain
primaryActionBtn.Text = I18n.T("START_MATCH")
primaryActionBtn.Parent = waitingView
makeCorner(primaryActionBtn, 8)
makeStroke(primaryActionBtn, Color3.fromRGB(255, 255, 255), 1.2, 0.7)
styleButton(primaryActionBtn, 15)

leaveBtn.MouseButton1Click:Connect(function()
	lobbyActionRemote:FireServer("LeaveRoom")
end)

primaryActionBtn.MouseButton1Click:Connect(function()
	local room = getMyRoom()
	if not room then return end
	if room.HostUserId == player.UserId then
		lobbyActionRemote:FireServer("StartMatch")
	else
		lobbyActionRemote:FireServer("ToggleReady")
	end
end)

-- Overlay de cuenta regresiva
local countdownOverlay = Instance.new("Frame")
countdownOverlay.Size = UDim2.fromScale(1, 1)
countdownOverlay.BackgroundColor3 = Color3.fromRGB(8, 10, 16)
countdownOverlay.BackgroundTransparency = 0.25
countdownOverlay.Visible = false
countdownOverlay.ZIndex = 20
countdownOverlay.Parent = lobbyGui

local countdownLabel = Instance.new("TextLabel")
countdownLabel.Size = UDim2.new(0.8, 0, 0, 110)
countdownLabel.Position = UDim2.fromScale(0.1, 0.42)
countdownLabel.BackgroundTransparency = 1
countdownLabel.Font = Enum.Font.GothamBlack
countdownLabel.TextColor3 = PALETTE.Gold
countdownLabel.TextScaled = true
countdownLabel.Text = "3"
countdownLabel.ZIndex = 21
countdownLabel.Parent = countdownOverlay

-- Banner de notificaciones (toast)
local toastLabel = Instance.new("TextLabel")
toastLabel.Size = UDim2.new(0, 440, 0, 38)
toastLabel.Position = UDim2.new(0.5, -220, 0.06, 0)
toastLabel.BackgroundColor3 = Color3.fromRGB(165, 55, 35)
toastLabel.BackgroundTransparency = 0.08
toastLabel.Font = Enum.Font.GothamBold
toastLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
toastLabel.TextScaled = true
toastLabel.Visible = false
toastLabel.ZIndex = 30
toastLabel.Parent = lobbyGui
makeCorner(toastLabel, 8)
addPadding(toastLabel, 10, 4)
styleTextBounds(toastLabel, 11, 14)

matchNotificationRemote.OnClientEvent:Connect(function(msg: string)
	toastLabel.Text = tostring(msg)
	toastLabel.Visible = true
	task.delay(3.5, function()
		if toastLabel.Text == tostring(msg) then
			toastLabel.Visible = false
		end
	end)
end)

-- ==========================================
-- MODO ESPECTADOR (Último en Pie / Mid-match)
-- ==========================================
local spectatorGui = Instance.new("ScreenGui")
spectatorGui.Name = "V8_SpectatorHUD"
spectatorGui.ResetOnSpawn = false
spectatorGui.Enabled = false
spectatorGui.Parent = playerGui

local specBar = Instance.new("Frame")
specBar.Size = UDim2.new(0, 380, 0, 46)
specBar.AnchorPoint = Vector2.new(0.5, 1)
specBar.Position = UDim2.new(0.5, 0, 1, -24)
specBar.BackgroundColor3 = PALETTE.Panel
specBar.BackgroundTransparency = 0.1
specBar.Parent = spectatorGui
makeCorner(specBar, 10)
makeStroke(specBar, PALETTE.Accent, 1.5, 0.3)

local specPrevBtn = Instance.new("TextButton")
specPrevBtn.Size = UDim2.new(0, 76, 1, -10)
specPrevBtn.Position = UDim2.new(0, 5, 0, 5)
specPrevBtn.BackgroundColor3 = PALETTE.Control
specPrevBtn.Font = Enum.Font.GothamBlack
specPrevBtn.TextColor3 = PALETTE.Gold
specPrevBtn.Text = I18n.T("PREV")
specPrevBtn.Parent = specBar
makeCorner(specPrevBtn, 6)
styleButton(specPrevBtn, 12)

local specLabel = Instance.new("TextLabel")
specLabel.Size = UDim2.new(1, -172, 1, 0)
specLabel.Position = UDim2.new(0, 86, 0, 0)
specLabel.BackgroundTransparency = 1
specLabel.Font = Enum.Font.GothamBlack
specLabel.TextColor3 = PALETTE.TextMain
specLabel.TextScaled = true
specLabel.Text = I18n.T("SPECTATING")
specLabel.Parent = specBar
styleTextBounds(specLabel, 11, 15)

local specNextBtn = Instance.new("TextButton")
specNextBtn.Size = UDim2.new(0, 76, 1, -10)
specNextBtn.Position = UDim2.new(1, -81, 0, 5)
specNextBtn.BackgroundColor3 = PALETTE.Control
specNextBtn.Font = Enum.Font.GothamBlack
specNextBtn.TextColor3 = PALETTE.Gold
specNextBtn.Text = I18n.T("NEXT")
specNextBtn.Parent = specBar
makeCorner(specNextBtn, 6)
styleButton(specNextBtn, 12)

local spectateIndex = 1
local wasSpectating = false

local function getAliveCars(): { Model }
	local list: { Model } = {}
	local folder = Workspace:FindFirstChild("ActiveVehicles")
	if folder then
		for _, child in ipairs(folder:GetChildren()) do
			if child:IsA("Model")
				and child.PrimaryPart
				and not child:GetAttribute("Destroyed")
				and not child:GetAttribute("IsDestroyed")
				and ((child:GetAttribute("Health") :: number?) or 0) > 0
			then
				table.insert(list, child)
			end
		end
	end
	return list
end

specPrevBtn.MouseButton1Click:Connect(function()
	spectateIndex -= 1
end)

specNextBtn.MouseButton1Click:Connect(function()
	spectateIndex += 1
end)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed or not spectatorGui.Enabled then
		return
	end
	if input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.Left or input.KeyCode == Enum.KeyCode.ButtonL1 then
		spectateIndex -= 1
	elseif input.KeyCode == Enum.KeyCode.D or input.KeyCode == Enum.KeyCode.Right or input.KeyCode == Enum.KeyCode.ButtonR1 then
		spectateIndex += 1
	end
end)

-- ==========================================
-- RENDERIZADO DE SALAS Y ESTADO
-- ==========================================
local function renderRooms()
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(activeRoomJsonVal.Value)
	end)
	if ok and typeof(decoded) == "table" then
		currentRooms = decoded
	else
		currentRooms = {}
	end

	tabRoomsBtn.Text = string.format("%s (%d)", I18n.T("ACTIVE_ROOMS"), #currentRooms)

	local myRoom, myMember = getMyRoom()
	if myRoom and myMember then
		browserView.Visible = false
		waitingView.Visible = true

		local isHost = myRoom.HostUserId == player.UserId
		local modeLabel = getModeLabel(myRoom.Mode)
		local arrow = if isHost then "  >" else ""

		waitTitle.Text = string.format(I18n.T("ROOM_OF"), myRoom.HostName)
		hostHintLbl.Visible = isHost
		membersScroll.Position = UDim2.new(0, 12, 0, if isHost then 136 else 120)
		membersScroll.Size = UDim2.new(1, -24, 1, if isHost then -234 else -218)

		hostModeBtn.Text = string.format("MODO: %s%s", modeLabel, arrow)
		hostArenaBtn.Text = string.format("MAPA: %s%s", getArenaDisplayName(myRoom.ArenaId), arrow)
		hostCapBtn.Text = string.format("CUPO: %d%s", myRoom.MaxPlayers, arrow)
		hostBotsBtn.Text = (if myRoom.FillBots then I18n.T("BOTS_ON") else I18n.T("BOTS_OFF")) .. arrow
		hostBotsBtn.BackgroundColor3 = if myRoom.FillBots then PALETTE.Green else PALETTE.Red
		hostDiffBtn.Text = string.format("IA: %s%s", getDiffLabel(myRoom.BotDifficulty), arrow)
		hostDiffBtn.BackgroundTransparency = if myRoom.FillBots then 0 else 0.5
		hostDiffBtn.TextTransparency = if myRoom.FillBots then 0 else 0.45

		hostModeBtn.Active = isHost
		hostArenaBtn.Active = isHost
		hostCapBtn.Active = isHost
		hostBotsBtn.Active = isHost
		hostDiffBtn.Active = isHost

		local isTdm = (myRoom.Mode == "TeamDeathmatch")
		teamRow.Visible = isTdm
		if isTdm then
			local vigC, coyC = countRoomTeams(myRoom)
			local onCoyotes = (myMember.Team == "Coyotes")
			local vigTxt = string.format(I18n.T("JOIN_TEAM"), string.upper(I18n.T("TEAM_Vigilantes")), vigC)
			local coyTxt = string.format(I18n.T("JOIN_TEAM"), string.upper(I18n.T("TEAM_Coyotes")), coyC)
			joinVigBtn.Text = (if not onCoyotes then "* " else "") .. vigTxt
			joinCoyBtn.Text = (if onCoyotes then "* " else "") .. coyTxt
			joinVigBtn.BackgroundColor3 = if not onCoyotes then Color3.fromRGB(28, 114, 214) else Color3.fromRGB(24, 72, 132)
			joinCoyBtn.BackgroundColor3 = if onCoyotes then Color3.fromRGB(218, 94, 28) else Color3.fromRGB(132, 60, 24)
			vigStroke.Transparency = if not onCoyotes then 0.05 else 0.75
			coyStroke.Transparency = if onCoyotes then 0.05 else 0.75
		end

		for _, child in ipairs(membersScroll:GetChildren()) do
			if child:IsA("Frame") or child:IsA("TextLabel") then
				child:Destroy()
			end
		end

		for _, m in ipairs(myRoom.Members) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 34)
			row.BackgroundColor3 = PALETTE.Card
			row.Parent = membersScroll
			makeCorner(row, 6)

			local badgeColor = PALETTE.Border
			if isTdm and Config.TEAMS[m.Team] then
				badgeColor = Config.TEAMS[m.Team].Color
			end
			local bar = Instance.new("Frame")
			bar.Size = UDim2.new(0, 6, 1, -10)
			bar.Position = UDim2.new(0, 5, 0, 5)
			bar.BackgroundColor3 = badgeColor
			bar.BorderSizePixel = 0
			bar.Parent = row
			makeCorner(bar, 3)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(0.50, -16, 1, 0)
			nameLbl.Position = UDim2.new(0, 18, 0, 0)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = Enum.Font.GothamBold
			nameLbl.TextColor3 = PALETTE.TextMain
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.TextScaled = true
			local tag = if m.UserId == myRoom.HostUserId then " [" .. I18n.T("HOST_TAG") .. "]" else ""
			nameLbl.Text = m.Name .. tag
			nameLbl.Parent = row
			styleTextBounds(nameLbl, 10, 13)

			local vehLbl = Instance.new("TextLabel")
			vehLbl.Size = UDim2.new(0.28, 0, 1, 0)
			vehLbl.Position = UDim2.new(0.51, 0, 0, 0)
			vehLbl.BackgroundTransparency = 1
			vehLbl.Font = Enum.Font.Gotham
			vehLbl.TextColor3 = PALETTE.TextSub
			vehLbl.TextScaled = true
			local vc = Config.VEHICLE_TYPES[m.VehicleId]
			vehLbl.Text = if vc then vc.DisplayName else m.VehicleId
			vehLbl.Parent = row
			styleTextBounds(vehLbl, 10, 12)

			local rdyLbl = Instance.new("TextLabel")
			rdyLbl.Size = UDim2.new(0.18, -8, 1, -10)
			rdyLbl.Position = UDim2.new(0.81, 0, 0, 5)
			rdyLbl.BackgroundColor3 = if m.Ready then PALETTE.Green else Color3.fromRGB(92, 68, 42)
			rdyLbl.Font = Enum.Font.GothamBlack
			rdyLbl.TextColor3 = PALETTE.TextMain
			rdyLbl.TextScaled = true
			rdyLbl.Text = if m.Ready then I18n.T("READY") else "..."
			rdyLbl.Parent = row
			makeCorner(rdyLbl, 4)
			styleTextBounds(rdyLbl, 9, 11)
		end

		if myRoom.FillBots then
			local botSlots = math.max(0, myRoom.MaxPlayers - #myRoom.Members)
			for i = 1, botSlots do
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, 0, 0, 28)
				row.BackgroundColor3 = PALETTE.Card
				row.BackgroundTransparency = 0.45
				row.Parent = membersScroll
				makeCorner(row, 6)

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(1, -16, 1, 0)
				lbl.Position = UDim2.new(0, 12, 0, 0)
				lbl.BackgroundTransparency = 1
				lbl.Font = Enum.Font.Gotham
				lbl.TextColor3 = PALETTE.TextDim
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextSize = 12
				lbl.Text = string.format("%s #%d  •  %s", I18n.T("BOT_SLOT"), i, getDiffLabel(myRoom.BotDifficulty))
				lbl.Parent = row
			end
		end

		if isHost then
			primaryActionBtn.Text = I18n.T("START_MATCH")
			primaryActionBtn.BackgroundColor3 = PALETTE.Green
		else
			primaryActionBtn.Text = if myMember.Ready then I18n.T("NOT_READY") else I18n.T("READY")
			primaryActionBtn.BackgroundColor3 = if myMember.Ready then PALETTE.Amber else PALETTE.Blue
		end
	else
		browserView.Visible = true
		waitingView.Visible = false
		updateTabsUI()

		for _, child in ipairs(roomsTabFrame:GetChildren()) do
			if child:IsA("Frame") or child:IsA("TextLabel") or child:IsA("TextButton") then
				child:Destroy()
			end
		end

		if #currentRooms == 0 then
			local empty = Instance.new("TextLabel")
			empty.Size = UDim2.new(1, 0, 0, 72)
			empty.BackgroundTransparency = 1
			empty.Font = Enum.Font.GothamBold
			empty.TextColor3 = PALETTE.TextSub
			empty.TextSize = 14
			empty.TextWrapped = true
			empty.Text = I18n.T("NO_ROOMS")
			empty.Parent = roomsTabFrame

			local goCreate = Instance.new("TextButton")
			goCreate.Size = UDim2.new(0, 210, 0, 38)
			goCreate.BackgroundColor3 = PALETTE.Accent
			goCreate.Font = Enum.Font.GothamBlack
			goCreate.TextColor3 = PALETTE.TextMain
			goCreate.Text = I18n.T("CREATE_MATCH")
			goCreate.Parent = roomsTabFrame
			makeCorner(goCreate, 8)
			styleButton(goCreate, 13)
			goCreate.MouseButton1Click:Connect(function()
				activeTab = "Create"
				updateTabsUI()
			end)
		else
			for _, r in ipairs(currentRooms) do
				local card = Instance.new("Frame")
				card.Size = UDim2.new(1, 0, 0, 62)
				card.BackgroundColor3 = PALETTE.Card
				card.Parent = roomsTabFrame
				makeCorner(card, 8)
				makeStroke(card, PALETTE.Border, 1, 0.55)

				local line1 = Instance.new("TextLabel")
				line1.Size = UDim2.new(0.73, -12, 0, 24)
				line1.Position = UDim2.new(0, 12, 0, 8)
				line1.BackgroundTransparency = 1
				line1.Font = Enum.Font.GothamBlack
				line1.TextColor3 = PALETTE.TextMain
				line1.TextXAlignment = Enum.TextXAlignment.Left
				line1.TextScaled = true
				line1.Text = string.format("%s  •  %s", string.format(I18n.T("ROOM_OF"), r.HostName), getModeLabel(r.Mode))
				line1.Parent = card
				styleTextBounds(line1, 11, 14)

				local botTxt = if r.FillBots then ("Bots (" .. getDiffLabel(r.BotDifficulty) .. ")") else I18n.T("NO_BOTS_SHORT")
				local line2 = Instance.new("TextLabel")
				line2.Size = UDim2.new(0.73, -12, 0, 20)
				line2.Position = UDim2.new(0, 12, 0, 34)
				line2.BackgroundTransparency = 1
				line2.Font = Enum.Font.Gotham
				line2.TextColor3 = PALETTE.TextSub
				line2.TextXAlignment = Enum.TextXAlignment.Left
				line2.TextScaled = true
				line2.Text = string.format("%s  •  %d/%d %s  •  %s", getArenaDisplayName(r.ArenaId), #r.Members, r.MaxPlayers, I18n.T("MAX_PLAYERS"), botTxt)
				line2.Parent = card
				styleTextBounds(line2, 10, 12)

				local canJoin = (r.State == "Waiting" and #r.Members < r.MaxPlayers)
				local joinBtn = Instance.new("TextButton")
				joinBtn.Size = UDim2.new(0.24, -10, 0, 38)
				joinBtn.Position = UDim2.new(0.76, 0, 0.5, -19)
				joinBtn.BackgroundColor3 = if canJoin then PALETTE.Blue else PALETTE.Control
				joinBtn.Font = Enum.Font.GothamBlack
				joinBtn.TextColor3 = if canJoin then PALETTE.TextMain else PALETTE.TextDim
				joinBtn.Text = if r.State == "InMatch" then I18n.T("IN_PROGRESS") else I18n.T("JOIN_ROOM")
				joinBtn.Parent = card
				makeCorner(joinBtn, 6)
				styleButton(joinBtn, 13)

				if canJoin then
					joinBtn.MouseButton1Click:Connect(function()
						lobbyActionRemote:FireServer("JoinRoom", { RoomId = r.Id })
					end)
				end
			end
		end
	end
end

local function refreshAllLanguage()
	langBtn.Text = string.upper(I18n.Lang)
	titleLbl.Text = I18n.T("LOBBY_TITLE")
	subtitleLbl.Text = I18n.T("LOBBY_SUBTITLE")
	tabCreateBtn.Text = I18n.T("CREATE_MATCH")
	lblMode.Text = I18n.T("LBL_MODE")
	lblArena.Text = I18n.T("LBL_ARENA")
	lblCap.Text = I18n.T("LBL_PLAYERS")
	lblBots.Text = I18n.T("LBL_BOTS")
	createRoomBtn.Text = I18n.T("CREATE_ROOM")
	hostHintLbl.Text = I18n.T("HOST_HINT")
	leaveBtn.Text = I18n.T("LEAVE_ROOM")
	specPrevBtn.Text = I18n.T("PREV")
	specNextBtn.Text = I18n.T("NEXT")
	for mId, btn in pairs(modeBtns) do
		btn.Text = getModeLabel(mId)
	end
	for dId, btn in pairs(diffBtns) do
		btn.Text = getDiffLabel(dId)
	end
	for _, entry in ipairs(statLabels) do
		entry.Label.Text = I18n.T(entry.Key)
	end
	refreshVehiclePreview()
	refreshDraftControls()
	renderRooms()
end

langBtn.MouseButton1Click:Connect(function()
	I18n.Toggle()
	refreshAllLanguage()
end)

local function updatePhaseUI()
	local phase = phaseVal.Value
	if phase == "Lobby" then
		lobbyGui.Enabled = true
		mainCard.Visible = true
		countdownOverlay.Visible = false
		spectatorGui.Enabled = false
		renderRooms()
	elseif phase == "Countdown" then
		lobbyGui.Enabled = true
		mainCard.Visible = false
		countdownOverlay.Visible = true
		countdownLabel.Text = string.format(I18n.T("COUNTDOWN_BAR"), timeLeftVal.Value)
		spectatorGui.Enabled = false
	else
		lobbyGui.Enabled = false
		countdownOverlay.Visible = false
	end
end

phaseVal:GetPropertyChangedSignal("Value"):Connect(updatePhaseUI)
timeLeftVal:GetPropertyChangedSignal("Value"):Connect(function()
	if phaseVal.Value == "Countdown" then
		countdownLabel.Text = string.format(I18n.T("COUNTDOWN_BAR"), timeLeftVal.Value)
	end
end)
activeRoomJsonVal:GetPropertyChangedSignal("Value"):Connect(renderRooms)

-- Inicialización
refreshAllLanguage()
updateTabsUI()
updatePhaseUI()
if VEHICLE_IDS[selectedVehicleIdx] then
	lobbyActionRemote:FireServer("SetVehicle", { VehicleId = VEHICLE_IDS[selectedVehicleIdx] })
end

-- Si se agregan o quitan modelos 3D en ReplicatedStorage/VehicleMeshes, actualizar el selector dinámicamente
local function rebuildVehicleList()
	local currentId = VEHICLE_IDS[selectedVehicleIdx]
	VEHICLE_IDS = VehicleFactory.GetAvailableVehicleIds()
	local foundIdx = if currentId then table.find(VEHICLE_IDS, currentId) else nil
	selectedVehicleIdx = foundIdx or 1
	refreshVehiclePreview()
	if VEHICLE_IDS[selectedVehicleIdx] then
		lobbyActionRemote:FireServer("SetVehicle", { VehicleId = VEHICLE_IDS[selectedVehicleIdx] })
	end
end

if vehicleMeshesFolder then
	vehicleMeshesFolder.ChildAdded:Connect(rebuildVehicleList)
	vehicleMeshesFolder.ChildRemoved:Connect(rebuildVehicleList)
end

-- Rotación del podio 3D + Cámara del Modo Espectador
RunService.RenderStepped:Connect(function(dt: number)
	if lobbyGui.Enabled and previewCar and previewCar.PrimaryPart then
		previewAngle += dt * 0.75
		local camPos = previewCenter + Vector3.new(math.sin(previewAngle) * previewDist, previewDist * 0.30, math.cos(previewAngle) * previewDist)
		vpCam.CFrame = CFrame.lookAt(camPos, previewCenter)
	end

	-- Modo Espectador
	local phase = phaseVal.Value
	local isEliminated = player:GetAttribute("Eliminated") == true
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local isSeated = hum ~= nil and hum.SeatPart ~= nil and hum.SeatPart:IsA("VehicleSeat")
	local shouldSpectate = (phase == "EnPartida") and isEliminated and (not lobbyGui.Enabled)

	if shouldSpectate then
		local alive = getAliveCars()
		if #alive > 0 then
			spectatorGui.Enabled = true
			wasSpectating = true
			if spectateIndex < 1 then
				spectateIndex = #alive
			elseif spectateIndex > #alive then
				spectateIndex = 1
			end
			local target = alive[spectateIndex]
			local chassis = target.PrimaryPart
			local camera = Workspace.CurrentCamera
			if chassis and camera then
				camera.CameraType = Enum.CameraType.Scriptable
				local owner = (target:GetAttribute("OwnerName") :: string?) or target.Name
				local hp = math.max(0, math.ceil((target:GetAttribute("Health") :: number?) or 0))
				specLabel.Text = string.format("%s: %s (%d HP)", I18n.T("SPECTATING"), owner, hp)
				local desiredPos = chassis.Position - chassis.CFrame.LookVector * 28 + Vector3.new(0, 12, 0)
				camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(desiredPos, chassis.Position + Vector3.new(0, 3, 0)), math.clamp(dt * 8, 0, 1))
			end
		else
			spectatorGui.Enabled = false
		end
	else
		spectatorGui.Enabled = false
		if wasSpectating then
			wasSpectating = false
			local camera = Workspace.CurrentCamera
			if camera and not isSeated then
				camera.CameraType = Enum.CameraType.Custom
			end
		end
	end
end)
