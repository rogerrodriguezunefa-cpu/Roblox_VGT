local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local I18n = require(Shared:WaitForChild("I18n"))
local VehicleFactory = require(Shared:WaitForChild("VehicleFactory"))
local ProgressionConfig = require(Shared:WaitForChild("ProgressionConfig"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local flipRemote = Remotes:WaitForChild("FlipVehicle") :: RemoteEvent
local firePrimary = Remotes:WaitForChild("FirePrimary") :: RemoteEvent
local fireSpecial = Remotes:WaitForChild("FireSpecial") :: RemoteEvent
local fireExclusiveSpecial = Remotes:WaitForChild("FireExclusiveSpecial") :: RemoteEvent
local selectWeaponSlot = Remotes:WaitForChild("SelectWeaponSlot") :: RemoteEvent
local bulletEffect = Remotes:WaitForChild("BulletEffect") :: RemoteEvent
local selectVehicleRemote = Remotes:WaitForChild("SelectVehicle") :: RemoteEvent
local selectArenaRemote = Remotes:WaitForChild("SelectArena") :: RemoteEvent
local returnToGarageRemote = Remotes:WaitForChild("ReturnToGarage") :: RemoteEvent
local killFeedRemote = Remotes:WaitForChild("KillFeed") :: RemoteEvent

local matchState = ReplicatedStorage:WaitForChild("MatchState")
local phaseVal = matchState:WaitForChild("Phase") :: StringValue
local timeLeftVal = matchState:WaitForChild("TimeLeft") :: IntValue
local winnerVal = matchState:WaitForChild("WinnerText") :: StringValue
local gameModeVal = matchState:WaitForChild("GameMode") :: StringValue
local vigScoreVal = matchState:WaitForChild("TeamVigilantesScore") :: IntValue
local coyScoreVal = matchState:WaitForChild("TeamCoyotesScore") :: IntValue
local aliveCountVal = matchState:WaitForChild("AliveCount") :: IntValue

local activeCar: Model? = nil
local activeSeat: VehicleSeat? = nil
local lockedTarget: Model? = nil
local prevLockedTarget: Model? = nil
local turboEnergy = Config.VEHICLE.TURBO_MAX
local lastFireClient = 0
local lastOverheatClickClient = 0

local lockAcquireSound = Instance.new("Sound")
lockAcquireSound.Name = "LockAcquirePing"
lockAcquireSound.SoundId = "rbxasset://sounds/volume_slider.ogg"
lockAcquireSound.Volume = 0.22
lockAcquireSound.PlaybackSpeed = 1.96
lockAcquireSound.Parent = player:WaitForChild("PlayerGui")

-- Retícula 3D de fijado de objetivo (Lock-on)
local lockGui = Instance.new("BillboardGui")
lockGui.Name = "LockOnReticle"
lockGui.Size = UDim2.new(0, 86, 0, 86)
lockGui.AlwaysOnTop = true
lockGui.Enabled = false
lockGui.Parent = player:WaitForChild("PlayerGui")

local lockBox = Instance.new("Frame")
lockBox.Size = UDim2.fromScale(1, 1)
lockBox.BackgroundTransparency = 1
lockBox.Parent = lockGui

local lockStroke = Instance.new("UIStroke")
lockStroke.Color = Color3.fromRGB(255, 65, 55)
lockStroke.Thickness = 2.5
lockStroke.Parent = lockBox

local lockLabel = Instance.new("TextLabel")
lockLabel.Size = UDim2.new(1, 0, 0, 18)
lockLabel.Position = UDim2.new(0, 0, 1, 2)
lockLabel.BackgroundTransparency = 1
lockLabel.Font = Enum.Font.GothamBlack
lockLabel.TextColor3 = Color3.fromRGB(255, 85, 65)
lockLabel.TextStrokeTransparency = 0.2
lockLabel.TextSize = 12
lockLabel.Text = "[ TARGET ]"
lockLabel.Parent = lockBox

-- ==========================================
-- HUD BÁSICO DE CONDUCCIÓN (Fase 1)
-- ==========================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "V8_StarterHUD"
screenGui.ResetOnSpawn = false
screenGui.Enabled = false
screenGui.Parent = player:WaitForChild("PlayerGui")

local isTouch = UserInputService.TouchEnabled

local container = Instance.new("Frame")
container.Name = "StatsPanel"
container.Size = if isTouch then UDim2.new(0, 224, 0, 134) else UDim2.new(0, 310, 0, 168)
container.Position = if isTouch then UDim2.new(1, -234, 0, 44) else UDim2.new(1, -330, 1, -188)
container.BackgroundColor3 = Color3.fromRGB(18, 20, 26)
container.BackgroundTransparency = 0.25
container.Parent = screenGui

local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 10)
panelCorner.Parent = container

local panelStroke = Instance.new("UIStroke")
panelStroke.Color = Color3.fromRGB(245, 125, 25)
panelStroke.Thickness = 1.6
panelStroke.Transparency = 0.35
panelStroke.Parent = container

local speedLabel = Instance.new("TextLabel")
speedLabel.Name = "SpeedLabel"
speedLabel.Size = UDim2.new(0.5, -10, 0, 32)
speedLabel.Position = UDim2.new(0, 10, 0, 8)
speedLabel.BackgroundTransparency = 1
speedLabel.Font = Enum.Font.GothamBlack
speedLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
speedLabel.TextXAlignment = Enum.TextXAlignment.Left
speedLabel.TextSize = 22
speedLabel.Text = "0 KM/H"
speedLabel.Parent = container

local healthLabel = Instance.new("TextLabel")
healthLabel.Name = "HealthLabel"
healthLabel.Size = UDim2.new(0.5, -10, 0, 32)
healthLabel.Position = UDim2.new(0.5, 0, 0, 8)
healthLabel.BackgroundTransparency = 1
healthLabel.Font = Enum.Font.GothamBold
healthLabel.TextColor3 = Color3.fromRGB(95, 225, 115)
healthLabel.TextXAlignment = Enum.TextXAlignment.Right
healthLabel.TextSize = 18
healthLabel.Text = "HP 100"
healthLabel.Parent = container

local healthBg = Instance.new("Frame")
healthBg.Name = "HealthBg"
healthBg.Size = UDim2.new(1, -20, 0, 14)
healthBg.Position = UDim2.new(0, 10, 0, 44)
healthBg.BackgroundColor3 = Color3.fromRGB(45, 48, 58)
healthBg.BorderSizePixel = 0
healthBg.Parent = container

local healthBgCorner = Instance.new("UICorner")
healthBgCorner.CornerRadius = UDim.new(0, 4)
healthBgCorner.Parent = healthBg

local healthFill = Instance.new("Frame")
healthFill.Name = "HealthFill"
healthFill.Size = UDim2.fromScale(1, 1)
healthFill.BackgroundColor3 = Color3.fromRGB(80, 215, 100)
healthFill.BorderSizePixel = 0
healthFill.Parent = healthBg

local healthFillCorner = Instance.new("UICorner")
healthFillCorner.CornerRadius = UDim.new(0, 4)
healthFillCorner.Parent = healthFill

local turboBg = Instance.new("Frame")
turboBg.Name = "TurboBg"
turboBg.Size = UDim2.new(1, -20, 0, 12)
turboBg.Position = UDim2.new(0, 10, 0, 64)
turboBg.BackgroundColor3 = Color3.fromRGB(45, 48, 58)
turboBg.BorderSizePixel = 0
turboBg.Parent = container

local turboBgCorner = Instance.new("UICorner")
turboBgCorner.CornerRadius = UDim.new(0, 4)
turboBgCorner.Parent = turboBg

local turboFill = Instance.new("Frame")
turboFill.Name = "TurboFill"
turboFill.Size = UDim2.fromScale(1, 1)
turboFill.BackgroundColor3 = Color3.fromRGB(60, 185, 255)
turboFill.BorderSizePixel = 0
turboFill.Parent = turboBg

local turboFillCorner = Instance.new("UICorner")
turboFillCorner.CornerRadius = UDim.new(0, 4)
turboFillCorner.Parent = turboFill

local heatBg = Instance.new("Frame")
heatBg.Name = "HeatBg"
heatBg.Size = UDim2.new(1, -20, 0, 8)
heatBg.Position = UDim2.new(0, 10, 0, 78)
heatBg.BackgroundColor3 = Color3.fromRGB(40, 34, 34)
heatBg.BorderSizePixel = 0
heatBg.Parent = container
Instance.new("UICorner", heatBg).CornerRadius = UDim.new(0, 3)

local heatFill = Instance.new("Frame")
heatFill.Name = "HeatFill"
heatFill.Size = UDim2.fromScale(0, 1)
heatFill.BackgroundColor3 = Color3.fromRGB(255, 165, 45)
heatFill.BorderSizePixel = 0
heatFill.Parent = heatBg
Instance.new("UICorner", heatFill).CornerRadius = UDim.new(0, 3)

local slotLabels: { TextButton } = {}
for s = 1, 3 do
	local slotLbl = Instance.new("TextButton")
	slotLbl.Name = "Slot" .. s
	slotLbl.Size = UDim2.new(0.31, 0, 0, 22)
	slotLbl.Position = UDim2.new(0.025 + (s - 1) * 0.325, 0, 0, 82)
	slotLbl.BackgroundColor3 = Color3.fromRGB(32, 36, 46)
	slotLbl.BackgroundTransparency = 0.2
	slotLbl.Font = Enum.Font.GothamBold
	slotLbl.TextColor3 = Color3.fromRGB(160, 165, 180)
	slotLbl.TextScaled = true
	slotLbl.Text = s .. ": ---"
	slotLbl.Parent = container

	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(0, 4)
	sc.Parent = slotLbl

	slotLbl.MouseButton1Click:Connect(function()
		if activeCar then
			selectWeaponSlot:FireServer(s)
		end
	end)

	slotLabels[s] = slotLbl
end

local exclusiveLabel = Instance.new("TextButton")
exclusiveLabel.Name = "ExclusiveLabel"
exclusiveLabel.AutoButtonColor = true
exclusiveLabel.Size = UDim2.new(1, -20, 0, 26)
exclusiveLabel.Position = UDim2.new(0, 10, 0, 108)
exclusiveLabel.BackgroundColor3 = Color3.fromRGB(24, 42, 32)
exclusiveLabel.BackgroundTransparency = 0.15
exclusiveLabel.Font = Enum.Font.GothamBlack
exclusiveLabel.TextColor3 = Color3.fromRGB(80, 240, 120)
exclusiveLabel.TextSize = 13
exclusiveLabel.Text = "[X] ESPECIAL: 0 (Caja Verde)"
exclusiveLabel.Parent = container

exclusiveLabel.MouseButton1Click:Connect(function()
	if activeCar then
		fireExclusiveSpecial:FireServer(lockedTarget)
	end
end)

local exCorner = Instance.new("UICorner")
exCorner.CornerRadius = UDim.new(0, 6)
exCorner.Parent = exclusiveLabel

local controlsHint = Instance.new("TextLabel")
controlsHint.Name = "ControlsHint"
controlsHint.Size = UDim2.new(1, -20, 0, 26)
controlsHint.Position = UDim2.new(0, 10, 0, 138)
controlsHint.BackgroundTransparency = 1
controlsHint.Font = Enum.Font.Gotham
controlsHint.TextColor3 = Color3.fromRGB(200, 205, 215)
controlsHint.TextXAlignment = Enum.TextXAlignment.Left
controlsHint.TextSize = 10
controlsHint.Text = "1-3: Arma | Q: Disparar | X: Esp | Clic Der/C: Cam 360°"
controlsHint.Visible = not isTouch
controlsHint.Parent = container

-- ==========================================
-- RADAR SONAR CIRCULAR (Enemigos cercanos)
-- ==========================================
local radarFrame = Instance.new("Frame")
radarFrame.Name = "SonarRadar"
radarFrame.Size = if isTouch then UDim2.new(0, 96, 0, 96) else UDim2.new(0, 152, 0, 152)
radarFrame.Position = if isTouch then UDim2.new(0, 12, 0, 48) else UDim2.new(0, 20, 1, -172)
radarFrame.BackgroundColor3 = Color3.fromRGB(10, 28, 18)
radarFrame.BackgroundTransparency = 0.2
radarFrame.Parent = screenGui

local radarCorner = Instance.new("UICorner")
radarCorner.CornerRadius = UDim.new(1, 0)
radarCorner.Parent = radarFrame

local radarStroke = Instance.new("UIStroke")
radarStroke.Color = Color3.fromRGB(65, 225, 115)
radarStroke.Thickness = 2
radarStroke.Parent = radarFrame

local innerRing = Instance.new("Frame")
innerRing.Size = UDim2.fromScale(0.5, 0.5)
innerRing.Position = UDim2.fromScale(0.25, 0.25)
innerRing.BackgroundTransparency = 1
innerRing.Parent = radarFrame

local irCorner = Instance.new("UICorner")
irCorner.CornerRadius = UDim.new(1, 0)
irCorner.Parent = innerRing

local irStroke = Instance.new("UIStroke")
irStroke.Color = Color3.fromRGB(45, 145, 80)
irStroke.Thickness = 1
irStroke.Parent = innerRing

local crossH = Instance.new("Frame")
crossH.Size = UDim2.new(1, 0, 0, 1)
crossH.Position = UDim2.new(0, 0, 0.5, 0)
crossH.BackgroundColor3 = Color3.fromRGB(45, 145, 80)
crossH.BackgroundTransparency = 0.4
crossH.BorderSizePixel = 0
crossH.Parent = radarFrame

local crossV = Instance.new("Frame")
crossV.Size = UDim2.new(0, 1, 1, 0)
crossV.Position = UDim2.new(0.5, 0, 0, 0)
crossV.BackgroundColor3 = Color3.fromRGB(45, 145, 80)
crossV.BackgroundTransparency = 0.4
crossV.BorderSizePixel = 0
crossV.Parent = radarFrame

local playerDot = Instance.new("Frame")
playerDot.Size = UDim2.new(0, 8, 0, 8)
playerDot.Position = UDim2.new(0.5, -4, 0.5, -4)
playerDot.BackgroundColor3 = Color3.fromRGB(95, 255, 145)
playerDot.ZIndex = 3
playerDot.Parent = radarFrame

local pdCorner = Instance.new("UICorner")
pdCorner.CornerRadius = UDim.new(1, 0)
pdCorner.Parent = playerDot

local radarBlips: { Frame } = {}

-- ==========================================
-- CONTROLES TÁCTILES PARA MOBILE (TouchEnabled)
-- ==========================================
local touchFiring = false
local touchTurbo = false

local touchPanel = Instance.new("Frame")
touchPanel.Name = "TouchControls"
touchPanel.Size = UDim2.new(0, 232, 0, 148)
touchPanel.Position = UDim2.new(1, -242, 1, -158)
touchPanel.BackgroundTransparency = 1
touchPanel.Visible = isTouch
touchPanel.Parent = screenGui

local function makeTouchBtn(name: string, text: string, pos: UDim2, size: UDim2, color: Color3): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = size
	btn.Position = pos
	btn.BackgroundColor3 = color
	btn.BackgroundTransparency = 0.14
	btn.Font = Enum.Font.GothamBlack
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.TextScaled = true
	btn.Text = text
	btn.Parent = touchPanel

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = btn

	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = Color3.fromRGB(255, 255, 255)
	s.Transparency = 0.72
	s.Thickness = 1.5
	s.Parent = btn
	return btn
end

local btnFire = makeTouchBtn("BtnFire", "FIRE", UDim2.new(0, 98, 0, 74), UDim2.new(0, 130, 0, 68), Color3.fromRGB(220, 65, 50))
btnFire.MouseButton1Down:Connect(function()
	touchFiring = true
end)
btnFire.MouseButton1Up:Connect(function()
	touchFiring = false
end)
btnFire.MouseLeave:Connect(function()
	touchFiring = false
end)

local btnWpn = makeTouchBtn("BtnWpn", "ARMA", UDim2.new(0, 4, 0, 74), UDim2.new(0, 86, 0, 68), Color3.fromRGB(235, 145, 35))
btnWpn.MouseButton1Click:Connect(function()
	if activeCar then
		fireSpecial:FireServer(false, lockedTarget)
	end
end)

local btnSpec = makeTouchBtn("BtnSpec", "ESP", UDim2.new(0, 4, 0, 16), UDim2.new(0, 52, 0, 48), Color3.fromRGB(55, 195, 95))
btnSpec.MouseButton1Click:Connect(function()
	if activeCar then
		fireExclusiveSpecial:FireServer(lockedTarget)
	end
end)

local btnDrift = makeTouchBtn("BtnDrift", "DRIFT", UDim2.new(0, 62, 0, 16), UDim2.new(0, 56, 0, 48), Color3.fromRGB(245, 125, 25))
btnDrift.MouseButton1Down:Connect(function()
	if activeSeat then
		activeSeat:SetAttribute("IsDrifting", true)
	end
end)
btnDrift.MouseButton1Up:Connect(function()
	if activeSeat then
		activeSeat:SetAttribute("IsDrifting", false)
	end
end)
btnDrift.MouseLeave:Connect(function()
	if activeSeat then
		activeSeat:SetAttribute("IsDrifting", false)
	end
end)

local btnFlip = makeTouchBtn("BtnFlip", "FLIP", UDim2.new(0, 124, 0, 16), UDim2.new(0, 48, 0, 48), Color3.fromRGB(95, 105, 125))
btnFlip.MouseButton1Click:Connect(function()
	if activeCar then
		flipRemote:FireServer()
	end
end)

local btnTurbo = makeTouchBtn("BtnTurbo", "TURBO", UDim2.new(0, 178, 0, 16), UDim2.new(0, 50, 0, 48), Color3.fromRGB(45, 160, 240))
btnTurbo.MouseButton1Down:Connect(function()
	touchTurbo = true
end)
btnTurbo.MouseButton1Up:Connect(function()
	touchTurbo = false
end)
btnTurbo.MouseLeave:Connect(function()
	touchTurbo = false
end)

-- ==========================================
-- HUD DE PARTIDA, KILL FEED Y GARAJE (Fase 5)
-- ==========================================
local matchGui = Instance.new("ScreenGui")
matchGui.Name = "V8_MatchHUD"
matchGui.ResetOnSpawn = false
matchGui.Parent = player:WaitForChild("PlayerGui")

local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = if isTouch then UDim2.new(0, 224, 0, 30) else UDim2.new(0, 440, 0, 42)
topBar.Position = if isTouch then UDim2.new(1, -234, 0, 8) else UDim2.new(0.5, -220, 0, 14)
topBar.BackgroundColor3 = Color3.fromRGB(18, 20, 26)
topBar.BackgroundTransparency = 0.2
topBar.Parent = matchGui

local topCorner = Instance.new("UICorner")
topCorner.CornerRadius = UDim.new(0, 8)
topCorner.Parent = topBar

local matchLabel = Instance.new("TextLabel")
matchLabel.Size = UDim2.new(1, -8, 1, 0)
matchLabel.Position = UDim2.new(0, 4, 0, 0)
matchLabel.BackgroundTransparency = 1
matchLabel.Font = Enum.Font.GothamBlack
matchLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
matchLabel.TextScaled = isTouch
matchLabel.TextSize = 16
matchLabel.Text = "03:00  |  BAJAS: 0"
matchLabel.Parent = topBar

-- Píldora en vivo del Desafío de la Ruleta durante la partida
local challengeHudFrame = Instance.new("Frame")
challengeHudFrame.Name = "ActiveChallengeHUD"
challengeHudFrame.Size = if isTouch then UDim2.new(0, 250, 0, 26) else UDim2.new(0, 420, 0, 28)
challengeHudFrame.Position = if isTouch then UDim2.new(0.5, -125, 0, 8) else UDim2.new(0.5, -210, 0, 60)
challengeHudFrame.BackgroundColor3 = Color3.fromRGB(18, 26, 16)
challengeHudFrame.BackgroundTransparency = 0.14
challengeHudFrame.Visible = false
challengeHudFrame.Parent = matchGui
Instance.new("UICorner", challengeHudFrame).CornerRadius = UDim.new(0, 7)
local chHudStroke = Instance.new("UIStroke")
chHudStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
chHudStroke.Color = Color3.fromRGB(185, 248, 48)
chHudStroke.Thickness = 1.4
chHudStroke.Parent = challengeHudFrame
ProgressionConfig.CreateRadCoinIcon(challengeHudFrame, UDim2.new(0, 18, 0, 18), UDim2.new(0, 8, 0.5, 0), Vector2.new(0, 0.5))

local challengeHudLabel = Instance.new("TextLabel")
challengeHudLabel.Size = UDim2.new(1, -36, 1, 0)
challengeHudLabel.Position = UDim2.new(0, 32, 0, 0)
challengeHudLabel.BackgroundTransparency = 1
challengeHudLabel.Font = Enum.Font.GothamBold
challengeHudLabel.TextColor3 = Color3.fromRGB(195, 255, 55)
challengeHudLabel.TextXAlignment = Enum.TextXAlignment.Left
challengeHudLabel.TextScaled = true
challengeHudLabel.Text = ""
challengeHudLabel.Parent = challengeHudFrame

local killFeedLabel = Instance.new("TextLabel")
killFeedLabel.Name = "KillFeedLabel"
killFeedLabel.Size = UDim2.new(0, 380, 0, 32)
killFeedLabel.Position = UDim2.new(0.5, -190, 0, 62)
killFeedLabel.BackgroundColor3 = Color3.fromRGB(25, 20, 20)
killFeedLabel.BackgroundTransparency = 0.3
killFeedLabel.Font = Enum.Font.GothamBold
killFeedLabel.TextColor3 = Color3.fromRGB(255, 200, 75)
killFeedLabel.TextSize = 15
killFeedLabel.Text = ""
killFeedLabel.Visible = false
killFeedLabel.Parent = matchGui

local kfCorner = Instance.new("UICorner")
kfCorner.CornerRadius = UDim.new(0, 6)
kfCorner.Parent = killFeedLabel

local winnerBanner = Instance.new("TextLabel")
winnerBanner.Name = "WinnerBanner"
winnerBanner.Size = UDim2.new(0, 480, 0, 64)
winnerBanner.Position = UDim2.new(0.5, -240, 0.25, 0)
winnerBanner.BackgroundColor3 = Color3.fromRGB(20, 22, 30)
winnerBanner.BackgroundTransparency = 0.15
winnerBanner.Font = Enum.Font.GothamBlack
winnerBanner.TextColor3 = Color3.fromRGB(255, 215, 65)
winnerBanner.TextScaled = true
winnerBanner.Visible = false
winnerBanner.Parent = matchGui

local wbCorner = Instance.new("UICorner")
wbCorner.CornerRadius = UDim.new(0, 10)
wbCorner.Parent = winnerBanner

local garageBtn = Instance.new("TextButton")
garageBtn.Name = "GarageButton"
garageBtn.Size = if isTouch then UDim2.new(0, 88, 0, 34) else UDim2.new(0, 130, 0, 36)
garageBtn.Position = if isTouch then UDim2.new(0, 10, 0, 8) else UDim2.new(0, 16, 0, 14)
garageBtn.BackgroundColor3 = Color3.fromRGB(28, 34, 48)
garageBtn.Font = Enum.Font.GothamBold
garageBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
garageBtn.TextSize = if isTouch then 12 else 14
garageBtn.Text = "Garaje [M]"
garageBtn.Parent = matchGui

local gbCorner = Instance.new("UICorner")
gbCorner.CornerRadius = UDim.new(0, 8)
gbCorner.Parent = garageBtn

local gbStroke = Instance.new("UIStroke")
gbStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
gbStroke.Color = Color3.fromRGB(90, 110, 150)
gbStroke.Transparency = 0.45
gbStroke.Parent = garageBtn

local arenaBtn = Instance.new("TextButton")
arenaBtn.Name = "ArenaButton"
arenaBtn.Size = if isTouch then UDim2.new(0, 84, 0, 34) else UDim2.new(0, 130, 0, 36)
arenaBtn.Position = if isTouch then UDim2.new(0, 104, 0, 8) else UDim2.new(0, 154, 0, 14)
arenaBtn.BackgroundColor3 = Color3.fromRGB(28, 34, 48)
arenaBtn.Font = Enum.Font.GothamBold
arenaBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
arenaBtn.TextSize = if isTouch then 12 else 14
arenaBtn.Text = "Mapas [N]"
arenaBtn.Parent = matchGui

local abCorner = Instance.new("UICorner")
abCorner.CornerRadius = UDim.new(0, 8)
abCorner.Parent = arenaBtn

local abStroke = Instance.new("UIStroke")
abStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
abStroke.Color = Color3.fromRGB(90, 110, 150)
abStroke.Transparency = 0.45
abStroke.Parent = arenaBtn

local langBtn = Instance.new("TextButton")
langBtn.Name = "LangButton"
langBtn.Size = if isTouch then UDim2.new(0, 42, 0, 34) else UDim2.new(0, 56, 0, 36)
langBtn.Position = if isTouch then UDim2.new(0, 194, 0, 8) else UDim2.new(0, 292, 0, 14)
langBtn.BackgroundColor3 = Color3.fromRGB(38, 44, 62)
langBtn.Font = Enum.Font.GothamBlack
langBtn.TextColor3 = Color3.fromRGB(255, 215, 85)
langBtn.TextSize = 14
langBtn.Text = string.upper(I18n.Lang)
langBtn.Parent = matchGui

local lbCorner = Instance.new("UICorner")
lbCorner.CornerRadius = UDim.new(0, 8)
lbCorner.Parent = langBtn

local camResetBtn = Instance.new("TextButton")
camResetBtn.Name = "CamResetButton"
camResetBtn.Size = if isTouch then UDim2.new(0, 52, 0, 34) else UDim2.new(0, 84, 0, 36)
camResetBtn.Position = if isTouch then UDim2.new(0, 242, 0, 8) else UDim2.new(0, 356, 0, 14)
camResetBtn.BackgroundColor3 = Color3.fromRGB(32, 40, 56)
camResetBtn.Font = Enum.Font.GothamBold
camResetBtn.TextColor3 = Color3.fromRGB(140, 220, 255)
camResetBtn.TextSize = if isTouch then 11 else 13
camResetBtn.Text = if isTouch then "CAM" else "Cam [C]"
camResetBtn.Parent = matchGui

local crCorner = Instance.new("UICorner")
crCorner.CornerRadius = UDim.new(0, 8)
crCorner.Parent = camResetBtn

local garageFrame = Instance.new("Frame")
garageFrame.Name = "GarageFrame"
garageFrame.AnchorPoint = Vector2.new(0.5, 0.5)
garageFrame.Size = UDim2.fromScale(0.9, 0.84)
garageFrame.Position = UDim2.fromScale(0.5, 0.5)
garageFrame.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
garageFrame.BackgroundTransparency = 0.05
garageFrame.Visible = false
garageFrame.Active = true
garageFrame.Parent = matchGui

-- Botón invisible Modal para asegurar que el ratón esté libre para hacer clics
local garageModal = Instance.new("TextButton")
garageModal.Name = "ModalFreeMouse"
garageModal.Size = UDim2.new(0, 0, 0, 0)
garageModal.BackgroundTransparency = 1
garageModal.Text = ""
garageModal.Modal = true
garageModal.Parent = garageFrame

local gfConstraint = Instance.new("UISizeConstraint")
gfConstraint.MaxSize = Vector2.new(680, 500)
gfConstraint.Parent = garageFrame

local gfCorner = Instance.new("UICorner")
gfCorner.CornerRadius = UDim.new(0, 12)
gfCorner.Parent = garageFrame

local gfTitle = Instance.new("TextLabel")
gfTitle.Size = UDim2.new(1, -60, 0, 38)
gfTitle.Position = UDim2.new(0, 16, 0, 0)
gfTitle.BackgroundTransparency = 1
gfTitle.Font = Enum.Font.GothamBlack
gfTitle.TextColor3 = Color3.fromRGB(255, 210, 80)
gfTitle.TextSize = 18
gfTitle.TextXAlignment = Enum.TextXAlignment.Left
gfTitle.Text = "ELIGE TU VEHÍCULO DE VIGILANTE 8 (13)"
gfTitle.Parent = garageFrame

-- Botón de cerrar [X]
local gfClose = Instance.new("TextButton")
gfClose.Name = "CloseBtn"
gfClose.Size = UDim2.new(0, 32, 0, 32)
gfClose.Position = UDim2.new(1, -40, 0, 4)
gfClose.BackgroundColor3 = Color3.fromRGB(45, 30, 30)
gfClose.Font = Enum.Font.GothamBold
gfClose.TextColor3 = Color3.fromRGB(255, 100, 100)
gfClose.TextSize = 16
gfClose.Text = "X"
gfClose.Parent = garageFrame
Instance.new("UICorner", gfClose).CornerRadius = UDim.new(0, 6)
gfClose.Activated:Connect(function()
	garageFrame.Visible = false
end)

local garageScroll = Instance.new("ScrollingFrame")
garageScroll.Name = "GarageScroll"
garageScroll.Size = UDim2.new(1, -24, 1, -50)
garageScroll.Position = UDim2.new(0, 12, 0, 42)
garageScroll.BackgroundTransparency = 1
garageScroll.ScrollBarThickness = 6
garageScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
garageScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
garageScroll.Parent = garageFrame

local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.new(0, 200, 0, 275)
grid.CellPadding = UDim2.new(0, 10, 0, 10)
grid.Parent = garageScroll

local langUpdaters: { () -> () } = {}

local function addStatBar(parent: Instance, yPos: number, labelKey: string, ratio: number, barColor: Color3)
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.45, -7, 0, 14)
	lbl.Position = UDim2.new(0, 7, 0, yPos)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextColor3 = Color3.fromRGB(190, 195, 210)
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextSize = 10
	lbl.Text = I18n.T(labelKey)
	lbl.Parent = parent

	table.insert(langUpdaters, function()
		lbl.Text = I18n.T(labelKey)
	end)

	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(0.55, -7, 0, 10)
	bg.Position = UDim2.new(0.45, 0, 0, yPos + 2)
	bg.BackgroundColor3 = Color3.fromRGB(45, 48, 60)
	bg.BorderSizePixel = 0
	bg.Parent = parent

	local bgC = Instance.new("UICorner")
	bgC.CornerRadius = UDim.new(0, 3)
	bgC.Parent = bg

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(math.clamp(ratio, 0.05, 1), 1)
	fill.BackgroundColor3 = barColor
	fill.BorderSizePixel = 0
	fill.Parent = bg

	local fC = Instance.new("UICorner")
	fC.CornerRadius = UDim.new(0, 3)
	fC.Parent = fill
