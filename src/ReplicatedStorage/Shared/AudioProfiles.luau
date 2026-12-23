--!strict
-- ReplicatedStorage/Shared/AudioProfiles.luau
-- Perfiles acústicos 100% compatibles (PC, Consola y Mobile) basados en assets locales rbxasset://sounds/
-- combinados con síntesis DSP nativa de Roblox (Equalizer, Distortion, Tremolo, PitchShift, Chorus, Flange).

local AudioProfiles = {}

-- Archivos de audio garantizados en el cliente local de Roblox (cero errores de permisos o carga)
AudioProfiles.ASSETS = {
	AIRFLOW_LOOP = "rbxasset://sounds/action_falling.ogg",
	CHURN_LOOP = "rbxasset://sounds/action_swim.mp3",
	EXPLOSION = "rbxasset://sounds/impact_explosion_03.mp3",
	THUD = "rbxasset://sounds/action_jump_land.mp3",
	LAUNCH = "rbxasset://sounds/action_jump.mp3",
	SWEEP = "rbxasset://sounds/action_get_up.mp3",
	HISS = "rbxasset://sounds/impact_water.mp3",
	CLANK = "rbxasset://sounds/action_footsteps_plastic.mp3",
	PING = "rbxasset://sounds/volume_slider.ogg",
}

export type EngineArchetype = {
	Id: string,
	HasGears: boolean,
	BaseVolume: number,
	ChugVolume: number,
	IdlePitch: number,
	MaxPitch: number,
	ChugIdlePitch: number,
	ChugMaxPitch: number,
	PitchOctave: number,
	DistortionIdle: number,
	DistortionLoad: number,
	LowGain: number,
	MidGain: number,
	HighGain: number,
	TremoloIdleHz: number,
	TremoloMaxHz: number,
	TremoloDepth: number,
	TremoloDuty: number,
	RevUpRate: number,
	RevDownRate: number,
	UseSciFiModulation: boolean,
	AirBrakeHiss: boolean,
	MGFirePitch: number,
}

