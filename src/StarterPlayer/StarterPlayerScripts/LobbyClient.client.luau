--!strict
-- StarterPlayer/StarterPlayerScripts/LobbyClient.client.luau
-- Lobby estilo Roblox (salas de 2-6 jugadores, selector 3D de vehículo, arena, 3 modos, bots opcionales + dificultad)
-- y Modo Espectador automático para "Último en Pie" o jugadores que entran a mitad de partida.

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

-- Listas ordenadas de vehículos y arenas
local VEHICLE_IDS: { string } = {}
for id, cfg in pairs(Config.VEHICLE_TYPES) do
	if cfg.Enabled then
		table.insert(VEHICLE_IDS, id)
	end
end
table.sort(VEHICLE_IDS)

local ARENA_IDS: { string } = {}
for id in pairs(Config.ARENAS) do
	table.insert(ARENA_IDS, id)
end
table.sort(ARENA_IDS)

local MODE_ORDER = { "FFA", "TeamDeathmatch", "LastCarStanding" }
local DIFF_ORDER = { "Easy", "Medium", "Hard" }

-- Estado local del Lobby y Creación de Sala
local selectedVehicleIdx = math.max(1, table.find(VEHICLE_IDS, "Rattler") or 1)
local draftMode = "FFA"
local draftArenaIdx = math.max(1, table.find(ARENA_IDS, "GhostTown") or 1)
local draftMaxPlayers = 6
local draftFillBots = true
local draftDifficulty = "Medium"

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

local function makeStroke(parent: Instance, color: Color3, thickness: number?, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 1.5
	s.Transparency = transparency or 0.35
	s.Parent = parent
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
backdrop.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
backdrop.BackgroundTransparency = 0.25
backdrop.Parent = lobbyGui

-- Botón invisible Modal para liberar el cursor en el Lobby
local modalBtn = Instance.new("TextButton")
modalBtn.Size = UDim2.new(0, 0, 0, 0)
modalBtn.BackgroundTransparency = 1
modalBtn.Text = ""
modalBtn.Modal = true
modalBtn.Parent = backdrop

local mainCard = Instance.new("Frame")
mainCard.Name = "MainLobbyCard"
mainCard.AnchorPoint = Vector2.new(0.5, 0.5)
mainCard.Position = UDim2.fromScale(0.5, 0.53)
mainCard.Size = UDim2.fromScale(0.94, 0.84)
mainCard.BackgroundColor3 = Color3.fromRGB(16, 19, 27)
mainCard.BackgroundTransparency = 0.04
mainCard.Parent = backdrop
makeCorner(mainCard, 14)
makeStroke(mainCard, Color3.fromRGB(245, 130, 35), 2, 0.25)

local sizeConstraint = Instance.new("UISizeConstraint")
sizeConstraint.MaxSize = Vector2.new(980, 560)
sizeConstraint.Parent = mainCard

-- Encabezado del Lobby
local header = Instance.new("Frame")
header.Size = UDim2.new(1, -24, 0, 42)
header.Position = UDim2.new(0, 12, 0, 8)
header.BackgroundTransparency = 1
header.Parent = mainCard

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, 0, 1, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Font = Enum.Font.GothamBlack
titleLbl.TextColor3 = Color3.fromRGB(255, 210, 75)
titleLbl.TextScaled = true
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Text = I18n.T("LOBBY_TITLE")
titleLbl.Parent = header

-- ==========================================
-- PANEL IZQUIERDO: SELECTOR 3D DE VEHÍCULO
-- ==========================================
local leftPanel = Instance.new("Frame")
leftPanel.Name = "VehiclePanel"
leftPanel.Size = UDim2.new(0.40, -14, 1, -64)
leftPanel.Position = UDim2.new(0, 12, 0, 52)
leftPanel.BackgroundColor3 = Color3.fromRGB(22, 26, 36)
leftPanel.Parent = mainCard
makeCorner(leftPanel, 10)
makeStroke(leftPanel, Color3.fromRGB(85, 100, 135), 1.2, 0.5)

local viewport = Instance.new("ViewportFrame")
viewport.Size = UDim2.new(1, -16, 0.48, 0)
viewport.Position = UDim2.new(0, 8, 0, 8)
viewport.BackgroundColor3 = Color3.fromRGB(14, 17, 24)
viewport.Ambient = Color3.fromRGB(190, 200, 220)
viewport.LightColor = Color3.fromRGB(255, 250, 235)
viewport.LightDirection = Vector3.new(-1, -1.2, -1)
viewport.Parent = leftPanel
makeCorner(viewport, 8)

local worldModel = Instance.new("WorldModel")
worldModel.Parent = viewport

local vpCam = Instance.new("Camera")
vpCam.FieldOfView = 45
vpCam.Parent = viewport
viewport.CurrentCamera = vpCam

local previewCar: Model? = nil
local previewAngle = 0
local previewCenter = Vector3.new(0, 1.0, 0)
local previewDist = 22

local factionBadge = Instance.new("TextLabel")
factionBadge.Size = UDim2.new(1, -20, 0, 20)
factionBadge.Position = UDim2.new(0, 10, 0.50, 6)
factionBadge.BackgroundColor3 = Color3.fromRGB(40, 75, 130)
factionBadge.Font = Enum.Font.GothamBold
factionBadge.TextColor3 = Color3.fromRGB(255, 255, 255)
factionBadge.TextScaled = true
factionBadge.Text = "VIGILANTES"
factionBadge.Parent = leftPanel
makeCorner(factionBadge, 5)

local vehNameLbl = Instance.new("TextLabel")
vehNameLbl.Size = UDim2.new(1, -92, 0, 30)
vehNameLbl.Position = UDim2.new(0, 46, 0.56, 4)
vehNameLbl.BackgroundTransparency = 1
vehNameLbl.Font = Enum.Font.GothamBlack
vehNameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
vehNameLbl.TextScaled = true
vehNameLbl.Text = "RATTLER"
vehNameLbl.Parent = leftPanel

local prevVehBtn = Instance.new("TextButton")
prevVehBtn.Size = UDim2.new(0, 34, 0, 30)
prevVehBtn.Position = UDim2.new(0, 8, 0.56, 4)
prevVehBtn.BackgroundColor3 = Color3.fromRGB(38, 46, 66)
prevVehBtn.Font = Enum.Font.GothamBlack
prevVehBtn.TextColor3 = Color3.fromRGB(255, 215, 95)
prevVehBtn.TextSize = 16
prevVehBtn.Text = "<"
prevVehBtn.Parent = leftPanel
makeCorner(prevVehBtn, 6)

local nextVehBtn = Instance.new("TextButton")
nextVehBtn.Size = UDim2.new(0, 34, 0, 30)
nextVehBtn.Position = UDim2.new(1, -42, 0.56, 4)
nextVehBtn.BackgroundColor3 = Color3.fromRGB(38, 46, 66)
nextVehBtn.Font = Enum.Font.GothamBlack
nextVehBtn.TextColor3 = Color3.fromRGB(255, 215, 95)
nextVehBtn.TextSize = 16
nextVehBtn.Text = ">"
nextVehBtn.Parent = leftPanel
makeCorner(nextVehBtn, 6)

local specialLbl = Instance.new("TextLabel")
specialLbl.Size = UDim2.new(1, -16, 0, 20)
specialLbl.Position = UDim2.new(0, 8, 0.64, 4)
specialLbl.BackgroundTransparency = 1
specialLbl.Font = Enum.Font.GothamBold
specialLbl.TextColor3 = Color3.fromRGB(120, 245, 130)
specialLbl.TextScaled = true
specialLbl.Text = "ESPECIAL"
specialLbl.Parent = leftPanel

local function createStatRow(yScale: number, labelText: string, barColor: Color3): Frame
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -16, 0, 18)
	row.Position = UDim2.new(0, 8, yScale, 0)
	row.BackgroundTransparency = 1
	row.Parent = leftPanel

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.38, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextColor3 = Color3.fromRGB(190, 200, 220)
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextScaled = true
	lbl.Text = labelText
	lbl.Parent = row

	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(0.60, 0, 0.65, 0)
	bg.Position = UDim2.new(0.40, 0, 0.175, 0)
	bg.BackgroundColor3 = Color3.fromRGB(36, 42, 56)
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