end

for _, vId in ipairs(VehicleFactory.GetAvailableVehicleIds()) do
	local vCfg = Config.VEHICLE_TYPES[vId]
	if not vCfg or not vCfg.Enabled then
		continue
	end
	local card = Instance.new("TextButton")
	card.Name = "Card_" .. vId
	card.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
	card.Text = ""
	card.Parent = garageScroll

	local cCorner = Instance.new("UICorner")
	cCorner.CornerRadius = UDim.new(0, 8)
	cCorner.Parent = card

	-- Vista previa 3D del vehículo LEGO en ViewportFrame
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Preview3D"
	viewport.Size = UDim2.new(1, -14, 0, 76)
	viewport.Position = UDim2.new(0, 7, 0, 7)
	viewport.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
	viewport.Ambient = Color3.fromRGB(190, 195, 210)
	viewport.LightColor = Color3.fromRGB(255, 255, 255)
	viewport.LightDirection = Vector3.new(-1, -1, 1)
	viewport.Active = false
	viewport.Parent = card

	local vpCorner = Instance.new("UICorner")
	vpCorner.CornerRadius = UDim.new(0, 6)
	vpCorner.Parent = viewport

	local world = Instance.new("WorldModel")
	world.Parent = viewport

	local previewCar = VehicleFactory.CreateCar({
		Name = "Preview_" .. vId,
		CFrame = CFrame.new(0, 0, 0),
		IsBot = false,
		VehicleType = vId,
	})
	for _, desc in ipairs(previewCar:GetDescendants()) do
		if desc:IsA("ProximityPrompt") or desc:IsA("BillboardGui") then
			desc:Destroy()
		end
	end
	previewCar.Parent = world

	local vpCam = Instance.new("Camera")
	local vScale = vCfg.Scale or Config.VEHICLE.SCALE or 1.35
	vpCam.CFrame = CFrame.lookAt(Vector3.new(11.5, 5.2, -13.5) * vScale, Vector3.new(0, 1.0 * vScale, 0))
	vpCam.Parent = viewport
	viewport.CurrentCamera = vpCam

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, -14, 0, 20)
	nameLbl.Position = UDim2.new(0, 7, 0, 86)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBlack
	nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	nameLbl.TextScaled = true
	nameLbl.Text = vCfg.DisplayName
	nameLbl.Active = false
	nameLbl.Parent = card

	local charLbl = Instance.new("TextLabel")
	charLbl.Size = UDim2.new(1, -14, 0, 15)
	charLbl.Position = UDim2.new(0, 7, 0, 106)
	charLbl.BackgroundTransparency = 1
	charLbl.Font = Enum.Font.GothamBold
	charLbl.TextColor3 = Color3.fromRGB(255, 205, 85)
	charLbl.TextSize = 11
	charLbl.Text = vCfg.Character
	charLbl.Active = false
	charLbl.Parent = card

	local statsLbl = Instance.new("TextLabel")
	statsLbl.Size = UDim2.new(1, -14, 0, 44)
	statsLbl.Position = UDim2.new(0, 7, 0, 122)
	statsLbl.BackgroundTransparency = 1
	statsLbl.Font = Enum.Font.Gotham
	statsLbl.TextColor3 = Color3.fromRGB(195, 200, 215)
	statsLbl.TextWrapped = true
	statsLbl.TextYAlignment = Enum.TextYAlignment.Top
	statsLbl.TextSize = 10
	statsLbl.Text = string.format("%s\n%s", vCfg.SpecialName, I18n.T("DESC_" .. vId))
	statsLbl.Active = false
	statsLbl.Parent = card

	table.insert(langUpdaters, function()
		statsLbl.Text = string.format("%s\n%s", vCfg.SpecialName, I18n.T("DESC_" .. vId))
	end)

	addStatBar(card, 172, "STAT_SPEED", vCfg.MaxSpeed / 85, Color3.fromRGB(60, 185, 255))
	addStatBar(card, 192, "STAT_ARMOR", vCfg.MaxHealth / 170, Color3.fromRGB(80, 215, 110))
	addStatBar(card, 212, "STAT_SPECIAL", (vCfg.SpecialPower or 70) / 100, Color3.fromRGB(255, 115, 55))

	-- Botón destacado para elegir
	local chooseBtn = Instance.new("TextButton")
	chooseBtn.Name = "ChooseBtn"
	chooseBtn.Size = UDim2.new(1, -14, 0, 28)
	chooseBtn.Position = UDim2.new(0, 7, 0, 238)
	chooseBtn.BackgroundColor3 = Color3.fromRGB(245, 125, 25)
	chooseBtn.Font = Enum.Font.GothamBlack
	chooseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	chooseBtn.TextSize = 12
	chooseBtn.Text = "ELEGIR AUTO"
	chooseBtn.Parent = card
	Instance.new("UICorner", chooseBtn).CornerRadius = UDim.new(0, 6)

	local function onSelectVehicle()
		garageFrame.Visible = false
		selectVehicleRemote:FireServer(vId)
	end
	card.Activated:Connect(onSelectVehicle)
	chooseBtn.Activated:Connect(onSelectVehicle)
