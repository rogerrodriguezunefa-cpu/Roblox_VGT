--!strict
-- ServerScriptService/ProgressionService.luau
-- Gestiona Monedas Radiactivas, DataStore, Clases de Piloto, Mejoras de Taller por vehículo,
-- Ruleta de Desafíos con cronómetro en partida y compras con Robux (MarketplaceService.ProcessReceipt).

local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local ProgressionConfig = require(Shared:WaitForChild("ProgressionConfig"))
local AudioBus = require(ServerScriptService:WaitForChild("AudioBus"))

local remotes = ReplicatedStorage:FindFirstChild("Remotes") :: Folder?
if not remotes then
	local f = Instance.new("Folder")
	f.Name = "Remotes"
	f.Parent = ReplicatedStorage
	remotes = f
end

local progressionRemote = (remotes :: Folder):FindFirstChild("ProgressionRemote") :: RemoteEvent?
if not progressionRemote then
	local ev = Instance.new("RemoteEvent")
	ev.Name = "ProgressionRemote"
	ev.Parent = remotes
	progressionRemote = ev
end

local function notifyPlayer(player: Player, msg: string)
	local notif = (remotes :: Folder):FindFirstChild("MatchNotification") :: RemoteEvent?
	if notif then
		notif:FireClient(player, msg)
	end
end

export type VehicleUpgradeLevels = {
	Armor: number,
	Engine: number,
	Turbo: number,
	Cooling: number,
}

export type PlayerProfile = {
	RadCoins: number,
	UnlockedClasses: { [string]: boolean },
	EquippedClass: string,
	VehicleUpgrades: { [string]: VehicleUpgradeLevels },
	PendingChallengeId: string?,
}

type ActiveChallengeState = {
	ChallengeId: string,
	Progress: number,
	Goal: number,
	ExpiresAt: number,
	Completed: boolean,
	Failed: boolean,
	LastSpecialUsedAt: number,
}

local profileStore: DataStore? = nil
pcall(function()
	profileStore = DataStoreService:GetDataStore("V8_PlayerProgression_v1")
end)

local profiles: { [Player]: PlayerProfile } = {}
local dirtyPlayers: { [Player]: boolean } = {}
local activeChallenges: { [Player]: ActiveChallengeState } = {}
local lastSpinClock: { [Player]: number } = {}
local lastDamageClock: { [Model]: number } = {}

local ProgressionService = {}

local function makeDefaultUpgrades(): VehicleUpgradeLevels
	return { Armor = 0, Engine = 0, Turbo = 0, Cooling = 0 }
end

local function sanitizeProfile(raw: any): PlayerProfile
	local data = if typeof(raw) == "table" then raw else {}
	local coins = if typeof(data.RadCoins) == "number" then math.max(0, math.floor(data.RadCoins)) else ProgressionConfig.WELCOME_COINS
	local unlocked: { [string]: boolean } = { Drifter = true }
	if typeof(data.UnlockedClasses) == "table" then
		for k, v in pairs(data.UnlockedClasses) do
			if typeof(k) == "string" and v == true and ProgressionConfig.PILOT_CLASSES[k] then
				unlocked[k] = true
			end
		end
	end
	local equipped = if typeof(data.EquippedClass) == "string" and unlocked[data.EquippedClass]
		then data.EquippedClass
		else "Drifter"

	local vUpgrades: { [string]: VehicleUpgradeLevels } = {}
	if typeof(data.VehicleUpgrades) == "table" then
		for vId, levels in pairs(data.VehicleUpgrades) do
			if typeof(vId) == "string" and typeof(levels) == "table" then
				vUpgrades[vId] = {
					Armor = math.clamp(math.floor(tonumber(levels.Armor) or 0), 0, 5),
					Engine = math.clamp(math.floor(tonumber(levels.Engine) or 0), 0, 5),
					Turbo = math.clamp(math.floor(tonumber(levels.Turbo) or 0), 0, 5),
					Cooling = math.clamp(math.floor(tonumber(levels.Cooling) or 0), 0, 5),
				}
			end
		end
	end

	local pending = if typeof(data.PendingChallengeId) == "string" and ProgressionConfig.GetChallengeById(data.PendingChallengeId)
		then data.PendingChallengeId
		else nil

	return {
		RadCoins = coins,
		UnlockedClasses = unlocked,
		EquippedClass = equipped,
		VehicleUpgrades = vUpgrades,
		PendingChallengeId = pending,
	}
end