local spdFill = createStatRow(0.73, I18n.T("STAT_SPEED"), Color3.fromRGB(65, 195, 255))
local armFill = createStatRow(0.81, I18n.T("STAT_ARMOR"), Color3.fromRGB(90, 225, 115))
local spcFill = createStatRow(0.89, I18n.T("STAT_SPECIAL"), Color3.fromRGB(255, 165, 50))

local function refreshVehiclePreview()
	local vId = VEHICLE_IDS[selectedVehicleIdx]
	local vCfg = Config.VEHICLE_TYPES[vId]
	if not vCfg then
		return
	end
	local faction = CampaignData.GetFactionForVehicle(vId)
	factionBadge.Text = string.upper(faction.Name)
	factionBadge.BackgroundColor3 = faction.Color
	vehNameLbl.Text = string.upper(vCfg.DisplayName)
	specialLbl.Text = "★ " .. string.upper(vCfg.SpecialName)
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
-- PANEL DERECHO: BROWSER / CREAR / SALA DE ESPERA
-- ==========================================
local rightPanel = Instance.new("Frame")
rightPanel.Name = "RoomsPanel"
rightPanel.Size = UDim2.new(0.60, -14, 1, -64)
rightPanel.Position = UDim2.new(0.40, 2, 0, 52)
rightPanel.BackgroundColor3 = Color3.fromRGB(22, 26, 36)
rightPanel.Parent = mainCard
makeCorner(rightPanel, 10)
makeStroke(rightPanel, Color3.fromRGB(85, 100, 135), 1.2, 0.5)

-- Vista 1: Lista de Salas + Crear Partida
local browserView = Instance.new("Frame")
browserView.Size = UDim2.fromScale(1, 1)
browserView.BackgroundTransparency = 1
browserView.Parent = rightPanel

local roomsHeader = Instance.new("TextLabel")
roomsHeader.Size = UDim2.new(1, -20, 0, 24)
roomsHeader.Position = UDim2.new(0, 10, 0, 8)
roomsHeader.BackgroundTransparency = 1
roomsHeader.Font = Enum.Font.GothamBlack
roomsHeader.TextColor3 = Color3.fromRGB(165, 205, 255)
roomsHeader.TextXAlignment = Enum.TextXAlignment.Left
roomsHeader.TextSize = 14
roomsHeader.Text = I18n.T("ACTIVE_ROOMS")
roomsHeader.Parent = browserView