AudioProfiles.ENGINE_ARCHETYPES = {
	-- 1. Muscle Car Clásico Años 70 (Rattler, Jefferson, Palomino, Manta): V8 ronco y agresivo
	MuscleV8 = {
		Id = "MuscleV8",
		HasGears = true,
		BaseVolume = 0.56,
		ChugVolume = 0.44,
		IdlePitch = 0.54,
		MaxPitch = 1.62,
		ChugIdlePitch = 0.58,
		ChugMaxPitch = 1.48,
		PitchOctave = 0.72,
		DistortionIdle = 0.64,
		DistortionLoad = 0.86,
		LowGain = 9,
		MidGain = 3,
		HighGain = -12,
		TremoloIdleHz = 11.5,
		TremoloMaxHz = 20.0,
		TremoloDepth = 0.52,
		TremoloDuty = 0.56,
		RevUpRate = 7.8,
		RevDownRate = 5.6,
		UseSciFiModulation = false,
		AirBrakeHiss = false,
		MGFirePitch = 1.0,
	},

	-- 2. Buggy / Compacto Ligero de Altas RPM (Strider, Leprechaun): revolucionado y ágil
	BuggyHighRev = {
		Id = "BuggyHighRev",
		HasGears = true,
		BaseVolume = 0.50,
		ChugVolume = 0.36,
		IdlePitch = 0.86,
		MaxPitch = 2.28,
		ChugIdlePitch = 0.92,
		ChugMaxPitch = 2.05,
		PitchOctave = 1.16,
		DistortionIdle = 0.50,
		DistortionLoad = 0.76,
		LowGain = -1,
		MidGain = 8,
		HighGain = 1,
		TremoloIdleHz = 14.5,
		TremoloMaxHz = 20.0,
		TremoloDepth = 0.42,
		TremoloDuty = 0.52,
		RevUpRate = 10.2,
		RevDownRate = 7.5,
		UseSciFiModulation = false,
		AirBrakeHiss = false,
		MGFirePitch = 1.18,
	},

	-- 3. Camioneta 4x4 / Todoterreno (Clydesdale, Glenn4x4, StagPickup): torque robusto medio-grave
	Pickup4x4 = {
		Id = "Pickup4x4",
		HasGears = true,
		BaseVolume = 0.54,
		ChugVolume = 0.42,
		IdlePitch = 0.50,
		MaxPitch = 1.44,
		ChugIdlePitch = 0.52,
		ChugMaxPitch = 1.34,
		PitchOctave = 0.68,
		DistortionIdle = 0.56,
		DistortionLoad = 0.80,
		LowGain = 8,
		MidGain = 4,
		HighGain = -11,
		TremoloIdleHz = 10.0,
		TremoloMaxHz = 19.0,
		TremoloDepth = 0.48,
		TremoloDuty = 0.54,
		RevUpRate = 6.5,
		RevDownRate = 5.0,
		UseSciFiModulation = false,
		AirBrakeHiss = false,
		MGFirePitch = 0.94,
	},

	-- 4. Furgoneta / Utilitario Clásico (Van): motor 6 cilindros suave y cálido
	VanTouring = {
		Id = "VanTouring",
		HasGears = true,
		BaseVolume = 0.48,
		ChugVolume = 0.34,
		IdlePitch = 0.58,
		MaxPitch = 1.42,
		ChugIdlePitch = 0.60,
		ChugMaxPitch = 1.30,
		PitchOctave = 0.78,
		DistortionIdle = 0.38,
		DistortionLoad = 0.64,
		LowGain = 6,
		MidGain = 4,
		HighGain = -10,
		TremoloIdleHz = 11.0,
		TremoloMaxHz = 18.5,
		TremoloDepth = 0.32,
		TremoloDuty = 0.62,
		RevUpRate = 5.8,
		RevDownRate = 4.6,
		UseSciFiModulation = false,
		AirBrakeHiss = false,
		MGFirePitch = 0.98,
	},

	-- 5. Camión Pesado / Autobús Diésel (MothTruck, SchoolBus): retumbo grave diésel + freno de aire
	HeavyDiesel = {
		Id = "HeavyDiesel",
		HasGears = true,
		BaseVolume = 0.64,
		ChugVolume = 0.54,
		IdlePitch = 0.38,
		MaxPitch = 1.04,
		ChugIdlePitch = 0.40,
		ChugMaxPitch = 0.98,
		PitchOctave = 0.54,
		DistortionIdle = 0.70,
		DistortionLoad = 0.90,
		LowGain = 10,
		MidGain = 2,
		HighGain = -16,
		TremoloIdleHz = 7.8,
		TremoloMaxHz = 16.5,
		TremoloDepth = 0.65,
		TremoloDuty = 0.45,
		RevUpRate = 4.2,
		RevDownRate = 3.5,
		UseSciFiModulation = false,
		AirBrakeHiss = true,
		MGFirePitch = 0.84,
	},

	-- 6. Platillo Volador Alienígena (LuxoSaucer): turbina electromagnética continua con Chorus/Flange
	AlienSaucer = {
		Id = "AlienSaucer",
		HasGears = false,
		BaseVolume = 0.48,
		ChugVolume = 0.24,
		IdlePitch = 1.05,
		MaxPitch = 2.25,
		ChugIdlePitch = 1.25,
		ChugMaxPitch = 2.40,
		PitchOctave = 1.55,
		DistortionIdle = 0.12,
		DistortionLoad = 0.28,
		LowGain = 2,
		MidGain = 7,
		HighGain = 6,
		TremoloIdleHz = 6.5,
		TremoloMaxHz = 15.0,
		TremoloDepth = 0.25,
		TremoloDuty = 0.70,
		RevUpRate = 8.5,
		RevDownRate = 6.5,
		UseSciFiModulation = true,
		AirBrakeHiss = false,
		MGFirePitch = 1.32,
	},
}

-- Mapeo exacto de los 13 vehículos del catálogo a su estilo de motor
AudioProfiles.VEHICLE_TO_ENGINE = {
	Rattler = "MuscleV8",
	Clydesdale = "Pickup4x4",
	Strider = "BuggyHighRev",
	Jefferson = "MuscleV8",
	Van = "VanTouring",
	MothTruck = "HeavyDiesel",
	Glenn4x4 = "Pickup4x4",
	Palomino = "MuscleV8",
	Leprechaun = "BuggyHighRev",
	StagPickup = "Pickup4x4",
	SchoolBus = "HeavyDiesel",
	Manta = "MuscleV8",
	LuxoSaucer = "AlienSaucer",
}

