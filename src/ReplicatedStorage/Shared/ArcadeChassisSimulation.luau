--!strict
-- ReplicatedStorage/Shared/ArcadeChassisSimulation.luau
-- Simulación física compartida (Cliente para el conductor, Servidor para bots/vehículos vacíos).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local ArcadeChassisSimulation = {}

local function getWaterDepthAt(pos: Vector3): number
	for _, water in ipairs(CollectionService:GetTagged("ShallowWater")) do
		local cx = water:GetAttribute("WaterCenterX")
		local cz = water:GetAttribute("WaterCenterZ")
		local rx = water:GetAttribute("WaterRX")
		local rz = water:GetAttribute("WaterRZ")
		local topY = water:GetAttribute("WaterTopY")
		if typeof(cx) == "number" and typeof(cz) == "number" and typeof(rx) == "number" and typeof(rz) == "number" and typeof(topY) == "number" then
			local nx = (pos.X - cx) / math.max(1, rx)
			local nz = (pos.Z - cz) / math.max(1, rz)
			if (nx * nx + nz * nz) <= 1 and pos.Y <= topY + 2.8 then
				return math.max(0.2, topY - math.max(0, pos.Y - 2.0))
			end
		end
	end
	return 0
end

local function getOrCreateWaterSplash(chassis: BasePart): ParticleEmitter
	local existing = chassis:FindFirstChild("WaterSplashFX")
	if existing and existing:IsA("ParticleEmitter") then
		return existing
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "WaterSplashFX"
	emitter.Enabled = false
	emitter.Color = ColorSequence.new(Color3.fromRGB(220, 242, 255), Color3.fromRGB(165, 215, 245))
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2),
		NumberSequenceKeypoint.new(0.6, 2.8),
		NumberSequenceKeypoint.new(1, 0.5),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.45, 0.75)
	emitter.Rate = 45
	emitter.Speed = NumberRange.new(10, 20)
	emitter.SpreadAngle = Vector2.new(65, 65)
	emitter.Acceleration = Vector3.new(0, -35, 0)
	emitter.Parent = chassis
	return emitter
end

export type ChassisConfig = {
	SuspensionRestLength: number,
	SpringStiffness: number,
	SpringDamping: number,
	WheelRadius: number,
	MaxSpeed: number,
	Acceleration: number,
	TurnSpeed: number,
	LateralGrip: number,
	DriftGrip: number,
	Downforce: number,
}

local DEFAULT_CONFIG: ChassisConfig = {
	SuspensionRestLength = 2.8,
	SpringStiffness = 200,
	SpringDamping = 20,
	WheelRadius = 1.5,
	MaxSpeed = 95,
	Acceleration = 95,
	TurnSpeed = 2.5,
	LateralGrip = 0.88,
	DriftGrip = 0.22,
	Downforce = 25,
}

local VEHICLE_PRESETS: { [string]: ChassisConfig } = {
	Strider = {
		SuspensionRestLength = 2.6, SpringStiffness = 190, SpringDamping = 18, WheelRadius = 1.4,
		MaxSpeed = 105, Acceleration = 98, TurnSpeed = 2.8, LateralGrip = 0.85, DriftGrip = 0.18, Downforce = 25,
	},
	Leprechaun = {
		SuspensionRestLength = 2.6, SpringStiffness = 190, SpringDamping = 18, WheelRadius = 1.4,
		MaxSpeed = 105, Acceleration = 98, TurnSpeed = 2.8, LateralGrip = 0.85, DriftGrip = 0.18, Downforce = 25,
	},
	Rattler = {
		SuspensionRestLength = 2.7, SpringStiffness = 195, SpringDamping = 19, WheelRadius = 1.45,
		MaxSpeed = 105, Acceleration = 95, TurnSpeed = 2.8, LateralGrip = 0.86, DriftGrip = 0.18, Downforce = 25,
	},
	StagPickup = {
		SuspensionRestLength = 3.2, SpringStiffness = 225, SpringDamping = 22, WheelRadius = 1.65,
		MaxSpeed = 90, Acceleration = 90, TurnSpeed = 2.4, LateralGrip = 0.90, DriftGrip = 0.24, Downforce = 28,
	},
	Glenn4x4 = {
		SuspensionRestLength = 3.3, SpringStiffness = 225, SpringDamping = 22, WheelRadius = 1.75,
		MaxSpeed = 92, Acceleration = 95, TurnSpeed = 2.4, LateralGrip = 0.90, DriftGrip = 0.24, Downforce = 28,
	},
	Clydesdale = {
		SuspensionRestLength = 3.2, SpringStiffness = 225, SpringDamping = 22, WheelRadius = 1.65,
		MaxSpeed = 90, Acceleration = 88, TurnSpeed = 2.3, LateralGrip = 0.90, DriftGrip = 0.24, Downforce = 28,
	},
	SchoolBus = {
		SuspensionRestLength = 3.0, SpringStiffness = 235, SpringDamping = 24, WheelRadius = 1.7,
		MaxSpeed = 78, Acceleration = 75, TurnSpeed = 1.9, LateralGrip = 0.95, DriftGrip = 0.30, Downforce = 32,
	},
	MothTruck = {
		SuspensionRestLength = 3.0, SpringStiffness = 235, SpringDamping = 24, WheelRadius = 1.7,
		MaxSpeed = 78, Acceleration = 75, TurnSpeed = 1.9, LateralGrip = 0.95, DriftGrip = 0.30, Downforce = 32,
	},
}