local roomsScroll = Instance.new("ScrollingFrame")
roomsScroll.Size = UDim2.new(1, -20, 0.36, 0)
roomsScroll.Position = UDim2.new(0, 10, 0, 34)
roomsScroll.BackgroundColor3 = Color3.fromRGB(14, 17, 25)
roomsScroll.BorderSizePixel = 0
roomsScroll.ScrollBarThickness = 5
roomsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
roomsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
roomsScroll.Parent = browserView
makeCorner(roomsScroll, 8)

local roomsListLayout = Instance.new("UIListLayout")
roomsListLayout.Padding = UDim.new(0, 6)
roomsListLayout.Parent = roomsScroll

local roomsPadding = Instance.new("UIPadding")
roomsPadding.PaddingTop = UDim.new(0, 6)
roomsPadding.PaddingLeft = UDim.new(0, 6)
roomsPadding.PaddingRight = UDim.new(0, 6)
roomsPadding.PaddingBottom = UDim.new(0, 6)
roomsPadding.Parent = roomsScroll

local createBox = Instance.new("Frame")
createBox.Size = UDim2.new(1, -20, 0.56, -42)
createBox.Position = UDim2.new(0, 10, 0.44, 0)
createBox.BackgroundColor3 = Color3.fromRGB(17, 21, 30)
createBox.Parent = browserView
makeCorner(createBox, 8)
makeStroke(createBox, Color3.fromRGB(245, 130, 35), 1, 0.5)

local createTitle = Instance.new("TextLabel")
createTitle.Size = UDim2.new(1, -16, 0, 22)
createTitle.Position = UDim2.new(0, 8, 0, 6)
createTitle.BackgroundTransparency = 1
createTitle.Font = Enum.Font.GothamBlack
createTitle.TextColor3 = Color3.fromRGB(255, 200, 90)
createTitle.TextXAlignment = Enum.TextXAlignment.Left
createTitle.TextSize = 13
createTitle.Text = I18n.T("CREATE_MATCH")
createTitle.Parent = createBox

-- Helper para crear fila de pills
local modeBtns: { [string]: TextButton } = {}
local modeRow = Instance.new("Frame")
modeRow.Size = UDim2.new(1, -16, 0, 30)
modeRow.Position = UDim2.new(0, 8, 0, 32)
modeRow.BackgroundTransparency = 1
modeRow.Parent = createBox

for i, mId in ipairs(MODE_ORDER) do
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0.32, 0, 1, 0)
	btn.Position = UDim2.new((i - 1) * 0.34, 0, 0, 0)
	btn.BackgroundColor3 = Color3.fromRGB(36, 42, 58)
	btn.Font = Enum.Font.GothamBold
	btn.TextColor3 = Color3.fromRGB(225, 230, 240)
	btn.TextScaled = true
	btn.Text = getModeLabel(mId)
	btn.Parent = modeRow
	makeCorner(btn, 6)
	modeBtns[mId] = btn
end

-- Fila Arena
local arenaRow = Instance.new("Frame")
arenaRow.Size = UDim2.new(1, -16, 0, 30)
arenaRow.Position = UDim2.new(0, 8, 0, 68)
arenaRow.BackgroundColor3 = Color3.fromRGB(26, 32, 46)
arenaRow.Parent = createBox
makeCorner(arenaRow, 6)

local prevArenaBtn = Instance.new("TextButton")
prevArenaBtn.Size = UDim2.new(0, 34, 1, 0)
prevArenaBtn.BackgroundColor3 = Color3.fromRGB(38, 46, 66)
prevArenaBtn.Font = Enum.Font.GothamBlack
prevArenaBtn.TextColor3 = Color3.fromRGB(255, 215, 95)
prevArenaBtn.Text = "<"
prevArenaBtn.TextSize = 15
prevArenaBtn.Parent = arenaRow
makeCorner(prevArenaBtn, 6)

local arenaNameLbl = Instance.new("TextLabel")
arenaNameLbl.Size = UDim2.new(1, -76, 1, 0)
arenaNameLbl.Position = UDim2.new(0, 38, 0, 0)
arenaNameLbl.BackgroundTransparency = 1
arenaNameLbl.Font = Enum.Font.GothamBold
arenaNameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
arenaNameLbl.TextScaled = true
arenaNameLbl.Text = getArenaDisplayName(ARENA_IDS[draftArenaIdx])
arenaNameLbl.Parent = arenaRow

local nextArenaBtn = Instance.new("TextButton")
nextArenaBtn.Size = UDim2.new(0, 34, 1, 0)
nextArenaBtn.Position = UDim2.new(1, -34, 0, 0)
nextArenaBtn.BackgroundColor3 = Color3.fromRGB(38, 46, 66)
nextArenaBtn.Font = Enum.Font.GothamBlack
nextArenaBtn.TextColor3 = Color3.fromRGB(255, 215, 95)
nextArenaBtn.Text = ">"
nextArenaBtn.TextSize = 15
nextArenaBtn.Parent = arenaRow
makeCorner(nextArenaBtn, 6)