local function syncProfileToClient(player: Player)
	local prof = profiles[player]
	if not prof or not player.Parent then
		return
	end
	player:SetAttribute("RadCoins", prof.RadCoins)
	player:SetAttribute("EquippedClass", prof.EquippedClass)
	player:SetAttribute("PendingChallengeId", prof.PendingChallengeId or "")
	if progressionRemote then
		progressionRemote:FireClient(player, "SyncProfile", prof)
	end
end

local function saveProfile(player: Player)
	local prof = profiles[player]
	if not prof or not profileStore then
		return
	end
	dirtyPlayers[player] = nil
	local key = "Player_" .. tostring(player.UserId)
	local payload = {
		RadCoins = prof.RadCoins,
		UnlockedClasses = prof.UnlockedClasses,
		EquippedClass = prof.EquippedClass,
		VehicleUpgrades = prof.VehicleUpgrades,
		PendingChallengeId = prof.PendingChallengeId,
	}
	pcall(function()
		(profileStore :: DataStore):SetAsync(key, payload)
	end)
end

local function loadProfile(player: Player)
	local loaded: any = nil
	if profileStore then
		local key = "Player_" .. tostring(player.UserId)
		pcall(function()
			loaded = (profileStore :: DataStore):GetAsync(key)
		end)
	end
	profiles[player] = sanitizeProfile(loaded)
	syncProfileToClient(player)
end

function ProgressionService.GetProfile(player: Player): PlayerProfile
	local prof = profiles[player]
	if not prof then
		prof = sanitizeProfile(nil)
		profiles[player] = prof
	end
	return prof
end

function ProgressionService.GetVehicleLevels(player: Player, vehicleId: string): VehicleUpgradeLevels
	local prof = ProgressionService.GetProfile(player)
	local levels = prof.VehicleUpgrades[vehicleId]
	if not levels then
		levels = makeDefaultUpgrades()
		prof.VehicleUpgrades[vehicleId] = levels
	end
	return levels
end

function ProgressionService.AddCoins(player: Player, amount: number, reason: string?)
	if amount <= 0 or not player.Parent then
		return
	end
	local prof = ProgressionService.GetProfile(player)
	prof.RadCoins += math.floor(amount)
	dirtyPlayers[player] = true
	syncProfileToClient(player)
	if reason and reason ~= "" then
		notifyPlayer(player, string.format("+%d Monedas Radiactivas (%s)", math.floor(amount), reason))
	end
end

function ProgressionService.GetCoinDropMultiplier(player: Player): number
	local prof = ProgressionService.GetProfile(player)
	local cls = ProgressionConfig.PILOT_CLASSES[prof.EquippedClass]
	return if cls then cls.CoinDropMult else 1.0
end

-- =========================================================================
-- APLICAR CLASE DE PILOTO + MEJORAS DE TALLER AL VEHÍCULO EN PARTIDA
-- =========================================================================
local STARTER_WEAPONS = { "Interceptor", "Rockets", "Mortar", "Cannon" }