type SimState = {
	WheelSpinAngle: number,
	CurrentSteer: number,
	PrevCompression: { [string]: number },
	RayParams: RaycastParams,
	BrakeLights: { BasePart },
	FlippedSince: number?,
}

local vehicleStates: { [Model]: SimState } = {}

function ArcadeChassisSimulation.GetConfig(vehicle: Model): ChassisConfig
	local vType = vehicle:GetAttribute("VehicleType")
	local base = if typeof(vType) == "string" and VEHICLE_PRESETS[vType] then VEHICLE_PRESETS[vType] else DEFAULT_CONFIG
	local cfg: ChassisConfig = table.clone(base)

	local meshWheelRadius = vehicle:GetAttribute("MeshWheelRadius")
	if typeof(meshWheelRadius) == "number" then
		cfg.WheelRadius = meshWheelRadius
	end
	local meshRestLength = vehicle:GetAttribute("MeshSuspensionRestLength")
	if typeof(meshRestLength) == "number" then
		cfg.SuspensionRestLength = meshRestLength
	end
	return cfg
end

local function getOrCreateState(vehicle: Model): SimState
	local state = vehicleStates[vehicle]
	if state then
		return state
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterDescendantsInstances = { vehicle }
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true

	local brakeLights: { BasePart } = {}
	for _, desc in ipairs(vehicle:GetDescendants()) do
		if desc:IsA("BasePart") and desc:GetAttribute("IsBrakeLight") then
			table.insert(brakeLights, desc)
		end
	end

	state = {
		WheelSpinAngle = 0,
		CurrentSteer = 0,
		PrevCompression = { FL = 0, FR = 0, RL = 0, RR = 0 },
		RayParams = rayParams,
		BrakeLights = brakeLights,
	}
	vehicleStates[vehicle] = state

	vehicle.AncestryChanged:Connect(function(_, parent)
		if not parent then
			vehicleStates[vehicle] = nil
		end
	end)

	return state
end

-- Calcula la orientación de reposo de una rueda relativa al Chassis, garantizando que su EJE (la dimensión
-- más delgada del MeshPart = ancho del neumático) quede SIEMPRE alineado con el eje X (derecha) del Chassis.
-- Así el giro se aplica sobre el eje real de la rueda, sin importar cómo Import 3D orientó el MeshPart.
function ArcadeChassisSimulation.ComputeWheelRest(chassisCF: CFrame, wheel: BasePart): CFrame
	local rest = chassisCF.Rotation:Inverse() * wheel.CFrame.Rotation
	local s = wheel.Size
	local localAxle = if s.X <= s.Y and s.X <= s.Z then Vector3.xAxis elseif s.Y <= s.Z then Vector3.yAxis else Vector3.zAxis
	local axleInChassis = rest:VectorToWorldSpace(localAxle)
	local target = if axleInChassis.X >= 0 then Vector3.xAxis else -Vector3.xAxis
	if axleInChassis:Dot(target) < 0.999 then
		rest = CFrame.fromRotationBetweenVectors(axleInChassis, target) * rest
	end
	return rest