end

local arenaFrame = Instance.new("Frame")
arenaFrame.Name = "ArenaFrame"
arenaFrame.AnchorPoint = Vector2.new(0.5, 0.5)
arenaFrame.Size = UDim2.fromScale(0.9, 0.8)
arenaFrame.Position = UDim2.fromScale(0.5, 0.5)
arenaFrame.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
arenaFrame.BackgroundTransparency = 0.06
arenaFrame.Visible = false
arenaFrame.Active = true
arenaFrame.Parent = matchGui

local arenaModal = Instance.new("TextButton")
arenaModal.Name = "ModalFreeMouseArena"
arenaModal.Size = UDim2.new(0, 0, 0, 0)
arenaModal.BackgroundTransparency = 1
arenaModal.Text = ""
arenaModal.Modal = true
arenaModal.Parent = arenaFrame

local afConstraint = Instance.new("UISizeConstraint")
afConstraint.MaxSize = Vector2.new(680, 460)
afConstraint.Parent = arenaFrame

local afCorner = Instance.new("UICorner")
afCorner.CornerRadius = UDim.new(0, 12)
afCorner.Parent = arenaFrame

local afTitle = Instance.new("TextLabel")
afTitle.Size = UDim2.new(1, -60, 0, 38)
afTitle.Position = UDim2.new(0, 16, 0, 0)
afTitle.BackgroundTransparency = 1
afTitle.Font = Enum.Font.GothamBlack
afTitle.TextColor3 = Color3.fromRGB(115, 220, 255)
afTitle.TextSize = 18
afTitle.TextXAlignment = Enum.TextXAlignment.Left
afTitle.Text = "ELIGE LA ARENA DE COMBATE (10)"
afTitle.Parent = arenaFrame

