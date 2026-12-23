--!strict
-- StarterPlayer/StarterPlayerScripts/ArenaInspectorClient.client.luau
-- Modo Inspector de Mapas: permite recorrer las 10 arenas desde el Lobby con cámara libre 360° (dron) y presets cenital/panorámica.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local lobbyActionRemote = Remotes:WaitForChild("LobbyAction") :: RemoteEvent

local matchState = ReplicatedStorage:WaitForChild("MatchState")
local phaseVal = matchState:WaitForChild("Phase") :: StringValue
local currentArenaVal = matchState:WaitForChild("CurrentArena") :: StringValue

local arenaOrder: { string } = Config.ARENA_ORDER
local arenaIdx = 1
local inspecting = false

local camPos = Vector3.new(0, 320, 620)
local camYaw = 0
local camPitch = math.rad(-26)
local dragging = false
local lastMousePos = Vector2.zero

local function findArenaIndex(arenaId: string): number
	for i, id in ipairs(arenaOrder) do
		if id == arenaId then
			return i
		end
	end
	return 1
end

local function makeCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function makeStroke(parent: Instance, color: Color3, thickness: number?)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = color
	s.Thickness = thickness or 1.4
	s.Transparency = 0.35
	s.Parent = parent
end

-- ==========================================
-- UI DEL INSPECTOR (V8_ArenaInspector)
-- ==========================================
local gui = Instance.new("ScreenGui")
gui.Name = "V8_ArenaInspector"
gui.ResetOnSpawn = false
gui.DisplayOrder = 25
gui.IgnoreGuiInset = true
gui.Enabled = (phaseVal.Value == "Lobby")
gui.Parent = playerGui

-- Botón flotante discreto visible en el Lobby (esquina superior derecha, sólo en Studio)
local toggleBtn = Instance.new("TextButton")
toggleBtn.Name = "InspectMapsBtn"
toggleBtn.AnchorPoint = Vector2.new(1, 0)
toggleBtn.Size = UDim2.new(0, 214, 0, 32)
toggleBtn.Position = UDim2.new(1, -14, 0, 54)
toggleBtn.BackgroundColor3 = Color3.fromRGB(22, 28, 42)
toggleBtn.BackgroundTransparency = 0.1
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.TextColor3 = Color3.fromRGB(255, 215, 85)
toggleBtn.TextSize = 13
toggleBtn.Text = "🗺 INSPECCIONAR MAPAS [F8]"
toggleBtn.Parent = gui
makeCorner(toggleBtn, 8)
makeStroke(toggleBtn, Color3.fromRGB(245, 125, 25), 1.4)

-- Barra superior compacta activa solo en Modo Inspector
local bar = Instance.new("Frame")
bar.Name = "InspectorBar"
bar.AnchorPoint = Vector2.new(0.5, 0)
bar.Size = UDim2.new(0.96, 0, 0, 52)
bar.Position = UDim2.new(0.5, 0, 0, 12)
bar.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
bar.BackgroundTransparency = 0.12
bar.Visible = false
bar.Parent = gui
makeCorner(bar, 10)
makeStroke(bar, Color3.fromRGB(245, 125, 25), 1.5)

local barConstraint = Instance.new("UISizeConstraint")
barConstraint.MaxSize = Vector2.new(960, 52)
barConstraint.Parent = bar

local barLayout = Instance.new("UIListLayout")
barLayout.FillDirection = Enum.FillDirection.Horizontal
barLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
barLayout.VerticalAlignment = Enum.VerticalAlignment.Center
barLayout.Padding = UDim.new(0, 8)
barLayout.SortOrder = Enum.SortOrder.LayoutOrder
barLayout.Parent = bar

local function makeBarBtn(text: string, width: number, bg: Color3, order: number): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, width, 0, 34)
	b.BackgroundColor3 = bg
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.TextSize = 13
	b.Text = text
	b.LayoutOrder = order
	b.Parent = bar
	makeCorner(b, 6)
	return b
end

local prevBtn = makeBarBtn("<", 36, Color3.fromRGB(36, 44, 62), 1)

local arenaLabel = Instance.new("TextLabel")
arenaLabel.Size = UDim2.new(0, 230, 0, 34)
arenaLabel.BackgroundColor3 = Color3.fromRGB(26, 32, 46)
arenaLabel.Font = Enum.Font.GothamBlack
arenaLabel.TextColor3 = Color3.fromRGB(255, 215, 85)
arenaLabel.TextSize = 14
arenaLabel.Text = "1/10 — Ghost Town"
arenaLabel.TextTruncate = Enum.TextTruncate.AtEnd
arenaLabel.LayoutOrder = 2
arenaLabel.Parent = bar
makeCorner(arenaLabel, 6)

local nextBtn = makeBarBtn(">", 36, Color3.fromRGB(36, 44, 62), 3)
local panoramicBtn = makeBarBtn("Panorámica", 104, Color3.fromRGB(40, 72, 112), 4)
local topDownBtn = makeBarBtn("Cenital", 82, Color3.fromRGB(40, 72, 112), 5)
local streetBtn = makeBarBtn("Nivel Auto", 96, Color3.fromRGB(40, 72, 112), 6)
local exitBtn = makeBarBtn("VOLVER AL LOBBY", 148, Color3.fromRGB(185, 58, 45), 7)