function ProgressionService.ApplyLoadoutToCar(player: Player, car: Model)
	local prof = ProgressionService.GetProfile(player)
	local cls = ProgressionConfig.PILOT_CLASSES[prof.EquippedClass] or ProgressionConfig.PILOT_CLASSES.Drifter
	local vType = (car:GetAttribute("VehicleType") :: string?) or "Rattler"
	local levels = ProgressionService.GetVehicleLevels(player, vType)

	local baseMaxHp = (car:GetAttribute("MaxHealth") :: number?) or Config.VEHICLE.MAX_HEALTH
	local armorMult = 1 + levels.Armor * 0.08
	local finalMaxHp = math.round(baseMaxHp * armorMult + cls.BonusHP)
	car:SetAttribute("MaxHealth", finalMaxHp)
	car:SetAttribute("Health", finalMaxHp)

	local speedMult = cls.SpeedMult * (1 + levels.Engine * 0.04)
	local baseMaxSpeed = (car:GetAttribute("MaxSpeed") :: number?) or Config.VEHICLE.MAX_SPEED
	car:SetAttribute("MaxSpeed", math.round(baseMaxSpeed * speedMult))
	car:SetAttribute("EngineSpeedMult", speedMult)

	local turboRegenMult = cls.TurboRegenMult * (1 + levels.Turbo * 0.14)
	car:SetAttribute("TurboRegenMult", turboRegenMult)

	local mgHeatMult = math.clamp(cls.MGHeatMult * (1 - levels.Cooling * 0.10), 0.30, 1.0)
	car:SetAttribute("MGHeatMult", mgHeatMult)
	car:SetAttribute("DamageMult", cls.DamageMult)
	car:SetAttribute("AutoRepairPerSec", cls.AutoRepairPerSec)
	car:SetAttribute("PilotClass", cls.Id)

	if cls.StartRandomWeapon then
		local wId = STARTER_WEAPONS[math.random(1, #STARTER_WEAPONS)]
		local wCfg = Config.WEAPONS.CATALOG[wId]
		if wCfg then
			car:SetAttribute("Slot1Weapon", wId)
			car:SetAttribute("Slot1Ammo", wCfg.Ammo)
			car:SetAttribute("ActiveSlot", 1)
		end
	end

	if cls.StartSpecialAmmo > 0 then
		local cur = (car:GetAttribute("ExclusiveSpecialAmmo") :: number?) or 0
		car:SetAttribute("ExclusiveSpecialAmmo", math.min(8, cur + cls.StartSpecialAmmo))
	end

	lastDamageClock[car] = os.clock()
	local prevHp = finalMaxHp
	car:GetAttributeChangedSignal("Health"):Connect(function()
		local nowHp = (car:GetAttribute("Health") :: number?) or 0
		if nowHp < prevHp then
			lastDamageClock[car] = os.clock()
		end
		prevHp = nowHp
	end)
end

-- =========================================================================
-- DESAFÍOS CRONOMETRADOS DE LA RULETA DEL LOBBY
-- =========================================================================
local function pushChallengeAttributes(player: Player, st: ActiveChallengeState?)
	if not player.Parent then
		return
	end
	if not st then
		player:SetAttribute("ActiveChallengeId", "")
		player:SetAttribute("ChallengeProgress", 0)
		player:SetAttribute("ChallengeGoal", 0)
		player:SetAttribute("ChallengeTimeLeft", 0)
		return
	end
	player:SetAttribute("ActiveChallengeId", st.ChallengeId)
	player:SetAttribute("ChallengeProgress", math.floor(st.Progress))
	player:SetAttribute("ChallengeGoal", st.Goal)
	player:SetAttribute("ChallengeTimeLeft", math.max(0, math.ceil(st.ExpiresAt - os.clock())))
end

function ProgressionService.StartMatchChallenge(player: Player)
	local prof = ProgressionService.GetProfile(player)
	local ch = ProgressionConfig.GetChallengeById(prof.PendingChallengeId)
	if not ch then
		activeChallenges[player] = nil
		pushChallengeAttributes(player, nil)
		return
	end
	-- Consumir el desafío pendiente al arrancar la partida
	prof.PendingChallengeId = nil
	dirtyPlayers[player] = true
	syncProfileToClient(player)

	local st: ActiveChallengeState = {
		ChallengeId = ch.Id,
		Progress = 0,
		Goal = ch.Goal,
		ExpiresAt = os.clock() + ch.TimeLimit,
		Completed = false,
		Failed = false,
		LastSpecialUsedAt = -99,
	}
	activeChallenges[player] = st
	pushChallengeAttributes(player, st)
end

function ProgressionService.ClearMatchChallenge(player: Player)
	activeChallenges[player] = nil
	pushChallengeAttributes(player, nil)
end

function ProgressionService.MarkSpecialUsed(player: Player)
	local st = activeChallenges[player]
	if st and not st.Completed and not st.Failed then
		st.LastSpecialUsedAt = os.clock()
	end
end

function ProgressionService.OnPlayerDied(player: Player)
	local st = activeChallenges[player]
	if not st or st.Completed or st.Failed then
		return
	end
	local ch = ProgressionConfig.GetChallengeById(st.ChallengeId)
	if ch and ch.Metric == "FlawlessKill" then
		st.Failed = true
		notifyPlayer(player, "Desafío fallido: tu vehículo fue destruido.")
		activeChallenges[player] = nil
		pushChallengeAttributes(player, nil)
	end
end

function ProgressionService.RecordEvent(player: Player, eventType: "Kills" | "Pickups" | "Damage", amount: number)
	local st = activeChallenges[player]
	if not st or st.Completed or st.Failed then
		return
	end
	if os.clock() > st.ExpiresAt then
		st.Failed = true
		activeChallenges[player] = nil
		pushChallengeAttributes(player, nil)
		return
	end

	local ch = ProgressionConfig.GetChallengeById(st.ChallengeId)
	if not ch then
		return
	end

	local matched = false
	if ch.Metric == eventType then
		matched = true
	elseif ch.Metric == "FlawlessKill" and eventType == "Kills" then
		matched = true
	elseif ch.Metric == "SpecialKills" and eventType == "Kills" and (os.clock() - st.LastSpecialUsedAt) <= 8.0 then
		matched = true
	end

	if not matched then
		return
	end

	st.Progress = math.min(st.Goal, st.Progress + amount)
	pushChallengeAttributes(player, st)

	if st.Progress >= st.Goal then
		st.Completed = true
		activeChallenges[player] = nil
		pushChallengeAttributes(player, nil)
		ProgressionService.AddCoins(player, ch.RewardCoins, "Desafío: " .. ch.Title)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			AudioBus.Emit("PickupSpecial", root.Position)
		end
	end
end

-- Bucle de 1s: actualizar cronómetros de desafíos y autorreparación de clase Mecánico
task.spawn(function()
	while true do
		task.wait(1)
		local now = os.clock()

		for player, st in pairs(activeChallenges) do
			if not player.Parent then
				activeChallenges[player] = nil
			elseif not st.Completed and not st.Failed then
				local rem = st.ExpiresAt - now
				if rem <= 0 then
					st.Failed = true
					activeChallenges[player] = nil
					pushChallengeAttributes(player, nil)
					notifyPlayer(player, "Tiempo agotado en el desafío de la Ruleta.")
				else
					player:SetAttribute("ChallengeTimeLeft", math.ceil(rem))
				end
			end
		end

		local activeVehicles = Workspace:FindFirstChild("ActiveVehicles")
		if activeVehicles then
			for _, car in ipairs(activeVehicles:GetChildren()) do
				if car:IsA("Model") and not car:GetAttribute("Destroyed") and not car:GetAttribute("IsDestroyed") then
					local regen = (car:GetAttribute("AutoRepairPerSec") :: number?) or 0
					if regen > 0 then
						local lastHit = lastDamageClock[car] or 0
						if (now - lastHit) >= 5.0 then
							local hp = (car:GetAttribute("Health") :: number?) or 0
							local maxHp = (car:GetAttribute("MaxHealth") :: number?) or 100
							if hp > 0 and hp < maxHp then
								car:SetAttribute("Health", math.min(maxHp, hp + regen))
							end
						end
					end
				end
			end
		end
	end
end)

-- =========================================================================
-- HANDLERS CLIENTE -> SERVIDOR (TIENDA DE CLASES, TALLER, RULETA Y ROBUX)
-- =========================================================================
local onRouletteSpunCallback: (() -> ())? = nil
function ProgressionService.SetRouletteSpinVisualHook(fn: () -> ())
	onRouletteSpunCallback = fn
end

if progressionRemote then
	progressionRemote.OnServerEvent:Connect(function(player: Player, action: any, payload: any)
		if typeof(action) ~= "string" then
			return
		end
		local data = if typeof(payload) == "table" then payload else {}
		local prof = ProgressionService.GetProfile(player)

		if action == "RequestProfile" then
			syncProfileToClient(player)
		elseif action == "BuyOrEquipClass" then
			local classId = data.ClassId
			if typeof(classId) ~= "string" then
				return
			end
			local cls = ProgressionConfig.PILOT_CLASSES[classId]
			if not cls then
				return
			end
			if prof.UnlockedClasses[classId] then
				prof.EquippedClass = classId
				dirtyPlayers[player] = true
				syncProfileToClient(player)
				notifyPlayer(player, "Clase equipada: " .. cls.Name)
			else
				if prof.RadCoins < cls.CoinCost then
					notifyPlayer(player, string.format("Necesitas %d Monedas Radiactivas para desbloquear %s.", cls.CoinCost, cls.Name))
					return
				end
				prof.RadCoins -= cls.CoinCost
				prof.UnlockedClasses[classId] = true
				prof.EquippedClass = classId
				dirtyPlayers[player] = true
				syncProfileToClient(player)
				notifyPlayer(player, "¡Desbloqueaste y equipaste: " .. cls.Name .. "!")
			end
		elseif action == "UpgradeVehicle" then
			local vehicleId = data.VehicleId
			local trackId = data.TrackId
			if typeof(vehicleId) ~= "string" or typeof(trackId) ~= "string" then
				return
			end
			if not Config.VEHICLE_TYPES[vehicleId] then
				return
			end
			local track = ProgressionConfig.VEHICLE_UPGRADES[trackId]
			if not track then
				return
			end
			local levels = ProgressionService.GetVehicleLevels(player, vehicleId)
			local curLevel = (levels :: any)[trackId] :: number
			if curLevel >= track.MaxLevel then
				notifyPlayer(player, track.Name .. " ya está al nivel máximo (Nv. 5).")
				return
			end
			local cost = track.Costs[curLevel + 1] or 999
			if prof.RadCoins < cost then
				notifyPlayer(player, string.format("Necesitas %d Monedas Radiactivas para esta mejora.", cost))
				return
			end
			prof.RadCoins -= cost
			;(levels :: any)[trackId] = curLevel + 1
			dirtyPlayers[player] = true
			syncProfileToClient(player)
			notifyPlayer(player, string.format("¡%s mejorado a Nivel %d!", track.Name, curLevel + 1))
		elseif action == "SpinRoulette" then
			local now = os.clock()
			if lastSpinClock[player] and (now - lastSpinClock[player]) < 2.5 then
				return
			end
			lastSpinClock[player] = now

			local chosenIdx = math.random(1, #ProgressionConfig.CHALLENGES)
			local chosen = ProgressionConfig.CHALLENGES[chosenIdx]
			prof.PendingChallengeId = chosen.Id
			dirtyPlayers[player] = true
			syncProfileToClient(player)
			if onRouletteSpunCallback then
				task.spawn(onRouletteSpunCallback)
			end
			if progressionRemote then
				progressionRemote:FireClient(player, "RouletteResult", {
					Index = chosenIdx,
					ChallengeId = chosen.Id,
				})
			end
		elseif action == "PromptRobuxPack" then
			local packId = data.PackId
			for _, pack in ipairs(ProgressionConfig.ROBUX_COIN_PACKS) do
				if pack.Id == packId then
					if pack.DevProductId > 0 then
						pcall(function()
							MarketplaceService:PromptProductPurchase(player, pack.DevProductId)
						end)
					else
						notifyPlayer(player, string.format("Configura DevProductId en ProgressionConfig.luau para '%s' (%d R$).", pack.Name, pack.RobuxPrice))
					end
					return
				end
			end
		elseif action == "PromptRobuxClass" then
			local classId = data.ClassId
			if typeof(classId) == "string" then
				local cls = ProgressionConfig.PILOT_CLASSES[classId]
				if cls and not prof.UnlockedClasses[classId] then
					if cls.DevProductId > 0 then
						pcall(function()
							MarketplaceService:PromptProductPurchase(player, cls.DevProductId)
						end)
					else
						notifyPlayer(player, string.format("Configura DevProductId en ProgressionConfig.luau para '%s' (%d R$).", cls.Name, cls.RobuxPrice))
					end
				end
			end
		end
	end)
end

-- Procesamiento oficial de recibos de Robux (Developer Products)
MarketplaceService.ProcessReceipt = function(receiptInfo: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local productId = receiptInfo.ProductId
	if typeof(productId) ~= "number" or productId <= 0 then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	for _, pack in ipairs(ProgressionConfig.ROBUX_COIN_PACKS) do
		if pack.DevProductId == productId then
			ProgressionService.AddCoins(player, pack.Coins, pack.Name)
			saveProfile(player)
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
	end

	for classId, cls in pairs(ProgressionConfig.PILOT_CLASSES) do
		if cls.DevProductId == productId then
			local prof = ProgressionService.GetProfile(player)
			prof.UnlockedClasses[classId] = true
			prof.EquippedClass = classId
			saveProfile(player)
			syncProfileToClient(player)
			notifyPlayer(player, "¡Clase desbloqueada con Robux: " .. cls.Name .. "!")
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
	end

	return Enum.ProductPurchaseDecision.NotProcessedYet
end

for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(loadProfile, p)
end
Players.PlayerAdded:Connect(loadProfile)
Players.PlayerRemoving:Connect(function(player: Player)
	saveProfile(player)
	profiles[player] = nil
	activeChallenges[player] = nil
	lastSpinClock[player] = nil
end)

game:BindToClose(function()
	if RunService:IsStudio() then
		return
	end
	for p in pairs(profiles) do
		saveProfile(p)
	end
end)

-- Autoguardado periódico de perfiles modificados cada 60s
task.spawn(function()
	while true do
		task.wait(60)
		for p in pairs(dirtyPlayers) do
			if p.Parent then
				saveProfile(p)
			else
				dirtyPlayers[p] = nil
			end
		end
	end
end)

return ProgressionService