local afClose = Instance.new("TextButton")
afClose.Name = "CloseBtn"
afClose.Size = UDim2.new(0, 32, 0, 32)
afClose.Position = UDim2.new(1, -40, 0, 4)
afClose.BackgroundColor3 = Color3.fromRGB(45, 30, 30)
afClose.Font = Enum.Font.GothamBold
afClose.TextColor3 = Color3.fromRGB(255, 100, 100)
afClose.TextSize = 16
afClose.Text = "X"
afClose.Parent = arenaFrame
Instance.new("UICorner", afClose).CornerRadius = UDim.new(0, 6)
afClose.Activated:Connect(function()
	arenaFrame.Visible = false
end)

local arenaScroll = Instance.new("ScrollingFrame")
arenaScroll.Name = "ArenaScroll"
arenaScroll.Size = UDim2.new(1, -24, 1, -50)
arenaScroll.Position = UDim2.new(0, 12, 0, 42)
arenaScroll.BackgroundTransparency = 1
arenaScroll.ScrollBarThickness = 6
arenaScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
arenaScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
arenaScroll.Parent = arenaFrame

local arenaGrid = Instance.new("UIGridLayout")
arenaGrid.CellSize = UDim2.new(0, 195, 0, 165)
arenaGrid.CellPadding = UDim2.new(0, 10, 0, 10)
arenaGrid.Parent = arenaScroll

