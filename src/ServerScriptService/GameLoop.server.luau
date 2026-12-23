--!strict
-- ServerScriptService/GameLoop.server.luau
-- Gestor central de Lobby de Salas (2-6 jugadores), 3 modos (FFA, TeamDeathmatch, LastCarStanding),
-- bots opcionales con dificultad seleccionable (Easy, Medium, Hard) y ciclo de rondas.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local VehicleFactory = require(Shared:WaitForChild("VehicleFactory"))

-- Carpeta única de eventos remotos (reutilizar si otro módulo como AudioBus ya la creó)
local remotes = ReplicatedStorage:FindFirstChild("Remotes") :: Folder?
if not remotes then
	local f = Instance.new("Folder")
	f.Name = "Remotes"
	f.Parent = ReplicatedStorage
	remotes = f
end

local function getOrCreateRemote(name: string): RemoteEvent
	local existing = (remotes :: Folder):FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end
	local ev = Instance.new("RemoteEvent")
	ev.Name = name
	ev.Parent = remotes
	return ev
end

local flipRemote = getOrCreateRemote("FlipVehicle")
local selectVehicleRemote = getOrCreateRemote("SelectVehicle")
local selectArenaRemote = getOrCreateRemote("SelectArena")
local returnToGarageRemote = getOrCreateRemote("ReturnToGarage")
local lobbyActionRemote = getOrCreateRemote("LobbyAction")
local matchNotificationRemote = getOrCreateRemote("MatchNotification")

-- Estado único de la partida replicado a los clientes
local matchState = ReplicatedStorage:FindFirstChild("MatchState") :: Folder?
if not matchState then
	local ms = Instance.new("Folder")
	ms.Name = "MatchState"
	ms.Parent = ReplicatedStorage
	matchState = ms
end

local phaseVal = Instance.new("StringValue")
phaseVal.Name = "Phase"
phaseVal.Value = "Lobby"
phaseVal.Parent = matchState

local timeLeftVal = Instance.new("IntValue")
timeLeftVal.Name = "TimeLeft"
timeLeftVal.Value = Config.MATCH.ROUND_DURATION
timeLeftVal.Parent = matchState

local winnerVal = Instance.new("StringValue")
winnerVal.Name = "WinnerText"
winnerVal.Value = ""
winnerVal.Parent = matchState

local currentArenaVal = Instance.new("StringValue")
currentArenaVal.Name = "CurrentArena"
currentArenaVal.Value = "GhostTown"
currentArenaVal.Parent = matchState

local gameModeVal = Instance.new("StringValue")
gameModeVal.Name = "GameMode"
gameModeVal.Value = "FFA"
gameModeVal.Parent = matchState

local botDiffVal = Instance.new("StringValue")
botDiffVal.Name = "BotDifficulty"
botDiffVal.Value = "Medium"
botDiffVal.Parent = matchState

local botsEnabledVal = Instance.new("BoolValue")
botsEnabledVal.Name = "BotsEnabled"
botsEnabledVal.Value = true
botsEnabledVal.Parent = matchState

local maxPlayersVal = Instance.new("IntValue")
maxPlayersVal.Name = "MaxPlayers"
maxPlayersVal.Value = Config.LOBBY.MAX_PLAYERS
maxPlayersVal.Parent = matchState

local vigScoreVal = Instance.new("IntValue")
vigScoreVal.Name = "TeamVigilantesScore"
vigScoreVal.Value = 0
vigScoreVal.Parent = matchState

local coyScoreVal = Instance.new("IntValue")
coyScoreVal.Name = "TeamCoyotesScore"
coyScoreVal.Value = 0
coyScoreVal.Parent = matchState

local aliveCountVal = Instance.new("IntValue")
aliveCountVal.Name = "AliveCount"
aliveCountVal.Value = 0
aliveCountVal.Parent = matchState

local activeRoomJsonVal = Instance.new("StringValue")
activeRoomJsonVal.Name = "ActiveRoomJson"
activeRoomJsonVal.Value = "[]"
activeRoomJsonVal.Parent = matchState

-- Requerir BotAIService, ProgressionService y LobbyWorldBuilder después de crear Remotes y MatchState
local BotAIService = require(ServerScriptService:WaitForChild("BotAIService"))
local ProgressionService = require(ServerScriptService:WaitForChild("ProgressionService"))
local LobbyWorldBuilder = require(ServerScriptService:WaitForChild("LobbyWorldBuilder"))

LobbyWorldBuilder.Build()
ProgressionService.SetRouletteSpinVisualHook(LobbyWorldBuilder.SpinPhysicalWheel)

-- Carpeta de vehículos activos
local vehiclesFolder = Instance.new("Folder")
vehiclesFolder.Name = "ActiveVehicles"
vehiclesFolder.Parent = Workspace

-- Tipos de sala y bots
type RoomMember = {
	UserId: number,
	Name: string,
	VehicleId: string,
	Team: string,
	Ready: boolean,
}

type Room = {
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
	State: string, -- "Waiting" | "InMatch"
	Members: { RoomMember },
}

type BotState = {
	Model: Model,
	SteerDir: number,
	NextDecision: number,
	ReverseUntil: number,
	UpsideDownSince: number?,
	WheelSpeed: number,
}

local playerCars: { [Player]: Model } = {}
local playerSelectedVehicle: { [Player]: string } = {}
local matchStartVehicle: { [Player]: string } = {}
local lastFlipTime: { [Player]: number } = {}
local rooms: { Room } = {}
local nextRoomNum = 1
local bots: { BotState } = {}
local activeMatchRoom: Room? = nil
local matchIdCounter = 0

local function broadcastRooms()
	local ok, encoded = pcall(function()
		return HttpService:JSONEncode(rooms)
	end)
	if ok and typeof(encoded) == "string" then
		activeRoomJsonVal.Value = encoded
	end
end

local function findRoomById(roomId: string): (Room?, number?)
	for i, r in ipairs(rooms) do
		if r.Id == roomId then
			return r, i
		end
	end
	return nil, nil
end

local function findPlayerRoom(player: Player): (Room?, RoomMember?, number?, number?)
	for ri, r in ipairs(rooms) do
		for mi, m in ipairs(r.Members) do
			if m.UserId == player.UserId then
				return r, m, ri, mi
			end
		end
	end
	return nil, nil, nil, nil
end

local function countTeamMembers(room: Room): (number, number)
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