end

local function getWheelRestRotation(chassis: BasePart, wheel: BasePart): CFrame
	local cached = wheel:GetAttribute("WheelRestCF")
	if typeof(cached) == "CFrame" then
		return cached
	end
	local rest = ArcadeChassisSimulation.ComputeWheelRest(chassis.CFrame, wheel)
	wheel:SetAttribute("WheelRestCF", rest)
	return rest
end

-- Excluir el vehículo y TODOS los personajes de los rayos (el avatar sentado no debe contar como "suelo")
local function refreshRayFilter(state: SimState, vehicle: Model)
	local list: { Instance } = { vehicle }
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character then
			table.insert(list, plr.Character)
		end
	end
	state.RayParams.FilterDescendantsInstances = list
end

local function getOrCreateWheelWeld(chassis: BasePart, wheel: BasePart): Weld
	local existing = wheel:FindFirstChild("WheelVisualWeld")
	if existing and existing:IsA("Weld") then
		return existing
	end
	local w = Instance.new("Weld")
	w.Name = "WheelVisualWeld"
	w.Part0 = chassis
	w.Part1 = wheel
	w.C0 = chassis.CFrame:ToObjectSpace(wheel.CFrame)
	w.C1 = CFrame.new()
	w.Parent = wheel
	return w
end