for _, aId in ipairs(Config.ARENA_ORDER) do
	local aCfg = Config.ARENAS[aId]
	local card = Instance.new("TextButton")
	card.Name = "Arena_" .. aId
	card.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
	card.Text = ""
	card.Parent = arenaScroll

	local cCorner = Instance.new("UICorner")
	cCorner.CornerRadius = UDim.new(0, 8)
	cCorner.Parent = card

	local swatch = Instance.new("Frame")
	swatch.Size = UDim2.new(1, -14, 0, 10)
	swatch.Position = UDim2.new(0, 7, 0, 7)
	swatch.BackgroundColor3 = aCfg.FloorColor
	swatch.BorderSizePixel = 0
	swatch.Active = false
	swatch.Parent = card

	local sCorner = Instance.new("UICorner")
	sCorner.CornerRadius = UDim.new(0, 4)
	sCorner.Parent = swatch

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, -14, 0, 22)
	nameLbl.Position = UDim2.new(0, 7, 0, 20)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBlack
	nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	nameLbl.TextScaled = true
	nameLbl.Text = aCfg.DisplayName
	nameLbl.Active = false
	nameLbl.Parent = card

	local locLbl = Instance.new("TextLabel")
	locLbl.Size = UDim2.new(1, -14, 0, 16)
	locLbl.Position = UDim2.new(0, 7, 0, 42)
	locLbl.BackgroundTransparency = 1
	locLbl.Font = Enum.Font.GothamBold
	locLbl.TextColor3 = if aCfg.Unlockable then Color3.fromRGB(255, 165, 75) else Color3.fromRGB(120, 225, 255)
	locLbl.TextSize = 11
	locLbl.Text = aCfg.Location
	locLbl.Active = false
	locLbl.Parent = card

	local descLbl = Instance.new("TextLabel")
	descLbl.Size = UDim2.new(1, -14, 0, 58)
	descLbl.Position = UDim2.new(0, 7, 0, 58)
	descLbl.BackgroundTransparency = 1
	descLbl.Font = Enum.Font.Gotham
	descLbl.TextColor3 = Color3.fromRGB(195, 200, 215)
	descLbl.TextWrapped = true
	descLbl.TextYAlignment = Enum.TextYAlignment.Top
	descLbl.TextSize = 10
	descLbl.Text = I18n.T("ARENA_" .. aId)
	descLbl.Active = false
	descLbl.Parent = card

	table.insert(langUpdaters, function()
		descLbl.Text = I18n.T("ARENA_" .. aId)
	end)

	local chooseArenaBtn = Instance.new("TextButton")
	chooseArenaBtn.Name = "ChooseArenaBtn"
	chooseArenaBtn.Size = UDim2.new(1, -14, 0, 26)
	chooseArenaBtn.Position = UDim2.new(0, 7, 0, 128)
	chooseArenaBtn.BackgroundColor3 = Color3.fromRGB(45, 125, 245)
	chooseArenaBtn.Font = Enum.Font.GothamBlack
	chooseArenaBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	chooseArenaBtn.TextSize = 12
	chooseArenaBtn.Text = "CARGAR ARENA"
	chooseArenaBtn.Parent = card
	Instance.new("UICorner", chooseArenaBtn).CornerRadius = UDim.new(0, 6)

	local function onSelectArena()
		arenaFrame.Visible = false
		selectArenaRemote:FireServer(aId)
	end
	card.Activated:Connect(onSelectArena)
	chooseArenaBtn.Activated:Connect(onSelectArena)
end

local function refreshLanguage()
	langBtn.Text = string.upper(I18n.Lang)
	garageBtn.Text = I18n.T("GARAGE_BTN")
	arenaBtn.Text = I18n.T("MAPS_BTN")
	gfTitle.Text = I18n.T("CHOOSE_VEHICLE")
	afTitle.Text = I18n.T("CHOOSE_ARENA")
	controlsHint.Text = I18n.T("CONTROLS_HINT")
	for _, fn in ipairs(langUpdaters) do
		fn()
	end
end

refreshLanguage()

langBtn.MouseButton1Click:Connect(function()
	I18n.Toggle()
	refreshLanguage()
end)

arenaBtn.MouseButton1Click:Connect(function()
	arenaFrame.Visible = not arenaFrame.Visible
	if arenaFrame.Visible then
		garageFrame.Visible = false
	end
end)

garageBtn.MouseButton1Click:Connect(function()
	garageFrame.Visible = not garageFrame.Visible
	if garageFrame.Visible then
		arenaFrame.Visible = false
	end
end)

killFeedRemote.OnClientEvent:Connect(function(attackerName: string, victimName: string)
	local msg = string.format(I18n.T("KILLED_MSG"), attackerName, victimName)
	killFeedLabel.Text = msg
	killFeedLabel.Visible = true
	task.delay(3.5, function()
		if killFeedLabel.Text == msg then
			killFeedLabel.Visible = false
		end
	end)
end)

-- ==========================================
-- DETECCIÓN DE ASIENTO Y CONTROLES
-- ==========================================
local function setMobileJumpVisible(visible: boolean)
	local pGui = player:FindFirstChild("PlayerGui")
	local touchGui = pGui and pGui:FindFirstChild("TouchGui")
	local frame = touchGui and touchGui:FindFirstChild("TouchControlFrame")
	local jumpBtn = frame and frame:FindFirstChild("JumpButton") :: GuiObject?
	if jumpBtn then
		jumpBtn.Visible = visible
	end
end