local function autoPickTeam(room: Room): string
	local vig, coy = countTeamMembers(room)
	if coy < vig then
		return "Coyotes"
	end
	return "Vigilantes"
end

local function removePlayerFromRoom(player: Player)
	local room, _, ri, mi = findPlayerRoom(player)
	if not room or not ri or not mi then
		return
	end
	table.remove(room.Members, mi)
	if #room.Members == 0 then
		table.remove(rooms, ri)
	elseif room.HostUserId == player.UserId then
		local newHost = room.Members[1]
		room.HostUserId = newHost.UserId
		room.HostName = newHost.Name
		newHost.Ready = true
	end
	broadcastRooms()
end

local function sanitizeMode(mode: any): string
	if typeof(mode) == "string" and Config.MODES[mode] then
		return mode
	end
	return "FFA"
end

local function sanitizeArena(arenaId: any): string
	if typeof(arenaId) == "string" and Config.ARENAS[arenaId] then
		return arenaId
	end
	return "GhostTown"
end

local function sanitizeDifficulty(diff: any): string
	if typeof(diff) == "string" and Config.BOT_DIFFICULTIES[diff] then
		return diff
	end
	return "Medium"
end

local function getDefaultAvailableVehicle(): string
	local available = VehicleFactory.GetAvailableVehicleIds()
	return available[1] or "Rattler"
end

local function sanitizeVehicle(vehicleId: any): string
	local available = VehicleFactory.GetAvailableVehicleIds()
	if typeof(vehicleId) == "string" and table.find(available, vehicleId) ~= nil then
		return vehicleId
	end
	return available[1] or "Rattler"
end

local function sanitizeMaxPlayers(val: any): number
	if typeof(val) == "number" then
		return math.clamp(math.floor(val), Config.LOBBY.MIN_PLAYERS, Config.LOBBY.MAX_PLAYERS)
	end
	return Config.LOBBY.MAX_PLAYERS
end

local function setNetworkOwnerRecursive(model: Model, owner: Player?)
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and not desc.Anchored then
			pcall(function()
				desc:SetNetworkOwner(owner)
			end)
		end
	end
end

local function flipCar(car: Model)
	local chassis = car.PrimaryPart
	if not chassis then
		return
	end
	local pos = chassis.Position
	local look = chassis.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude < 0.01 then
		flatLook = Vector3.new(0, 0, -1)
	end
	local uprightCFrame = CFrame.lookAt(pos + Vector3.new(0, 4, 0), pos + Vector3.new(0, 4, 0) + flatLook.Unit)
	car:PivotTo(uprightCFrame)
	chassis.AssemblyLinearVelocity = Vector3.zero
	chassis.AssemblyAngularVelocity = Vector3.zero
end

local function clearAllActiveVehicles()
	table.clear(bots)
	for p, car in pairs(playerCars) do
		if car and car.Parent then
			car:Destroy()
		end
		playerCars[p] = nil
	end
	for _, child in ipairs(vehiclesFolder:GetChildren()) do
		child:Destroy()
	end
	aliveCountVal.Value = 0
end

local function tintBotGuiForTeam(botCar: Model, teamId: string?, driverName: string)
	local billboard = botCar:FindFirstChild("BotHealthGui")
	local bg = billboard and billboard:FindFirstChild("Bg")
	local fill = bg and bg:FindFirstChild("Fill") :: Frame?
	local label = bg and bg:FindFirstChild("Label") :: TextLabel?
	if teamId and Config.TEAMS[teamId] then
		local tColor = Config.TEAMS[teamId].Color
		if fill then
			fill.BackgroundColor3 = tColor
		end
		if label then
			label.Text = string.format("[%s] %s", string.sub(string.upper(teamId), 1, 3), driverName)
		end
	elseif label then
		label.Text = string.format("%s 100", driverName)
	end
end

local function countAliveVehicles(): { Model }
	local alive: { Model } = {}
	for _, child in ipairs(vehiclesFolder:GetChildren()) do
		if child:IsA("Model")
			and child:GetAttribute("IsVehicle")
			and not child:GetAttribute("Destroyed")
			and not child:GetAttribute("IsDestroyed")
			and ((child:GetAttribute("Health") :: number?) or 0) > 0
		then
			table.insert(alive, child)
		end
	end
	return alive
end

local function recordTeamKillScore(destroyedCar: Model)
	if gameModeVal.Value ~= "TeamDeathmatch" then
		return
	end
	local victimTeam = destroyedCar:GetAttribute("Team")
	if victimTeam == "Vigilantes" then
		coyScoreVal.Value += 1
	elseif victimTeam == "Coyotes" then
		vigScoreVal.Value += 1
	else
		local atkTeam = destroyedCar:GetAttribute("LastAttackerTeam")
		if atkTeam == "Vigilantes" then
			vigScoreVal.Value += 1
		elseif atkTeam == "Coyotes" then
			coyScoreVal.Value += 1
		end
	end
end

local function getSpawnCFrame(slotIndex: number, totalSlots: number, teamId: string?): CFrame
	local radius = if gameModeVal.Value == "TeamDeathmatch" then 165 else 135
	local angle: number
	if gameModeVal.Value == "TeamDeathmatch" and teamId then
		local baseAngle = if teamId == "Vigilantes" then 0 else math.pi
		local spread = (slotIndex - 1) * 0.35 - 0.35
		angle = baseAngle + spread
	else
		angle = ((slotIndex - 1) / math.max(1, totalSlots)) * math.pi * 2
	end
	local pos = Vector3.new(math.cos(angle) * radius, 5, math.sin(angle) * radius)
	return CFrame.lookAt(pos, Vector3.new(0, 5, 0))
end