-- Fila Cupo (2-6 jugadores)
local capRow = Instance.new("Frame")
capRow.Size = UDim2.new(1, -16, 0, 28)
capRow.Position = UDim2.new(0, 8, 0, 104)
capRow.BackgroundTransparency = 1
capRow.Parent = createBox

local capLbl = Instance.new("TextLabel")
capLbl.Size = UDim2.new(0.28, 0, 1, 0)
capLbl.BackgroundTransparency = 1
capLbl.Font = Enum.Font.GothamBold
capLbl.TextColor3 = Color3.fromRGB(190, 200, 220)
capLbl.TextXAlignment = Enum.TextXAlignment.Left
capLbl.TextScaled = true
capLbl.Text = I18n.T("MAX_PLAYERS") .. ":"
capLbl.Parent = capRow

local capBtns: { [number]: TextButton } = {}
for n = 2, 6 do
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0.13, 0, 1, 0)
	btn.Position = UDim2.new(0.29 + (n - 2) * 0.142, 0, 0, 0)
	btn.BackgroundColor3 = Color3.fromRGB(36, 42, 58)
	btn.Font = Enum.Font.GothamBlack
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.TextSize = 13
	btn.Text = tostring(n)
	btn.Parent = capRow
	makeCorner(btn, 6)
	capBtns[n] = btn
end

-- Fila Bots + Dificultad
local botsRow = Instance.new("Frame")
botsRow.Size = UDim2.new(1, -16, 0, 30)
botsRow.Position = UDim2.new(0, 8, 0, 138)
botsRow.BackgroundTransparency = 1
botsRow.Parent = createBox

local botsToggleBtn = Instance.new("TextButton")
botsToggleBtn.Size = UDim2.new(0.28, 0, 1, 0)
botsToggleBtn.BackgroundColor3 = Color3.fromRGB(45, 135, 70)
botsToggleBtn.Font = Enum.Font.GothamBold
botsToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
botsToggleBtn.TextScaled = true
botsToggleBtn.Text = I18n.T("BOTS_ON")
botsToggleBtn.Parent = botsRow
makeCorner(botsToggleBtn, 6)

local diffBtns: { [string]: TextButton } = {}
for i, dId in ipairs(DIFF_ORDER) do
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0.22, 0, 1, 0)
	btn.Position = UDim2.new(0.31 + (i - 1) * 0.23, 0, 0, 0)
	btn.BackgroundColor3 = Color3.fromRGB(36, 42, 58)
	btn.Font = Enum.Font.GothamBold
	btn.TextColor3 = Color3.fromRGB(220, 225, 235)
	btn.TextScaled = true
	btn.Text = getDiffLabel(dId)
	btn.Parent = botsRow
	makeCorner(btn, 6)
	diffBtns[dId] = btn
end

local createRoomBtn = Instance.new("TextButton")
createRoomBtn.Size = UDim2.new(1, -16, 0, 38)
createRoomBtn.Position = UDim2.new(0, 8, 1, -46)
createRoomBtn.BackgroundColor3 = Color3.fromRGB(235, 115, 30)
createRoomBtn.Font = Enum.Font.GothamBlack
createRoomBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
createRoomBtn.TextSize = 15
createRoomBtn.Text = I18n.T("CREATE_ROOM")
createRoomBtn.Parent = createBox
makeCorner(createRoomBtn, 8)

local function refreshDraftControls()
	for mId, btn in pairs(modeBtns) do
		btn.BackgroundColor3 = if mId == draftMode then Color3.fromRGB(235, 115, 30) else Color3.fromRGB(36, 42, 58)
	end
	local arenaId = ARENA_IDS[draftArenaIdx]
	local aCfg = Config.ARENAS[arenaId]
	arenaNameLbl.Text = if aCfg then (aCfg.DisplayName .. " (" .. aCfg.Location .. ")") else arenaId
	for n, btn in pairs(capBtns) do
		btn.BackgroundColor3 = if n == draftMaxPlayers then Color3.fromRGB(55, 145, 240) else Color3.fromRGB(36, 42, 58)
	end
	botsToggleBtn.Text = if draftFillBots then I18n.T("BOTS_ON") else I18n.T("BOTS_OFF")
	botsToggleBtn.BackgroundColor3 = if draftFillBots then Color3.fromRGB(45, 145, 75) else Color3.fromRGB(95, 48, 48)
	for dId, btn in pairs(diffBtns) do
		btn.BackgroundColor3 = if dId == draftDifficulty then Color3.fromRGB(205, 145, 35) else Color3.fromRGB(36, 42, 58)
		btn.TextTransparency = if draftFillBots then 0 else 0.45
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

-- Vista 2: Sala de Espera (cuando el jugador está dentro de una sala)
local waitingView = Instance.new("Frame")
waitingView.Size = UDim2.fromScale(1, 1)
waitingView.BackgroundTransparency = 1
waitingView.Visible = false
waitingView.Parent = rightPanel