function AudioProfiles.GetEngineForVehicle(vehicleType: string?, bodyStyle: string?): EngineArchetype
	local key = if vehicleType then AudioProfiles.VEHICLE_TO_ENGINE[vehicleType] else nil
	if not key and bodyStyle then
		if bodyStyle == "Buggy" then
			key = "BuggyHighRev"
		elseif bodyStyle == "Pickup" then
			key = "Pickup4x4"
		elseif bodyStyle == "Van" then
			key = "VanTouring"
		elseif bodyStyle == "Truck" or bodyStyle == "Bus" then
			key = "HeavyDiesel"
		elseif bodyStyle == "Saucer" then
			key = "AlienSaucer"
		else
			key = "MuscleV8"
		end
	end
	return AudioProfiles.ENGINE_ARCHETYPES[key or "MuscleV8"] or AudioProfiles.ENGINE_ARCHETYPES.MuscleV8
end

export type SoundLayer = {
	Asset: string,
	Volume: number,
	Pitch: number,
	PitchJitter: number?,
	Delay: number?,
	Duration: number?,
	TimeOffset: number?,
	Distortion: number?,
	Octave: number?,
	LowGain: number?,
	MidGain: number?,
	HighGain: number?,
	FlangeMix: number?,
	FlangeRate: number?,
	ChorusMix: number?,
	TremoloHz: number?,
	RollOffMax: number?,
}

local A = AudioProfiles.ASSETS