-- Leyenda de controles en la parte inferior
local hintLabel = Instance.new("TextLabel")
hintLabel.Name = "InspectorHint"
hintLabel.AnchorPoint = Vector2.new(0.5, 1)
hintLabel.Size = UDim2.new(0, 560, 0, 28)
hintLabel.Position = UDim2.new(0.5, 0, 1, -14)
hintLabel.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
hintLabel.BackgroundTransparency = 0.25
hintLabel.Font = Enum.Font.Gotham
hintLabel.TextColor3 = Color3.fromRGB(220, 228, 240)
hintLabel.TextSize = 12
hintLabel.Text = "WASD: Volar | E/Space: Subir | Q/Ctrl: Baja | Shift: Rápido | Arrastrar clic: Girar cámara | F8: Salir"
hintLabel.Visible = false
hintLabel.Parent = gui
makeCorner(hintLabel, 6)

local function setCameraLookAt(pos: Vector3, target: Vector3)
	camPos = pos
	local dir = (target - pos).Unit
	camYaw = math.atan2(-dir.X, -dir.Z)
	camPitch = math.asin(math.clamp(dir.Y, -0.99, 0.99))
end

local function updateArenaLabel()
	local id = arenaOrder[arenaIdx] or "GhostTown"
	local cfg = Config.ARENAS[id]
	local name = if cfg then cfg.DisplayName else id
	arenaLabel.Text = string.format("%d/%d — %s", arenaIdx, #arenaOrder, name)
end

local function requestArena(idx: number)
	arenaIdx = ((idx - 1) % #arenaOrder) + 1
	local id = arenaOrder[arenaIdx]
	updateArenaLabel()
	lobbyActionRemote:FireServer("InspectArena", { ArenaId = id })
end

local function setInspecting(active: boolean)
	if inspecting == active then
		return
	end
	inspecting = active
	dragging = false

	local lobbyGui = playerGui:FindFirstChild("V8_LobbyUI") :: ScreenGui?
	local camera = Workspace.CurrentCamera

	if active then
		arenaIdx = findArenaIndex(currentArenaVal.Value)
		updateArenaLabel()
		toggleBtn.Visible = false
		bar.Visible = true
		hintLabel.Visible = true
		if lobbyGui then
			lobbyGui.Enabled = false
		end
		if camera then
			camera.CameraType = Enum.CameraType.Scriptable
		end
		setCameraLookAt(Vector3.new(0, 320, 620), Vector3.new(0, 0, 0))
	else
		toggleBtn.Visible = (phaseVal.Value == "Lobby")
		bar.Visible = false
		hintLabel.Visible = false
		if lobbyGui and phaseVal.Value == "Lobby" then
			lobbyGui.Enabled = true
		end
		if camera then
			camera.CameraType = Enum.CameraType.Custom
		end
	end
end

toggleBtn.MouseButton1Click:Connect(function()
	if phaseVal.Value == "Lobby" then
		setInspecting(true)
	end
end)

exitBtn.MouseButton1Click:Connect(function()
	setInspecting(false)
end)

prevBtn.MouseButton1Click:Connect(function()
	requestArena(arenaIdx - 1)
end)

nextBtn.MouseButton1Click:Connect(function()
	requestArena(arenaIdx + 1)
end)

panoramicBtn.MouseButton1Click:Connect(function()
	setCameraLookAt(Vector3.new(0, 320, 620), Vector3.new(0, 0, 0))
end)

topDownBtn.MouseButton1Click:Connect(function()
	setCameraLookAt(Vector3.new(0, 880, 10), Vector3.new(0, 0, 0))
end)

streetBtn.MouseButton1Click:Connect(function()
	setCameraLookAt(Vector3.new(0, 16, 140), Vector3.new(0, 6, 0))
end)

phaseVal.Changed:Connect(function(newPhase: string)
	local inLobby = (newPhase == "Lobby")
	if not inLobby and inspecting then
		setInspecting(false)
	end
	gui.Enabled = inLobby
	toggleBtn.Visible = inLobby and (not inspecting)
end)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if input.KeyCode == Enum.KeyCode.F8 and phaseVal.Value == "Lobby" then
		setInspecting(not inspecting)
		return
	end
	if not inspecting or gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
		dragging = true
		lastMousePos = UserInputService:GetMouseLocation()
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
		dragging = false
	end
end)

UserInputService.InputChanged:Connect(function(input: InputObject)
	if not inspecting or not dragging then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		local cur = UserInputService:GetMouseLocation()
		local delta = cur - lastMousePos
		lastMousePos = cur
		camYaw -= delta.X * 0.0045
		camPitch = math.clamp(camPitch - delta.Y * 0.0045, math.rad(-88), math.rad(82))
	end
end)

RunService.RenderStepped:Connect(function(dt: number)
	if not inspecting then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable

	local rot = CFrame.fromOrientation(camPitch, camYaw, 0)
	local move = Vector3.zero
	if UserInputService:IsKeyDown(Enum.KeyCode.W) then
		move += rot.LookVector
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.S) then
		move -= rot.LookVector
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) then
		move += rot.RightVector
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.A) then
		move -= rot.RightVector
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.E) or UserInputService:IsKeyDown(Enum.KeyCode.Space) then
		move += Vector3.yAxis
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.Q) or UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
		move -= Vector3.yAxis
	end

	if move.Magnitude > 0 then
		local speed = if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then 420 else 140
		camPos += move.Unit * (speed * dt)
		camPos = Vector3.new(
			math.clamp(camPos.X, -1100, 1100),
			math.clamp(camPos.Y, 4, 1400),
			math.clamp(camPos.Z, -1100, 1100)
		)
	end

	camera.CFrame = CFrame.new(camPos) * rot
end)