local waitTitle = Instance.new("TextLabel")
waitTitle.Size = UDim2.new(1, -20, 0, 28)
waitTitle.Position = UDim2.new(0, 10, 0, 8)
waitTitle.BackgroundTransparency = 1
waitTitle.Font = Enum.Font.GothamBlack
waitTitle.TextColor3 = Color3.fromRGB(255, 210, 75)
waitTitle.TextXAlignment = Enum.TextXAlignment.Left
waitTitle.TextScaled = true
waitTitle.Text = I18n.T("WAITING_ROOM")
waitTitle.Parent = waitingView

local waitInfo = Instance.new("TextLabel")
waitInfo.Size = UDim2.new(1, -20, 0, 22)
waitInfo.Position = UDim2.new(0, 10, 0, 36)
waitInfo.BackgroundTransparency = 1
waitInfo.Font = Enum.Font.GothamBold
waitInfo.TextColor3 = Color3.fromRGB(180, 210, 255)
waitInfo.TextXAlignment = Enum.TextXAlignment.Left
waitInfo.TextScaled = true
waitInfo.Text = ""
waitInfo.Parent = waitingView

-- Controles rápidos para el Host dentro de la sala
local hostControls = Instance.new("Frame")
hostControls.Size = UDim2.new(1, -20, 0, 34)
hostControls.Position = UDim2.new(0, 10, 0, 62)
hostControls.BackgroundTransparency = 1
hostControls.Parent = waitingView

local hostModeBtn = Instance.new("TextButton")
hostModeBtn.Size = UDim2.new(0.24, 0, 1, 0)
hostModeBtn.BackgroundColor3 = Color3.fromRGB(40, 50, 70)
hostModeBtn.Font = Enum.Font.GothamBold
hostModeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
hostModeBtn.TextScaled = true
hostModeBtn.Text = "Modo"
hostModeBtn.Parent = hostControls
makeCorner(hostModeBtn, 6)

local hostArenaBtn = Instance.new("TextButton")
hostArenaBtn.Size = UDim2.new(0.24, 0, 1, 0)
hostArenaBtn.Position = UDim2.new(0.255, 0, 0, 0)
hostArenaBtn.BackgroundColor3 = Color3.fromRGB(40, 50, 70)
hostArenaBtn.Font = Enum.Font.GothamBold
hostArenaBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
hostArenaBtn.TextScaled = true
hostArenaBtn.Text = "Arena"
hostArenaBtn.Parent = hostControls
makeCorner(hostArenaBtn, 6)

local hostCapBtn = Instance.new("TextButton")
hostCapBtn.Size = UDim2.new(0.14, 0, 1, 0)
hostCapBtn.Position = UDim2.new(0.51, 0, 0, 0)
hostCapBtn.BackgroundColor3 = Color3.fromRGB(45, 95, 165)
hostCapBtn.Font = Enum.Font.GothamBold
hostCapBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
hostCapBtn.TextScaled = true
hostCapBtn.Text = "6"
hostCapBtn.Parent = hostControls
makeCorner(hostCapBtn, 6)

local hostBotsBtn = Instance.new("TextButton")
hostBotsBtn.Size = UDim2.new(0.17, 0, 1, 0)
hostBotsBtn.Position = UDim2.new(0.665, 0, 0, 0)
hostBotsBtn.BackgroundColor3 = Color3.fromRGB(45, 145, 75)
hostBotsBtn.Font = Enum.Font.GothamBold
hostBotsBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
hostBotsBtn.TextScaled = true
hostBotsBtn.Text = "Bots"
hostBotsBtn.Parent = hostControls
makeCorner(hostBotsBtn, 6)

local hostDiffBtn = Instance.new("TextButton")
hostDiffBtn.Size = UDim2.new(0.15, 0, 1, 0)
hostDiffBtn.Position = UDim2.new(0.85, 0, 0, 0)
hostDiffBtn.BackgroundColor3 = Color3.fromRGB(205, 145, 35)
hostDiffBtn.Font = Enum.Font.GothamBold
hostDiffBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
hostDiffBtn.TextScaled = true
hostDiffBtn.Text = "Medio"
hostDiffBtn.Parent = hostControls
makeCorner(hostDiffBtn, 6)

