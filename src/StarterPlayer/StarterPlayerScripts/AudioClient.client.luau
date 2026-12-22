--!strict
-- StarterPlayer/StarterPlayerScripts/AudioClient.client.luau
-- Simulación acústica en tiempo real para los 13 vehículos (motores por arquetipo, marchas, turbo, derrape, impactos)
-- y reproducción espacial 3D para todas las armas (ametralladora, 5 armas estándar, 13 armas especiales y explosiones).

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local AudioProfiles = require(Shared:WaitForChild("AudioProfiles"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local bulletEffect = Remotes:WaitForChild("BulletEffect") :: RemoteEvent
local weaponVFX = Remotes:WaitForChild("WeaponVFX") :: RemoteEvent
local combatAudio = Remotes:WaitForChild("CombatAudio") :: RemoteEvent

local emitterContainer = Workspace:FindFirstChild("V8_AudioEmitters") :: Folder?
if not emitterContainer then
	local f = Instance.new("Folder")
	f.Name = "V8_AudioEmitters"
	f.Parent = Workspace
	emitterContainer = f
end

-- =========================================================================
-- 1. REPRODUCTOR 3D DE ARMAS, EXPLOSIONES Y PICKUPS
-- =========================================================================
local MAX_HEAR_DISTANCE = 540

local function playLayerAt(layer: AudioProfiles.SoundLayer, position: Vector3, pitchScale: number)
	local cam = Workspace.CurrentCamera
	if cam and (cam.CFrame.Position - position).Magnitude > (layer.RollOffMax or MAX_HEAR_DISTANCE) + 40 then
		return
	end

	local anchor = Instance.new("Part")
	anchor.Name = "SFXNode"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = position
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Parent = emitterContainer

	local snd = Instance.new("Sound")
	snd.SoundId = layer.Asset
	snd.Volume = layer.Volume
	local jitter = if layer.PitchJitter then (math.random() * 2 - 1) * layer.PitchJitter else 0
	snd.PlaybackSpeed = math.clamp((layer.Pitch + jitter) * pitchScale, 0.2, 4.0)
	snd.RollOffMode = Enum.RollOffMode.InverseTapered
	snd.RollOffMinDistance = 16
	snd.RollOffMaxDistance = layer.RollOffMax or 300
	if layer.TimeOffset then
		snd.TimePosition = layer.TimeOffset
	end

	if layer.LowGain or layer.MidGain or layer.HighGain then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain = math.clamp(layer.LowGain or 0, -80, 10)
		eq.MidGain = math.clamp(layer.MidGain or 0, -80, 10)
		eq.HighGain = math.clamp(layer.HighGain or 0, -80, 10)
		eq.Parent = snd
	end

	if layer.Distortion and layer.Distortion > 0 then
		local dist = Instance.new("DistortionSoundEffect")
		dist.Level = math.clamp(layer.Distortion, 0, 0.98)
		dist.Parent = snd
	end

	if layer.Octave and math.abs(layer.Octave - 1) > 0.02 then
		local ps = Instance.new("PitchShiftSoundEffect")
		ps.Octave = math.clamp(layer.Octave, 0.5, 2.0)
		ps.Parent = snd
	end

	if layer.FlangeMix and layer.FlangeMix > 0 then
		local fl = Instance.new("FlangeSoundEffect")
		fl.Mix = math.clamp(layer.FlangeMix, 0, 1)
		fl.Depth = 0.78
		fl.Rate = math.clamp(layer.FlangeRate or 8, 0.1, 20)
		fl.Parent = snd
	end

	if layer.ChorusMix and layer.ChorusMix > 0 then
		local ch = Instance.new("ChorusSoundEffect")
		ch.Mix = math.clamp(layer.ChorusMix, 0, 1)
		ch.Depth = 0.65
		ch.Rate = 4.5
		ch.Parent = snd
	end

	if layer.TremoloHz and layer.TremoloHz > 0 then
		local tr = Instance.new("TremoloSoundEffect")
		tr.Frequency = math.clamp(layer.TremoloHz, 0.5, 20)
		tr.Depth = 0.75
		tr.Duty = 0.5
		tr.Parent = snd
	end

	snd.Parent = anchor
	snd:Play()

	if layer.Duration and layer.Duration > 0 then
		task.delay(layer.Duration, function()
			if snd.Parent then
				snd:Stop()
			end
			if anchor.Parent then
				anchor:Destroy()
			end
		end)
	else
		Debris:AddItem(anchor, 2.8)
	end
end

local function playWeaponRecipe(recipeKey: string, position: Vector3, pitchScale: number?)
	local recipe = AudioProfiles.WEAPON_RECIPES[recipeKey]
	if not recipe then
		recipe = AudioProfiles.WEAPON_RECIPES.MG_Default
	end
	local scale = pitchScale or 1.0
	for _, layer in ipairs(recipe) do
		if layer.Delay and layer.Delay > 0 then
			task.delay(layer.Delay, function()
				playLayerAt(layer, position, scale)
			end)
		else
			playLayerAt(layer, position, scale)
		end
	end
end

-- Buscar tono de ametralladora según el vehículo más cercano al origen del disparo
local function getNearestVehicleMGPitch(originPos: Vector3): number
	local folder = Workspace:FindFirstChild("ActiveVehicles")
	if not folder then
		return 1.0
	end
	local bestCar: Model? = nil
	local bestDist = 26
	for _, car in ipairs(folder:GetChildren()) do
		if car:IsA("Model") and car.PrimaryPart then
			local d = (car.PrimaryPart.Position - originPos).Magnitude
			if d < bestDist then
				bestDist = d
				bestCar = car
			end
		end
	end
	if bestCar then
		local vType = bestCar:GetAttribute("VehicleType") :: string?
		local vCfg = if vType then Config.VEHICLE_TYPES[vType] else nil
		local eng = AudioProfiles.GetEngineForVehicle(vType, if vCfg then vCfg.BodyStyle else nil)
		return eng.MGFirePitch
	end
	return 1.0
end

-- Eventos de disparo existentes (ametralladora principal + armas modulares/bots)
bulletEffect.OnClientEvent:Connect(function(startPos: Vector3, endPos: Vector3, hitVehicle: boolean)
	if typeof(startPos) == "Vector3" then
		local pitch = getNearestVehicleMGPitch(startPos)
		playWeaponRecipe("MG_Default", startPos, pitch)
	end
	if hitVehicle and typeof(endPos) == "Vector3" then
		playWeaponRecipe("BulletHit", endPos, 1.0)
	end
end)

local VFX_WEAPON_MAP: { [string]: string } = {
	BotMG = "MG_Default",
	Gridlock = "Special_Rattler",
	Invasion = "Special_VanLaser",
	GammaSwarm = "Special_StagPickup",
	SkyHammerMortar = "Weapon_Mortar",
	InterceptorMissiles = "Weapon_Interceptor",
	ScatterMissiles = "Special_Glenn4x4",
	SteelBelted = "Special_SteelBelted",
}

weaponVFX.OnClientEvent:Connect(function(originPos: Vector3, hitPos: Vector3, weaponId: string?)
	if typeof(originPos) ~= "Vector3" then
		return
	end
	local mapped = if weaponId then VFX_WEAPON_MAP[weaponId] else nil
	if mapped == "MG_Default" then
		playWeaponRecipe("MG_Default", originPos, getNearestVehicleMGPitch(originPos))
	else
		playWeaponRecipe(mapped or "Special_Palomino", originPos, 1.0)
	end
	if typeof(hitPos) == "Vector3" and mapped ~= "MG_Default" then
		playWeaponRecipe("BulletHit", hitPos, 0.85)
	end
end)

combatAudio.OnClientEvent:Connect(function(recipeKey: string, position: Vector3, pitchScale: number?)
	if typeof(recipeKey) == "string" and typeof(position) == "Vector3" then
		playWeaponRecipe(recipeKey, position, if typeof(pitchScale) == "number" then pitchScale else 1.0)
	end
end)

-- =========================================================================
-- 2. SIMULADOR DINÁMICO DE MOTORES, MARCHAS, TURBO Y DERRAPE (13 AUTOS)
-- =========================================================================
type VehicleAudioRig = {
	Car: Model,
	Chassis: BasePart,
	Seat: VehicleSeat?,
	Profile: AudioProfiles.EngineArchetype,
	Folder: Folder,
	MainSound: Sound,
	MainDistortion: DistortionSoundEffect,
	MainTremolo: TremoloSoundEffect,
	ChugSound: Sound,
	TurboSound: Sound,
	SkidSound: Sound,
	Rpm: number,
	CurrentGear: number,
	ShiftDipTimer: number,
	PrevVelocity: Vector3,
	LastImpactClock: number,
	LastAirBrakeClock: number,
	Paused: boolean,
}

local activeRigs: { [Model]: VehicleAudioRig } = {}

local function findVehicleSeat(car: Model, chassis: BasePart): VehicleSeat?
	local direct = car:FindFirstChild("DriverSeat")
	if direct and direct:IsA("VehicleSeat") then
		return direct
	end
	local onChassis = chassis:FindFirstChildOfClass("VehicleSeat")
	if onChassis then
		return onChassis
	end
	return car:FindFirstChildWhichIsA("VehicleSeat", true)
end

local function createVehicleAudioRig(car: Model): VehicleAudioRig?
	if activeRigs[car] then
		return activeRigs[car]
	end
	local chassis = car.PrimaryPart or (car:FindFirstChild("Chassis") :: BasePart?)
	if not chassis or not chassis:IsA("BasePart") then
		return nil
	end

	local vType = (car:GetAttribute("VehicleType") :: string?) or "Rattler"
	local vCfg = Config.VEHICLE_TYPES[vType]
	local profile = AudioProfiles.GetEngineForVehicle(vType, if vCfg then vCfg.BodyStyle else nil)

	local rigFolder = Instance.new("Folder")
	rigFolder.Name = "EngineAudioRig"
	rigFolder.Parent = chassis

	-- Capa 1: Rugido principal del motor (filtrado y modulado según cilindrada/estilo)
	local mainSnd = Instance.new("Sound")
	mainSnd.Name = "EngineRoar"
	mainSnd.SoundId = AudioProfiles.ASSETS.AIRFLOW_LOOP
	mainSnd.Looped = true
	mainSnd.Volume = profile.BaseVolume * 0.55
	mainSnd.PlaybackSpeed = profile.IdlePitch
	mainSnd.RollOffMode = Enum.RollOffMode.InverseTapered
	mainSnd.RollOffMinDistance = 16
	mainSnd.RollOffMaxDistance = 280

	local mainEq = Instance.new("EqualizerSoundEffect")
	mainEq.LowGain = math.clamp(profile.LowGain, -80, 10)
	mainEq.MidGain = math.clamp(profile.MidGain, -80, 10)
	mainEq.HighGain = math.clamp(profile.HighGain, -80, 10)
	mainEq.Parent = mainSnd

	local mainDist = Instance.new("DistortionSoundEffect")
	mainDist.Level = math.clamp(profile.DistortionIdle, 0, 0.96)
	mainDist.Parent = mainSnd

	local mainPitch = Instance.new("PitchShiftSoundEffect")
	mainPitch.Octave = math.clamp(profile.PitchOctave, 0.5, 2.0)
	mainPitch.Parent = mainSnd

	local mainTrem = Instance.new("TremoloSoundEffect")
	mainTrem.Frequency = math.clamp(profile.TremoloIdleHz, 0.5, 20)
	mainTrem.Depth = math.clamp(profile.TremoloDepth, 0, 1)
	mainTrem.Duty = math.clamp(profile.TremoloDuty, 0.1, 0.9)
	mainTrem.Parent = mainSnd

	if profile.UseSciFiModulation then
		local fl = Instance.new("FlangeSoundEffect")
		fl.Rate = 2.2
		fl.Depth = 0.85
		fl.Mix = 0.82
		fl.Parent = mainSnd

		local ch = Instance.new("ChorusSoundEffect")
		ch.Rate = 3.6
		ch.Depth = 0.65
		ch.Mix = 0.75
		ch.Parent = mainSnd
	end
	mainSnd.Parent = rigFolder

	-- Capa 2: Pulso mecánico de pistones / levas (o resonador alienígena)
	local chugSnd = Instance.new("Sound")
	chugSnd.Name = "EnginePulse"
	chugSnd.SoundId = AudioProfiles.ASSETS.CHURN_LOOP
	chugSnd.Looped = true
	chugSnd.Volume = profile.ChugVolume * 0.55
	chugSnd.PlaybackSpeed = profile.ChugIdlePitch
	chugSnd.RollOffMode = Enum.RollOffMode.InverseTapered
	chugSnd.RollOffMinDistance = 14
	chugSnd.RollOffMaxDistance = 210

	local chugEq = Instance.new("EqualizerSoundEffect")
	chugEq.LowGain = math.clamp(profile.LowGain, -80, 10)
	chugEq.MidGain = math.clamp(profile.MidGain - 2, -80, 10)
	chugEq.HighGain = if profile.UseSciFiModulation then 2 else -18
	chugEq.Parent = chugSnd

	if not profile.UseSciFiModulation then
		local chugDist = Instance.new("DistortionSoundEffect")
		chugDist.Level = math.clamp(profile.DistortionIdle * 0.85, 0, 0.92)
		chugDist.Parent = chugSnd
	end
	chugSnd.Parent = rigFolder

	-- Capa 3: Silbido de turbina / postquemador Turbo
	local turboSnd = Instance.new("Sound")
	turboSnd.Name = "TurboWhine"
	turboSnd.SoundId = AudioProfiles.ASSETS.AIRFLOW_LOOP
	turboSnd.Looped = true
	turboSnd.Volume = 0
	turboSnd.PlaybackSpeed = 1.85
	turboSnd.RollOffMode = Enum.RollOffMode.InverseTapered
	turboSnd.RollOffMinDistance = 14
	turboSnd.RollOffMaxDistance = 220

	local turboEq = Instance.new("EqualizerSoundEffect")
	turboEq.LowGain = -10
	turboEq.MidGain = 6
	turboEq.HighGain = 9
	turboEq.Parent = turboSnd

	local turboFl = Instance.new("FlangeSoundEffect")
	turboFl.Rate = 4.5
	turboFl.Depth = 0.55
	turboFl.Mix = 0.6
	turboFl.Parent = turboSnd
	turboSnd.Parent = rigFolder

	-- Capa 4: Chillido de neumáticos al derrapar (Drift / deslizamiento lateral)
	local skidSnd = Instance.new("Sound")
	skidSnd.Name = "TireSkid"
	skidSnd.SoundId = AudioProfiles.ASSETS.AIRFLOW_LOOP
	skidSnd.Looped = true
	skidSnd.Volume = 0
	skidSnd.PlaybackSpeed = 2.15
	skidSnd.RollOffMode = Enum.RollOffMode.InverseTapered
	skidSnd.RollOffMinDistance = 14
	skidSnd.RollOffMaxDistance = 200

	local skidEq = Instance.new("EqualizerSoundEffect")
	skidEq.LowGain = -24
	skidEq.MidGain = 9
	skidEq.HighGain = 8
	skidEq.Parent = skidSnd

	local skidPitch = Instance.new("PitchShiftSoundEffect")
	skidPitch.Octave = 1.75
	skidPitch.Parent = skidSnd

	local skidFl = Instance.new("FlangeSoundEffect")
	skidFl.Rate = 9.0
	skidFl.Depth = 0.72
	skidFl.Mix = 0.78
	skidFl.Parent = skidSnd
	skidSnd.Parent = rigFolder

	mainSnd:Play()
	chugSnd:Play()
	turboSnd:Play()
	skidSnd:Play()

	local rig: VehicleAudioRig = {
		Car = car,
		Chassis = chassis,
		Seat = findVehicleSeat(car, chassis),
		Profile = profile,
		Folder = rigFolder,
		MainSound = mainSnd,
		MainDistortion = mainDist,
		MainTremolo = mainTrem,
		ChugSound = chugSnd,
		TurboSound = turboSnd,
		SkidSound = skidSnd,
		Rpm = 0.08,
		CurrentGear = 1,
		ShiftDipTimer = 0,
		PrevVelocity = chassis.AssemblyLinearVelocity,
		LastImpactClock = 0,
		LastAirBrakeClock = 0,
		Paused = false,
	}

	activeRigs[car] = rig
	return rig
end

local function destroyRig(car: Model, rig: VehicleAudioRig)
	activeRigs[car] = nil
	if rig.Folder.Parent then
		rig.Folder:Destroy()
	end
end

-- Sonido 2D sutil en cabina para cambio de slot o advertencia local
function PlayLocalUIFeedback(pitch: number, vol: number)
	local s = Instance.new("Sound")
	s.SoundId = AudioProfiles.ASSETS.PING
	s.PlaybackSpeed = pitch
	s.Volume = vol
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 0.5)
end

local scanAccumulator = 0

local function scanVehicles()
	local activeFolder = Workspace:FindFirstChild("ActiveVehicles")
	if activeFolder then
		for _, child in ipairs(activeFolder:GetChildren()) do
			if child:IsA("Model") and not child:GetAttribute("Destroyed") and not child:GetAttribute("IsDestroyed") then
				createVehicleAudioRig(child)
			end
		end
	end
	for _, tagged in ipairs(CollectionService:GetTagged("CombatVehicle")) do
		if tagged:IsA("Model") and tagged:IsDescendantOf(Workspace) and not tagged:GetAttribute("Destroyed") and not tagged:GetAttribute("IsDestroyed") then
			createVehicleAudioRig(tagged)
		end
	end
end

RunService.Heartbeat:Connect(function(dt: number)
	scanAccumulator += dt
	if scanAccumulator >= 0.45 then
		scanAccumulator = 0
		scanVehicles()
	end

	local cam = Workspace.CurrentCamera
	local listenerPos = if cam then cam.CFrame.Position else Vector3.zero
	local now = os.clock()

	for car, rig in pairs(activeRigs) do
		if not car.Parent or not rig.Chassis.Parent or car:GetAttribute("Destroyed") or car:GetAttribute("IsDestroyed") then
			destroyRig(car, rig)
			continue
		end

		local dist = (rig.Chassis.Position - listenerPos).Magnitude
		if dist > 300 then
			if not rig.Paused then
				rig.Paused = true
				rig.MainSound:Pause()
				rig.ChugSound:Pause()
				rig.TurboSound:Pause()
				rig.SkidSound:Pause()
			end
			continue
		elseif rig.Paused then
			rig.Paused = false
			rig.MainSound:Resume()
			rig.ChugSound:Resume()
			rig.TurboSound:Resume()
			rig.SkidSound:Resume()
		end

		if not rig.Seat or not rig.Seat.Parent then
			rig.Seat = findVehicleSeat(car, rig.Chassis)
		end

		local profile = rig.Profile
		local vel = rig.Chassis.AssemblyLinearVelocity
		local speed = vel.Magnitude
		local throttle = if rig.Seat then math.abs(rig.Seat.ThrottleFloat) else 0
		local rawThrottle = if rig.Seat then rig.Seat.ThrottleFloat else 0
		local isTurbo = car:GetAttribute("ClientTurbo") == true
		local isLocalCar = rig.Seat ~= nil and player.Character ~= nil and rig.Seat.Occupant == player.Character:FindFirstChildOfClass("Humanoid")
		local listenerGain = if isLocalCar then 1.0 else 0.72

		local maxSpeedAttr = (car:GetAttribute("MaxSpeed") :: number?) or Config.VEHICLE.MAX_SPEED
		local refTopStuds = math.max(55, maxSpeedAttr * 1.35)
		local speedNorm = math.clamp(speed / refTopStuds, 0, 1.3)

		-- Simulación de caja de cambios arcade de 4 velocidades (o planeo continuo para OVNI)
		local targetRpm: number
		if profile.HasGears then
			local newGear = math.clamp(math.floor(speedNorm * 3.4) + 1, 1, 4)
			if newGear > rig.CurrentGear and throttle > 0.2 then
				rig.ShiftDipTimer = 0.14
			end
			rig.CurrentGear = newGear

			local gearFloor = (newGear - 1) / 3.4
			local gearSpan = 1 / 3.4
			local inGearProgress = math.clamp((speedNorm - gearFloor) / gearSpan, 0, 1.15)
			local baseGearRpm = 0.18 + inGearProgress * 0.72 + (newGear - 1) * 0.04
			targetRpm = math.clamp(math.max(throttle * 0.34, baseGearRpm * (0.65 + throttle * 0.42)), 0.06, 1.2)
		else
			targetRpm = math.clamp(0.12 + speedNorm * 0.75 + throttle * 0.22, 0.08, 1.25)
		end

		if isTurbo then
			targetRpm = math.min(1.32, targetRpm + 0.22)
		end

		if rig.ShiftDipTimer > 0 then
			rig.ShiftDipTimer = math.max(0, rig.ShiftDipTimer - dt)
			targetRpm *= 0.68
		end

		local rate = if targetRpm > rig.Rpm then profile.RevUpRate else profile.RevDownRate
		rig.Rpm += (targetRpm - rig.Rpm) * math.clamp(dt * rate, 0, 1)

		local rpmAlpha = math.clamp(rig.Rpm, 0, 1.25)
		local loadFactor = math.clamp(throttle * 0.75 + (if isTurbo then 0.35 else 0), 0, 1)

		-- Actualizar tono, volumen, distorsión y frecuencia de cilindros
		rig.MainSound.PlaybackSpeed = profile.IdlePitch + (profile.MaxPitch - profile.IdlePitch) * rpmAlpha
		rig.MainSound.Volume = profile.BaseVolume * (0.52 + 0.48 * math.max(rpmAlpha * 0.7, loadFactor)) * listenerGain
		rig.MainDistortion.Level = math.clamp(
			profile.DistortionIdle + (profile.DistortionLoad - profile.DistortionIdle) * loadFactor,
			0,
			0.96
		)
		rig.MainTremolo.Frequency = math.clamp(
			profile.TremoloIdleHz + (profile.TremoloMaxHz - profile.TremoloIdleHz) * math.clamp(rpmAlpha, 0, 1),
			0.5,
			20.0
		)

		rig.ChugSound.PlaybackSpeed = profile.ChugIdlePitch + (profile.ChugMaxPitch - profile.ChugIdlePitch) * rpmAlpha
		rig.ChugSound.Volume = profile.ChugVolume * (0.68 - 0.22 * math.clamp(rpmAlpha, 0, 1) + 0.28 * loadFactor) * listenerGain

		-- Silbido de Turbo
		local targetTurboVol = if isTurbo then (0.42 * listenerGain) else 0
		rig.TurboSound.Volume += (targetTurboVol - rig.TurboSound.Volume) * math.clamp(dt * 10, 0, 1)
		rig.TurboSound.PlaybackSpeed = 1.65 + rpmAlpha * 0.65

		-- Válvula neumática de freno de aire en camiones pesados / autobús
		if profile.AirBrakeHiss and speed > 28 and rawThrottle < -0.5 and (now - rig.LastAirBrakeClock) > 2.4 then
			rig.LastAirBrakeClock = now
			playLayerAt({
				Asset = AudioProfiles.ASSETS.HISS,
				Volume = 0.38 * listenerGain,
				Pitch = 1.55,
				HighGain = 7,
				LowGain = -12,
				Duration = 0.38,
				RollOffMax = 150,
			}, rig.Chassis.Position, 1.0)
		end

		-- Chillido de neumáticos en derrape (Drift o alto deslizamiento lateral en suelo)
		local lateralSpeed = math.abs(rig.Chassis.CFrame.RightVector:Dot(vel))
		local isDrifting = (rig.Seat ~= nil and rig.Seat:GetAttribute("IsDrifting") == true)
		local groundedApprox = math.abs(vel.Y) < 12
		local slipIntensity = 0
		if groundedApprox and speed > 22 then
			if isDrifting and lateralSpeed > 8 then
				slipIntensity = math.clamp(lateralSpeed / 36, 0.25, 1.0)
			elseif lateralSpeed > 18 then
				slipIntensity = math.clamp((lateralSpeed - 16) / 34, 0, 0.85)
			end
		end
		local targetSkidVol = slipIntensity * 0.36 * listenerGain
		rig.SkidSound.Volume += (targetSkidVol - rig.SkidSound.Volume) * math.clamp(dt * 12, 0, 1)
		rig.SkidSound.PlaybackSpeed = 1.95 + slipIntensity * 0.45

		-- Golpe seco de suspensión / choque fuerte
		local deltaV = (vel - rig.PrevVelocity).Magnitude
		rig.PrevVelocity = vel
		if deltaV > 36 and (now - rig.LastImpactClock) > 0.38 then
			rig.LastImpactClock = now
			local impactVol = math.clamp((deltaV - 30) / 75, 0.22, 0.72) * listenerGain
			playLayerAt({
				Asset = AudioProfiles.ASSETS.THUD,
				Volume = impactVol,
				Pitch = 0.82,
				PitchJitter = 0.08,
				LowGain = 7,
				RollOffMax = 180,
			}, rig.Chassis.Position, 1.0)
		end
	end
end)