local function onSeated(active: boolean, seatPart: BasePart?)
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if active and seatPart and seatPart:IsA("VehicleSeat") then
		local car = seatPart.Parent
		if car and car:IsA("Model") and car:GetAttribute("IsVehicle") then
			activeCar = car
			activeSeat = seatPart
			screenGui.Enabled = true
			if humanoid and phaseVal.Value == "EnPartida" then
				humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
				humanoid.Jump = false
			end
			setMobileJumpVisible(phaseVal.Value ~= "EnPartida")
			if camera then
				camera.CameraType = Enum.CameraType.Scriptable
			end
			return
		end
	end

	activeCar = nil
	activeSeat = nil
	screenGui.Enabled = false
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	end
	setMobileJumpVisible(true)
	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end
end

local function hookCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Seated:Connect(onSeated)
	humanoid:GetPropertyChangedSignal("Jump"):Connect(function()
		if activeCar and phaseVal.Value == "EnPartida" and humanoid.Jump then
			humanoid.Jump = false
		end
	end)
	if humanoid.SeatPart then
		onSeated(true, humanoid.SeatPart)
	end
end

if player.Character then
	hookCharacter(player.Character)
end
player.CharacterAdded:Connect(hookCharacter)

-- Estado de Cámara Orbital 360° (PC, Consola y Mobile)
local camYawOffset = 0
local camPitch = math.rad(18)
local camDistance = 30
local isOrbitDragging = false
local rightClickStartPos: Vector3? = nil
local lastMousePos: Vector2? = nil
local lastManualCamTime = 0
local orbitTouchInput: InputObject? = nil
local gamepadRightStick = Vector2.zero

local function resetCameraOrbit()
	camYawOffset = 0
	camPitch = math.rad(18)
	camDistance = 30
	lastManualCamTime = 0
end

camResetBtn.MouseButton1Click:Connect(resetCameraOrbit)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.M or input.KeyCode == Enum.KeyCode.DPadLeft
		or input.KeyCode == Enum.KeyCode.N or input.KeyCode == Enum.KeyCode.DPadRight
	then
		return
	end
	if not activeCar then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.MouseButton3 then
		isOrbitDragging = true
		rightClickStartPos = input.Position
		lastMousePos = Vector2.new(input.Position.X, input.Position.Y)
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		return
	elseif input.UserInputType == Enum.UserInputType.Touch and not orbitTouchInput then
		orbitTouchInput = input
		return
	end

	if input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.ButtonR3 then
		resetCameraOrbit()
	elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.DPadUp then
		flipRemote:FireServer()
	elseif input.KeyCode == Enum.KeyCode.One then
		selectWeaponSlot:FireServer(1)
	elseif input.KeyCode == Enum.KeyCode.Two then
		selectWeaponSlot:FireServer(2)
	elseif input.KeyCode == Enum.KeyCode.Three then
		selectWeaponSlot:FireServer(3)
	elseif input.KeyCode == Enum.KeyCode.ButtonL1 then
		local curSlot = (activeCar:GetAttribute("ActiveSlot") :: number?) or 1
		selectWeaponSlot:FireServer((curSlot % 3) + 1)
	elseif input.KeyCode == Enum.KeyCode.X or input.KeyCode == Enum.KeyCode.ButtonY then
		fireExclusiveSpecial:FireServer(lockedTarget)
	elseif input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonX then
		local wantsCombo = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
		fireSpecial:FireServer(wantsCombo, lockedTarget)
	end
end)

UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
	if not activeCar then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement and isOrbitDragging then
		local delta = input.Delta
		if delta.Magnitude == 0 and lastMousePos then
			local cur = Vector2.new(input.Position.X, input.Position.Y)
			delta = Vector3.new(cur.X - lastMousePos.X, cur.Y - lastMousePos.Y, 0)
			lastMousePos = cur
		end
		camYawOffset -= delta.X * 0.0065
		camPitch = math.clamp(camPitch + delta.Y * 0.0045, math.rad(5), math.rad(58))
		lastManualCamTime = os.clock()
	elseif input.UserInputType == Enum.UserInputType.MouseWheel and not gameProcessed then
		camDistance = math.clamp(camDistance - input.Position.Z * 2.5, 16, 48)
	elseif input.UserInputType == Enum.UserInputType.Touch and input == orbitTouchInput and not gameProcessed then
		camYawOffset -= input.Delta.X * 0.008
		camPitch = math.clamp(camPitch + input.Delta.Y * 0.005, math.rad(5), math.rad(58))
		lastManualCamTime = os.clock()
	elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
		local pos = input.Position
		if math.abs(pos.X) > 0.15 or math.abs(pos.Y) > 0.15 then
			gamepadRightStick = Vector2.new(pos.X, pos.Y)
		else
			gamepadRightStick = Vector2.zero
		end
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.MouseButton3 then
		isOrbitDragging = false
		lastMousePos = nil
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		-- Si fue un clic derecho rápido sin arrastrar, disparar el arma especial igual que antes
		if activeCar and input.UserInputType == Enum.UserInputType.MouseButton2 and rightClickStartPos then
			if (input.Position - rightClickStartPos).Magnitude < 6 then
				local wantsCombo = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
				fireSpecial:FireServer(wantsCombo, lockedTarget)
			end
		end
		rightClickStartPos = nil
	elseif input == orbitTouchInput then
		orbitTouchInput = nil
	end
end)