hostModeBtn.MouseButton1Click:Connect(function()
	local room = getMyRoom()
	if not room or room.HostUserId ~= player.UserId then return end
	local idx = table.find(MODE_ORDER, room.Mode) or 1
	local nextMode = MODE_ORDER[(idx % #MODE_ORDER) + 1]
	lobbyActionRemote:FireServer("UpdateRoom", { Mode = nextMode })
end)

hostArenaBtn.MouseButton1Click:Connect(function()
	local room = getMyRoom()
	if not room or room.HostUserId ~= player.UserId then return end
	local idx = table.find(ARENA_IDS, room.ArenaId) or 1
	local nextArena = ARENA_IDS[(idx % #ARENA_IDS) + 1]
	lobbyActionRemote:FireServer("UpdateRoom", { ArenaId = nextArena })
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
	local nextDiff = DIFF_ORDER[(idx % #DIFF_ORDER) + 1]
	lobbyActionRemote:FireServer("UpdateRoom", { BotDifficulty = nextDiff })
end)

local membersScroll = Instance.new("ScrollingFrame")
membersScroll.Size = UDim2.new(1, -20, 1, -196)
membersScroll.Position = UDim2.new(0, 10, 0, 104)
membersScroll.BackgroundColor3 = Color3.fromRGB(14, 17, 25)
membersScroll.BorderSizePixel = 0
membersScroll.ScrollBarThickness = 5
membersScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
membersScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
membersScroll.Parent = waitingView
makeCorner(membersScroll, 8)

local membersLayout = Instance.new("UIListLayout")
membersLayout.Padding = UDim.new(0, 5)
membersLayout.Parent = membersScroll

local membersPad = Instance.new("UIPadding")
membersPad.PaddingTop = UDim.new(0, 6)
membersPad.PaddingLeft = UDim.new(0, 6)
membersPad.PaddingRight = UDim.new(0, 6)
membersPad.PaddingBottom = UDim.new(0, 6)
membersPad.Parent = membersScroll

-- Selector de equipo (solo visible en TeamDeathmatch)
local teamRow = Instance.new("Frame")
teamRow.Size = UDim2.new(1, -20, 0, 32)
teamRow.Position = UDim2.new(0, 10, 1, -86)
teamRow.BackgroundTransparency = 1
teamRow.Visible = false
teamRow.Parent = waitingView

local joinVigBtn = Instance.new("TextButton")
joinVigBtn.Size = UDim2.new(0.49, 0, 1, 0)
joinVigBtn.BackgroundColor3 = Config.TEAMS.Vigilantes.Color
joinVigBtn.Font = Enum.Font.GothamBlack
joinVigBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
joinVigBtn.TextSize = 13
joinVigBtn.Text = string.upper(I18n.T("TEAM_Vigilantes"))
joinVigBtn.Parent = teamRow
makeCorner(joinVigBtn, 6)

local joinCoyBtn = Instance.new("TextButton")
joinCoyBtn.Size = UDim2.new(0.49, 0, 1, 0)
joinCoyBtn.Position = UDim2.new(0.51, 0, 0, 0)
joinCoyBtn.BackgroundColor3 = Config.TEAMS.Coyotes.Color
joinCoyBtn.Font = Enum.Font.GothamBlack
joinCoyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
joinCoyBtn.TextSize = 13
joinCoyBtn.Text = string.upper(I18n.T("TEAM_Coyotes"))
joinCoyBtn.Parent = teamRow
makeCorner(joinCoyBtn, 6)

joinVigBtn.MouseButton1Click:Connect(function()
	lobbyActionRemote:FireServer("SetTeam", { Team = "Vigilantes" })
end)

joinCoyBtn.MouseButton1Click:Connect(function()
	lobbyActionRemote:FireServer("SetTeam", { Team = "Coyotes" })
end)

-- Footer: Salir / Listo / Iniciar Partida
local leaveBtn = Instance.new("TextButton")
leaveBtn.Size = UDim2.new(0.30, 0, 0, 38)
leaveBtn.Position = UDim2.new(0, 10, 1, -46)
leaveBtn.BackgroundColor3 = Color3.fromRGB(130, 48, 48)
leaveBtn.Font = Enum.Font.GothamBlack
leaveBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
leaveBtn.TextSize = 14
leaveBtn.Text = I18n.T("LEAVE_ROOM")
leaveBtn.Parent = waitingView
makeCorner(leaveBtn, 8)

local primaryActionBtn = Instance.new("TextButton")
primaryActionBtn.Size = UDim2.new(0.66, -10, 0, 38)
primaryActionBtn.Position = UDim2.new(0.34, 0, 1, -46)
primaryActionBtn.BackgroundColor3 = Color3.fromRGB(50, 180, 85)
primaryActionBtn.Font = Enum.Font.GothamBlack
primaryActionBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
primaryActionBtn.TextSize = 15
primaryActionBtn.Text = I18n.T("START_MATCH")
primaryActionBtn.Parent = waitingView
makeCorner(primaryActionBtn, 8)

leaveBtn.MouseButton1Click:Connect(function()
	lobbyActionRemote:FireServer("LeaveRoom")
end)

primaryActionBtn.MouseButton1Click:Connect(function()
	local room = getMyRoom()
	if not room then
		return
	end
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
countdownLabel.TextColor3 = Color3.fromRGB(255, 215, 70)
countdownLabel.TextScaled = true
countdownLabel.Text = "3"
countdownLabel.ZIndex = 21
countdownLabel.Parent = countdownOverlay

-- Banner de notificaciones (toast)
local toastLabel = Instance.new("TextLabel")
toastLabel.Size = UDim2.new(0, 440, 0, 38)
toastLabel.Position = UDim2.new(0.5, -220, 0.08, 0)
toastLabel.BackgroundColor3 = Color3.fromRGB(165, 55, 35)
toastLabel.BackgroundTransparency = 0.1
toastLabel.Font = Enum.Font.GothamBold
toastLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
toastLabel.TextScaled = true
toastLabel.Visible = false
toastLabel.ZIndex = 30
toastLabel.Parent = lobbyGui
makeCorner(toastLabel, 8)

matchNotificationRemote.OnClientEvent:Connect(function(msg: string)
	toastLabel.Text = "  " .. tostring(msg) .. "  "
	toastLabel.Visible = true
	task.delay(3.5, function()
		if toastLabel.Text == "  " .. tostring(msg) .. "  " then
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
specBar.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
specBar.BackgroundTransparency = 0.12
specBar.Parent = spectatorGui
makeCorner(specBar, 10)
makeStroke(specBar, Color3.fromRGB(245, 130, 35), 1.5, 0.3)

local specPrevBtn = Instance.new("TextButton")
specPrevBtn.Size = UDim2.new(0, 74, 1, -10)
specPrevBtn.Position = UDim2.new(0, 5, 0, 5)
specPrevBtn.BackgroundColor3 = Color3.fromRGB(36, 44, 62)
specPrevBtn.Font = Enum.Font.GothamBlack
specPrevBtn.TextColor3 = Color3.fromRGB(255, 215, 90)
specPrevBtn.TextSize = 12
specPrevBtn.Text = I18n.T("PREV")
specPrevBtn.Parent = specBar
makeCorner(specPrevBtn, 6)

local specLabel = Instance.new("TextLabel")
specLabel.Size = UDim2.new(1, -166, 1, 0)
specLabel.Position = UDim2.new(0, 83, 0, 0)
specLabel.BackgroundTransparency = 1
specLabel.Font = Enum.Font.GothamBlack
specLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
specLabel.TextScaled = true
specLabel.Text = I18n.T("SPECTATING")
specLabel.Parent = specBar

local specNextBtn = Instance.new("TextButton")
specNextBtn.Size = UDim2.new(0, 74, 1, -10)
specNextBtn.Position = UDim2.new(1, -79, 0, 5)
specNextBtn.BackgroundColor3 = Color3.fromRGB(36, 44, 62)
specNextBtn.Font = Enum.Font.GothamBlack
specNextBtn.TextColor3 = Color3.fromRGB(255, 215, 90)
specNextBtn.TextSize = 12
specNextBtn.Text = I18n.T("NEXT")
specNextBtn.Parent = specBar
makeCorner(specNextBtn, 6)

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

	local myRoom, myMember = getMyRoom()
	if myRoom and myMember then
		browserView.Visible = false
		waitingView.Visible = true

		local isHost = myRoom.HostUserId == player.UserId
		local modeLabel = getModeLabel(myRoom.Mode)
		local botsDesc = if myRoom.FillBots then (I18n.T("BOTS_ON") .. " (" .. getDiffLabel(myRoom.BotDifficulty) .. ")") else I18n.T("BOTS_OFF")
		waitTitle.Text = string.format("%s — %s", string.upper(I18n.T("WAITING_ROOM")), myRoom.HostName)
		waitInfo.Text = string.format("%s  |  %s  |  %d/%d  |  %s", modeLabel, getArenaDisplayName(myRoom.ArenaId), #myRoom.Members, myRoom.MaxPlayers, botsDesc)

		hostControls.Visible = isHost
		if isHost then
			hostModeBtn.Text = modeLabel
			hostArenaBtn.Text = getArenaDisplayName(myRoom.ArenaId)
			hostCapBtn.Text = string.format("%d J", myRoom.MaxPlayers)
			hostBotsBtn.Text = if myRoom.FillBots then I18n.T("BOTS_ON") else I18n.T("BOTS_OFF")
			hostBotsBtn.BackgroundColor3 = if myRoom.FillBots then Color3.fromRGB(45, 145, 75) else Color3.fromRGB(95, 48, 48)
			hostDiffBtn.Text = getDiffLabel(myRoom.BotDifficulty)
		end

		teamRow.Visible = (myRoom.Mode == "TeamDeathmatch")

		for _, child in ipairs(membersScroll:GetChildren()) do
			if child:IsA("Frame") or child:IsA("TextLabel") then
				child:Destroy()
			end
		end

		for _, m in ipairs(myRoom.Members) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 32)
			row.BackgroundColor3 = Color3.fromRGB(28, 34, 48)
			row.Parent = membersScroll
			makeCorner(row, 6)

			local badgeColor = Color3.fromRGB(95, 110, 140)
			if myRoom.Mode == "TeamDeathmatch" and Config.TEAMS[m.Team] then
				badgeColor = Config.TEAMS[m.Team].Color
			end
			local bar = Instance.new("Frame")
			bar.Size = UDim2.new(0, 6, 1, -8)
			bar.Position = UDim2.new(0, 4, 0, 4)
			bar.BackgroundColor3 = badgeColor
			bar.BorderSizePixel = 0
			bar.Parent = row
			makeCorner(bar, 3)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(0.55, -16, 1, 0)
			nameLbl.Position = UDim2.new(0, 16, 0, 0)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = Enum.Font.GothamBold
			nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.TextScaled = true
			local tag = if m.UserId == myRoom.HostUserId then " [" .. I18n.T("HOST_TAG") .. "]" else ""
			nameLbl.Text = m.Name .. tag
			nameLbl.Parent = row

			local vehLbl = Instance.new("TextLabel")
			vehLbl.Size = UDim2.new(0.25, 0, 1, 0)
			vehLbl.Position = UDim2.new(0.55, 0, 0, 0)
			vehLbl.BackgroundTransparency = 1
			vehLbl.Font = Enum.Font.Gotham
			vehLbl.TextColor3 = Color3.fromRGB(190, 205, 230)
			vehLbl.TextScaled = true
			local vc = Config.VEHICLE_TYPES[m.VehicleId]
			vehLbl.Text = if vc then vc.DisplayName else m.VehicleId
			vehLbl.Parent = row

			local rdyLbl = Instance.new("TextLabel")
			rdyLbl.Size = UDim2.new(0.18, -6, 1, -8)
			rdyLbl.Position = UDim2.new(0.81, 0, 0, 4)
			rdyLbl.BackgroundColor3 = if m.Ready then Color3.fromRGB(45, 150, 75) else Color3.fromRGB(85, 65, 45)
			rdyLbl.Font = Enum.Font.GothamBold
			rdyLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
			rdyLbl.TextScaled = true
			rdyLbl.Text = if m.Ready then I18n.T("READY") else "..."
			rdyLbl.Parent = row
			makeCorner(rdyLbl, 4)
		end

		if myRoom.FillBots then
			local botSlots = math.max(0, myRoom.MaxPlayers - #myRoom.Members)
			for i = 1, botSlots do
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, 0, 0, 26)
				row.BackgroundColor3 = Color3.fromRGB(22, 26, 36)
				row.BackgroundTransparency = 0.25
				row.Parent = membersScroll
				makeCorner(row, 6)

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(1, -14, 1, 0)
				lbl.Position = UDim2.new(0, 10, 0, 0)
				lbl.BackgroundTransparency = 1
				lbl.Font = Enum.Font.Gotham
				lbl.TextColor3 = Color3.fromRGB(145, 155, 175)
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextSize = 12
				lbl.Text = string.format("%s #%d (%s)", I18n.T("BOT_SLOT"), i, getDiffLabel(myRoom.BotDifficulty))
				lbl.Parent = row
			end
		end

		if isHost then
			primaryActionBtn.Text = I18n.T("START_MATCH")
			primaryActionBtn.BackgroundColor3 = Color3.fromRGB(50, 185, 85)
		else
			primaryActionBtn.Text = if myMember.Ready then I18n.T("NOT_READY") else I18n.T("READY")
			primaryActionBtn.BackgroundColor3 = if myMember.Ready then Color3.fromRGB(190, 120, 35) else Color3.fromRGB(55, 145, 240)
		end
	else
		browserView.Visible = true
		waitingView.Visible = false

		for _, child in ipairs(roomsScroll:GetChildren()) do
			if child:IsA("Frame") or child:IsA("TextLabel") then
				child:Destroy()
			end
		end

		if #currentRooms == 0 then
			local empty = Instance.new("TextLabel")
			empty.Size = UDim2.new(1, 0, 0, 42)
			empty.BackgroundTransparency = 1
			empty.Font = Enum.Font.Gotham
			empty.TextColor3 = Color3.fromRGB(150, 165, 190)
			empty.TextSize = 13
			empty.Text = I18n.T("NO_ROOMS")
			empty.Parent = roomsScroll
		else
			for _, r in ipairs(currentRooms) do
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, 0, 0, 46)
				row.BackgroundColor3 = Color3.fromRGB(28, 34, 48)
				row.Parent = roomsScroll
				makeCorner(row, 6)

				local info = Instance.new("TextLabel")
				info.Size = UDim2.new(0.72, -10, 1, -6)
				info.Position = UDim2.new(0, 10, 0, 3)
				info.BackgroundTransparency = 1
				info.Font = Enum.Font.GothamBold
				info.TextColor3 = Color3.fromRGB(240, 245, 255)
				info.TextXAlignment = Enum.TextXAlignment.Left
				info.TextScaled = true
				local botTxt = if r.FillBots then ("Bots " .. getDiffLabel(r.BotDifficulty)) else "Sin Bots"
				info.Text = string.format("%s | %s | %s | %d/%d | %s", r.HostName, getModeLabel(r.Mode), getArenaDisplayName(r.ArenaId), #r.Members, r.MaxPlayers, botTxt)
				info.Parent = row

				local joinBtn = Instance.new("TextButton")
				joinBtn.Size = UDim2.new(0.24, -8, 1, -12)
				joinBtn.Position = UDim2.new(0.76, 0, 0, 6)
				joinBtn.BackgroundColor3 = if r.State == "Waiting" and #r.Members < r.MaxPlayers
					then Color3.fromRGB(50, 155, 245)
					else Color3.fromRGB(70, 75, 88)
				joinBtn.Font = Enum.Font.GothamBlack
				joinBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
				joinBtn.TextScaled = true
				joinBtn.Text = if r.State == "InMatch" then "EN CURSO" else I18n.T("JOIN_ROOM")
				joinBtn.Parent = row
				makeCorner(joinBtn, 6)

				if r.State == "Waiting" and #r.Members < r.MaxPlayers then
					joinBtn.MouseButton1Click:Connect(function()
						lobbyActionRemote:FireServer("JoinRoom", { RoomId = r.Id })
					end)
				end
			end
		end
	end
end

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
refreshVehiclePreview()
refreshDraftControls()
renderRooms()
updatePhaseUI()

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
	local shouldSpectate = (phase == "EnPartida") and (isEliminated or not isSeated) and (not lobbyGui.Enabled)

	if shouldSpectate and isEliminated then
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
