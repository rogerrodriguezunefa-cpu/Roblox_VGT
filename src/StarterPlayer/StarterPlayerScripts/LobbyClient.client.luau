--!strict
-- StarterPlayer/StarterPlayerScripts/LobbyClient.client.luau
-- Controlador cliente del Lobby 3D caminable "Parada Ruta 66" (estilo 99 Noches):
--   * Sin ventana bloqueante al aparecer: el jugador camina libremente por la plaza.
--   * Auto 3D del jugador exhibido girando en vivo sobre la plataforma física del Taller.
--   * Ventanas independientes por estación (ProximityPrompts + accesos rápidos):
--       1. Podio de Vehículos 3D
--       2. Puesto de Clases de Piloto (separado)
--       3. Taller Mecánico de Mejoras de Vehículo (separado)
--       4. Ruleta Radiactiva de Desafíos con animación y sonido
--       5. Surtidor Radiactivo (Packs de Monedas Rad con Robux)
--   * Barra inferior compacta cuando el jugador entra caminando a BAHÍA 1, 2 o 3.

local Debris = game:GetService("Debris")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local I18n = require(Shared:WaitForChild("I18n"))
local CampaignData = require(Shared:WaitForChild("CampaignData"))
local VehicleFactory = require(Shared:WaitForChild("VehicleFactory"))
local ProgressionConfig = require(Shared:WaitForChild("ProgressionConfig"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local lobbyActionRemote = Remotes:WaitForChild("LobbyAction") :: RemoteEvent
local matchNotificationRemote = Remotes:WaitForChild("MatchNotification") :: RemoteEvent
local progressionRemote = Remotes:WaitForChild("ProgressionRemote") :: RemoteEvent

local matchState = ReplicatedStorage:WaitForChild("MatchState")
local phaseVal = matchState:WaitForChild("Phase") :: StringValue
local timeLeftVal = matchState:WaitForChild("TimeLeft") :: IntValue
local activeRoomJsonVal = matchState:WaitForChild("ActiveRoomJson") :: StringValue

local vehicleMeshesFolder = ReplicatedStorage:WaitForChild("VehicleMeshes", 3)
local VEHICLE_IDS: { string } = VehicleFactory.GetAvailableVehicleIds()

local ARENA_IDS: { string } = {}
for _, aId in ipairs(Config.ARENA_ORDER) do
	if Config.ARENAS[aId] then
		table.insert(ARENA_IDS, aId)
	end
end

local MODE_ORDER = { "FFA", "TeamDeathmatch", "LastCarStanding" }
local DIFF_ORDER = { "Easy", "Medium", "Hard" }

local PALETTE = {
	BgDark = Color3.fromRGB(14, 18, 26),
	Panel = Color3.fromRGB(22, 27, 38),
	Card = Color3.fromRGB(29, 36, 50),
	Inset = Color3.fromRGB(12, 15, 22),
	Control = Color3.fromRGB(38, 46, 64),
	Border = Color3.fromRGB(82, 96, 128),
	Accent = Color3.fromRGB(240, 122, 32),
	Gold = Color3.fromRGB(255, 210, 72),
	RadGreen = Color3.fromRGB(190, 248, 48),
	Blue = Color3.fromRGB(46, 138, 238),
	Green = Color3.fromRGB(46, 174, 86),
	Red = Color3.fromRGB(172, 54, 54),
	Amber = Color3.fromRGB(214, 148, 36),
	TextMain = Color3.fromRGB(246, 248, 255),
	TextSub = Color3.fromRGB(176, 188, 214),
	TextDim = Color3.fromRGB(126, 138, 162),
}

type VehicleUpgradeLevels = {
	Armor: number,
	Engine: number,
	Turbo: number,
	Cooling: number,
}

type ClientProfile = {
	RadCoins: number,
	UnlockedClasses: { [string]: boolean },
	EquippedClass: string,
	VehicleUpgrades: { [string]: VehicleUpgradeLevels },
	PendingChallengeId: string?,
}

type RoomMember = {
	UserId: number,
	Name: string,
	VehicleId: string,
	Team: string,
	Ready: boolean,
}

type RoomData = {
	Id: string,
	BayIndex: number?,
	AutoStartLeft: number?,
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

local profile: ClientProfile = {
	RadCoins = (player:GetAttribute("RadCoins") :: number?) or 25,
	UnlockedClasses = { Drifter = true },
	EquippedClass = "Drifter",
	VehicleUpgrades = {},
	PendingChallengeId = nil,
}

local selectedVehicleIdx = 1
local currentRooms: { RoomData } = {}
local activeModal: "None" | "Vehicles" | "Classes" | "Upgrades" | "Roulette" | "Robux" = "None"
local isSpinningRoulette = false

local function playUiTick(pitch: number, volume: number?)
	local s = Instance.new("Sound")
	s.SoundId = "rbxasset://sounds/volume_slider.ogg"
	s.PlaybackSpeed = pitch
	s.Volume = volume or 0.28
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 0.45)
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
	s.Thickness = thickness or 1.5
	s.Transparency = transparency or 0.35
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

local function styleTextBounds(obj: GuiObject, minSize: number, maxSize: number)
	local c = Instance.new("UITextSizeConstraint")
	c.MinTextSize = minSize
	c.MaxTextSize = maxSize
	c.Parent = obj
end

local function styleButton(btn: TextButton, maxTextSize: number?)
	btn.AutoButtonColor = true
	btn.TextScaled = true
	addPadding(btn, 8, 4)
	styleTextBounds(btn, 10, maxTextSize or 14)
end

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

local function getSelectedVehicleId(): string
	return VEHICLE_IDS[selectedVehicleIdx] or VEHICLE_IDS[1] or "Rattler"
end

local function getLevelsForVehicle(vId: string): VehicleUpgradeLevels
	return profile.VehicleUpgrades[vId] or { Armor = 0, Engine = 0, Turbo = 0, Cooling = 0 }
end

local function getModeLabel(modeId: string): string
	return I18n.T("MODE_" .. modeId)
end

local function getDiffLabel(diffId: string): string
	return I18n.T("DIFF_" .. diffId)
end

-- =========================================================================
-- EXHIBIDOR 3D FÍSICO EN LA PLATAFORMA GIRATORIA DEL TALLER (RUTA 66)
-- =========================================================================
local worldTurntableCar: Model? = nil
local worldTurntableVehicleId = ""
local worldTurntableAngle = 0
local worldTurntableOffsetY = 2.6

local function refreshWorldTurntableCar()
	local lobbyFolder = Workspace:FindFirstChild("Route66Lobby")
	local turntable = lobbyFolder and lobbyFolder:FindFirstChild("VehicleTurntable") :: BasePart?
	if not turntable or phaseVal.Value ~= "Lobby" then
		if worldTurntableCar then
			worldTurntableCar:Destroy()
			worldTurntableCar = nil
			worldTurntableVehicleId = ""
		end
		return
	end

	local vId = getSelectedVehicleId()
	if worldTurntableCar and worldTurntableCar.Parent and worldTurntableVehicleId == vId then
		return
	end

	if worldTurntableCar then
		worldTurntableCar:Destroy()
		worldTurntableCar = nil
	end

	local ok, car = pcall(function()
		return VehicleFactory.CreateCar({
			Name = "TurntableDisplay_" .. vId,
			CFrame = CFrame.new(turntable.Position + Vector3.new(0, 3.2, 0)),
			IsBot = false,
			VehicleType = vId,
		})
	end)
	if ok and car then
		for _, desc in ipairs(car:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.Anchored = true
				desc.CanCollide = false
				desc.CanQuery = false
				desc.CanTouch = false
			elseif desc:IsA("ProximityPrompt") or desc:IsA("VehicleSeat") then
				if desc:IsA("ProximityPrompt") then
					desc:Destroy()
				else
					(desc :: VehicleSeat).Disabled = true
				end
			end
		end
		local _, boxSize = car:GetBoundingBox()
		worldTurntableOffsetY = math.clamp(boxSize.Y * 0.46, 2.0, 4.6)
		car.Parent = lobbyFolder
		worldTurntableCar = car
		worldTurntableVehicleId = vId
	end
end

-- =========================================================================
-- SCREENGUI PRINCIPAL DEL LOBBY CAMINABLE (NO BLOQUEA LA CÁMARA)
-- =========================================================================
local lobbyGui = Instance.new("ScreenGui")
lobbyGui.Name = "V8_LobbyUI"
lobbyGui.ResetOnSpawn = false
lobbyGui.DisplayOrder = 10
lobbyGui.IgnoreGuiInset = false
lobbyGui.Enabled = (phaseVal.Value == "Lobby" or phaseVal.Value == "Countdown")
lobbyGui.Parent = playerGui

local isTouch = UserInputService.TouchEnabled

-- 1. HUD SUPERIOR COMPACTO DE RUTA 66 (Monedas Radiactivas + Accesos rápidos)
local hudBar = Instance.new("Frame")
hudBar.Name = "Route66TopHUD"
hudBar.Size = if isTouch then UDim2.new(1, -16, 0, 76) else UDim2.new(0, 650, 0, 50)
hudBar.Position = if isTouch then UDim2.new(0, 8, 0, 6) else UDim2.new(0, 14, 0, 10)
hudBar.BackgroundColor3 = PALETTE.BgDark
hudBar.BackgroundTransparency = 0.12
hudBar.Parent = lobbyGui
makeCorner(hudBar, 10)
makeStroke(hudBar, PALETTE.Border, 1.4, 0.35)

-- Contador de Monedas Radiactivas con icono vectorial + botón [+]
local coinPill = Instance.new("Frame")
coinPill.Size = if isTouch then UDim2.new(0, 152, 0, 34) else UDim2.new(0, 166, 0, 36)
coinPill.Position = UDim2.new(0, 8, 0, 7)
coinPill.BackgroundColor3 = PALETTE.Inset
coinPill.Parent = hudBar
makeCorner(coinPill, 8)
makeStroke(coinPill, PALETTE.RadGreen, 1.4, 0.25)

ProgressionConfig.CreateRadCoinIcon(coinPill, UDim2.new(0, 24, 0, 24), UDim2.new(0, 7, 0.5, 0), Vector2.new(0, 0.5))

local coinValueLbl = Instance.new("TextLabel")
coinValueLbl.Size = UDim2.new(1, -74, 1, 0)
coinValueLbl.Position = UDim2.new(0, 36, 0, 0)
coinValueLbl.BackgroundTransparency = 1
coinValueLbl.Font = Enum.Font.GothamBlack
coinValueLbl.TextColor3 = PALETTE.RadGreen
coinValueLbl.TextXAlignment = Enum.TextXAlignment.Left
coinValueLbl.TextScaled = true
coinValueLbl.Text = "25"
coinValueLbl.Parent = coinPill
styleTextBounds(coinValueLbl, 13, 18)

local addCoinsBtn = Instance.new("TextButton")
addCoinsBtn.Size = UDim2.new(0, 30, 0, 26)
addCoinsBtn.Position = UDim2.new(1, -34, 0.5, -13)
addCoinsBtn.BackgroundColor3 = PALETTE.Green
addCoinsBtn.Font = Enum.Font.GothamBlack
addCoinsBtn.TextColor3 = PALETTE.TextMain
addCoinsBtn.Text = "+"
addCoinsBtn.Parent = coinPill
makeCorner(addCoinsBtn, 6)
styleButton(addCoinsBtn, 16)

-- Botones rápidos de estación (para abrir también con clic/touch además de caminar en 3D)
local function makeQuickChip(xPos: number, yPos: number, width: number, color: Color3, text: string): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, width, 0, if isTouch then 30 else 36)
	b.Position = UDim2.new(0, xPos, 0, yPos)
	b.BackgroundColor3 = PALETTE.Control
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = PALETTE.TextMain
	b.Text = text
	b.Parent = hudBar
	makeCorner(b, 7)
	makeStroke(b, color, 1.3, 0.35)
	styleButton(b, 12)
	return b
end

local quickVehBtn = makeQuickChip(if isTouch then 166 else 182, 7, if isTouch then 118 else 118, PALETTE.Gold, "Auto: ---")
local quickClassBtn = makeQuickChip(if isTouch then 290 else 306, 7, if isTouch then 118 else 116, PALETTE.Blue, "Clase")
local quickUpgBtn = makeQuickChip(if isTouch then 8 else 428, if isTouch then 43 else 7, if isTouch then 135 else 102, PALETTE.Green, "Taller")
local quickRoulBtn = makeQuickChip(if isTouch then 150 else 536, if isTouch then 43 else 7, if isTouch then 160 else 106, PALETTE.RadGreen, "Ruleta")

-- Píldora debajo del HUD que recuerda el desafío activo para la próxima partida
local pendingChallengeBanner = Instance.new("TextLabel")
pendingChallengeBanner.Size = if isTouch then UDim2.new(1, -16, 0, 26) else UDim2.new(0, 440, 0, 26)
pendingChallengeBanner.Position = if isTouch then UDim2.new(0, 8, 0, 86) else UDim2.new(0, 14, 0, 64)
pendingChallengeBanner.BackgroundColor3 = Color3.fromRGB(22, 30, 18)
pendingChallengeBanner.BackgroundTransparency = 0.12
pendingChallengeBanner.Font = Enum.Font.GothamBold
pendingChallengeBanner.TextColor3 = PALETTE.RadGreen
pendingChallengeBanner.TextXAlignment = Enum.TextXAlignment.Left
pendingChallengeBanner.TextScaled = true
pendingChallengeBanner.Text = "Camina hacia una BAHÍA (1-3) para jugar o gira la Ruleta de Desafíos"
pendingChallengeBanner.Parent = lobbyGui
makeCorner(pendingChallengeBanner, 6)
makeStroke(pendingChallengeBanner, PALETTE.RadGreen, 1.2, 0.45)
addPadding(pendingChallengeBanner, 10, 3)
styleTextBounds(pendingChallengeBanner, 10, 13)

-- =========================================================================
-- 2. BARRA INFERIOR DE BAHÍA FÍSICA (Solo visible al estar parado dentro de Bahía 1-3)
-- =========================================================================
local bayDock = Instance.new("Frame")
bayDock.Name = "PhysicalBayDock"
bayDock.AnchorPoint = Vector2.new(0.5, 1)
bayDock.Position = UDim2.new(0.5, 0, 1, -12)
bayDock.Size = if isTouch then UDim2.new(0.96, 0, 0, 146) else UDim2.new(0, 690, 0, 138)
bayDock.BackgroundColor3 = PALETTE.BgDark
bayDock.BackgroundTransparency = 0.06
bayDock.Visible = false
bayDock.Parent = lobbyGui
makeCorner(bayDock, 12)
makeStroke(bayDock, PALETTE.Accent, 2, 0.15)

local bayHeaderLbl = Instance.new("TextLabel")
bayHeaderLbl.Size = UDim2.new(1, -24, 0, 24)
bayHeaderLbl.Position = UDim2.new(0, 12, 0, 6)
bayHeaderLbl.BackgroundTransparency = 1
bayHeaderLbl.Font = Enum.Font.GothamBlack
bayHeaderLbl.TextColor3 = PALETTE.Gold
bayHeaderLbl.TextXAlignment = Enum.TextXAlignment.Left
bayHeaderLbl.TextScaled = true
bayHeaderLbl.Text = "BAHÍA 1"
bayHeaderLbl.Parent = bayDock
styleTextBounds(bayHeaderLbl, 12, 16)

local function makeBayChip(pos: UDim2, size: UDim2, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Position = pos
	b.Size = size
	b.BackgroundColor3 = color
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = PALETTE.TextMain
	b.Parent = bayDock
	makeCorner(b, 6)
	makeStroke(b, PALETTE.Border, 1.1, 0.45)
	styleButton(b, 12)
	return b
end

local bayModeBtn = makeBayChip(UDim2.new(0, 12, 0, 34), UDim2.new(0.32, -8, 0, 30), PALETTE.Control)
local bayArenaBtn = makeBayChip(UDim2.new(0.33, 4, 0, 34), UDim2.new(0.34, -8, 0, 30), PALETTE.Control)
local bayCapBtn = makeBayChip(UDim2.new(0.68, 0, 0, 34), UDim2.new(0.14, -4, 0, 30), Color3.fromRGB(36, 78, 138))
local bayBotsBtn = makeBayChip(UDim2.new(0.83, 0, 0, 34), UDim2.new(0.17, -12, 0, 30), PALETTE.Green)

local bayDiffBtn = makeBayChip(UDim2.new(0, 12, 0, 68), UDim2.new(0.24, -6, 0, 26), PALETTE.Amber)
local bayVigBtn = makeBayChip(UDim2.new(0.25, 4, 0, 68), UDim2.new(0.36, -6, 0, 26), Color3.fromRGB(28, 114, 214))
local bayCoyBtn = makeBayChip(UDim2.new(0.62, 4, 0, 68), UDim2.new(0.38, -16, 0, 26), Color3.fromRGB(218, 94, 28))

local bayStartBtn = Instance.new("TextButton")
bayStartBtn.Size = UDim2.new(1, -24, 0, 34)
bayStartBtn.Position = UDim2.new(0, 12, 1, -40)
bayStartBtn.BackgroundColor3 = PALETTE.Green
bayStartBtn.Font = Enum.Font.GothamBlack
bayStartBtn.TextColor3 = PALETTE.TextMain
bayStartBtn.Text = "INICIAR PARTIDA AHORA"
bayStartBtn.Parent = bayDock
makeCorner(bayStartBtn, 8)
makeStroke(bayStartBtn, Color3.fromRGB(255, 255, 255), 1.3, 0.5)
styleButton(bayStartBtn, 15)

bayModeBtn.MouseButton1Click:Connect(function()
	local room = getMyRoom()
	if not room or room.HostUserId ~= player.UserId then return end
	local idx = table.find(MODE_ORDER, room.Mode) or 1
	lobbyActionRemote:FireServer("UpdateRoom", { Mode = MODE_ORDER[(idx % #MODE_ORDER) + 1] })
end)

bayArenaBtn.MouseButton1Click:Connect(function()
	local room = getMyRoom()
	if not room or room.HostUserId ~= player.UserId then return end
	local idx = table.find(ARENA_IDS, room.ArenaId) or 1
	lobbyActionRemote:FireServer("UpdateRoom", { ArenaId = ARENA_IDS[(idx % #ARENA_IDS) + 1] })
end)

bayCapBtn.MouseButton1Click:Connect(function()
	local room = getMyRoom()
	if not room or room.HostUserId ~= player.UserId then return end
	local nextCap = room.MaxPlayers + 1
	if nextCap > 6 then
		nextCap = math.max(2, #room.Members)
	end
	lobbyActionRemote:FireServer("UpdateRoom", { MaxPlayers = nextCap })
end)

bayBotsBtn.MouseButton1Click:Connect(function()
	local room = getMyRoom()
	if not room or room.HostUserId ~= player.UserId then return end
	lobbyActionRemote:FireServer("UpdateRoom", { FillBots = not room.FillBots })
end)

bayDiffBtn.MouseButton1Click:Connect(function()
	local room = getMyRoom()
	if not room or room.HostUserId ~= player.UserId then return end
	local idx = table.find(DIFF_ORDER, room.BotDifficulty) or 2
	lobbyActionRemote:FireServer("UpdateRoom", { BotDifficulty = DIFF_ORDER[(idx % #DIFF_ORDER) + 1] })
end)

bayVigBtn.MouseButton1Click:Connect(function()
	lobbyActionRemote:FireServer("SetTeam", { Team = "Vigilantes" })
end)

bayCoyBtn.MouseButton1Click:Connect(function()
	lobbyActionRemote:FireServer("SetTeam", { Team = "Coyotes" })
end)

bayStartBtn.MouseButton1Click:Connect(function()
	local room = getMyRoom()
	if not room then return end
	if room.HostUserId == player.UserId then
		lobbyActionRemote:FireServer("StartMatch")
	else
		lobbyActionRemote:FireServer("ToggleReady")
	end
end)

-- =========================================================================
-- 3. CONTENEDOR MODAL COMPARTIDO PARA LAS 5 ESTACIONES DE RUTA 66
-- =========================================================================
local modalBackdrop = Instance.new("Frame")
modalBackdrop.Name = "StationModalBackdrop"
modalBackdrop.Size = UDim2.fromScale(1, 1)
modalBackdrop.BackgroundColor3 = Color3.fromRGB(6, 8, 14)
modalBackdrop.BackgroundTransparency = 0.35
modalBackdrop.Visible = false
modalBackdrop.ZIndex = 12
modalBackdrop.Parent = lobbyGui

local freeMouseBtn = Instance.new("TextButton")
freeMouseBtn.Size = UDim2.new(0, 0, 0, 0)
freeMouseBtn.BackgroundTransparency = 1
freeMouseBtn.Text = ""
freeMouseBtn.Modal = true
freeMouseBtn.Parent = modalBackdrop

local modalWindow = Instance.new("Frame")
modalWindow.AnchorPoint = Vector2.new(0.5, 0.5)
modalWindow.Position = UDim2.fromScale(0.5, 0.5)
modalWindow.Size = UDim2.fromScale(0.90, 0.80)
modalWindow.BackgroundColor3 = PALETTE.BgDark
modalWindow.ZIndex = 13
modalWindow.Parent = modalBackdrop
makeCorner(modalWindow, 14)
local modalStroke = makeStroke(modalWindow, PALETTE.Accent, 2, 0.15)

local modalSizeConstraint = Instance.new("UISizeConstraint")
modalSizeConstraint.MaxSize = Vector2.new(780, 510)
modalSizeConstraint.Parent = modalWindow

local modalTitle = Instance.new("TextLabel")
modalTitle.Size = UDim2.new(1, -76, 0, 40)
modalTitle.Position = UDim2.new(0, 18, 0, 8)
modalTitle.BackgroundTransparency = 1
modalTitle.Font = Enum.Font.GothamBlack
modalTitle.TextColor3 = PALETTE.Gold
modalTitle.TextXAlignment = Enum.TextXAlignment.Left
modalTitle.TextScaled = true
modalTitle.ZIndex = 14
modalTitle.Text = "ESTACIÓN"
modalTitle.Parent = modalWindow
styleTextBounds(modalTitle, 15, 22)

local closeModalBtn = Instance.new("TextButton")
closeModalBtn.Size = UDim2.new(0, 38, 0, 34)
closeModalBtn.Position = UDim2.new(1, -50, 0, 11)
closeModalBtn.BackgroundColor3 = PALETTE.Red
closeModalBtn.Font = Enum.Font.GothamBlack
closeModalBtn.TextColor3 = PALETTE.TextMain
closeModalBtn.Text = "X"
closeModalBtn.ZIndex = 14
closeModalBtn.Parent = modalWindow
makeCorner(closeModalBtn, 8)
styleButton(closeModalBtn, 16)

local function makeStationPage(): Frame
	local page = Instance.new("Frame")
	page.Size = UDim2.new(1, -28, 1, -64)
	page.Position = UDim2.new(0, 14, 0, 54)
	page.BackgroundTransparency = 1
	page.Visible = false
	page.ZIndex = 14
	page.Parent = modalWindow
	return page
end

local vehiclesPage = makeStationPage()
local classesPage = makeStationPage()
local upgradesPage = makeStationPage()
local roulettePage = makeStationPage()
local robuxPage = makeStationPage()

-- -------------------------------------------------------------------------
-- PÁGINA A: SELECTOR DE VEHÍCULOS 3D (PODIO DEL TALLER)
-- -------------------------------------------------------------------------
local vpFrame = Instance.new("ViewportFrame")
vpFrame.Size = UDim2.new(0.54, -8, 1, -12)
vpFrame.Position = UDim2.new(0, 0, 0, 6)
vpFrame.BackgroundColor3 = PALETTE.Inset
vpFrame.Ambient = Color3.fromRGB(198, 206, 225)
vpFrame.LightColor = Color3.fromRGB(255, 250, 236)
vpFrame.LightDirection = Vector3.new(-1, -1.2, -1)
vpFrame.ZIndex = 15
vpFrame.Parent = vehiclesPage
makeCorner(vpFrame, 10)
makeStroke(vpFrame, PALETTE.Border, 1.2, 0.45)

local vpWorld = Instance.new("WorldModel")
vpWorld.Parent = vpFrame
local vpCam = Instance.new("Camera")
vpCam.FieldOfView = 44
vpCam.Parent = vpFrame
vpFrame.CurrentCamera = vpCam

local previewCar: Model? = nil
local previewAngle = 0
local previewCenter = Vector3.zero
local previewDist = 22

local vehInfoCol = Instance.new("Frame")
vehInfoCol.Size = UDim2.new(0.46, -8, 1, -12)
vehInfoCol.Position = UDim2.new(0.54, 8, 0, 6)
vehInfoCol.BackgroundColor3 = PALETTE.Panel
vehInfoCol.ZIndex = 15
vehInfoCol.Parent = vehiclesPage
makeCorner(vehInfoCol, 10)
addPadding(vehInfoCol, 14, 14)

local factionBadge = Instance.new("TextLabel")
factionBadge.Size = UDim2.new(1, 0, 0, 24)
factionBadge.BackgroundColor3 = PALETTE.Inset
factionBadge.Font = Enum.Font.GothamBlack
factionBadge.TextColor3 = PALETTE.Blue
factionBadge.TextScaled = true
factionBadge.ZIndex = 16
factionBadge.Parent = vehInfoCol
makeCorner(factionBadge, 6)
local factionStroke = makeStroke(factionBadge, PALETTE.Blue, 1.3, 0.25)
styleTextBounds(factionBadge, 10, 12)

local vehNavRow = Instance.new("Frame")
vehNavRow.Size = UDim2.new(1, 0, 0, 42)
vehNavRow.Position = UDim2.new(0, 0, 0, 34)
vehNavRow.BackgroundTransparency = 1
vehNavRow.ZIndex = 16
vehNavRow.Parent = vehInfoCol

local prevVehBtn = Instance.new("TextButton")
prevVehBtn.Size = UDim2.new(0, 42, 1, 0)
prevVehBtn.BackgroundColor3 = PALETTE.Control
prevVehBtn.Font = Enum.Font.GothamBlack
prevVehBtn.TextColor3 = PALETTE.Gold
prevVehBtn.Text = "<"
prevVehBtn.ZIndex = 16
prevVehBtn.Parent = vehNavRow
makeCorner(prevVehBtn, 8)
styleButton(prevVehBtn, 18)

local vehNameLbl = Instance.new("TextLabel")
vehNameLbl.Size = UDim2.new(1, -96, 1, 0)
vehNameLbl.Position = UDim2.new(0, 48, 0, 0)
vehNameLbl.BackgroundTransparency = 1
vehNameLbl.Font = Enum.Font.GothamBlack
vehNameLbl.TextColor3 = PALETTE.TextMain
vehNameLbl.TextScaled = true
vehNameLbl.ZIndex = 16
vehNameLbl.Parent = vehNavRow
styleTextBounds(vehNameLbl, 14, 22)

local nextVehBtn = Instance.new("TextButton")
nextVehBtn.Size = UDim2.new(0, 42, 1, 0)
nextVehBtn.Position = UDim2.new(1, -42, 0, 0)
nextVehBtn.BackgroundColor3 = PALETTE.Control
nextVehBtn.Font = Enum.Font.GothamBlack
nextVehBtn.TextColor3 = PALETTE.Gold
nextVehBtn.Text = ">"
nextVehBtn.ZIndex = 16
nextVehBtn.Parent = vehNavRow
makeCorner(nextVehBtn, 8)
styleButton(nextVehBtn, 18)

local specialLbl = Instance.new("TextLabel")
specialLbl.Size = UDim2.new(1, 0, 0, 22)
specialLbl.Position = UDim2.new(0, 0, 0, 84)
specialLbl.BackgroundTransparency = 1
specialLbl.Font = Enum.Font.GothamBlack
specialLbl.TextColor3 = PALETTE.RadGreen
specialLbl.TextScaled = true
specialLbl.ZIndex = 16
specialLbl.Parent = vehInfoCol
styleTextBounds(specialLbl, 11, 14)

local specialDescLbl = Instance.new("TextLabel")
specialDescLbl.Size = UDim2.new(1, 0, 0, 42)
specialDescLbl.Position = UDim2.new(0, 0, 0, 108)
specialDescLbl.BackgroundTransparency = 1
specialDescLbl.Font = Enum.Font.Gotham
specialDescLbl.TextColor3 = PALETTE.TextSub
specialDescLbl.TextWrapped = true
specialDescLbl.TextScaled = true
specialDescLbl.ZIndex = 16
specialDescLbl.Parent = vehInfoCol
styleTextBounds(specialDescLbl, 10, 13)

local function makeVehStatBar(yPos: number, labelText: string, barColor: Color3): Frame
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 22)
	row.Position = UDim2.new(0, 0, 0, yPos)
	row.BackgroundTransparency = 1
	row.ZIndex = 16
	row.Parent = vehInfoCol

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.38, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextColor3 = PALETTE.TextSub
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextScaled = true
	lbl.Text = labelText
	lbl.ZIndex = 16
	lbl.Parent = row
	styleTextBounds(lbl, 10, 12)

	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(0.60, 0, 0, 12)
	bg.Position = UDim2.new(0.40, 0, 0.5, -6)
	bg.BackgroundColor3 = PALETTE.Inset
	bg.BorderSizePixel = 0
	bg.ZIndex = 16
	bg.Parent = row
	makeCorner(bg, 4)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0.5, 1)
	fill.BackgroundColor3 = barColor
	fill.BorderSizePixel = 0
	fill.ZIndex = 17
	fill.Parent = bg
	makeCorner(fill, 4)
	return fill
end

local spdFill = makeVehStatBar(162, "Velocidad", Color3.fromRGB(65, 195, 255))
local armFill = makeVehStatBar(192, "Blindaje", Color3.fromRGB(90, 225, 115))
local spcFill = makeVehStatBar(222, "Poder Esp.", Color3.fromRGB(255, 165, 50))

local vehUpgradeSummaryLbl = Instance.new("TextLabel")
vehUpgradeSummaryLbl.Size = UDim2.new(1, 0, 0, 32)
vehUpgradeSummaryLbl.Position = UDim2.new(0, 0, 0, 256)
vehUpgradeSummaryLbl.BackgroundTransparency = 1
vehUpgradeSummaryLbl.Font = Enum.Font.GothamBold
vehUpgradeSummaryLbl.TextColor3 = PALETTE.Gold
vehUpgradeSummaryLbl.TextScaled = true
vehUpgradeSummaryLbl.ZIndex = 16
vehUpgradeSummaryLbl.Parent = vehInfoCol
styleTextBounds(vehUpgradeSummaryLbl, 10, 13)

local confirmVehBtn = Instance.new("TextButton")
confirmVehBtn.Size = UDim2.new(1, 0, 0, 40)
confirmVehBtn.Position = UDim2.new(0, 0, 1, -42)
confirmVehBtn.BackgroundColor3 = PALETTE.Green
confirmVehBtn.Font = Enum.Font.GothamBlack
confirmVehBtn.TextColor3 = PALETTE.TextMain
confirmVehBtn.Text = "EQUIPADO EN TALLER"
confirmVehBtn.ZIndex = 16
confirmVehBtn.Parent = vehInfoCol
makeCorner(confirmVehBtn, 8)
styleButton(confirmVehBtn, 14)

-- -------------------------------------------------------------------------
-- PÁGINA B: PUESTO DE CLASES DE PILOTO (ESTACIÓN SEPARADA)
-- -------------------------------------------------------------------------
local classesScroll = Instance.new("ScrollingFrame")
classesScroll.Size = UDim2.fromScale(1, 1)
classesScroll.BackgroundTransparency = 1
classesScroll.BorderSizePixel = 0
classesScroll.ScrollBarThickness = 6
classesScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
classesScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
classesScroll.ZIndex = 15
classesScroll.Parent = classesPage

local classesLayout = Instance.new("UIListLayout")
classesLayout.Padding = UDim.new(0, 8)
classesLayout.Parent = classesScroll

-- -------------------------------------------------------------------------
-- PÁGINA C: TALLER DE MEJORAS DE VEHÍCULO (ESTACIÓN SEPARADA)
-- -------------------------------------------------------------------------
local upgHeaderLbl = Instance.new("TextLabel")
upgHeaderLbl.Size = UDim2.new(1, 0, 0, 28)
upgHeaderLbl.BackgroundTransparency = 1
upgHeaderLbl.Font = Enum.Font.GothamBlack
upgHeaderLbl.TextColor3 = PALETTE.TextSub
upgHeaderLbl.TextXAlignment = Enum.TextXAlignment.Left
upgHeaderLbl.TextScaled = true
upgHeaderLbl.ZIndex = 15
upgHeaderLbl.Parent = upgradesPage
styleTextBounds(upgHeaderLbl, 11, 15)

local upgListFrame = Instance.new("Frame")
upgListFrame.Size = UDim2.new(1, 0, 1, -36)
upgListFrame.Position = UDim2.new(0, 0, 0, 34)
upgListFrame.BackgroundTransparency = 1
upgListFrame.ZIndex = 15
upgListFrame.Parent = upgradesPage

local upgLayout = Instance.new("UIListLayout")
upgLayout.Padding = UDim.new(0, 10)
upgLayout.Parent = upgListFrame

-- -------------------------------------------------------------------------
-- PÁGINA D: RULETA RADIACTIVA DE DESAFÍOS
-- -------------------------------------------------------------------------
local rouletteSubLbl = Instance.new("TextLabel")
rouletteSubLbl.Size = UDim2.new(1, 0, 0, 26)
rouletteSubLbl.BackgroundTransparency = 1
rouletteSubLbl.Font = Enum.Font.GothamBold
rouletteSubLbl.TextColor3 = PALETTE.TextSub
rouletteSubLbl.TextScaled = true
rouletteSubLbl.ZIndex = 15
rouletteSubLbl.Text = "Gira la ruleta para activar un reto cronometrado y ganar Monedas Radiactivas en tu próxima partida:"
rouletteSubLbl.Parent = roulettePage
styleTextBounds(rouletteSubLbl, 10, 14)

local rouletteGridFrame = Instance.new("Frame")
rouletteGridFrame.Size = UDim2.new(1, 0, 1, -92)
rouletteGridFrame.Position = UDim2.new(0, 0, 0, 34)
rouletteGridFrame.BackgroundTransparency = 1
rouletteGridFrame.ZIndex = 15
rouletteGridFrame.Parent = roulettePage

local rouletteGrid = Instance.new("UIGridLayout")
rouletteGrid.CellSize = UDim2.new(0.32, 0, 0.47, 0)
rouletteGrid.CellPadding = UDim2.new(0.02, 0, 0.05, 0)
rouletteGrid.Parent = rouletteGridFrame

local rouletteCards: { { Card: Frame, Stroke: UIStroke, Id: string } } = {}
for idx, ch in ipairs(ProgressionConfig.CHALLENGES) do
	local card = Instance.new("Frame")
	card.Name = "Challenge_" .. idx
	card.BackgroundColor3 = PALETTE.Card
	card.ZIndex = 16
	card.Parent = rouletteGridFrame
	makeCorner(card, 10)
	local st = makeStroke(card, ch.Color, 1.8, 0.55)
	addPadding(card, 10, 8)

	local tLbl = Instance.new("TextLabel")
	tLbl.Size = UDim2.new(1, 0, 0, 22)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.GothamBlack
	tLbl.TextColor3 = ch.Color
	tLbl.TextScaled = true
	tLbl.Text = ch.Title
	tLbl.ZIndex = 17
	tLbl.Parent = card
	styleTextBounds(tLbl, 11, 15)

	local dLbl = Instance.new("TextLabel")
	dLbl.Size = UDim2.new(1, 0, 0.50, 0)
	dLbl.Position = UDim2.new(0, 0, 0, 26)
	dLbl.BackgroundTransparency = 1
	dLbl.Font = Enum.Font.Gotham
	dLbl.TextColor3 = PALETTE.TextMain
	dLbl.TextWrapped = true
	dLbl.TextScaled = true
	dLbl.Text = ch.Description
	dLbl.ZIndex = 17
	dLbl.Parent = card
	styleTextBounds(dLbl, 10, 13)

	local rewRow = Instance.new("Frame")
	rewRow.Size = UDim2.new(1, 0, 0, 24)
	rewRow.Position = UDim2.new(0, 0, 1, -24)
	rewRow.BackgroundColor3 = PALETTE.Inset
	rewRow.ZIndex = 17
	rewRow.Parent = card
	makeCorner(rewRow, 6)

	ProgressionConfig.CreateRadCoinIcon(rewRow, UDim2.new(0, 18, 0, 18), UDim2.new(0, 8, 0.5, 0), Vector2.new(0, 0.5)).ZIndex = 18

	local rewTxt = Instance.new("TextLabel")
	rewTxt.Size = UDim2.new(1, -34, 1, 0)
	rewTxt.Position = UDim2.new(0, 30, 0, 0)
	rewTxt.BackgroundTransparency = 1
	rewTxt.Font = Enum.Font.GothamBlack
	rewTxt.TextColor3 = PALETTE.RadGreen
	rewTxt.TextXAlignment = Enum.TextXAlignment.Left
	rewTxt.TextScaled = true
	rewTxt.Text = string.format("+%d MONEDAS RAD", ch.RewardCoins)
	rewTxt.ZIndex = 18
	rewTxt.Parent = rewRow
	styleTextBounds(rewTxt, 10, 12)

	table.insert(rouletteCards, { Card = card, Stroke = st, Id = ch.Id })
end

local spinRouletteBtn = Instance.new("TextButton")
spinRouletteBtn.Size = UDim2.new(0, 320, 0, 44)
spinRouletteBtn.AnchorPoint = Vector2.new(0.5, 1)
spinRouletteBtn.Position = UDim2.new(0.5, 0, 1, -2)
spinRouletteBtn.BackgroundColor3 = PALETTE.Accent
spinRouletteBtn.Font = Enum.Font.GothamBlack
spinRouletteBtn.TextColor3 = PALETTE.TextMain
spinRouletteBtn.Text = "GIRAR RULETA DE DESAFÍOS"
spinRouletteBtn.ZIndex = 16
spinRouletteBtn.Parent = roulettePage
makeCorner(spinRouletteBtn, 10)
makeStroke(spinRouletteBtn, PALETTE.RadGreen, 1.8, 0.25)
styleButton(spinRouletteBtn, 16)

spinRouletteBtn.MouseButton1Click:Connect(function()
	if isSpinningRoulette then
		return
	end
	progressionRemote:FireServer("SpinRoulette")
end)

-- -------------------------------------------------------------------------
-- PÁGINA E: SURTIDOR RADIACTIVO (PACKS DE MONEDAS CON ROBUX)
-- -------------------------------------------------------------------------
local robuxSubLbl = Instance.new("TextLabel")
robuxSubLbl.Size = UDim2.new(1, 0, 0, 28)
robuxSubLbl.BackgroundTransparency = 1
robuxSubLbl.Font = Enum.Font.GothamBold
robuxSubLbl.TextColor3 = PALETTE.TextSub
robuxSubLbl.TextScaled = true
robuxSubLbl.ZIndex = 15
robuxSubLbl.Text = "También puedes encontrar Monedas Radiactivas gratis explorando la arena o completando desafíos de la Ruleta:"
robuxSubLbl.Parent = robuxPage
styleTextBounds(robuxSubLbl, 10, 14)

local packsRow = Instance.new("Frame")
packsRow.Size = UDim2.new(1, 0, 1, -44)
packsRow.Position = UDim2.new(0, 0, 0, 38)
packsRow.BackgroundTransparency = 1
packsRow.ZIndex = 15
packsRow.Parent = robuxPage

for idx, pack in ipairs(ProgressionConfig.ROBUX_COIN_PACKS) do
	local card = Instance.new("Frame")
	card.Size = UDim2.new(0.31, 0, 0.92, 0)
	card.Position = UDim2.new((idx - 1) * 0.345, 0, 0.04, 0)
	card.BackgroundColor3 = PALETTE.Card
	card.ZIndex = 16
	card.Parent = packsRow
	makeCorner(card, 12)
	makeStroke(card, PALETTE.RadGreen, 1.8, 0.35)
	addPadding(card, 14, 14)

	local tag = Instance.new("TextLabel")
	tag.Size = UDim2.new(1, 0, 0, 22)
	tag.BackgroundColor3 = PALETTE.Inset
	tag.Font = Enum.Font.GothamBlack
	tag.TextColor3 = PALETTE.Gold
	tag.TextScaled = true
	tag.Text = pack.BonusTag
	tag.ZIndex = 17
	tag.Parent = card
	makeCorner(tag, 6)
	styleTextBounds(tag, 10, 12)

	local icon = ProgressionConfig.CreateRadCoinIcon(card, UDim2.new(0, 68, 0, 68), UDim2.new(0.5, 0, 0, 44), Vector2.new(0.5, 0))
	icon.ZIndex = 17

	local pName = Instance.new("TextLabel")
	pName.Size = UDim2.new(1, 0, 0, 26)
	pName.Position = UDim2.new(0, 0, 0, 126)
	pName.BackgroundTransparency = 1
	pName.Font = Enum.Font.GothamBlack
	pName.TextColor3 = PALETTE.TextMain
	pName.TextScaled = true
	pName.Text = pack.Name
	pName.ZIndex = 17
	pName.Parent = card
	styleTextBounds(pName, 12, 17)

	local pCoins = Instance.new("TextLabel")
	pCoins.Size = UDim2.new(1, 0, 0, 34)
	pCoins.Position = UDim2.new(0, 0, 0, 156)
	pCoins.BackgroundTransparency = 1
	pCoins.Font = Enum.Font.GothamBlack
	pCoins.TextColor3 = PALETTE.RadGreen
	pCoins.TextScaled = true
	pCoins.Text = string.format("+%d MONEDAS RAD", pack.Coins)
	pCoins.ZIndex = 17
	pCoins.Parent = card
	styleTextBounds(pCoins, 14, 21)

	local buyBtn = Instance.new("TextButton")
	buyBtn.Size = UDim2.new(1, 0, 0, 42)
	buyBtn.Position = UDim2.new(0, 0, 1, -42)
	buyBtn.BackgroundColor3 = PALETTE.Green
	buyBtn.Font = Enum.Font.GothamBlack
	buyBtn.TextColor3 = PALETTE.TextMain
	buyBtn.Text = string.format("R$ %d", pack.RobuxPrice)
	buyBtn.ZIndex = 17
	buyBtn.Parent = card
	makeCorner(buyBtn, 8)
	styleButton(buyBtn, 16)

	buyBtn.MouseButton1Click:Connect(function()
		playUiTick(1.4)
		progressionRemote:FireServer("PromptRobuxPack", { PackId = pack.Id })
	end)
end

-- =========================================================================
-- FUNCIONES DE RENDERIZADO DE PÁGINAS Y PERFIL
-- =========================================================================
local function refreshVehicleModalPreview()
	local vId = getSelectedVehicleId()
	local vCfg = Config.VEHICLE_TYPES[vId]
	if not vCfg then
		return
	end
	local faction = CampaignData.GetFactionForVehicle(vId)
	factionBadge.Text = string.upper(faction.Name)
	factionBadge.TextColor3 = faction.Color
	factionStroke.Color = faction.Color
	vehNameLbl.Text = string.upper(vCfg.DisplayName)
	specialLbl.Text = "* " .. string.upper(vCfg.SpecialName)
	specialDescLbl.Text = I18n.T("DESC_" .. vId)

	local lv = getLevelsForVehicle(vId)
	spdFill.Size = UDim2.fromScale(math.clamp(((vCfg.MaxSpeed or 60) * (1 + lv.Engine * 0.04)) / 95, 0.15, 1), 1)
	armFill.Size = UDim2.fromScale(math.clamp(((vCfg.MaxHealth or 100) * (1 + lv.Armor * 0.08)) / 190, 0.15, 1), 1)
	spcFill.Size = UDim2.fromScale(math.clamp((vCfg.SpecialPower or 75) / 100, 0.15, 1), 1)
	vehUpgradeSummaryLbl.Text = string.format("Taller: Blindaje Nv.%d | Motor Nv.%d | Turbo Nv.%d | MG Nv.%d", lv.Armor, lv.Engine, lv.Turbo, lv.Cooling)

	if previewCar then
		previewCar:Destroy()
		previewCar = nil
	end
	local ok, car = pcall(function()
		return VehicleFactory.CreateCar({
			Name = "ModalPreview_" .. vId,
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
		car.Parent = vpWorld
		previewCar = car
		local boxCF, boxSize = car:GetBoundingBox()
		previewCenter = boxCF.Position
		previewDist = math.max(14, boxSize.Magnitude * 0.92)
	end
end

local function renderClassesPage()
	for _, ch in ipairs(classesScroll:GetChildren()) do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end

	for _, classId in ipairs(ProgressionConfig.CLASS_ORDER) do
		local cls = ProgressionConfig.PILOT_CLASSES[classId]
		if not cls then
			continue
		end
		local unlocked = profile.UnlockedClasses[classId] == true
		local equipped = profile.EquippedClass == classId

		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -10, 0, 74)
		row.BackgroundColor3 = PALETTE.Card
		row.ZIndex = 16
		row.Parent = classesScroll
		makeCorner(row, 10)
		makeStroke(row, if equipped then PALETTE.RadGreen else cls.AccentColor, if equipped then 2.2 else 1.2, if equipped then 0.05 else 0.55)
		addPadding(row, 12, 8)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(0.60, 0, 0, 22)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.GothamBlack
		nameLbl.TextColor3 = cls.AccentColor
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextScaled = true
		nameLbl.Text = string.format("%s  [%s]", string.upper(cls.Name), cls.Tagline)
		nameLbl.ZIndex = 17
		nameLbl.Parent = row
		styleTextBounds(nameLbl, 11, 15)

		local descLbl = Instance.new("TextLabel")
		descLbl.Size = UDim2.new(0.62, 0, 0, 34)
		descLbl.Position = UDim2.new(0, 0, 0, 24)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = Enum.Font.Gotham
		descLbl.TextColor3 = PALETTE.TextMain
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextWrapped = true
		descLbl.TextScaled = true
		descLbl.Text = cls.Description
		descLbl.ZIndex = 17
		descLbl.Parent = row
		styleTextBounds(descLbl, 10, 12)

		if unlocked then
			local eqBtn = Instance.new("TextButton")
			eqBtn.Size = UDim2.new(0.34, 0, 0, 42)
			eqBtn.Position = UDim2.new(0.66, 0, 0.5, -21)
			eqBtn.BackgroundColor3 = if equipped then PALETTE.Green else PALETTE.Blue
			eqBtn.Font = Enum.Font.GothamBlack
			eqBtn.TextColor3 = PALETTE.TextMain
			eqBtn.Text = if equipped then "* CLASE EQUIPADA" else "EQUIPAR CLASE"
			eqBtn.ZIndex = 17
			eqBtn.Parent = row
			makeCorner(eqBtn, 8)
			styleButton(eqBtn, 13)

			if not equipped then
				eqBtn.MouseButton1Click:Connect(function()
					playUiTick(1.5)
					progressionRemote:FireServer("BuyOrEquipClass", { ClassId = classId })
				end)
			end
		else
			local buyCoinBtn = Instance.new("TextButton")
			buyCoinBtn.Size = UDim2.new(0.21, -4, 0, 42)
			buyCoinBtn.Position = UDim2.new(0.64, 0, 0.5, -21)
			buyCoinBtn.BackgroundColor3 = if profile.RadCoins >= cls.CoinCost then PALETTE.Accent else PALETTE.Control
			buyCoinBtn.Font = Enum.Font.GothamBlack
			buyCoinBtn.TextColor3 = PALETTE.RadGreen
			buyCoinBtn.Text = string.format("%d RAD", cls.CoinCost)
			buyCoinBtn.ZIndex = 17
			buyCoinBtn.Parent = row
			makeCorner(buyCoinBtn, 8)
			styleButton(buyCoinBtn, 13)

			buyCoinBtn.MouseButton1Click:Connect(function()
				playUiTick(1.3)
				progressionRemote:FireServer("BuyOrEquipClass", { ClassId = classId })
			end)

			local buyRbxBtn = Instance.new("TextButton")
			buyRbxBtn.Size = UDim2.new(0.15, -4, 0, 42)
			buyRbxBtn.Position = UDim2.new(0.85, 4, 0.5, -21)
			buyRbxBtn.BackgroundColor3 = PALETTE.Green
			buyRbxBtn.Font = Enum.Font.GothamBlack
			buyRbxBtn.TextColor3 = PALETTE.TextMain
			buyRbxBtn.Text = string.format("R$ %d", cls.RobuxPrice)
			buyRbxBtn.ZIndex = 17
			buyRbxBtn.Parent = row
			makeCorner(buyRbxBtn, 8)
			styleButton(buyRbxBtn, 13)

			buyRbxBtn.MouseButton1Click:Connect(function()
				playUiTick(1.4)
				progressionRemote:FireServer("PromptRobuxClass", { ClassId = classId })
			end)
		end
	end
end

local function renderUpgradesPage()
	local vId = getSelectedVehicleId()
	local vCfg = Config.VEHICLE_TYPES[vId]
	local vName = if vCfg then string.upper(vCfg.DisplayName) else vId
	upgHeaderLbl.Text = string.format("MEJORAS PERMANENTES PARA: %s", vName)

	for _, ch in ipairs(upgListFrame:GetChildren()) do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end

	local levels = getLevelsForVehicle(vId)
	for _, trackId in ipairs(ProgressionConfig.UPGRADE_ORDER) do
		local track = ProgressionConfig.VEHICLE_UPGRADES[trackId]
		local curLv = (levels :: any)[trackId] :: number

		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 82)
		row.BackgroundColor3 = PALETTE.Card
		row.ZIndex = 16
		row.Parent = upgListFrame
		makeCorner(row, 10)
		makeStroke(row, track.Color, 1.3, 0.5)
		addPadding(row, 14, 10)

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(0.62, 0, 0, 22)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamBlack
		title.TextColor3 = track.Color
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextScaled = true
		title.Text = string.format("%s  (Nivel %d / %d)  •  %s", track.Name, curLv, track.MaxLevel, track.BonusPerLevelText)
		title.ZIndex = 17
		title.Parent = row
		styleTextBounds(title, 11, 15)

		local pipsRow = Instance.new("Frame")
		pipsRow.Size = UDim2.new(0.60, 0, 0, 16)
		pipsRow.Position = UDim2.new(0, 0, 0, 32)
		pipsRow.BackgroundTransparency = 1
		pipsRow.ZIndex = 17
		pipsRow.Parent = row

		for p = 1, track.MaxLevel do
			local pip = Instance.new("Frame")
			pip.Size = UDim2.new(0.18, 0, 1, 0)
			pip.Position = UDim2.new((p - 1) * 0.20, 0, 0, 0)
			pip.BackgroundColor3 = if p <= curLv then track.Color else PALETTE.Inset
			pip.BorderSizePixel = 0
			pip.ZIndex = 18
			pip.Parent = pipsRow
			makeCorner(pip, 4)
		end

		local upgBtn = Instance.new("TextButton")
		upgBtn.Size = UDim2.new(0.32, 0, 0, 46)
		upgBtn.Position = UDim2.new(0.68, 0, 0.5, -23)
		upgBtn.Font = Enum.Font.GothamBlack
		upgBtn.ZIndex = 17
		upgBtn.Parent = row
		makeCorner(upgBtn, 8)
		styleButton(upgBtn, 14)

		if curLv >= track.MaxLevel then
			upgBtn.BackgroundColor3 = PALETTE.Green
			upgBtn.TextColor3 = PALETTE.TextMain
			upgBtn.Text = "NIVEL MÁXIMO"
		else
			local nextCost = track.Costs[curLv + 1] or 99
			upgBtn.BackgroundColor3 = if profile.RadCoins >= nextCost then PALETTE.Accent else PALETTE.Control
			upgBtn.TextColor3 = PALETTE.RadGreen
			upgBtn.Text = string.format("MEJORAR (%d RAD)", nextCost)
			upgBtn.MouseButton1Click:Connect(function()
				playUiTick(1.45)
				progressionRemote:FireServer("UpgradeVehicle", {
					VehicleId = vId,
					TrackId = trackId,
				})
			end)
		end
	end
end

local function highlightRouletteSelection(activeChallengeId: string?)
	for _, entry in ipairs(rouletteCards) do
		local isSel = (activeChallengeId ~= nil and entry.Id == activeChallengeId)
		entry.Card.BackgroundColor3 = if isSel then Color3.fromRGB(42, 56, 32) else PALETTE.Card
		entry.Stroke.Thickness = if isSel then 3.2 else 1.6
		entry.Stroke.Transparency = if isSel then 0 else 0.55
	end
end

local function refreshTopHudSummary()
	coinValueLbl.Text = tostring(profile.RadCoins)
	local vId = getSelectedVehicleId()
	local vCfg = Config.VEHICLE_TYPES[vId]
	quickVehBtn.Text = "Auto: " .. (if vCfg then vCfg.DisplayName else vId)

	local cls = ProgressionConfig.PILOT_CLASSES[profile.EquippedClass]
	quickClassBtn.Text = "Clase: " .. (if cls then string.split(cls.Name, " ")[1] else "Base")

	local pending = ProgressionConfig.GetChallengeById(profile.PendingChallengeId)
	if pending then
		pendingChallengeBanner.Text = string.format("DESAFÍO ACTIVO: %s — %s (+%d Monedas Rad)", pending.Title, pending.Description, pending.RewardCoins)
		pendingChallengeBanner.TextColor3 = PALETTE.RadGreen
	else
		pendingChallengeBanner.Text = "Camina hacia una BAHÍA (1-3) para jugar o gira la Ruleta de Desafíos"
		pendingChallengeBanner.TextColor3 = PALETTE.TextSub
	end

	highlightRouletteSelection(profile.PendingChallengeId)
end

local function openStationModal(kind: "None" | "Vehicles" | "Classes" | "Upgrades" | "Roulette" | "Robux")
	activeModal = kind
	vehiclesPage.Visible = (kind == "Vehicles")
	classesPage.Visible = (kind == "Classes")
	upgradesPage.Visible = (kind == "Upgrades")
	roulettePage.Visible = (kind == "Roulette")
	robuxPage.Visible = (kind == "Robux")
	modalBackdrop.Visible = (kind ~= "None")

	if kind == "Vehicles" then
		modalTitle.Text = "PODIO DE VEHÍCULOS 3D"
		modalStroke.Color = PALETTE.Gold
		refreshVehicleModalPreview()
	elseif kind == "Classes" then
		modalTitle.Text = "PUESTO DE CLASES DE PILOTO"
		modalStroke.Color = PALETTE.Blue
		renderClassesPage()
	elseif kind == "Upgrades" then
		modalTitle.Text = "TALLER MECÁNICO DE MEJORAS"
		modalStroke.Color = PALETTE.Green
		renderUpgradesPage()
	elseif kind == "Roulette" then
		modalTitle.Text = "RULETA RADIACTIVA DE DESAFÍOS"
		modalStroke.Color = PALETTE.RadGreen
		highlightRouletteSelection(profile.PendingChallengeId)
	elseif kind == "Robux" then
		modalTitle.Text = "SURTIDOR DE MONEDAS RADIACTIVAS"
		modalStroke.Color = PALETTE.RadGreen
	end
end

closeModalBtn.MouseButton1Click:Connect(function()
	playUiTick(0.95)
	openStationModal("None")
end)
confirmVehBtn.MouseButton1Click:Connect(function()
	playUiTick(1.25)
	openStationModal("None")
end)

quickVehBtn.MouseButton1Click:Connect(function()
	playUiTick(1.2)
	openStationModal("Vehicles")
end)
quickClassBtn.MouseButton1Click:Connect(function()
	playUiTick(1.2)
	openStationModal("Classes")
end)
quickUpgBtn.MouseButton1Click:Connect(function()
	playUiTick(1.2)
	openStationModal("Upgrades")
end)
quickRoulBtn.MouseButton1Click:Connect(function()
	playUiTick(1.2)
	openStationModal("Roulette")
end)
addCoinsBtn.MouseButton1Click:Connect(function()
	playUiTick(1.3)
	openStationModal("Robux")
end)

prevVehBtn.MouseButton1Click:Connect(function()
	playUiTick(1.15)
	selectedVehicleIdx = ((selectedVehicleIdx - 2) % #VEHICLE_IDS) + 1
	local vId = getSelectedVehicleId()
	lobbyActionRemote:FireServer("SetVehicle", { VehicleId = vId })
	refreshTopHudSummary()
	refreshVehicleModalPreview()
	refreshWorldTurntableCar()
end)

nextVehBtn.MouseButton1Click:Connect(function()
	playUiTick(1.25)
	selectedVehicleIdx = (selectedVehicleIdx % #VEHICLE_IDS) + 1
	local vId = getSelectedVehicleId()
	lobbyActionRemote:FireServer("SetVehicle", { VehicleId = vId })
	refreshTopHudSummary()
	refreshVehicleModalPreview()
	refreshWorldTurntableCar()
end)

-- Conectar los ProximityPrompts físicos de las 5 estaciones de Ruta 66
ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, triggerPlayer: Player)
	if triggerPlayer ~= player or phaseVal.Value ~= "Lobby" then
		return
	end
	local pName = prompt.Name
	if pName == "Prompt_VehicleSelect" then
		playUiTick(1.25)
		openStationModal("Vehicles")
	elseif pName == "Prompt_Classes" then
		playUiTick(1.25)
		openStationModal("Classes")
	elseif pName == "Prompt_Upgrades" then
		playUiTick(1.25)
		openStationModal("Upgrades")
	elseif pName == "Prompt_Roulette" then
		playUiTick(1.25)
		openStationModal("Roulette")
	elseif pName == "Prompt_RobuxShop" then
		playUiTick(1.25)
		openStationModal("Robux")
	end
end)

-- Sincronización de perfil y animación de la Ruleta desde el servidor
progressionRemote.OnClientEvent:Connect(function(eventType: string, data: any)
	if eventType == "SyncProfile" and typeof(data) == "table" then
		profile.RadCoins = tonumber(data.RadCoins) or profile.RadCoins
		if typeof(data.UnlockedClasses) == "table" then
			profile.UnlockedClasses = data.UnlockedClasses
		end
		if typeof(data.EquippedClass) == "string" then
			profile.EquippedClass = data.EquippedClass
		end
		if typeof(data.VehicleUpgrades) == "table" then
			profile.VehicleUpgrades = data.VehicleUpgrades
		end
		profile.PendingChallengeId = if typeof(data.PendingChallengeId) == "string" and data.PendingChallengeId ~= ""
			then data.PendingChallengeId
			else nil

		refreshTopHudSummary()
		if activeModal == "Classes" then
			renderClassesPage()
		elseif activeModal == "Upgrades" then
			renderUpgradesPage()
		elseif activeModal == "Vehicles" then
			refreshVehicleModalPreview()
		end
	elseif eventType == "RouletteResult" and typeof(data) == "table" then
		local targetIdx = tonumber(data.Index) or 1
		local finalId = tostring(data.ChallengeId or "")
		isSpinningRoulette = true
		spinRouletteBtn.Text = "GIRANDO RULETA..."
		task.spawn(function()
			local totalSteps = 18 + targetIdx
			for step = 1, totalSteps do
				local curIdx = ((step - 1) % #rouletteCards) + 1
				highlightRouletteSelection(rouletteCards[curIdx].Id)
				playUiTick(1.1 + (curIdx * 0.12), 0.24)
				local progress = step / totalSteps
				task.wait(0.05 + progress * progress * 0.18)
			end
			highlightRouletteSelection(finalId)
			playUiTick(1.95, 0.42)
			isSpinningRoulette = false
			spinRouletteBtn.Text = "VOLVER A GIRAR RULETA"
			refreshTopHudSummary()
		end)
	end
end)

-- =========================================================================
-- OVERLAY DE CUENTA REGRESIVA, TOASTS Y MODO ESPECTADOR
-- =========================================================================
local countdownOverlay = Instance.new("Frame")
countdownOverlay.Size = UDim2.fromScale(1, 1)
countdownOverlay.BackgroundColor3 = Color3.fromRGB(8, 10, 16)
countdownOverlay.BackgroundTransparency = 0.25
countdownOverlay.Visible = false
countdownOverlay.ZIndex = 25
countdownOverlay.Parent = lobbyGui

local countdownLabel = Instance.new("TextLabel")
countdownLabel.Size = UDim2.new(0.8, 0, 0, 110)
countdownLabel.Position = UDim2.fromScale(0.1, 0.42)
countdownLabel.BackgroundTransparency = 1
countdownLabel.Font = Enum.Font.GothamBlack
countdownLabel.TextColor3 = PALETTE.Gold
countdownLabel.TextScaled = true
countdownLabel.ZIndex = 26
countdownLabel.Text = "3"
countdownLabel.Parent = countdownOverlay

local toastLabel = Instance.new("TextLabel")
toastLabel.Size = UDim2.new(0, 440, 0, 38)
toastLabel.AnchorPoint = Vector2.new(0.5, 0)
toastLabel.Position = UDim2.new(0.5, 0, 0, 96)
toastLabel.BackgroundColor3 = Color3.fromRGB(28, 38, 24)
toastLabel.BackgroundTransparency = 0.06
toastLabel.Font = Enum.Font.GothamBold
toastLabel.TextColor3 = PALETTE.RadGreen
toastLabel.TextScaled = true
toastLabel.Visible = false
toastLabel.ZIndex = 35
toastLabel.Parent = playerGui
local toastGui = Instance.new("ScreenGui")
toastGui.Name = "V8_ToastHUD"
toastGui.ResetOnSpawn = false
toastGui.DisplayOrder = 30
toastGui.Parent = playerGui
toastLabel.Parent = toastGui
makeCorner(toastLabel, 8)
makeStroke(toastLabel, PALETTE.RadGreen, 1.4, 0.25)
addPadding(toastLabel, 12, 4)
styleTextBounds(toastLabel, 11, 15)

matchNotificationRemote.OnClientEvent:Connect(function(msg: string)
	toastLabel.Text = tostring(msg)
	toastLabel.Visible = true
	task.delay(3.6, function()
		if toastLabel.Text == tostring(msg) then
			toastLabel.Visible = false
		end
	end)
end)

-- Modo Espectador para Último en Pie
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

-- =========================================================================
-- SINCRONIZACIÓN DE BAHÍAS DE PARTIDA Y FASES
-- =========================================================================
local function countTeams(room: RoomData): (number, number)
	local v = 0
	local c = 0
	for _, m in ipairs(room.Members) do
		if m.Team == "Coyotes" then
			c += 1
		else
			v += 1
		end
	end
	return v, c
end

local function renderBayDock()
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(activeRoomJsonVal.Value)
	end)
	if ok and typeof(decoded) == "table" then
		currentRooms = decoded
	else
		currentRooms = {}
	end

	local myRoom, myMember = getMyRoom()
	if not myRoom or not myMember or phaseVal.Value ~= "Lobby" then
		bayDock.Visible = false
		return
	end

	bayDock.Visible = true
	local isHost = (myRoom.HostUserId == player.UserId)
	local arrow = if isHost then " >" else ""
	local bayTitle = if myRoom.BayIndex then ("BAHÍA " .. tostring(myRoom.BayIndex)) else "SALA"
	local secs = myRoom.AutoStartLeft or 14
	local canStart = (#myRoom.Members >= 2) or (#myRoom.Members >= 1 and myRoom.FillBots)
	local timerTxt = if canStart then string.format("Iniciando en %ds (Sal de la bahía para cancelar)", secs) else "Esperando otro jugador o activa Bots"

	bayHeaderLbl.Text = string.format("%s  •  Host: %s (%d/%d)  •  %s", bayTitle, myRoom.HostName, #myRoom.Members, myRoom.MaxPlayers, timerTxt)
	local aCfg = Config.ARENAS[myRoom.ArenaId]
	local aName = if aCfg then aCfg.DisplayName else myRoom.ArenaId

	bayModeBtn.Text = "MODO: " .. getModeLabel(myRoom.Mode) .. arrow
	bayArenaBtn.Text = "MAPA: " .. aName .. arrow
	bayCapBtn.Text = string.format("CUPO: %d%s", myRoom.MaxPlayers, arrow)
	bayBotsBtn.Text = (if myRoom.FillBots then "Bots: SÍ" else "Bots: NO") .. arrow
	bayBotsBtn.BackgroundColor3 = if myRoom.FillBots then PALETTE.Green else PALETTE.Red
	bayDiffBtn.Text = "IA: " .. getDiffLabel(myRoom.BotDifficulty) .. arrow

	local isTdm = (myRoom.Mode == "TeamDeathmatch")
	bayVigBtn.Visible = isTdm
	bayCoyBtn.Visible = isTdm
	if isTdm then
		local vigC, coyC = countTeams(myRoom)
		local onCoy = (myMember.Team == "Coyotes")
		bayVigBtn.Text = string.format("%sVIGILANTES (%d)", if not onCoy then "* " else "", vigC)
		bayCoyBtn.Text = string.format("%sCOYOTES (%d)", if onCoy then "* " else "", coyC)
		bayVigBtn.BackgroundColor3 = if not onCoy then Color3.fromRGB(28, 114, 214) else Color3.fromRGB(22, 68, 126)
		bayCoyBtn.BackgroundColor3 = if onCoy then Color3.fromRGB(218, 94, 28) else Color3.fromRGB(128, 58, 22)
	end

	if isHost then
		bayStartBtn.Text = "INICIAR PARTIDA YA"
		bayStartBtn.BackgroundColor3 = PALETTE.Green
	else
		bayStartBtn.Text = if myMember.Ready then "* LISTO (Esperando arranque)" else "MARCAR LISTO"
		bayStartBtn.BackgroundColor3 = if myMember.Ready then PALETTE.Blue else PALETTE.Amber
	end
end

local function updatePhaseUI()
	local phase = phaseVal.Value
	if phase == "Lobby" then
		lobbyGui.Enabled = true
		hudBar.Visible = true
		pendingChallengeBanner.Visible = true
		countdownOverlay.Visible = false
		spectatorGui.Enabled = false
		renderBayDock()
		refreshWorldTurntableCar()
	elseif phase == "Countdown" then
		openStationModal("None")
		lobbyGui.Enabled = true
		hudBar.Visible = false
		pendingChallengeBanner.Visible = false
		bayDock.Visible = false
		countdownOverlay.Visible = true
		countdownLabel.Text = string.format(I18n.T("COUNTDOWN_BAR"), timeLeftVal.Value)
		spectatorGui.Enabled = false
	else
		openStationModal("None")
		lobbyGui.Enabled = false
		countdownOverlay.Visible = false
		refreshWorldTurntableCar()
	end
end

phaseVal:GetPropertyChangedSignal("Value"):Connect(updatePhaseUI)
timeLeftVal:GetPropertyChangedSignal("Value"):Connect(function()
	if phaseVal.Value == "Countdown" then
		countdownLabel.Text = string.format(I18n.T("COUNTDOWN_BAR"), timeLeftVal.Value)
	end
end)
activeRoomJsonVal:GetPropertyChangedSignal("Value"):Connect(renderBayDock)

local function rebuildVehicleList()
	local curId = VEHICLE_IDS[selectedVehicleIdx]
	VEHICLE_IDS = VehicleFactory.GetAvailableVehicleIds()
	local idx = if curId then table.find(VEHICLE_IDS, curId) else nil
	selectedVehicleIdx = idx or 1
	local chosen = getSelectedVehicleId()
	lobbyActionRemote:FireServer("SetVehicle", { VehicleId = chosen })
	refreshTopHudSummary()
	refreshWorldTurntableCar()
end

if vehicleMeshesFolder then
	vehicleMeshesFolder.ChildAdded:Connect(rebuildVehicleList)
	vehicleMeshesFolder.ChildRemoved:Connect(rebuildVehicleList)
end

-- Inicializar estado
rebuildVehicleList()
progressionRemote:FireServer("RequestProfile")
updatePhaseUI()

-- Bucle de animación: giro del auto en la plataforma física del Taller, preview modal y modo espectador
RunService.RenderStepped:Connect(function(dt: number)
	if phaseVal.Value == "Lobby" then
		if not worldTurntableCar or not worldTurntableCar.Parent then
			refreshWorldTurntableCar()
		end
		local lobbyFolder = Workspace:FindFirstChild("Route66Lobby")
		local turntable = lobbyFolder and lobbyFolder:FindFirstChild("VehicleTurntable") :: BasePart?
		if worldTurntableCar and turntable then
			worldTurntableAngle += dt * 0.55
			local targetCF = CFrame.new(turntable.Position + Vector3.new(0, worldTurntableOffsetY, 0)) * CFrame.Angles(0, worldTurntableAngle, 0)
			worldTurntableCar:PivotTo(targetCF)
		end

		if activeModal == "Vehicles" and previewCar and previewCar.PrimaryPart then
			previewAngle += dt * 0.75
			local camPos = previewCenter + Vector3.new(math.sin(previewAngle) * previewDist, previewDist * 0.30, math.cos(previewAngle) * previewDist)
			vpCam.CFrame = CFrame.lookAt(camPos, previewCenter)
		end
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