local function getSafeRespawnCFrame(teamId: string?): CFrame
	if gameModeVal.Value == "TeamDeathmatch" and teamId and teamId ~= "" then
		return getSpawnCFrame(math.random(1, 3), 3, teamId)
	end

	local bestCF = CFrame.lookAt(Vector3.new(135, 5, 45), Vector3.new(0, 5, 0))
	local bestMinDist = -1
	local arenaId = currentArenaVal.Value

	for attempt = 1, 10 do
		local angle = ((attempt - 1) / 10 + math.random() * 0.08) * math.pi * 2
		local radius = 125 + math.random(0, 30)
		local pos = Vector3.new(math.cos(angle) * radius, 5, math.sin(angle) * radius)
		if arenaId == "GhostTown" and math.abs(pos.Z) < 28 then
			pos = Vector3.new(pos.X, 5, if pos.Z >= 0 then 36 else -36)
		end

		local nearestEnemy = math.huge
		for _, child in ipairs(vehiclesFolder:GetChildren()) do
			if child:IsA("Model") and child.PrimaryPart and not child:GetAttribute("Destroyed") and not child:GetAttribute("IsDestroyed") then
				local d = (child.PrimaryPart.Position - pos).Magnitude
				if d < nearestEnemy then
					nearestEnemy = d
				end
			end
		end

		if nearestEnemy > bestMinDist then
			bestMinDist = nearestEnemy
			bestCF = CFrame.lookAt(pos, Vector3.new(0, 5, 0))
		end
	end

	return bestCF
end

local function spawnPlayerCar(player: Player, character: Model, spawnCFOverride: CFrame?)
	if playerCars[player] then
		playerCars[player]:Destroy()
		playerCars[player] = nil
	end

	local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
	local _rootPart = character:WaitForChild("HumanoidRootPart", 5)
	if not humanoid then
		return
	end

	local teamAttr = player:GetAttribute("Team")
	local teamId = if typeof(teamAttr) == "string" and teamAttr ~= "" then teamAttr else ""

	local spawnCF = spawnCFOverride or getSafeRespawnCFrame(teamId)

	local lockedId = if phaseVal.Value == "EnPartida"
		then matchStartVehicle[player]
		else nil
	local selectedId = sanitizeVehicle(lockedId or playerSelectedVehicle[player] or getDefaultAvailableVehicle())

	local car = VehicleFactory.CreateCar({
		Name = player.Name .. "_Car",
		CFrame = spawnCF,
		IsBot = false,
		OwnerName = player.Name,
		VehicleType = selectedId,
	})
	if teamId ~= "" then
		car:SetAttribute("Team", teamId)
	end
	ProgressionService.ApplyLoadoutToCar(player, car)
	car.Parent = vehiclesFolder
	playerCars[player] = car

	local myMatchId = matchIdCounter
	local handledDestruction = false
	local function onCarDestroyed()
		if handledDestruction then
			return
		end
		handledDestruction = true

		if phaseVal.Value == "EnPartida" and myMatchId == matchIdCounter then
			ProgressionService.OnPlayerDied(player)
			recordTeamKillScore(car)

			if gameModeVal.Value == "LastCarStanding" then
				player:SetAttribute("Eliminated", true)
				aliveCountVal.Value = #countAliveVehicles()
				return
			end

			local respawnDelay = Config.COMBAT.RESPAWN_DELAY or 3.5
			task.delay(respawnDelay, function()
				if player.Parent and playerCars[player] == car and phaseVal.Value == "EnPartida" and myMatchId == matchIdCounter then
					player:LoadCharacter()
				end
			end)
		end
	end

	car:GetAttributeChangedSignal("IsDestroyed"):Connect(function()
		if car:GetAttribute("IsDestroyed") == true then
			onCarDestroyed()
		end
	end)

	car:GetAttributeChangedSignal("Destroyed"):Connect(function()
		if car:GetAttribute("Destroyed") then
			onCarDestroyed()
		end
	end)

	setNetworkOwnerRecursive(car, player)

	local seat = car:WaitForChild("DriverSeat", 5) :: VehicleSeat?
	local chassis = car.PrimaryPart :: BasePart?
	if not seat or not chassis then
		return
	end
	local enterPrompt = chassis:FindFirstChild("EnterPrompt") :: ProximityPrompt?
	if enterPrompt and phaseVal.Value == "EnPartida" then
		enterPrompt.Enabled = false
	end

	-- Bloquear salto para que el jugador no abandone el vehículo durante la partida
	if phaseVal.Value == "EnPartida" then
		if humanoid:GetAttribute("OrigJumpPower") == nil then
			humanoid:SetAttribute("OrigJumpPower", humanoid.JumpPower)
			humanoid:SetAttribute("OrigJumpHeight", humanoid.JumpHeight)
		end
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
	end

	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local occupied = seat.Occupant ~= nil
		if enterPrompt then
			enterPrompt.Enabled = (phaseVal.Value ~= "EnPartida") and (not occupied)
		end
		if not occupied then
			local isDestroyed = car:GetAttribute("Destroyed") == true or car:GetAttribute("IsDestroyed") == true or seat.Disabled
			if phaseVal.Value == "EnPartida" and not isDestroyed and myMatchId == matchIdCounter and player.Parent and humanoid.Health > 0 and seat.Parent then
				task.defer(function()
					if seat.Parent and not seat.Occupant and not seat.Disabled and humanoid.Health > 0
						and not car:GetAttribute("Destroyed") and not car:GetAttribute("IsDestroyed")
						and phaseVal.Value == "EnPartida" and myMatchId == matchIdCounter
					then
						seat:Sit(humanoid)
					end
				end)
				return
			end
			local motors = car:FindFirstChild("DriveMotors")
			if motors then
				for _, hinge in ipairs(motors:GetChildren()) do
					if hinge:IsA("HingeConstraint") then
						hinge.AngularVelocity = 0
					end
				end
			end
		end
	end)

	if enterPrompt then
		enterPrompt.Triggered:Connect(function(triggerPlayer: Player)
			if seat.Occupant ~= nil then
				return
			end
			if gameModeVal.Value == "TeamDeathmatch" then
				local pTeam = triggerPlayer:GetAttribute("Team")
				local cTeam = car:GetAttribute("Team")
				if typeof(pTeam) == "string" and pTeam ~= "" and pTeam ~= cTeam then
					return
				end
			end
			local char = triggerPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				setNetworkOwnerRecursive(car, triggerPlayer)
				seat:Sit(hum)
			end
		end)
	end

	task.wait(0.15)
	if humanoid.Health > 0 and seat.Parent then
		character:PivotTo(seat.CFrame + Vector3.new(0, 2, 0))
		seat:Sit(humanoid)
		task.delay(0.25, function()
			if humanoid.Health > 0 and seat.Parent and seat.Occupant ~= humanoid and not seat.Disabled then
				seat:Sit(humanoid)
			end
		end)
	end
end