function ArcadeChassisSimulation.Step(vehicle: Model, dt: number)
	if dt <= 0 or dt > 0.1 then
		dt = math.min(dt, 0.05)
	end

	local chassisInst = vehicle:FindFirstChild("Chassis")
	if not chassisInst or not chassisInst:IsA("BasePart") then
		return
	end
	local chassis = chassisInst :: BasePart

	local seatInst = chassis:FindFirstChild("Seat") or vehicle:FindFirstChild("DriverSeat")
	if not seatInst or not seatInst:IsA("VehicleSeat") then
		return
	end
	local seat = seatInst :: VehicleSeat

	local wheelsFolder = vehicle:FindFirstChild("Wheels")
	if not wheelsFolder then
		return
	end

	local springFL = chassis:FindFirstChild("SpringFL") :: Attachment?
	local springFR = chassis:FindFirstChild("SpringFR") :: Attachment?
	local springRL = chassis:FindFirstChild("SpringRL") :: Attachment?
	local springRR = chassis:FindFirstChild("SpringRR") :: Attachment?
	local wheelFL = wheelsFolder:FindFirstChild("WheelFL") :: BasePart?
	local wheelFR = wheelsFolder:FindFirstChild("WheelFR") :: BasePart?
	local wheelRL = wheelsFolder:FindFirstChild("WheelRL") :: BasePart?
	local wheelRR = wheelsFolder:FindFirstChild("WheelRR") :: BasePart?
	local driveForce = chassis:FindFirstChild("ArcadeDriveForce") :: VectorForce?
	if not driveForce then
		local centerAtt = chassis:FindFirstChild("ArcadeCenterAttachment") :: Attachment?
		if not centerAtt then
			centerAtt = Instance.new("Attachment")
			centerAtt.Name = "ArcadeCenterAttachment"
			centerAtt.Parent = chassis
		end
		local newForce = Instance.new("VectorForce")
		newForce.Name = "ArcadeDriveForce"
		newForce.Attachment0 = centerAtt
		newForce.RelativeTo = Enum.ActuatorRelativeTo.World
		newForce.ApplyAtCenterOfMass = true
		newForce.Parent = chassis
		driveForce = newForce
	end

	if not (springFL and springFR and springRL and springRR and wheelFL and wheelFR and wheelRL and wheelRR and driveForce) then
		return
	end

	local state = getOrCreateState(vehicle)
	refreshRayFilter(state, vehicle)
	local CONFIG = ArcadeChassisSimulation.GetConfig(vehicle)

	local corners = {
		{ name = "FL", att = springFL, wheel = wheelFL, isFront = true },
		{ name = "FR", att = springFR, wheel = wheelFR, isFront = true },
		{ name = "RL", att = springRL, wheel = wheelRL, isFront = false },
		{ name = "RR", att = springRR, wheel = wheelRR, isFront = false },
	}

	local throttle = seat.ThrottleFloat
	local steer = -seat.SteerFloat
	local isDrifting = seat:GetAttribute("IsDrifting") == true

	state.CurrentSteer += (steer * math.rad(32) - state.CurrentSteer) * math.clamp(dt * 12, 0, 1)

	local steeringMotor = chassis:FindFirstChild("SteeringWheelMotor") :: Motor6D?
	if steeringMotor then
		steeringMotor.Transform = CFrame.Angles(0, 0, state.CurrentSteer * 2.2)
	end

	if #state.BrakeLights > 0 then
		local isBraking = throttle < -0.05 or isDrifting
		local lightColor = if isBraking then Color3.fromRGB(255, 35, 35) else Color3.fromRGB(140, 20, 20)
		for _, lightPart in ipairs(state.BrakeLights) do
			if lightPart.Color ~= lightColor then
				lightPart.Color = lightColor
			end
		end
	end

	local forwardDir = chassis.CFrame.LookVector
	local rightDir = chassis.CFrame.RightVector
	local upDir = chassis.CFrame.UpVector

	local velocity = chassis.AssemblyLinearVelocity
	local forwardSpeed = velocity:Dot(forwardDir)
	local lateralSpeed = velocity:Dot(rightDir)

	state.WheelSpinAngle = (state.WheelSpinAngle - (forwardSpeed * dt) / math.max(0.5, CONFIG.WheelRadius)) % (math.pi * 2)

	local totalForce = Vector3.zero
	local groundedWheels = 0

	for _, corner in ipairs(corners) do
		local origin = corner.att.WorldPosition
		-- Lanzar el rayo 2.5 studs más arriba para detectar el suelo incluso si el chasis roza o baja en baches/agua
		local rayHeadroom = 2.5
		local rayStart = origin + upDir * rayHeadroom
		local rayLength = CONFIG.SuspensionRestLength + CONFIG.WheelRadius + rayHeadroom
		local result = workspace:Raycast(rayStart, -upDir * rayLength, state.RayParams)

		local wheelTargetPos: Vector3
		if result then
			groundedWheels += 1
			local distance = (result.Distance - rayHeadroom) - CONFIG.WheelRadius
			local compression = math.clamp(CONFIG.SuspensionRestLength - distance, 0, CONFIG.SuspensionRestLength)

			local springVelocity = (compression - state.PrevCompression[corner.name]) / dt
			state.PrevCompression[corner.name] = compression

			local weightPerWheel = chassis.AssemblyMass * workspace.Gravity * 0.25
			local restCompression = math.max(0.4, CONFIG.SuspensionRestLength * 0.45)
			local stiffnessForce = (compression / restCompression) * weightPerWheel * (CONFIG.SpringStiffness / 180)
			local dampingForce = springVelocity * CONFIG.SpringDamping * chassis.AssemblyMass * 0.08
			local forceAtPoint = upDir * math.max(0, stiffnessForce + dampingForce)
			chassis:ApplyImpulseAtPosition(forceAtPoint * dt, origin)

			wheelTargetPos = result.Position + (upDir * CONFIG.WheelRadius)
		else
			state.PrevCompression[corner.name] = 0
			wheelTargetPos = origin - (upDir * CONFIG.SuspensionRestLength)
		end

		local steerAngle = if corner.isFront then state.CurrentSteer else 0
		local restRot = getWheelRestRotation(chassis, corner.wheel)
		local wheelWeld = getOrCreateWheelWeld(chassis, corner.wheel)
		local localWheelPos = chassis.CFrame:PointToObjectSpace(wheelTargetPos)
		wheelWeld.C0 = CFrame.new(localWheelPos)
			* CFrame.Angles(0, steerAngle, 0)
			* CFrame.Angles(state.WheelSpinAngle, 0, 0)
			* restRot
	end

	if groundedWheels >= 2 then
		if math.abs(throttle) > 0.05 then
			if (throttle > 0 and forwardSpeed < CONFIG.MaxSpeed) or (throttle < 0 and forwardSpeed > -CONFIG.MaxSpeed * 0.5) then
				totalForce += forwardDir * (throttle * CONFIG.Acceleration * chassis.AssemblyMass)
			end
		else
			totalForce -= forwardDir * (forwardSpeed * 1.5 * chassis.AssemblyMass)
		end

		local activeGrip = if isDrifting then CONFIG.DriftGrip else CONFIG.LateralGrip
		local lateralFriction = -rightDir * (lateralSpeed * activeGrip * 12 * chassis.AssemblyMass)
		totalForce += lateralFriction

		if math.abs(forwardSpeed) > 3 then
			local reverseFactor = if forwardSpeed >= 0 then 1 else -1
			local driftTurnBoost = if isDrifting then 1.35 else 1.0
			local targetYawRate = steer * CONFIG.TurnSpeed * driftTurnBoost * reverseFactor

			local currentAngVel = chassis.AssemblyAngularVelocity
			local newYaw = currentAngVel.Y + (targetYawRate - currentAngVel.Y) * math.clamp(dt * 10, 0, 1)
			chassis.AssemblyAngularVelocity = Vector3.new(
				currentAngVel.X * 0.9,
				newYaw,
				currentAngVel.Z * 0.9
			)
		end

		-- Resistencia realista y salpicaduras al cruzar zonas de agua poco profunda
		local waterDepth = getWaterDepthAt(chassis.Position)
		local splash = chassis:FindFirstChild("WaterSplashFX") :: ParticleEmitter?
		if waterDepth > 0 then
			totalForce -= forwardDir * (forwardSpeed * 1.15 * chassis.AssemblyMass)
			if not splash then
				splash = getOrCreateWaterSplash(chassis)
			end
			if splash then
				splash.Enabled = math.abs(forwardSpeed) > 8
			end
		elseif splash and splash.Enabled then
			splash.Enabled = false
		end

		totalForce -= upDir * (CONFIG.Downforce * chassis.AssemblyMass)

		-- Estabilizador anti-vuelco: amortigua balanceos laterales/frontales bruscos
		local ang = chassis.AssemblyAngularVelocity
		chassis.AssemblyAngularVelocity = Vector3.new(ang.X * 0.80, ang.Y, ang.Z * 0.80)
		state.FlippedSince = nil
	else
		chassis.AssemblyAngularVelocity *= 0.94
		if upDir.Y < 0.35 then
			local now = os.clock()
			if not state.FlippedSince then
				state.FlippedSince = now
			elseif now - state.FlippedSince > 1.5 then
				local look = chassis.CFrame.LookVector
				local yaw = math.atan2(-look.X, -look.Z)
				chassis.CFrame = CFrame.new(chassis.Position + Vector3.new(0, 3.5, 0)) * CFrame.Angles(0, yaw, 0)
				chassis.AssemblyLinearVelocity = Vector3.zero
				chassis.AssemblyAngularVelocity = Vector3.zero
				state.FlippedSince = nil
			end
		else
			state.FlippedSince = nil
		end
	end

	-- Rescate continuo si el chasis cae por debajo del terreno (aunque haya 1 rueda apoyada o choque inclinado)
	-- (Rayo corto desde el centro del chasis: nunca puede detectar el techo, armas ni al piloto como "suelo")
	local rescueRay = workspace:Raycast(chassis.Position + Vector3.new(0, chassis.Size.Y * 0.5, 0), Vector3.new(0, -(chassis.Size.Y + 2), 0), state.RayParams)
	if rescueRay and rescueRay.Normal.Y > 0.6 and chassis.Position.Y < rescueRay.Position.Y + (chassis.Size.Y * 0.42) then
		local look = chassis.CFrame.LookVector
		local yaw = math.atan2(-look.X, -look.Z)
		chassis.CFrame = CFrame.new(Vector3.new(chassis.Position.X, rescueRay.Position.Y + (chassis.Size.Y * 0.5) + CONFIG.WheelRadius * 0.5, chassis.Position.Z)) * CFrame.Angles(0, yaw, 0)
		chassis.AssemblyLinearVelocity = Vector3.new(chassis.AssemblyLinearVelocity.X, 0, chassis.AssemblyLinearVelocity.Z)
		chassis.AssemblyAngularVelocity = Vector3.zero
		state.FlippedSince = nil
	end

	driveForce.Force = totalForce
end

return ArcadeChassisSimulation