-- ==========================================
-- BUCLE DE CONDUCCIÓN Y CÁMARA ARCADE
-- ==========================================
RunService.RenderStepped:Connect(function(dt: number)
	-- Actualizar barra superior de partida (siempre visible)
	local totalSec = timeLeftVal.Value
	local mins = math.floor(totalSec / 60)
	local secs = totalSec % 60
	local ls = player:FindFirstChild("leaderstats")
	local killsVal = ls and ls:FindFirstChild("Eliminaciones") :: IntValue?
	local deathsVal = ls and ls:FindFirstChild("Muertes") :: IntValue?
	local dmgVal = ls and ls:FindFirstChild("Daño") :: IntValue?
	local kills = if killsVal then killsVal.Value else 0
	local deaths = if deathsVal then deathsVal.Value else 0
	local dmg = if dmgVal then dmgVal.Value else 0

	local curPhase = phaseVal.Value
	local curMode = gameModeVal.Value
	local inMatch = (curPhase == "EnPartida")
	garageBtn.Visible = false
	if garageFrame.Visible then
		garageFrame.Visible = false
	end
	arenaBtn.Visible = false
	camResetBtn.Visible = inMatch
	camResetBtn.Position = if isTouch then UDim2.new(0, 58, 0, 8) else UDim2.new(0, 80, 0, 14)
	langBtn.Visible = (curPhase ~= "Lobby")
	langBtn.Position = if isTouch then UDim2.new(0, 10, 0, 8) else UDim2.new(0, 16, 0, 14)
	topBar.Visible = (curPhase ~= "Lobby")

	-- Mostrar progreso del Desafío de la Ruleta en partida
	local activeChId = (player:GetAttribute("ActiveChallengeId") :: string?) or ""
	if inMatch and activeChId ~= "" then
		local chDef = ProgressionConfig.GetChallengeById(activeChId)
		local prog = (player:GetAttribute("ChallengeProgress") :: number?) or 0
		local goal = (player:GetAttribute("ChallengeGoal") :: number?) or 1
		local remSec = (player:GetAttribute("ChallengeTimeLeft") :: number?) or 0
		if chDef and remSec > 0 then
			challengeHudFrame.Visible = true
			challengeHudLabel.Text = string.format("%s: %d/%d  •  %ds  (+%d RAD)", chDef.Title, prog, goal, remSec, chDef.RewardCoins)
		else
			challengeHudFrame.Visible = false
		end
	else
		challengeHudFrame.Visible = false
	end

	if curPhase == "Lobby" then
		matchLabel.Text = I18n.T("LOBBY_BAR")
		winnerBanner.Visible = false
		garageFrame.Visible = false
		arenaFrame.Visible = false
	elseif curPhase == "Countdown" then
		matchLabel.Text = string.format(I18n.T("COUNTDOWN_BAR"), totalSec)
		winnerBanner.Visible = false
		garageFrame.Visible = false
		arenaFrame.Visible = false
	elseif curPhase == "FinRonda" then
		matchLabel.Text = string.format(I18n.T("NEW_ROUND") .. "  |  %d / %d / %d", totalSec, kills, deaths, dmg)
		winnerBanner.Text = winnerVal.Value
		winnerBanner.Visible = true
		garageFrame.Visible = false
	elseif curMode == "TeamDeathmatch" then
		matchLabel.Text = string.format("%02d:%02d  |  VIG %d - %d COY  |  %s: %d", mins, secs, vigScoreVal.Value, coyScoreVal.Value, I18n.T("KILLS"), kills)
		winnerBanner.Visible = false
	elseif curMode == "LastCarStanding" then
		matchLabel.Text = string.format("%02d:%02d  |  %s: %d  |  %s: %d", mins, secs, I18n.T("ALIVE"), aliveCountVal.Value, I18n.T("DAMAGE"), dmg)
		winnerBanner.Visible = false
	else
		matchLabel.Text = string.format("%02d:%02d  |  %s: %d  |  %s: %d  |  %s: %d", mins, secs, I18n.T("KILLS"), kills, I18n.T("DEATHS"), deaths, I18n.T("DAMAGE"), dmg)
		winnerBanner.Visible = false
	end

	if not activeCar or not activeSeat or not activeCar.Parent then
		return
	end

	local chassis = activeCar.PrimaryPart
	if not chassis then
		return
	end

	local throttle = activeSeat.ThrottleFloat
	local steer = activeSeat.SteerFloat

	if not UserInputService:GetFocusedTextBox() then
		local keyThrottle = 0
		if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
			keyThrottle += 1
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
			keyThrottle -= 1
		end
		if keyThrottle ~= 0 then
			throttle = keyThrottle
		end

		local keySteer = 0
		if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
			keySteer += 1
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
			keySteer -= 1
		end
		if keySteer ~= 0 then
			steer = keySteer
		end
	end

	-- Soporte de gatillos R2/L2 en Consola (Gamepad)
	if UserInputService.GamepadEnabled then
		if UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonR2) then
			throttle = 1
		elseif UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL2) then
			throttle = -1
		end
	end

	local wantsTurbo = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
		or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonB)
		or touchTurbo
	local turboRegenMult = (activeCar:GetAttribute("TurboRegenMult") :: number?) or 1.0
	local isTurbo = false
	if wantsTurbo and math.abs(throttle) > 0.1 and turboEnergy > 1 then
		isTurbo = true
		turboEnergy = math.max(0, turboEnergy - Config.VEHICLE.TURBO_DRAIN * dt)
	else
		turboEnergy = math.min(Config.VEHICLE.TURBO_MAX, turboEnergy + Config.VEHICLE.TURBO_REGEN * turboRegenMult * dt)
	end
	if (activeCar:GetAttribute("ClientTurbo") == true) ~= isTurbo then
		activeCar:SetAttribute("ClientTurbo", isTurbo)
	end

	local baseMaxSpeed = (activeCar:GetAttribute("MaxSpeed") :: number?) or Config.VEHICLE.MAX_SPEED
	local baseSteerAngle = (activeCar:GetAttribute("SteerAngle") :: number?) or Config.VEHICLE.STEER_ANGLE
	local targetSpeed = baseMaxSpeed * (if isTurbo then Config.VEHICLE.TURBO_MULTIPLIER else 1)

	-- Actualizar motores de las ruedas
	local motors = activeCar:FindFirstChild("DriveMotors")
	if motors then
		for _, hinge in ipairs(motors:GetChildren()) do
			if hinge:IsA("HingeConstraint") then
				hinge.AngularVelocity = -throttle * targetSpeed
			end
		end
	end

	-- Actualizar dirección delantera (mantiene buen giro incluso a alta velocidad)
	local vel = chassis.AssemblyLinearVelocity
	local speed = vel.Magnitude
	local speedFactor = math.clamp(speed / 95, 0, 1)
	local dynamicSteerAngle = baseSteerAngle * (1 - 0.25 * speedFactor)

	local servos = activeCar:FindFirstChild("SteerServos")
	if servos then
		for _, servo in ipairs(servos:GetChildren()) do
			if servo:IsA("HingeConstraint") then
				servo.TargetAngle = -steer * dynamicSteerAngle
			end
		end
	end

	-- Agarre lateral activo (evita derrapes excesivos en curvas rápidas)
	if speed > 12 then
		local lateralVel = chassis.CFrame.RightVector:Dot(vel)
		local gripStrength = math.clamp(dt * 6.5, 0, 0.45)
		chassis:ApplyImpulse(-chassis.CFrame.RightVector * lateralVel * chassis.AssemblyMass * gripStrength)
	end

	-- Empuje extra suave durante Turbo + bonificación de mejora de Motor / Clase
	local engineSpeedMult = (activeCar:GetAttribute("EngineSpeedMult") :: number?) or 1.0
	if engineSpeedMult > 1.01 and math.abs(throttle) > 0.1 then
		chassis:ApplyImpulse(chassis.CFrame.LookVector * throttle * ((engineSpeedMult - 1.0) * 11500) * dt)
	end
	if isTurbo and throttle > 0 then
		chassis:ApplyImpulse(chassis.CFrame.LookVector * Config.VEHICLE.TURBO_FORCE * dt)
	end

	-- Actualizar HUD (velocidad, vida y turbo)
	local studsPerSec = chassis.AssemblyLinearVelocity.Magnitude
	local kmh = math.floor(studsPerSec * 1.1)
	speedLabel.Text = string.format("%d KM/H", kmh)

	local hp = (activeCar:GetAttribute("Health") :: number?) or Config.VEHICLE.MAX_HEALTH
	local maxHp = (activeCar:GetAttribute("MaxHealth") :: number?) or Config.VEHICLE.MAX_HEALTH
	local hpRatio = math.clamp(hp / math.max(1, maxHp), 0, 1)
	healthLabel.Text = string.format("HP %d", math.ceil(hp))
	healthFill.Size = UDim2.fromScale(hpRatio, 1)
	if hpRatio > 0.5 then
		healthFill.BackgroundColor3 = Color3.fromRGB(80, 215, 100)
		healthLabel.TextColor3 = Color3.fromRGB(95, 225, 115)
	elseif hpRatio > 0.25 then
		healthFill.BackgroundColor3 = Color3.fromRGB(235, 190, 45)
		healthLabel.TextColor3 = Color3.fromRGB(245, 200, 60)
	else
		healthFill.BackgroundColor3 = Color3.fromRGB(225, 55, 55)
		healthLabel.TextColor3 = Color3.fromRGB(255, 85, 85)
	end

	turboFill.Size = UDim2.fromScale(turboEnergy / Config.VEHICLE.TURBO_MAX, 1)
	turboFill.BackgroundColor3 = if isTurbo
		then Color3.fromRGB(255, 165, 50)
		else Color3.fromRGB(60, 185, 255)

	-- Actualizar barra de calor de la ametralladora
	local nowHeat = Workspace:GetServerTimeNow()
	local lastShotTime = (activeCar:GetAttribute("MGLastShotTime") :: number?) or 0
	local rawHeat = (activeCar:GetAttribute("MGHeat") :: number?) or 0
	local isOverheated = activeCar:GetAttribute("MGOverheated") == true
	local overheatedUntil = (activeCar:GetAttribute("MGOverheatedUntil") :: number?) or 0
	local displayHeat = if isOverheated and nowHeat < overheatedUntil
		then 100
		else math.max(0, rawHeat - math.max(0, nowHeat - lastShotTime) * Config.COMBAT.MG_COOL_RATE)
	heatFill.Size = UDim2.fromScale(math.clamp(displayHeat / 100, 0, 1), 1)
	heatFill.BackgroundColor3 = if isOverheated and nowHeat < overheatedUntil
		then Color3.fromRGB(255, 45, 45)
		else Color3.fromRGB(255, 165, 45)

	local activeSlot = (activeCar:GetAttribute("ActiveSlot") :: number?) or 1
	for s = 1, 3 do
		local slotLbl = slotLabels[s]
		local wId = activeCar:GetAttribute("Slot" .. s .. "Weapon") :: string?
		local wAmmo = (activeCar:GetAttribute("Slot" .. s .. "Ammo") :: number?) or 0
		local isSelected = (s == activeSlot)

		if wId and wAmmo > 0 then
			local wCfg = Config.WEAPONS.CATALOG[wId]
			local shortName = if wCfg then wCfg.ShortName else wId
			slotLbl.Text = string.format("%d:%s x%d", s, shortName, wAmmo)
			slotLbl.TextColor3 = if wCfg then wCfg.Color else Color3.fromRGB(255, 255, 255)
		else
			slotLbl.Text = s .. ": ---"
			slotLbl.TextColor3 = Color3.fromRGB(130, 135, 150)
		end

		slotLbl.BackgroundColor3 = if isSelected
			then Color3.fromRGB(58, 66, 88)
			else Color3.fromRGB(28, 32, 42)
	end

	local vId = (activeCar:GetAttribute("VehicleType") :: string?) or "Rattler"
	local vCfg = Config.VEHICLE_TYPES[vId]
	local exName = if vCfg then string.upper(vCfg.SpecialName) else "ESPECIAL"
	local exAmmo = (activeCar:GetAttribute("ExclusiveSpecialAmmo") :: number?) or 0
	if exAmmo > 0 then
		exclusiveLabel.Text = string.format("[X] %s: %d", exName, exAmmo)
		exclusiveLabel.TextColor3 = Color3.fromRGB(80, 245, 120)
	else
		exclusiveLabel.Text = string.format("[X] %s: 0 (%s)", exName, I18n.T("GREEN_CRATE"))
		exclusiveLabel.TextColor3 = Color3.fromRGB(140, 155, 145)
	end

	-- Actualizar fijado de objetivo (Lock-on) al enemigo más cercano al frente
	lockedTarget = nil
	local vehiclesDir = Workspace:FindFirstChild("ActiveVehicles")
	if vehiclesDir then
		local bestScore = math.huge
		local bestDist = 0
		local forward = chassis.CFrame.LookVector
		local myTeam = activeCar:GetAttribute("Team")
		local isTdm = (gameModeVal.Value == "TeamDeathmatch")
		for _, otherCar in ipairs(vehiclesDir:GetChildren()) do
			if otherCar:IsA("Model") and otherCar ~= activeCar and otherCar:GetAttribute("IsVehicle") and not otherCar:GetAttribute("Destroyed") then
				local otherTeam = otherCar:GetAttribute("Team")
				if isTdm and typeof(myTeam) == "string" and myTeam ~= "" and myTeam == otherTeam then
					continue
				end
				local otherChassis = otherCar.PrimaryPart
				if otherChassis then
					local offset = otherChassis.Position - chassis.Position
					local dist = offset.Magnitude
					if dist <= 220 and dist > 2 then
						local dot = forward:Dot(offset.Unit)
						if dot >= 0.60 then
							local score = dist * (1.6 - dot * 0.6)
							if score < bestScore then
								bestScore = score
								bestDist = math.floor(dist)
								lockedTarget = otherCar
							end
						end
					end
				end
			end
		end
		if lockedTarget and lockedTarget.PrimaryPart then
			lockGui.Adornee = lockedTarget.PrimaryPart
			lockGui.Enabled = true
			lockLabel.Text = string.format("[ TARGET %dm ]", bestDist)
		else
			lockGui.Enabled = false
			lockGui.Adornee = nil
		end
	else
		lockGui.Enabled = false
		lockGui.Adornee = nil
	end

	if lockedTarget ~= prevLockedTarget then
		if lockedTarget ~= nil then
			lockAcquireSound:Play()
		end
		prevLockedTarget = lockedTarget
	end

	-- Disparo de ametralladora (PC: Clic izq/F, Consola: R1/RB, Mobile: botón FIRE)
	local isFiring = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
		or UserInputService:IsKeyDown(Enum.KeyCode.F)
		or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonR1)
		or touchFiring
	if isFiring and not UserInputService:GetFocusedTextBox() then
		local now = os.clock()
		local serverNow = Workspace:GetServerTimeNow()
		local overheated = activeCar:GetAttribute("MGOverheated") == true and serverNow < ((activeCar:GetAttribute("MGOverheatedUntil") :: number?) or 0)
		if not overheated and now - lastFireClient >= Config.COMBAT.MG_FIRE_RATE then
			lastFireClient = now
			firePrimary:FireServer(lockedTarget)
		elseif overheated and now - lastOverheatClickClient >= 0.35 then
			lastOverheatClickClient = now
			firePrimary:FireServer(lockedTarget)
		end
	end

	-- Cámara orbital 360° arcade (PC: Clic Der/Central + Rueda + C | Consola: Stick Der + R3 | Mobile: Deslizar)
	local camera = Workspace.CurrentCamera
	if camera then
		if gamepadRightStick.Magnitude > 0.15 then
			camYawOffset -= gamepadRightStick.X * 2.6 * dt
			camPitch = math.clamp(camPitch - gamepadRightStick.Y * 1.8 * dt, math.rad(5), math.rad(58))
			lastManualCamTime = os.clock()
		end

		-- Auto-centrado suave detrás del auto tras conducir sin mover la cámara manualmente
		if not isOrbitDragging and not orbitTouchInput and math.abs(throttle) > 0.1 and (os.clock() - lastManualCamTime > 2.4) then
			local shortestYaw = math.atan2(math.sin(camYawOffset), math.cos(camYawOffset))
			camYawOffset = shortestYaw * math.max(0, 1 - dt * 2.5)
		end

		local look = chassis.CFrame.LookVector
		local baseYaw = math.atan2(-look.X, -look.Z)
		local totalYaw = baseYaw + camYawOffset

		local speedZoom = math.clamp(studsPerSec / 60, 0, 1) * 5
		local effectiveDist = camDistance + speedZoom

		local orbitDir = CFrame.fromEulerAnglesYXZ(-camPitch, totalYaw, 0).LookVector
		local focusPoint = chassis.Position + Vector3.new(0, 5.5, 0)
		local desiredCamPos = focusPoint - orbitDir * effectiveDist

		-- Raycast anti-colisión (excluyendo vehículo, personaje y partes no sólidas)
		local camRayParams = RaycastParams.new()
		camRayParams.FilterType = Enum.RaycastFilterType.Exclude
		local filterList: { Instance } = { activeCar }
		if player.Character then
			table.insert(filterList, player.Character)
		end
		camRayParams.FilterDescendantsInstances = filterList
		camRayParams.IgnoreWater = true
		local camHit = Workspace:Raycast(focusPoint, desiredCamPos - focusPoint, camRayParams)
		if camHit and camHit.Instance.CanCollide then
			local hitDist = (camHit.Position - focusPoint).Magnitude
			if hitDist >= 10 then
				desiredCamPos = camHit.Position + camHit.Normal * 1.4
			end
		end

		local lookTarget = focusPoint + orbitDir * 18
		local goalCF = CFrame.lookAt(desiredCamPos, lookTarget)
		camera.CFrame = camera.CFrame:Lerp(goalCF, math.clamp(dt * 12, 0, 1))
	end

	-- Actualizar puntos enemigos en el Radar Sonar
	for _, b in ipairs(radarBlips) do
		b.Visible = false
	end
	local vehiclesFolder = Workspace:FindFirstChild("ActiveVehicles")
	if vehiclesFolder then
		local blipIdx = 0
		local maxRange = 620
		for _, otherCar in ipairs(vehiclesFolder:GetChildren()) do
			if otherCar:IsA("Model") and otherCar ~= activeCar and otherCar:GetAttribute("IsVehicle") and not otherCar:GetAttribute("Destroyed") then
				local otherChassis = otherCar.PrimaryPart
				if otherChassis then
					blipIdx += 1
					local blip = radarBlips[blipIdx]
					if not blip then
						blip = Instance.new("Frame")
						blip.Size = UDim2.new(0, 8, 0, 8)
						blip.BackgroundColor3 = Color3.fromRGB(255, 65, 65)
						blip.ZIndex = 4
						blip.Parent = radarFrame
						local bc = Instance.new("UICorner")
						bc.CornerRadius = UDim.new(1, 0)
						bc.Parent = blip
						radarBlips[blipIdx] = blip
					end
					local localOffset = chassis.CFrame:VectorToObjectSpace(otherChassis.Position - chassis.Position)
					local nx = localOffset.X / maxRange
					local nz = localOffset.Z / maxRange
					local mag = math.sqrt(nx * nx + nz * nz)
					if mag > 0.92 then
						nx = (nx / mag) * 0.92
						nz = (nz / mag) * 0.92
					end
					local otherTeam = otherCar:GetAttribute("Team")
					local myRadarTeam = activeCar:GetAttribute("Team")
					local isAlly = (gameModeVal.Value == "TeamDeathmatch") and typeof(myRadarTeam) == "string" and myRadarTeam ~= "" and myRadarTeam == otherTeam
					blip.BackgroundColor3 = if isAlly then Color3.fromRGB(70, 210, 255) else Color3.fromRGB(255, 65, 65)
					blip.Position = UDim2.new(0.5 + nx * 0.48, -4, 0.5 + nz * 0.48, -4)
					blip.Visible = true
				end
			end
		end
	end