local function applyWheelControl(car: Model, throttle: number, steer: number, speed: number)
	local motors = car:FindFirstChild("DriveMotors")
	if motors then
		for _, hinge in ipairs(motors:GetChildren()) do
			if hinge:IsA("HingeConstraint") then
				hinge.AngularVelocity = -throttle * speed
			end
		end
	end

	local servos = car:FindFirstChild("SteerServos")
	if servos then
		for _, servo in ipairs(servos:GetChildren()) do
			if servo:IsA("HingeConstraint") then
				servo.TargetAngle = -steer * Config.VEHICLE.STEER_ANGLE
			end
		end
	end
end

local BOT_TYPES = { "Rattler", "Manta", "Van", "StagPickup", "Glenn4x4", "Clydesdale", "Strider", "Leprechaun", "MothTruck" }
local BOT_DRIVERS = { "Sid Burn", "Molo", "Boogie", "Chassey Blue", "Loki", "John Torque" }

local function spawnBot(index: number, totalSlots: number, difficultyId: string, teamId: string?, matchId: number)
	if phaseVal.Value ~= "EnPartida" or matchId ~= matchIdCounter then
		return
	end
	local diffCfg = Config.BOT_DIFFICULTIES[difficultyId] or Config.BOT_DIFFICULTIES.Medium
	local spawnCF = getSpawnCFrame(index, totalSlots, teamId)
	local availableBotTypes = VehicleFactory.GetAvailableVehicleIds()
	local driverName = BOT_DRIVERS[((index - 1) % #BOT_DRIVERS) + 1]
	local vehicleType = availableBotTypes[((index - 1) % #availableBotTypes) + 1] or BOT_TYPES[((index - 1) % #BOT_TYPES) + 1]

	local botCar = VehicleFactory.CreateCar({
		Name = driverName .. " [" .. index .. "]",
		CFrame = spawnCF,
		IsBot = true,
		OwnerName = driverName,
		VehicleType = vehicleType,
	})
	botCar:SetAttribute("BotDifficulty", diffCfg.Id)
	if teamId and teamId ~= "" then
		botCar:SetAttribute("Team", teamId)
	end
	botCar.Parent = vehiclesFolder
	tintBotGuiForTeam(botCar, teamId, driverName)
	setNetworkOwnerRecursive(botCar, nil)
	BotAIService.StartBotAI(botCar, diffCfg.Id)

	local botEntry: BotState = {
		Model = botCar,
		SteerDir = if index % 2 == 0 then 1 else -1,
		NextDecision = os.clock() + math.random(2, 4),
		ReverseUntil = 0,
		UpsideDownSince = nil,
		WheelSpeed = diffCfg.WheelSpeed,
	}
	table.insert(bots, botEntry)

	local botDestroyedHandled = false
	local function onBotDestroyed()
		if botDestroyedHandled then
			return
		end
		botDestroyedHandled = true

		local idx = table.find(bots, botEntry)
		if idx then
			table.remove(bots, idx)
		end

		if phaseVal.Value == "EnPartida" and matchId == matchIdCounter then
			recordTeamKillScore(botCar)
			aliveCountVal.Value = #countAliveVehicles()

			if gameModeVal.Value ~= "LastCarStanding" then
				task.delay(4.0, function()
					if phaseVal.Value == "EnPartida" and matchId == matchIdCounter then
						spawnBot(index, totalSlots, diffCfg.Id, teamId, matchId)
					end
				end)
			end
		end
	end

	botCar:GetAttributeChangedSignal("IsDestroyed"):Connect(function()
		if botCar:GetAttribute("IsDestroyed") == true then
			onBotDestroyed()
		end
	end)

	botCar:GetAttributeChangedSignal("Destroyed"):Connect(function()
		if botCar:GetAttribute("Destroyed") then
			onBotDestroyed()
		end
	end)
end

local function resetPlayerStats(p: Player)
	p:SetAttribute("Eliminated", false)
	local ls = p:FindFirstChild("leaderstats")
	if not ls then
		return
	end
	local k = ls:FindFirstChild("Eliminaciones") :: IntValue?
	local d = ls:FindFirstChild("Muertes") :: IntValue?
	local dmg = ls:FindFirstChild("Daño") :: IntValue?
	if k then k.Value = 0 end
	if d then d.Value = 0 end
	if dmg then dmg.Value = 0 end
end

local function getPlayerDamage(ownerName: string): number
	local p = Players:FindFirstChild(ownerName)
	if not p then
		return 0
	end
	local ls = p:FindFirstChild("leaderstats")
	local dmg = ls and ls:FindFirstChild("Daño") :: IntValue?
	return if dmg then dmg.Value else 0
end

local function runMatch(room: Room)
	if phaseVal.Value ~= "Lobby" then
		return
	end

	matchIdCounter += 1
	local myMatchId = matchIdCounter
	activeMatchRoom = room
	room.State = "InMatch"

	local modeCfg = Config.MODES[room.Mode] or Config.MODES.FFA
	gameModeVal.Value = modeCfg.Id
	currentArenaVal.Value = room.ArenaId
	botDiffVal.Value = room.BotDifficulty
	botsEnabledVal.Value = room.FillBots
	maxPlayersVal.Value = room.MaxPlayers
	vigScoreVal.Value = 0
	coyScoreVal.Value = 0
	winnerVal.Value = ""

	-- Reset stats y equipos de los participantes humanos
	local participants: { { Player: Player, Member: RoomMember } } = {}
	for _, m in ipairs(room.Members) do
		local p = Players:GetPlayerByUserId(m.UserId)
		if p then
			resetPlayerStats(p)
			if modeCfg.TeamBased then
				p:SetAttribute("Team", m.Team)
			else
				p:SetAttribute("Team", "")
			end
			playerSelectedVehicle[p] = m.VehicleId
			matchStartVehicle[p] = m.VehicleId
			p:SetAttribute("SelectedVehicle", m.VehicleId)
			ProgressionService.StartMatchChallenge(p)
			table.insert(participants, { Player = p, Member = m })
		end
	end

	-- Construir la arena elegida
	local buildEvt = ServerScriptService:FindFirstChild("BuildArenaEvent") :: BindableEvent?
	if buildEvt then
		buildEvt:Fire(room.ArenaId)
	end

	clearAllActiveVehicles()
	phaseVal.Value = "Countdown"
	broadcastRooms()

	for t = Config.LOBBY.COUNTDOWN_SECONDS, 1, -1 do
		timeLeftVal.Value = t
		task.wait(1)
	end

	phaseVal.Value = "EnPartida"

	-- Spawnear jugadores humanos
	local vigIdx = 0
	local coyIdx = 0
	for i, entry in ipairs(participants) do
		local p = entry.Player
		local m = entry.Member
		local teamId = if modeCfg.TeamBased then m.Team else nil
		local spawnCF: CFrame
		if modeCfg.TeamBased then
			if teamId == "Coyotes" then
				coyIdx += 1
				spawnCF = getSpawnCFrame(coyIdx, 3, "Coyotes")
			else
				vigIdx += 1
				spawnCF = getSpawnCFrame(vigIdx, 3, "Vigilantes")
			end
		else
			spawnCF = getSpawnCFrame(i, math.max(room.MaxPlayers, #participants), nil)
		end

		if not p.Character then
			p:LoadCharacter()
			task.wait(0.2)
		end
		if p.Character then
			spawnPlayerCar(p, p.Character, spawnCF)
		end
	end

	-- Bots opcionales según modo y dificultad
	if room.FillBots then
		local botCounter = 0
		if modeCfg.TeamBased then
			local humanVig = 0
			local humanCoy = 0
			for _, entry in ipairs(participants) do
				if entry.Member.Team == "Coyotes" then
					humanCoy += 1
				else
					humanVig += 1
				end
			end
			local slotsPerTeam = math.clamp(math.floor(room.MaxPlayers / 2), 1, 3)
			local targetPerTeam = math.max(slotsPerTeam, math.max(humanVig, humanCoy))
			local needVig = math.max(0, targetPerTeam - humanVig)
			local needCoy = math.max(0, targetPerTeam - humanCoy)

			for _ = 1, needVig do
				botCounter += 1
				vigIdx += 1
				spawnBot(botCounter, targetPerTeam * 2, room.BotDifficulty, "Vigilantes", myMatchId)
			end
			for _ = 1, needCoy do
				botCounter += 1
				coyIdx += 1
				spawnBot(botCounter, targetPerTeam * 2, room.BotDifficulty, "Coyotes", myMatchId)
			end
		else
			local botsToSpawn = math.max(0, room.MaxPlayers - #participants)
			local totalSlots = #participants + botsToSpawn
			for i = 1, botsToSpawn do
				botCounter += 1
				spawnBot(#participants + i, totalSlots, room.BotDifficulty, nil, myMatchId)
			end
		end
	end

	-- Bucle de duración de ronda (3 minutos)
	local aliveList: { Model } = countAliveVehicles()
	aliveCountVal.Value = #aliveList
	for t = modeCfg.Duration, 1, -1 do
		timeLeftVal.Value = t
		aliveList = countAliveVehicles()
		aliveCountVal.Value = #aliveList
		if modeCfg.Id == "LastCarStanding" and #aliveList <= 1 then
			break
		end
		task.wait(1)
	end

	-- Cálculo de ganador según el modo de juego
	phaseVal.Value = "FinRonda"
	aliveList = countAliveVehicles()

	if modeCfg.Id == "TeamDeathmatch" then
		local vScore = vigScoreVal.Value
		local cScore = coyScoreVal.Value
		local winningTeam: string? = nil
		if vScore > cScore then
			winningTeam = "Vigilantes"
			winnerVal.Value = string.format("¡Ganan los VIGILANTES! (%d - %d)", vScore, cScore)
		elseif cScore > vScore then
			winningTeam = "Coyotes"
			winnerVal.Value = string.format("¡Ganan los COYOTES! (%d - %d)", cScore, vScore)
		else
			local vigDmg = 0
			local coyDmg = 0
			for _, entry in ipairs(participants) do
				local d = getPlayerDamage(entry.Player.Name)
				if entry.Member.Team == "Coyotes" then
					coyDmg += d
				else
					vigDmg += d
				end
			end
			if vigDmg > coyDmg then
				winningTeam = "Vigilantes"
				winnerVal.Value = string.format("¡VIGILANTES ganan por daño! (%d - %d)", vScore, cScore)
			elseif coyDmg > vigDmg then
				winningTeam = "Coyotes"
				winnerVal.Value = string.format("¡COYOTES ganan por daño! (%d - %d)", cScore, vScore)
			else
				winnerVal.Value = string.format("¡Empate entre equipos! (%d - %d)", vScore, cScore)
			end
		end
		for _, entry in ipairs(participants) do
			if winningTeam and entry.Member.Team == winningTeam then
				ProgressionService.AddCoins(entry.Player, 6, "Victoria por Equipos")
			else
				ProgressionService.AddCoins(entry.Player, 2, "Partida completada")
			end
		end
	elseif modeCfg.Id == "LastCarStanding" then
		local winningOwner: string? = nil
		if #aliveList == 1 then
			local lastCar = aliveList[1]
			local owner = (lastCar:GetAttribute("OwnerName") :: string?) or lastCar.Name
			winningOwner = owner
			winnerVal.Value = string.format("¡Último en Pie: %s!", owner)
		elseif #aliveList >= 2 then
			-- Desempate a 00:00: mayor HP restante, luego mayor daño infligido
			local bestCar: Model? = nil
			local bestHp = -1
			local bestDmg = -1
			for _, c in ipairs(aliveList) do
				local hp = (c:GetAttribute("Health") :: number?) or 0
				local owner = (c:GetAttribute("OwnerName") :: string?) or c.Name
				local dmg = if c:GetAttribute("IsBot") then 0 else getPlayerDamage(owner)
				if hp > bestHp or (hp == bestHp and dmg > bestDmg) then
					bestCar = c
					bestHp = hp
					bestDmg = dmg
				end
			end
			if bestCar then
				local owner = (bestCar:GetAttribute("OwnerName") :: string?) or bestCar.Name
				winningOwner = owner
				winnerVal.Value = string.format("¡Ganador: %s! (%d HP | %d daño)", owner, math.ceil(bestHp), bestDmg)
			else
				winnerVal.Value = "¡Empate!"
			end
		else
			winnerVal.Value = "¡Empate! Todos los vehículos fueron destruidos."
		end
		for _, entry in ipairs(participants) do
			if winningOwner and entry.Player.Name == winningOwner then
				ProgressionService.AddCoins(entry.Player, 7, "Último en Pie")
			else
				ProgressionService.AddCoins(entry.Player, 2, "Partida completada")
			end
		end
	else
		-- Todos contra todos: más bajas -> menos muertes -> más daño
		local bestPlayer: Player? = nil
		local bestKills = -1
		local bestDeaths = math.huge
		local bestDamage = -1

		for _, entry in ipairs(participants) do
			local p = entry.Player
			if p.Parent then
				local ls = p:FindFirstChild("leaderstats")
				local kVal = ls and ls:FindFirstChild("Eliminaciones") :: IntValue?
				local dVal = ls and ls:FindFirstChild("Muertes") :: IntValue?
				local dmgVal = ls and ls:FindFirstChild("Daño") :: IntValue?
				local k = if kVal then kVal.Value else 0
				local d = if dVal then dVal.Value else 0
				local dmg = if dmgVal then dmgVal.Value else 0
				if k > bestKills or (k == bestKills and (d < bestDeaths or (d == bestDeaths and dmg > bestDamage))) then
					bestPlayer = p
					bestKills = k
					bestDeaths = d
					bestDamage = dmg
				end
			end
		end

		if bestPlayer and (bestKills > 0 or bestDamage > 0) then
			winnerVal.Value = string.format("¡Ganador: %s! (%d bajas | %d muertes | %d daño)", bestPlayer.Name, bestKills, bestDeaths, bestDamage)
			for _, entry in ipairs(participants) do
				if entry.Player == bestPlayer then
					ProgressionService.AddCoins(entry.Player, 6, "Ganador de la ronda")
				else
					ProgressionService.AddCoins(entry.Player, 2, "Partida completada")
				end
			end
		else
			winnerVal.Value = "¡Fin de la ronda!"
			for _, entry in ipairs(participants) do
				ProgressionService.AddCoins(entry.Player, 2, "Partida completada")
			end
		end
	end

	for t = Config.MATCH.INTERMISSION, 1, -1 do
		timeLeftVal.Value = t
		task.wait(1)
	end

	-- Regresar al Lobby 3D Caminable Ruta 66
	table.clear(matchStartVehicle)
	clearAllActiveVehicles()

	local _, finishedIdx = findRoomById(room.Id)
	if room.BayIndex and finishedIdx then
		table.remove(rooms, finishedIdx)
	else
		room.State = "Waiting"
		room.AutoStartLeft = 14
	end
	activeMatchRoom = nil
	phaseVal.Value = "Lobby"
	winnerVal.Value = ""
	broadcastRooms()

	for _, p in ipairs(Players:GetPlayers()) do
		p:SetAttribute("Eliminated", false)
		p:SetAttribute("Team", "")
		ProgressionService.ClearMatchChallenge(p)
		p:LoadCharacter()
	end
end

-- ==========================================
-- HANDLERS DE REMOTES
-- ==========================================
flipRemote.OnServerEvent:Connect(function(player: Player)
	local now = os.clock()
	if lastFlipTime[player] and now - lastFlipTime[player] < 2.0 then
		return
	end
	lastFlipTime[player] = now

	local car = playerCars[player]
	if car and car.Parent then
		flipCar(car)
	end
end)

selectVehicleRemote.OnServerEvent:Connect(function(player: Player, vehicleId: string)
	if phaseVal.Value ~= "Lobby" then
		return
	end
	local cleanId = sanitizeVehicle(vehicleId)
	playerSelectedVehicle[player] = cleanId
	player:SetAttribute("SelectedVehicle", cleanId)

	local room, member = findPlayerRoom(player)
	if room and member then
		member.VehicleId = cleanId
		broadcastRooms()
	end
end)

selectArenaRemote.OnServerEvent:Connect(function(_player: Player, _arenaId: string)
	-- La arena se selecciona desde la sala del Lobby antes de iniciar partida.
end)

lobbyActionRemote.OnServerEvent:Connect(function(player: Player, action: any, payload: any)
	if typeof(action) ~= "string" then
		return
	end
	local data = if typeof(payload) == "table" then payload else {}

	if action == "CreateRoom" then
		if phaseVal.Value ~= "Lobby" then
			matchNotificationRemote:FireClient(player, "Ya hay una partida en curso. Espera a que termine.")
			return
		end
		removePlayerFromRoom(player)

		local mode = sanitizeMode(data.Mode)
		local arenaId = sanitizeArena(data.ArenaId)
		local maxP = sanitizeMaxPlayers(data.MaxPlayers)
		local fillBots = if typeof(data.FillBots) == "boolean" then data.FillBots else true
		local diff = sanitizeDifficulty(data.BotDifficulty)
		local vehicleId = sanitizeVehicle(data.VehicleId or playerSelectedVehicle[player])
		playerSelectedVehicle[player] = vehicleId

		local roomId = "room_" .. tostring(nextRoomNum)
		nextRoomNum += 1

		local newRoom: Room = {
			Id = roomId,
			HostUserId = player.UserId,
			HostName = player.Name,
			Mode = mode,
			ArenaId = arenaId,
			MaxPlayers = maxP,
			FillBots = fillBots,
			BotDifficulty = diff,
			State = "Waiting",
			Members = {
				{
					UserId = player.UserId,
					Name = player.Name,
					VehicleId = vehicleId,
					Team = "Vigilantes",
					Ready = true,
				},
			},
		}
		table.insert(rooms, newRoom)
		broadcastRooms()
	elseif action == "JoinRoom" then
		local roomId = data.RoomId
		if typeof(roomId) ~= "string" then
			return
		end
		local room = findRoomById(roomId)
		if not room or room.State ~= "Waiting" then
			matchNotificationRemote:FireClient(player, "La sala ya no está disponible.")
			return
		end
		if #room.Members >= room.MaxPlayers then
			matchNotificationRemote:FireClient(player, "La sala está llena.")
			return
		end
		removePlayerFromRoom(player)

		local vehicleId = sanitizeVehicle(playerSelectedVehicle[player])
		table.insert(room.Members, {
			UserId = player.UserId,
			Name = player.Name,
			VehicleId = vehicleId,
			Team = autoPickTeam(room),
			Ready = false,
		})
		broadcastRooms()
	elseif action == "LeaveRoom" then
		removePlayerFromRoom(player)
	elseif action == "UpdateRoom" then
		local room = findPlayerRoom(player)
		if not room or room.HostUserId ~= player.UserId or room.State ~= "Waiting" then
			return
		end
		if data.Mode ~= nil then
			room.Mode = sanitizeMode(data.Mode)
		end
		if data.ArenaId ~= nil then
			room.ArenaId = sanitizeArena(data.ArenaId)
		end
		if data.MaxPlayers ~= nil then
			local newMax = sanitizeMaxPlayers(data.MaxPlayers)
			room.MaxPlayers = math.max(newMax, #room.Members)
		end
		if typeof(data.FillBots) == "boolean" then
			room.FillBots = data.FillBots
		end
		if data.BotDifficulty ~= nil then
			room.BotDifficulty = sanitizeDifficulty(data.BotDifficulty)
		end
		if room.AutoStartLeft then
			room.AutoStartLeft = math.max(room.AutoStartLeft, 9)
		end
		broadcastRooms()
	elseif action == "SetVehicle" then
		local vehicleId = sanitizeVehicle(data.VehicleId)
		playerSelectedVehicle[player] = vehicleId
		player:SetAttribute("SelectedVehicle", vehicleId)
		local room, member = findPlayerRoom(player)
		if room and member then
			member.VehicleId = vehicleId
			broadcastRooms()
		end
	elseif action == "SetTeam" then
		local room, member = findPlayerRoom(player)
		if not room or not member or room.State ~= "Waiting" then
			return
		end
		if data.Team == "Vigilantes" or data.Team == "Coyotes" then
			member.Team = data.Team
			broadcastRooms()
		end
	elseif action == "ToggleReady" then
		local room, member = findPlayerRoom(player)
		if not room or not member or room.State ~= "Waiting" then
			return
		end
		member.Ready = not member.Ready
		broadcastRooms()
	elseif action == "StartMatch" then
		if phaseVal.Value ~= "Lobby" then
			matchNotificationRemote:FireClient(player, "Ya hay una partida activa.")
			return
		end
		local room = findPlayerRoom(player)
		if not room or room.HostUserId ~= player.UserId or room.State ~= "Waiting" then
			return
		end
		if #room.Members < Config.LOBBY.MIN_PLAYERS and not room.FillBots then
			matchNotificationRemote:FireClient(player, "Activa los Bots o espera a otro jugador (mín. 2).")
			return
		end
		if room.Mode == "TeamDeathmatch" and not room.FillBots then
			local vig, coy = countTeamMembers(room)
			if vig == 0 or coy == 0 then
				-- Auto-balancear si todos quedaron en un solo equipo y no hay bots
				for i, m in ipairs(room.Members) do
					m.Team = if i % 2 == 1 then "Vigilantes" else "Coyotes"
				end
				broadcastRooms()
			end
		end
		task.spawn(function()
			runMatch(room)
		end)
	elseif action == "InspectArena" then
		if not RunService:IsStudio() or phaseVal.Value ~= "Lobby" then
			return
		end
		local arenaId = sanitizeArena(data.ArenaId)
		local buildEvt = ServerScriptService:FindFirstChild("BuildArenaEvent") :: BindableEvent?
		if buildEvt then
			buildEvt:Fire(arenaId)
		end
	end
end)

local function setupJoinedPlayer(player: Player)
	local initVeh = getDefaultAvailableVehicle()
	playerSelectedVehicle[player] = initVeh
	player:SetAttribute("SelectedVehicle", initVeh)
	player:SetAttribute("Eliminated", false)
	player:SetAttribute("Team", "")

	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		local ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player

		local kills = Instance.new("IntValue")
		kills.Name = "Eliminaciones"
		kills.Value = 0
		kills.Parent = ls

		local deaths = Instance.new("IntValue")
		deaths.Name = "Muertes"
		deaths.Value = 0
		deaths.Parent = ls

		local damageDealt = Instance.new("IntValue")
		damageDealt.Name = "Daño"
		damageDealt.Value = 0
		damageDealt.Parent = ls
	end

	local function onCharacterSpawned(character: Model)
		if phaseVal.Value == "EnPartida" and gameModeVal.Value ~= "LastCarStanding" and not player:GetAttribute("Eliminated") then
			if activeMatchRoom then
				for _, m in ipairs(activeMatchRoom.Members) do
					if m.UserId == player.UserId then
						spawnPlayerCar(player, character)
						return
					end
				end
			end
		end
		-- En fase Lobby (o jugador fuera de partida), asegurar aparición a pie en la Parada Ruta 66
		task.defer(function()
			local hrp = character:WaitForChild("HumanoidRootPart", 4) :: BasePart?
			local hum = character:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.JumpPower = 50
				hum.JumpHeight = 7.2
			end
			if hrp and (hrp.Position - LobbyWorldBuilder.ORIGIN).Magnitude > 210 then
				local jitter = Vector3.new(math.random(-8, 8), 0, math.random(-4, 4))
				character:PivotTo(LobbyWorldBuilder.SPAWN_CFRAME + jitter)
			end
		end)
	end

	player.CharacterAdded:Connect(onCharacterSpawned)
	if player.Character then
		task.spawn(onCharacterSpawned, player.Character)
	end
end

for _, existingPlayer in ipairs(Players:GetPlayers()) do
	setupJoinedPlayer(existingPlayer)
end
Players.PlayerAdded:Connect(setupJoinedPlayer)

Players.PlayerRemoving:Connect(function(player: Player)
	if playerCars[player] then
		playerCars[player]:Destroy()
		playerCars[player] = nil
	end
	removePlayerFromRoom(player)
	playerSelectedVehicle[player] = nil
	matchStartVehicle[player] = nil
	lastFlipTime[player] = nil
end)

-- =========================================================================
-- DETECCIÓN FÍSICA DE LAS 3 BAHÍAS DE PARTIDA EN LA PARADA RUTA 66 (Estilo 99 Noches)
-- =========================================================================
local MODE_NAMES_ES: { [string]: string } = {
	FFA = "Todos contra todos",
	TeamDeathmatch = "Equipos",
	LastCarStanding = "Último en Pie",
}

local function enterPhysicalBay(player: Player, bayIndex: number)
	if phaseVal.Value ~= "Lobby" then
		return
	end
	local bayRoomId = "bay_" .. tostring(bayIndex)
	local currentRoom = findPlayerRoom(player)
	if currentRoom and currentRoom.Id == bayRoomId then
		return
	end
	if currentRoom then
		removePlayerFromRoom(player)
	end

	local vehicleId = sanitizeVehicle(playerSelectedVehicle[player])
	local existingBay = findRoomById(bayRoomId)
	if not existingBay then
		local newBayRoom: Room = {
			Id = bayRoomId,
			BayIndex = bayIndex,
			AutoStartLeft = 14,
			HostUserId = player.UserId,
			HostName = player.Name,
			Mode = "FFA",
			ArenaId = "GhostTown",
			MaxPlayers = 6,
			FillBots = true,
			BotDifficulty = "Medium",
			State = "Waiting",
			Members = {
				{
					UserId = player.UserId,
					Name = player.Name,
					VehicleId = vehicleId,
					Team = "Vigilantes",
					Ready = true,
				},
			},
		}
		table.insert(rooms, newBayRoom)
		broadcastRooms()
	elseif existingBay.State == "Waiting" and #existingBay.Members < existingBay.MaxPlayers then
		table.insert(existingBay.Members, {
			UserId = player.UserId,
			Name = player.Name,
			VehicleId = vehicleId,
			Team = autoPickTeam(existingBay),
			Ready = true,
		})
		broadcastRooms()
	end
end

local function refreshAllBaySigns()
	for bayIdx = 1, 3 do
		local bayRoom = findRoomById("bay_" .. tostring(bayIdx))
		if not bayRoom or #bayRoom.Members == 0 then
			LobbyWorldBuilder.UpdateBayVisual(bayIdx, 0, 6, nil, nil, nil, Color3.fromRGB(65, 215, 105))
		else
			local arenaCfg = Config.ARENAS[bayRoom.ArenaId]
			local arenaTitle = if arenaCfg then arenaCfg.DisplayName else bayRoom.ArenaId
			local modeTitle = MODE_NAMES_ES[bayRoom.Mode] or bayRoom.Mode
			local botsTag = if bayRoom.FillBots then ("Bots: " .. bayRoom.BotDifficulty) else "Sin Bots"
			local summary = string.format("%s  •  %s  •  %s", modeTitle, arenaTitle, botsTag)
			local canCountdown = (#bayRoom.Members >= 2) or (#bayRoom.Members >= 1 and bayRoom.FillBots)
			local secs = bayRoom.AutoStartLeft or 14
			local status = if bayRoom.State == "InMatch"
				then "PARTIDA EN CURSO"
				elseif canCountdown then string.format("INICIANDO EN %ds...", secs)
				else "ESPERANDO OTRO JUGADOR (MÍN. 2)"
			local bColor = if canCountdown then Color3.fromRGB(58, 175, 255) else Color3.fromRGB(245, 165, 45)
			LobbyWorldBuilder.UpdateBayVisual(bayIdx, #bayRoom.Members, bayRoom.MaxPlayers, bayRoom.HostName, summary, status, bColor)
		end
	end
end

task.spawn(function()
	local tickAccum = 0
	while true do
		task.wait(0.25)
		if phaseVal.Value == "Lobby" then
			for _, p in ipairs(Players:GetPlayers()) do
				local char = p.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if hrp and hum and hum.Health > 0 then
					local bayIdx = LobbyWorldBuilder.GetBayIndexAtPosition(hrp.Position)
					local curRoom = findPlayerRoom(p)
					if bayIdx then
						enterPhysicalBay(p, bayIdx)
					elseif curRoom and curRoom.BayIndex ~= nil and curRoom.State == "Waiting" then
						removePlayerFromRoom(p)
					end
				end
			end

			tickAccum += 0.25
			if tickAccum >= 1.0 then
				tickAccum = 0
				local roomToLaunch: Room? = nil
				for bayIdx = 1, 3 do
					local bayRoom = findRoomById("bay_" .. tostring(bayIdx))
					if bayRoom and bayRoom.State == "Waiting" then
						local canCountdown = (#bayRoom.Members >= 2) or (#bayRoom.Members >= 1 and bayRoom.FillBots)
						if canCountdown then
							local nextSec = (bayRoom.AutoStartLeft or 14) - 1
							bayRoom.AutoStartLeft = nextSec
							if nextSec <= 0 and not roomToLaunch then
								roomToLaunch = bayRoom
							end
						else
							bayRoom.AutoStartLeft = 14
						end
					end
				end
				broadcastRooms()
				refreshAllBaySigns()

				if roomToLaunch and phaseVal.Value == "Lobby" then
					if roomToLaunch.Mode == "TeamDeathmatch" and not roomToLaunch.FillBots then
						local vig, coy = countTeamMembers(roomToLaunch)
						if vig == 0 or coy == 0 then
							for i, m in ipairs(roomToLaunch.Members) do
								m.Team = if i % 2 == 1 then "Vigilantes" else "Coyotes"
							end
						end
					end
					task.spawn(runMatch, roomToLaunch)
				end
			else
				refreshAllBaySigns()
			end
		end
	end
end)

-- Bucle de conducción para bots procedurales (cuando hay bots activos en partida)
RunService.Heartbeat:Connect(function()
	if #bots == 0 then
		return
	end
	local now = os.clock()
	for _, bot in ipairs(bots) do
		local car = bot.Model
		local chassis = car.PrimaryPart
		if not car.Parent or not chassis then
			continue
		end

		if chassis.CFrame.UpVector.Y < 0.2 then
			if not bot.UpsideDownSince then
				bot.UpsideDownSince = now
			elseif now - bot.UpsideDownSince > 2.0 then
				flipCar(car)
				bot.UpsideDownSince = nil
			end
		else
			bot.UpsideDownSince = nil
		end

		local rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Exclude
		rayParams.FilterDescendantsInstances = { car }

		local origin = chassis.Position + Vector3.new(0, 0.5, 0)
		local forward = chassis.CFrame.LookVector
		local hit = Workspace:Raycast(origin, forward * 28, rayParams)

		if hit then
			if hit.Distance < 10 and now > bot.ReverseUntil then
				bot.ReverseUntil = now + 1.1
				bot.SteerDir = -bot.SteerDir
			end
			applyWheelControl(car, if now < bot.ReverseUntil then -1 else 0.7, bot.SteerDir, bot.WheelSpeed)
		elseif now < bot.ReverseUntil then
			applyWheelControl(car, -0.9, -bot.SteerDir, bot.WheelSpeed)
		else
			if now > bot.NextDecision then
				bot.NextDecision = now + math.random(2, 5)
				local choices = { -0.6, 0, 0.6 }
				bot.SteerDir = choices[math.random(1, #choices)]
			end
			applyWheelControl(car, 1, bot.SteerDir, bot.WheelSpeed)
		end
	end
end)
