--!strict
-- ServerScriptService/BotAIService.luau
-- Controla la IA de conducción, evasión de obstáculos por raycast, recolección de cajas y disparo de bots enemigos.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local ProjectileService = require(ServerScriptService:WaitForChild("ProjectileService"))
local VehicleHealthService = require(ServerScriptService:WaitForChild("VehicleHealthService"))
local AudioBus = require(ServerScriptService:WaitForChild("AudioBus"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local BotAIService = {}

local AI_CONFIG = {
	MinCombatDistance = 35, -- Distancia mínima para no chocar de frente al disparar
	SensorLength = 28,      -- Longitud de rayos frontales para esquivar muros
}

local function isTeamMode(): boolean
	local matchState = ReplicatedStorage:FindFirstChild("MatchState")
	local modeVal = matchState and matchState:FindFirstChild("GameMode") :: StringValue?
	return modeVal ~= nil and modeVal.Value == "TeamDeathmatch"
end

local function isTeammate(carA: Model, carB: Model): boolean
	if not isTeamMode() then
		return false
	end
	local teamA = carA:GetAttribute("Team")
	local teamB = carB:GetAttribute("Team")
	return typeof(teamA) == "string" and teamA ~= "" and teamA == teamB
end

local function findVehicleFromInstance(inst: Instance?): Model?
	local cur = inst
	while cur and cur ~= workspace do
		if cur:IsA("Model") and (cur:GetAttribute("IsVehicle") or cur:HasTag("CombatVehicle")) then
			return cur
		end
		cur = cur.Parent
	end
	return nil
end

local function applyUnifiedDamage(botVehicle: Model, targetVehicle: Model, amount: number, hitPos: Vector3)
	if isTeammate(botVehicle, targetVehicle) then
		return
	end
	local botTeam = botVehicle:GetAttribute("Team")
	if typeof(botTeam) == "string" and botTeam ~= "" then
		targetVehicle:SetAttribute("LastAttackerTeam", botTeam)
	end
	local botOwner = (botVehicle:GetAttribute("OwnerName") :: string?) or botVehicle.Name
	targetVehicle:SetAttribute("LastAttacker", botOwner)

	local damageBindable = ServerScriptService:FindFirstChild("DamageVehicleEvent") :: BindableEvent?
	if damageBindable then
		damageBindable:Fire(targetVehicle, amount)
	else
		VehicleHealthService.ApplyDamage(targetVehicle, amount, hitPos)
	end
end

-- Verifica si el bot tiene arma en slots recolectables (1..3) o en EquippedWeapons
local function getBotSlotWeapon(botVehicle: Model): (number?, string?, number)
	for s = 1, Config.WEAPONS.MAX_SLOTS do
		local wId = botVehicle:GetAttribute("Slot" .. s .. "Weapon") :: string?
		local ammo = (botVehicle:GetAttribute("Slot" .. s .. "Ammo") :: number?) or 0
		if wId and wId ~= "" and ammo > 0 and wId ~= "Mines" then
			return s, wId, ammo
		end
	end
	return nil, nil, 0
end

-- Verifica si el bot tiene alguna arma con munición equipada (modelo modular)
local function getActiveWeapon(botVehicle: Model): Model?
	local equipped = botVehicle:FindFirstChild("EquippedWeapons")
	if not equipped then
		return nil
	end

	for _, weapon in ipairs(equipped:GetChildren()) do
		if weapon:IsA("Model") and ((weapon:GetAttribute("Ammo") :: number?) or 0) > 0 then
			return weapon
		end
	end
	return nil
end

-- Busca el pickup o caja de armas disponible más cercana en la arena
local function findNearestCrate(originPos: Vector3): BasePart?
	local nearest: BasePart? = nil
	local shortestDist = math.huge

	local pickupsFolder = workspace:FindFirstChild("Pickups")
	if pickupsFolder then
		for _, pad in ipairs(pickupsFolder:GetChildren()) do
			if pad:IsA("BasePart") and pad:GetAttribute("Available") == true then
				local pType = pad:GetAttribute("PickupType")
				if pType ~= "SpecialCrate" and pType ~= "Mines" then
					local dist = (pad.Position - originPos).Magnitude
					if dist < shortestDist then
						shortestDist = dist
						nearest = pad
					end
				end
			end
		end
	end

	for _, crate in ipairs(CollectionService:GetTagged("WeaponCrate")) do
		if crate:IsA("BasePart") and crate.CanTouch and crate.Transparency < 1 then
			local dist = (crate.Position - originPos).Magnitude
			if dist < shortestDist then
				shortestDist = dist
				nearest = crate
			end
		end
	end
	return nearest
end

-- Busca el vehículo enemigo vivo más cercano
local function findNearestEnemy(botVehicle: Model, detectionRange: number): Model?
	local myChassis = botVehicle.PrimaryPart
	if not myChassis then
		return nil
	end

	local nearest: Model? = nil
	local shortestDist = detectionRange

	for _, vehicle in ipairs(CollectionService:GetTagged("CombatVehicle")) do
		if vehicle:IsA("Model")
			and vehicle ~= botVehicle
			and vehicle.PrimaryPart
			and not vehicle:GetAttribute("IsDestroyed")
			and not vehicle:GetAttribute("Destroyed")
			and ((vehicle:GetAttribute("Health") :: number?) or 0) > 0
			and not isTeammate(botVehicle, vehicle)
		then
			local dist = (vehicle.PrimaryPart.Position - myChassis.Position).Magnitude
			if dist < shortestDist then
				shortestDist = dist
				nearest = vehicle
			end
		end
	end
	return nearest
end

-- Ráfaga realista de 3 balas de ametralladora (trazadores amarillos + raycast con dispersión, sin rayos azules)
local function botFireMG(botVehicle: Model, targetVehicle: Model, mgDamage: number)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local bulletEffect = if remotes then remotes:FindFirstChild("BulletEffect") :: RemoteEvent? else nil
	local perBulletDmg = math.max(1, math.round(mgDamage / 2))

	task.spawn(function()
		for shot = 1, 3 do
			if not botVehicle.Parent or botVehicle:GetAttribute("Destroyed") or botVehicle:GetAttribute("IsDestroyed") then
				break
			end
			local myChassis = botVehicle.PrimaryPart
			local targetRoot = targetVehicle.PrimaryPart
			if not myChassis or not targetRoot then
				break
			end

			local scale = (botVehicle:GetAttribute("VehicleScale") :: number?) or Config.VEHICLE.SCALE or 1.35
			local barrelName = if shot % 2 == 1 then "GunBarrelL" else "GunBarrelR"
			local barrel = botVehicle:FindFirstChild(barrelName) :: BasePart?
			local startPos = if barrel
				then barrel.Position + barrel.CFrame.LookVector * (1.4 * scale)
				else myChassis.Position + myChassis.CFrame.LookVector * (6.8 * scale) + myChassis.CFrame.RightVector * (if shot % 2 == 1 then -1.4 else 1.4) + Vector3.new(0, 1.2 * scale, 0)

			local toTarget = (targetRoot.Position - startPos)
			if toTarget.Magnitude < 1 then
				break
			end
			local spread = Vector3.new(
				(math.random() - 0.5) * 0.06,
				(math.random() - 0.5) * 0.03,
				(math.random() - 0.5) * 0.06
			)
			local dir = (toTarget.Unit + spread).Unit

			local rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
			rayParams.FilterDescendantsInstances = { botVehicle }

			local res = workspace:Raycast(startPos, dir * Config.COMBAT.MG_RANGE, rayParams)
			local endPos = if res then res.Position else startPos + dir * Config.COMBAT.MG_RANGE
			local hitCar: Model? = if res and res.Instance then findVehicleFromInstance(res.Instance) else nil
			local hitVehicle = false

			if hitCar and hitCar ~= botVehicle and not hitCar:GetAttribute("Destroyed") then
				hitVehicle = true
				applyUnifiedDamage(botVehicle, hitCar, perBulletDmg, endPos)
			end

			if bulletEffect then
				bulletEffect:FireAllClients(startPos, endPos, hitVehicle)
			end

			if shot < 3 then
				task.wait(0.11)
			end
		end
	end)
end

-- Dispara un proyectil real cuando el bot recolectó un arma estándar de la arena
local function botFireSlotWeapon(botVehicle: Model, slotIdx: number, weaponId: string, ammo: number, targetVehicle: Model)
	local myChassis = botVehicle.PrimaryPart
	local targetRoot = targetVehicle.PrimaryPart
	if not myChassis or not targetRoot then
		return
	end

	local cfg = Config.WEAPONS.CATALOG[weaponId]
	if not cfg then
		botVehicle:SetAttribute("Slot" .. slotIdx .. "Weapon", nil)
		botVehicle:SetAttribute("Slot" .. slotIdx .. "Ammo", 0)
		return
	end

	local nextAmmo = ammo - 1
	botVehicle:SetAttribute("Slot" .. slotIdx .. "Ammo", nextAmmo)
	if nextAmmo <= 0 then
		botVehicle:SetAttribute("Slot" .. slotIdx .. "Weapon", nil)
	end

	local scale = (botVehicle:GetAttribute("VehicleScale") :: number?) or Config.VEHICLE.SCALE or 1.35
	local startPos = myChassis.Position + myChassis.CFrame.LookVector * (7.2 * scale) + Vector3.new(0, 2.0 * scale, 0)
	local aimDir = (targetRoot.Position - startPos).Unit

	if weaponId == "Interceptor" then
		AudioBus.Emit("Weapon_Interceptor", startPos)
	elseif weaponId == "Rockets" then
		AudioBus.Emit("Weapon_Rockets", startPos)
	elseif weaponId == "Mortar" then
		AudioBus.Emit("Weapon_Mortar", startPos)
	elseif weaponId == "Cannon" then
		AudioBus.Emit("Weapon_Cannon", startPos)
	end

	local proj = Instance.new("Part")
	proj.Name = "BotProj_" .. weaponId
	proj.Size = if weaponId == "Cannon" or weaponId == "Mortar" then Vector3.new(1.4, 1.4, 1.4) else Vector3.new(0.9, 0.9, 3.0)
	proj.Color = cfg.Color
	proj.Material = Enum.Material.Neon
	proj.Anchored = true
	proj.CanCollide = false
	proj.CanQuery = false
	local vel = if weaponId == "Mortar"
		then (myChassis.CFrame.LookVector * cfg.Speed + Vector3.new(0, cfg.ArcUp, 0))
		else (aimDir * cfg.Speed)
	proj.CFrame = CFrame.lookAt(startPos, startPos + vel)
	proj.Parent = workspace

	local fire = Instance.new("Fire")
	fire.Size = 2.4
	fire.Heat = 6
	fire.Parent = proj

	local gravity = if weaponId == "Mortar" then cfg.Gravity else 0
	local turnRate = if weaponId == "Interceptor" then cfg.TurnRate else 0
	local blastRadius = if weaponId == "Mortar" then 18 elseif weaponId == "Interceptor" then 14 else 12
	local speed = vel.Magnitude
	local spawnedAt = os.clock()
	local conn: RBXScriptConnection

	local function detonateAt(pos: Vector3)
		local exp = Instance.new("Explosion")
		exp.Position = pos
		exp.BlastRadius = blastRadius
		exp.BlastPressure = 0
		exp.DestroyJointRadiusPercent = 0
		exp.Parent = workspace
		AudioBus.Emit(if blastRadius >= 18 then "ExplosionLarge" else "ExplosionMedium", pos)

		local vehiclesFolder = workspace:FindFirstChild("ActiveVehicles")
		if vehiclesFolder then
			for _, car in ipairs(vehiclesFolder:GetChildren()) do
				if car:IsA("Model") and car ~= botVehicle and car:GetAttribute("IsVehicle") and not car:GetAttribute("Destroyed") and car.PrimaryPart then
					if (car.PrimaryPart.Position - pos).Magnitude <= blastRadius + 3 then
						applyUnifiedDamage(botVehicle, car, math.round(cfg.Damage * 0.75), pos)
					end
				end
			end
		end
	end

	conn = RunService.Heartbeat:Connect(function(dt: number)
		if not proj.Parent or os.clock() - spawnedAt > cfg.Lifetime then
			conn:Disconnect()
			if proj.Parent then
				detonateAt(proj.Position)
				proj:Destroy()
			end
			return
		end

		if turnRate > 0 and targetVehicle.Parent and targetVehicle.PrimaryPart and not targetVehicle:GetAttribute("Destroyed") then
			local desired = (targetVehicle.PrimaryPart.Position + Vector3.new(0, 1, 0) - proj.Position).Unit
			vel = vel.Unit:Lerp(desired, math.clamp(dt * turnRate, 0, 1)).Unit * speed
		end
		if gravity > 0 then
			vel -= Vector3.new(0, gravity * dt, 0)
		end

		local step = vel * dt
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { botVehicle, proj }
		local hit = workspace:Raycast(proj.Position, step + vel.Unit * 1.4, rp)
		if hit then
			conn:Disconnect()
			detonateAt(hit.Position)
			proj:Destroy()
			return
		end
		local nextPos = proj.Position + step
		proj.CFrame = CFrame.lookAt(nextPos, nextPos + vel)
	end)
end

-- Ejecuta el disparo del bot usando ProjectileService (armas modulares)
local function botFireWeapon(botVehicle: Model, weaponModel: Model, targetVehicle: Model)
	local ammo = (weaponModel:GetAttribute("Ammo") :: number?) or 0
	if ammo <= 0 then
		weaponModel:Destroy()
		return
	end

	weaponModel:SetAttribute("Ammo", ammo - 1)
	local weaponId = (weaponModel:GetAttribute("WeaponId") :: string?) or "InterceptorMissiles"
	local muzzlePart = weaponModel.PrimaryPart or botVehicle.PrimaryPart
	if not muzzlePart then
		return
	end

	local spawnCFrame = muzzlePart.CFrame * CFrame.new(0, 0, -4)
	local botTeam = botVehicle:GetAttribute("Team")
	if typeof(botTeam) == "string" and botTeam ~= "" then
		targetVehicle:SetAttribute("LastAttackerTeam", botTeam)
	end
	local botOwner = (botVehicle:GetAttribute("OwnerName") :: string?) or botVehicle.Name
	targetVehicle:SetAttribute("LastAttacker", botOwner)

	if weaponId == "SteelBelted" then
		ProjectileService.SpawnBouncingTire(spawnCFrame, botVehicle, nil, 140, 40)
	else
		ProjectileService.SpawnHomingMissile(spawnCFrame, targetVehicle, botVehicle, nil, 120, 32)
	end

	if ((weaponModel:GetAttribute("Ammo") :: number?) or 0) <= 0 then
		task.delay(0.2, function()
			if weaponModel.Parent then
				weaponModel:Destroy()
			end
		end)
	end
end

-- Inicia el bucle de inteligencia artificial para un vehículo bot
function BotAIService.StartBotAI(botVehicle: Model, difficultyId: string?)
	if botVehicle:GetAttribute("BotAIActive") then
		return
	end

	local diffKey = difficultyId or (botVehicle:GetAttribute("BotDifficulty") :: string?) or "Medium"
	local diffCfg = Config.BOT_DIFFICULTIES[diffKey] or Config.BOT_DIFFICULTIES.Medium
	botVehicle:SetAttribute("BotDifficulty", diffCfg.Id)

	local chassisInst = botVehicle.PrimaryPart or botVehicle:FindFirstChild("Chassis")
	if not chassisInst or not chassisInst:IsA("BasePart") then
		return
	end
	local chassis = chassisInst :: BasePart

	local seatInst = chassis:FindFirstChildOfClass("VehicleSeat")
		or botVehicle:FindFirstChild("DriverSeat")
		or botVehicle:FindFirstChildWhichIsA("VehicleSeat", true)
	if not seatInst or not seatInst:IsA("VehicleSeat") then
		return
	end
	local seat = seatInst :: VehicleSeat

	botVehicle:SetAttribute("BotAIActive", true)

	-- Asegurar que el servidor controle la física del bot
	if chassis:CanSetNetworkOwnership() then
		chassis:SetNetworkOwner(nil)
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterDescendantsInstances = { botVehicle }
	rayParams.FilterType = Enum.RaycastFilterType.Exclude

	local lastFireTime = 0
	local stuckTimer = 0
	local isReversing = false

	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function(dt: number)
		-- Detener IA si el bot fue destruido
		if not botVehicle.Parent or botVehicle:GetAttribute("IsDestroyed") or botVehicle:GetAttribute("Destroyed") then
			connection:Disconnect()
			return
		end

		local myPos = chassis.Position
		local forward = chassis.CFrame.LookVector
		local right = chassis.CFrame.RightVector
		local speed = chassis.AssemblyLinearVelocity.Magnitude

		-- 1. Detección de atasco (si no se mueve durante 1.5s)
		if speed < 3 and not isReversing then
			stuckTimer += dt
			if stuckTimer > 1.5 then
				isReversing = true
				stuckTimer = 0
				task.delay(1.2, function()
					isReversing = false
				end)
			end
		else
			stuckTimer = 0
		end

		if isReversing then
			seat.ThrottleFloat = -0.8
			seat.SteerFloat = 1
			return
		end

		-- 2. Decidir objetivo (buscar caja si prefiere cajas y no tiene arma, o cazar enemigo)
		local activeWeapon = getActiveWeapon(botVehicle)
		local slotIdx, slotWeaponId, slotAmmo = getBotSlotWeapon(botVehicle)
		local hasAnySpecialWeapon = (activeWeapon ~= nil) or (slotWeaponId ~= nil)
		local enemy = findNearestEnemy(botVehicle, diffCfg.DetectionRange)
		local goalPosition: Vector3? = nil

		if not hasAnySpecialWeapon and diffCfg.PreferCrates then
			local crate = findNearestCrate(myPos)
			if crate then
				goalPosition = crate.Position
			elseif enemy and enemy.PrimaryPart then
				goalPosition = enemy.PrimaryPart.Position
			end
		elseif enemy and enemy.PrimaryPart then
			goalPosition = enemy.PrimaryPart.Position
		end

		-- 3. Navegación y evasión de obstáculos por raycast
		local throttle = diffCfg.Throttle
		local steer = 0

		local leftSensorDir = (forward - right * 0.45).Unit * AI_CONFIG.SensorLength
		local rightSensorDir = (forward + right * 0.45).Unit * AI_CONFIG.SensorLength

		local hitLeft = workspace:Raycast(myPos, leftSensorDir, rayParams)
		local hitRight = workspace:Raycast(myPos, rightSensorDir, rayParams)

		if hitLeft and not hitRight then
			steer = 1
		elseif hitRight and not hitLeft then
			steer = -1
		elseif hitLeft and hitRight then
			steer = 1
			throttle = -0.5
		elseif goalPosition then
			local toGoal = goalPosition - myPos
			local distToGoal = toGoal.Magnitude
			local flatGoal = Vector3.new(toGoal.X, 0, toGoal.Z)
			local flatRightVec = Vector3.new(right.X, 0, right.Z)

			if flatGoal.Magnitude > 0.001 and flatRightVec.Magnitude > 0.001 then
				local sideDot = flatRightVec.Unit:Dot(flatGoal.Unit)
				steer = math.clamp(sideDot * 2.5, -1, 1)
			end

			if hasAnySpecialWeapon and enemy and distToGoal < AI_CONFIG.MinCombatDistance then
				throttle = 0.2
			end
		end

		-- Activar derrape automático en curvas muy cerradas a alta velocidad
		seat:SetAttribute("IsDrifting", math.abs(steer) > 0.85 and speed > 55)

		seat.ThrottleFloat = throttle
		seat.SteerFloat = steer

		-- 4. Lógica de disparo (arma equipada o ametralladora base según dificultad)
		if enemy and enemy.PrimaryPart then
			local toEnemy = enemy.PrimaryPart.Position - myPos
			local dist = toEnemy.Magnitude
			if dist > 0.001 then
				local aimDot = forward:Dot(toEnemy.Unit)
				if dist <= diffCfg.AttackRange and aimDot >= 0.82 then
					if os.clock() - lastFireTime >= diffCfg.FireCooldown then
						lastFireTime = os.clock()
						if slotIdx and slotWeaponId then
							botFireSlotWeapon(botVehicle, slotIdx, slotWeaponId, slotAmmo, enemy)
						elseif activeWeapon then
							botFireWeapon(botVehicle, activeWeapon, enemy)
						elseif aimDot >= 0.84 then
							botFireMG(botVehicle, enemy, diffCfg.MGDamage)
						end
					end
				end
			end
		end
	end)
end

return BotAIService