end)

-- ==========================================
-- EFECTOS VISUALES DE DISPAROS
-- ==========================================
bulletEffect.OnClientEvent:Connect(function(startPos: Vector3, endPos: Vector3, hitVehicle: boolean)
	local dist = (endPos - startPos).Magnitude
	if dist < 0.1 then
		return
	end

	local beam = Instance.new("Part")
	beam.Name = "BulletTracer"
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.Material = Enum.Material.Neon
	beam.Color = Color3.fromRGB(255, 215, 80)
	beam.Size = Vector3.new(0.18, 0.18, dist)
	beam.CFrame = CFrame.lookAt(startPos, endPos) * CFrame.new(0, 0, -dist / 2)
	beam.Parent = Workspace
	Debris:AddItem(beam, 0.06)

	if hitVehicle then
		local spark = Instance.new("Part")
		spark.Name = "HitSpark"
		spark.Anchored = true
		spark.CanCollide = false
		spark.CanQuery = false
		spark.Shape = Enum.PartType.Ball
		spark.Material = Enum.Material.Neon
		spark.Color = Color3.fromRGB(255, 110, 30)
		spark.Size = Vector3.new(1.8, 1.8, 1.8)
		spark.Position = endPos
		spark.Parent = Workspace
		Debris:AddItem(spark, 0.09)
	end
end)

returnToGarageRemote.OnClientEvent:Connect(function()
	arenaFrame.Visible = false
	garageFrame.Visible = false
end)