-- Recetas multicapa para todas las armas estándar, las 13 armas especiales, impactos, explosiones y pickups
AudioProfiles.WEAPON_RECIPES = {
	-- Ametralladora base y recalentamiento
	MG_Default = {
		{ Asset = A.THUD, Volume = 0.44, Pitch = 1.62, PitchJitter = 0.09, Distortion = 0.68, LowGain = 5, MidGain = 6, HighGain = -2, RollOffMax = 240 },
		{ Asset = A.CLANK, Volume = 0.20, Pitch = 2.15, PitchJitter = 0.08, HighGain = 4, Duration = 0.09, RollOffMax = 160 },
	},
	MG_Overheat = {
		{ Asset = A.HISS, Volume = 0.58, Pitch = 1.45, HighGain = 8, LowGain = -10, Duration = 0.85, RollOffMax = 160 },
		{ Asset = A.PING, Volume = 0.45, Pitch = 0.68, Distortion = 0.55, RollOffMax = 140 },
	},
	MG_OverheatClick = {
		{ Asset = A.CLANK, Volume = 0.36, Pitch = 1.90, PitchJitter = 0.05, Duration = 0.08, RollOffMax = 90 },
	},
	BulletHit = {
		{ Asset = A.CLANK, Volume = 0.36, Pitch = 1.80, PitchJitter = 0.14, HighGain = 6, Duration = 0.11, RollOffMax = 150 },
		{ Asset = A.PING, Volume = 0.16, Pitch = 2.35, PitchJitter = 0.20, Duration = 0.08, RollOffMax = 130 },
	},

	-- 5 Armas Estándar Recolectables
	Weapon_Interceptor = {
		{ Asset = A.PING, Volume = 0.42, Pitch = 1.92, FlangeMix = 0.5, FlangeRate = 6, RollOffMax = 220 },
		{ Asset = A.LAUNCH, Volume = 0.62, Pitch = 0.92, PitchJitter = 0.05, Distortion = 0.42, RollOffMax = 280 },
		{ Asset = A.EXPLOSION, Volume = 0.36, Pitch = 1.88, HighGain = 4, LowGain = -4, Duration = 0.38, RollOffMax = 280 },
	},
	Weapon_Rockets = {
		{ Asset = A.EXPLOSION, Volume = 0.52, Pitch = 1.68, PitchJitter = 0.07, Distortion = 0.58, MidGain = 6, Duration = 0.42, RollOffMax = 300 },
		{ Asset = A.SWEEP, Volume = 0.46, Pitch = 1.55, PitchJitter = 0.06, HighGain = 5, RollOffMax = 260 },
	},
	Weapon_Mortar = {
		{ Asset = A.THUD, Volume = 0.85, Pitch = 0.58, PitchJitter = 0.04, Distortion = 0.62, LowGain = 10, MidGain = 2, HighGain = -12, RollOffMax = 320 },
		{ Asset = A.EXPLOSION, Volume = 0.44, Pitch = 1.05, LowGain = 8, HighGain = -10, Duration = 0.45, RollOffMax = 320 },
		{ Asset = A.SWEEP, Volume = 0.30, Pitch = 0.82, Delay = 0.06, RollOffMax = 240 },
	},
	Weapon_Cannon = {
		{ Asset = A.EXPLOSION, Volume = 0.88, Pitch = 0.76, PitchJitter = 0.04, Distortion = 0.78, LowGain = 10, MidGain = 4, RollOffMax = 380 },
		{ Asset = A.THUD, Volume = 0.90, Pitch = 0.48, Octave = 0.65, LowGain = 10, HighGain = -14, RollOffMax = 380 },
	},
	Weapon_MineDrop = {
		{ Asset = A.CLANK, Volume = 0.55, Pitch = 0.78, PitchJitter = 0.05, LowGain = 4, Duration = 0.18, RollOffMax = 180 },
		{ Asset = A.PING, Volume = 0.38, Pitch = 1.32, Delay = 0.05, RollOffMax = 160 },
	},
	Weapon_MineArm = {
		{ Asset = A.PING, Volume = 0.46, Pitch = 2.05, RollOffMax = 160 },
		{ Asset = A.PING, Volume = 0.42, Pitch = 2.35, Delay = 0.08, RollOffMax = 160 },
	},

	-- 13 Armas Especiales Exclusivas (Vigilante 8)
	-- 1. Rattler: Gridlock (Pulso eléctrico inmovilizador)
	Special_Rattler = {
		{ Asset = A.SWEEP, Volume = 0.68, Pitch = 1.85, Distortion = 0.55, FlangeMix = 0.85, FlangeRate = 10, RollOffMax = 300 },
		{ Asset = A.PING, Volume = 0.56, Pitch = 0.86, Octave = 1.5, ChorusMix = 0.75, RollOffMax = 280 },
	},
	-- 2. Clydesdale: Lightning Bolt (Trueno eléctrico de alto voltaje)
	Special_Clydesdale = {
		{ Asset = A.EXPLOSION, Volume = 0.82, Pitch = 1.48, Distortion = 0.85, HighGain = 8, MidGain = 6, FlangeMix = 0.65, FlangeRate = 14, RollOffMax = 380 },
		{ Asset = A.SWEEP, Volume = 0.58, Pitch = 2.25, HighGain = 8, RollOffMax = 320 },
	},
	-- 3. Strider: Tantrum Gun (Ráfaga rotativa pesada)
	Special_StriderShot = {
		{ Asset = A.THUD, Volume = 0.54, Pitch = 1.96, PitchJitter = 0.08, Distortion = 0.82, MidGain = 7, HighGain = 3, RollOffMax = 280 },
		{ Asset = A.EXPLOSION, Volume = 0.24, Pitch = 2.20, Duration = 0.14, RollOffMax = 240 },
	},
	-- 4. Jefferson: Bass Quake (Onda sísmica sub-grave años 70)
	Special_Jefferson = {
		{ Asset = A.EXPLOSION, Volume = 0.95, Pitch = 0.46, Octave = 0.62, Distortion = 0.72, LowGain = 10, MidGain = 2, HighGain = -16, ChorusMix = 0.65, RollOffMax = 420 },
		{ Asset = A.THUD, Volume = 0.95, Pitch = 0.42, LowGain = 10, HighGain = -18, Delay = 0.06, RollOffMax = 420 },
	},
	-- 5. Van: Invasion (Despliegue OVNI + disparos láser)
	Special_VanDeploy = {
		{ Asset = A.SWEEP, Volume = 0.62, Pitch = 1.35, ChorusMix = 0.85, FlangeMix = 0.75, FlangeRate = 7, RollOffMax = 280 },
		{ Asset = A.PING, Volume = 0.52, Pitch = 1.65, Delay = 0.10, ChorusMix = 0.8, RollOffMax = 260 },
	},
	Special_VanLaser = {
		{ Asset = A.PING, Volume = 0.46, Pitch = 2.15, PitchJitter = 0.10, FlangeMix = 0.75, FlangeRate = 12, RollOffMax = 250 },
		{ Asset = A.LAUNCH, Volume = 0.42, Pitch = 1.95, PitchJitter = 0.08, RollOffMax = 250 },
	},
	-- 6. MothTruck: Steel Belted (Lanzamiento y rebote de neumáticos gigantes)
	Special_SteelBelted = {
		{ Asset = A.LAUNCH, Volume = 0.74, Pitch = 0.68, LowGain = 7, RollOffMax = 280 },
		{ Asset = A.THUD, Volume = 0.72, Pitch = 0.76, Distortion = 0.45, LowGain = 8, RollOffMax = 280 },
	},
	TireBounce = {
		{ Asset = A.LAUNCH, Volume = 0.54, Pitch = 0.82, PitchJitter = 0.08, LowGain = 6, RollOffMax = 220 },
		{ Asset = A.THUD, Volume = 0.48, Pitch = 0.90, RollOffMax = 200 },
	},
	-- 7. Glenn4x4: Scatter Missiles (Salva triple de misiles de racimo)
	Special_Glenn4x4 = {
		{ Asset = A.LAUNCH, Volume = 0.66, Pitch = 0.98, Distortion = 0.50, RollOffMax = 300 },
		{ Asset = A.LAUNCH, Volume = 0.62, Pitch = 1.08, Delay = 0.08, Distortion = 0.50, RollOffMax = 300 },
		{ Asset = A.LAUNCH, Volume = 0.62, Pitch = 1.18, Delay = 0.16, Distortion = 0.50, RollOffMax = 300 },
		{ Asset = A.EXPLOSION, Volume = 0.45, Pitch = 1.62, Duration = 0.45, RollOffMax = 300 },
	},
	-- 8. Palomino: Super Death Ray (Cañón láser concentrado letal)
	Special_Palomino = {
		{ Asset = A.SWEEP, Volume = 0.80, Pitch = 1.72, Distortion = 0.68, FlangeMix = 0.85, FlangeRate = 8, HighGain = 7, RollOffMax = 380 },
		{ Asset = A.EXPLOSION, Volume = 0.66, Pitch = 1.28, Distortion = 0.60, MidGain = 7, Duration = 0.55, RollOffMax = 380 },
	},
	-- 9. Leprechaun: Disco Inferno (Bola disco + láseres funk)
	Special_LeprechaunDeploy = {
		{ Asset = A.PING, Volume = 0.55, Pitch = 1.25, ChorusMix = 0.75, RollOffMax = 260 },
		{ Asset = A.PING, Volume = 0.55, Pitch = 1.56, Delay = 0.09, ChorusMix = 0.75, RollOffMax = 260 },
		{ Asset = A.PING, Volume = 0.58, Pitch = 1.88, Delay = 0.18, ChorusMix = 0.75, RollOffMax = 260 },
	},
	Special_DiscoLaser = {
		{ Asset = A.PING, Volume = 0.46, Pitch = 2.30, PitchJitter = 0.16, FlangeMix = 0.8, FlangeRate = 14, RollOffMax = 240 },
		{ Asset = A.SWEEP, Volume = 0.34, Pitch = 2.10, Duration = 0.16, RollOffMax = 240 },
	},
	-- 10. StagPickup: Gamma Swarm (Enjambre zumbador de abejas radiactivas)
	Special_StagPickup = {
		{ Asset = A.AIRFLOW_LOOP, Volume = 0.72, Pitch = 1.75, Octave = 1.55, Distortion = 0.62, MidGain = 10, HighGain = 5, LowGain = -8, TremoloHz = 19.5, Duration = 0.95, RollOffMax = 300 },
		{ Asset = A.SWEEP, Volume = 0.50, Pitch = 1.48, ChorusMix = 0.8, RollOffMax = 260 },
	},
	-- 11. SchoolBus: Smog Check (Escape presurizado de nube tóxica)
	Special_SchoolBus = {
		{ Asset = A.HISS, Volume = 0.82, Pitch = 0.64, LowGain = 7, MidGain = 5, HighGain = -3, Duration = 1.15, RollOffMax = 280 },
		{ Asset = A.THUD, Volume = 0.68, Pitch = 0.52, Distortion = 0.55, LowGain = 9, RollOffMax = 260 },
	},
	-- 12. Manta: Scorcher (Chorro de lanzallamas)
	Special_MantaFlame = {
		{ Asset = A.HISS, Volume = 0.58, Pitch = 0.84, PitchJitter = 0.06, Distortion = 0.52, MidGain = 6, Duration = 0.28, RollOffMax = 240 },
		{ Asset = A.EXPLOSION, Volume = 0.34, Pitch = 1.18, PitchJitter = 0.06, LowGain = 5, Duration = 0.24, RollOffMax = 240 },
	},
	-- 13. LuxoSaucer: Cosmic Rays (Descarga alienígena de 5 rayos cósmicos)
	Special_LuxoSaucer = {
		{ Asset = A.SWEEP, Volume = 0.78, Pitch = 2.08, Octave = 1.35, ChorusMix = 0.85, FlangeMix = 0.85, FlangeRate = 11, HighGain = 7, RollOffMax = 360 },
		{ Asset = A.PING, Volume = 0.60, Pitch = 1.62, ChorusMix = 0.85, RollOffMax = 340 },
		{ Asset = A.EXPLOSION, Volume = 0.48, Pitch = 1.55, FlangeMix = 0.7, Duration = 0.45, RollOffMax = 340 },
	},

	-- Explosiones, colisiones y recolección de cajas
	ExplosionMedium = {
		{ Asset = A.EXPLOSION, Volume = 0.78, Pitch = 0.96, PitchJitter = 0.07, LowGain = 7, MidGain = 3, RollOffMax = 360 },
		{ Asset = A.THUD, Volume = 0.65, Pitch = 0.58, LowGain = 9, RollOffMax = 340 },
	},
	ExplosionLarge = {
		{ Asset = A.EXPLOSION, Volume = 0.96, Pitch = 0.74, PitchJitter = 0.05, Distortion = 0.45, LowGain = 10, MidGain = 4, RollOffMax = 460 },
		{ Asset = A.THUD, Volume = 0.88, Pitch = 0.45, Octave = 0.68, LowGain = 10, RollOffMax = 440 },
	},
	VehicleDestroyed = {
		{ Asset = A.EXPLOSION, Volume = 1.0, Pitch = 0.64, Distortion = 0.62, LowGain = 10, MidGain = 5, RollOffMax = 520 },
		{ Asset = A.EXPLOSION, Volume = 0.76, Pitch = 1.12, Delay = 0.12, RollOffMax = 480 },
		{ Asset = A.THUD, Volume = 0.95, Pitch = 0.42, LowGain = 10, RollOffMax = 500 },
	},
	PieceDetach = {
		{ Asset = A.CLANK, Volume = 0.62, Pitch = 0.85, PitchJitter = 0.10, Distortion = 0.4, Duration = 0.22, RollOffMax = 200 },
		{ Asset = A.THUD, Volume = 0.48, Pitch = 1.10, RollOffMax = 200 },
	},
	PickupWeapon = {
		{ Asset = A.CLANK, Volume = 0.46, Pitch = 1.25, Duration = 0.15, RollOffMax = 120 },
		{ Asset = A.PING, Volume = 0.48, Pitch = 1.50, Delay = 0.05, RollOffMax = 120 },
	},
	PickupSpecial = {
		{ Asset = A.PING, Volume = 0.54, Pitch = 1.35, ChorusMix = 0.6, RollOffMax = 140 },
		{ Asset = A.PING, Volume = 0.56, Pitch = 1.80, Delay = 0.08, ChorusMix = 0.6, RollOffMax = 140 },
	},
	PickupRepair = {
		{ Asset = A.PING, Volume = 0.50, Pitch = 1.15, RollOffMax = 130 },
		{ Asset = A.PING, Volume = 0.52, Pitch = 1.45, Delay = 0.07, RollOffMax = 130 },
		{ Asset = A.PING, Volume = 0.55, Pitch = 1.75, Delay = 0.14, RollOffMax = 130 },
	},
	PickupRadCoin = {
		{ Asset = A.PING, Volume = 0.58, Pitch = 1.55, ChorusMix = 0.75, RollOffMax = 160 },
		{ Asset = A.PING, Volume = 0.62, Pitch = 2.05, Delay = 0.07, ChorusMix = 0.75, RollOffMax = 160 },
		{ Asset = A.PING, Volume = 0.64, Pitch = 2.45, Delay = 0.14, ChorusMix = 0.85, RollOffMax = 160 },
	},
}

return AudioProfiles
