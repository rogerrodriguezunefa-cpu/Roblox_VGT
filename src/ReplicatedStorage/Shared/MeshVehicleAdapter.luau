--!strict
-- ReplicatedStorage/Shared/MeshVehicleAdapter.luau
-- Adaptador modular para vehículos importados desde Blender (.fbx -> Import 3D en ReplicatedStorage/VehicleMeshes).
-- Configura jerarquía estándar: Carroceria, Cabina_Interior, Cristales, Faros_Delanteros, Luces_Traseras,
-- Rueda_FL/FR/RL/RR y Volante, conectándolos con ArcadeChassisController, WeaponMountService y VehicleHealthService.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(script.Parent:WaitForChild("Config"))
local ArcadeChassisSimulation = require(script.Parent:WaitForChild("ArcadeChassisSimulation"))

local MeshVehicleAdapter = {}

-- Ajustes opcionales por vehículo (ej. si un .fbx entra rotado o requiere offset de asiento)
export type MeshProfile = {
	Scale: number?,
	ForwardYawDeg: number?,
	SeatOffset: Vector3?,
	WheelRadius: number?,
	SuspensionRestLength: number?,
}

local DEFAULT_MESH_SCALE = 1.38

local MESH_PROFILES: { [string]: MeshProfile } = {
	Glenn4x4 = {
		Scale = 1.42,
		ForwardYawDeg = 0,
		SuspensionRestLength = 2.6,
	},
	Leprechaun = {
		Scale = 1.38,
		ForwardYawDeg = 0,
		SuspensionRestLength = 2.2,
	},
	Strider = {
		Scale = 1.34,
		ForwardYawDeg = 0,
		SuspensionRestLength = 2.5,
	},
	MothTruck = {
		Scale = 1.45,
		ForwardYawDeg = 0,
		SuspensionRestLength = 2.7,
	},
}

local function getVehicleMeshesFolder(): Folder?
	local folder = ReplicatedStorage:FindFirstChild("VehicleMeshes")
	if folder and folder:IsA("Folder") then
		return folder
	end
	return nil
end

function MeshVehicleAdapter.HasMeshTemplate(vehicleType: string): boolean
	local folder = getVehicleMeshesFolder()
	if not folder then
		return false
	end
	return folder:FindFirstChild(vehicleType) ~= nil
end

local function weldParts(partA: BasePart, partB: BasePart): WeldConstraint
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = partA
	weld.Part1 = partB
	weld.Parent = partA
	return weld
end

local function weldAllBaseParts(chassis: BasePart, root: Instance)
	if root:IsA("BasePart") then
		weldParts(chassis, root)
	end
	for _, bp in ipairs(root:GetDescendants()) do
		if bp:IsA("BasePart") then
			weldParts(chassis, bp)
		end
	end
end

local function setAllDescendantsPhysics(root: Instance, canCollide: boolean, massless: boolean, transparency: number?, material: Enum.Material?, color: Color3?)
	if root:IsA("BasePart") then
		root.Anchored = false
		root.CanCollide = canCollide
		root.Massless = massless
		if transparency ~= nil then
			root.Transparency = transparency
		end
		if material ~= nil then
			root.Material = material
		end
		if color ~= nil then
			root.Color = color
		end
	end
	for _, desc in ipairs(root:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = false
			desc.CanCollide = canCollide
			desc.Massless = massless
			if transparency ~= nil then
				desc.Transparency = transparency
			end
			if material ~= nil then
				desc.Material = material
			end
			if color ~= nil then
				desc.Color = color
			end
		end
	end
end

function MeshVehicleAdapter.BuildFromMesh(
	vehicleType: string,
	model: Model,
	spawnCFrame: CFrame,
	maxSpeed: number
): (BasePart?, VehicleSeat?)
	local folder = getVehicleMeshesFolder()
	local template = folder and folder:FindFirstChild(vehicleType)
	if not template then
		return nil, nil
	end

	local profile = MESH_PROFILES[vehicleType] or {}
	local meshClone = template:Clone()
	local scaleFactor = profile.Scale or DEFAULT_MESH_SCALE
	if meshClone:IsA("Model") and scaleFactor ~= 1 then
		meshClone:ScaleTo(scaleFactor)
	end

	-- Si el template importado tiene un Model interno o es un Model directo, normalizarlo bajo Body
	local bodyModel = Instance.new("Model")
	bodyModel.Name = "Body"
	bodyModel.Parent = model

	local yawRad = math.rad(profile.ForwardYawDeg or 0)
	local targetPivot = spawnCFrame * CFrame.Angles(0, yawRad, 0)
	if meshClone:IsA("Model") then
		meshClone:PivotTo(targetPivot)
	elseif meshClone:IsA("BasePart") then
		meshClone.CFrame = targetPivot
	end

	-- Calcular BoundingBox del vehículo importado para dimensionar el Chassis invisible
	local boxCF, boxSize: Vector3
	if meshClone:IsA("Model") then
		boxCF, boxSize = meshClone:GetBoundingBox()
	else
		local bp = meshClone :: BasePart
		boxCF, boxSize = bp.CFrame, bp.Size
	end

	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Size = Vector3.new(
		math.max(4.5, boxSize.X * 0.78),
		math.max(1.8, boxSize.Y * 0.45),
		math.max(9.0, boxSize.Z * 0.84)
	)
	-- Mantener el Chassis en la parte media-alta para que las ruedas siempre sobresalgan debajo
	chassis.CFrame = CFrame.new(boxCF.Position + Vector3.new(0, 0.5, 0)) * spawnCFrame.Rotation
	chassis.Anchored = false
	chassis.CanCollide = true
	chassis.Massless = false
	chassis.Transparency = 1
	-- Fricción 0 en el chasis invisible para que nunca se trabe en el terreno
	chassis.CustomPhysicalProperties = PhysicalProperties.new(1.2, 0.0, 0.0, 100, 100)
	chassis.Parent = model
	model.PrimaryPart = chassis

	-- Carpetas estándar requeridas por ArcadeChassisController y VehicleHealthService
	local wheelsFolder = Instance.new("Folder")
	wheelsFolder.Name = "Wheels"
	wheelsFolder.Parent = model

	local detachableFolder = Instance.new("Folder")
	detachableFolder.Name = "DetachableParts"
	detachableFolder.Parent = model

	local specialWeaponParts: { BasePart } = {}

	-- Mover los hijos del mesh importado a su lugar correspondiente
	local wheelMap = {
		Rueda_FL = { Name = "WheelFL", Spring = "SpringFL", DefaultPos = Vector3.new(-boxSize.X * 0.42, -boxSize.Y * 0.25, -boxSize.Z * 0.34) },
		Rueda_FR = { Name = "WheelFR", Spring = "SpringFR", DefaultPos = Vector3.new(boxSize.X * 0.42, -boxSize.Y * 0.25, -boxSize.Z * 0.34) },
		Rueda_RL = { Name = "WheelRL", Spring = "SpringRL", DefaultPos = Vector3.new(-boxSize.X * 0.42, -boxSize.Y * 0.25, boxSize.Z * 0.34) },
		Rueda_RR = { Name = "WheelRR", Spring = "SpringRR", DefaultPos = Vector3.new(boxSize.X * 0.42, -boxSize.Y * 0.25, boxSize.Z * 0.34) },
	}

	local foundSprings: { [string]: Vector3 } = {}
	local cabinCenterLocal: Vector3? = nil
	local wheelRadiusEstimate = profile.WheelRadius or 1.4

	local childrenToProcess = if meshClone:IsA("Model") then meshClone:GetChildren() else { meshClone }
	for _, child in ipairs(childrenToProcess) do
		local name = child.Name

		if wheelMap[name] and child:IsA("BasePart") then
			local info = wheelMap[name]
			setAllDescendantsPhysics(child, false, true)
			child.Name = info.Name

			-- Orientación de reposo con el eje de la rueda (dimensión más delgada) forzado al eje X del Chassis
			local restCF = ArcadeChassisSimulation.ComputeWheelRest(chassis.CFrame, child)
			child:SetAttribute("WheelRestCF", restCF)

			-- Quitar uniones heredadas del import que puedan pelear con el Weld visual
			for _, d in ipairs(child:GetDescendants()) do
				if d:IsA("WeldConstraint") or d:IsA("JointInstance") then
					d:Destroy()
				end
			end
			for _, d in ipairs(child:GetDescendants()) do
				if d:IsA("BasePart") then
					weldParts(child, d)
				end
			end

			child.Parent = wheelsFolder

			-- Soldar visualmente al Chassis con Weld para actualizar C0 sin que caigan ni se desfasen
			local wheelWeld = Instance.new("Weld")
			wheelWeld.Name = "WheelVisualWeld"
			wheelWeld.Part0 = chassis
			wheelWeld.Part1 = child
			wheelWeld.C0 = CFrame.new(chassis.CFrame:PointToObjectSpace(child.Position)) * restCF
			wheelWeld.C1 = CFrame.new()
			wheelWeld.Parent = child

			-- Estimar radio real de la rueda importada
			wheelRadiusEstimate = math.clamp(math.max(child.Size.X, child.Size.Y, child.Size.Z) * 0.5, 1.0, 3.0)

			-- Guardar posición local relativa al chassis para ubicar el Spring justo en la base inferior de la carrocería
			local localPos = chassis.CFrame:PointToObjectSpace(child.Position)
			foundSprings[info.Spring] = Vector3.new(localPos.X, localPos.Y + wheelRadiusEstimate * 0.35, localPos.Z)
		elseif name == "Cristales" then
			setAllDescendantsPhysics(child, false, true, 0.45, Enum.Material.Glass)
			child.Parent = bodyModel
			if child:IsA("BasePart") then
				weldParts(chassis, child)
			else
				for _, bp in ipairs(child:GetDescendants()) do
					if bp:IsA("BasePart") then
						weldParts(chassis, bp)
					end
				end
			end
		elseif name == "Faros_Delanteros" then
			setAllDescendantsPhysics(child, false, true, nil, Enum.Material.Neon, Color3.fromRGB(255, 245, 200))
			child.Parent = bodyModel
			weldAllBaseParts(chassis, child)
			-- Anclar el SpotLight directamente al Chassis (PrimaryPart) para evitar retraso de interpolación del MeshPart soldado
			local spot = Instance.new("SpotLight")
			spot.Name = "HeadlightSpot"
			spot.Face = Enum.NormalId.Front
			spot.Range = 48
			spot.Brightness = 1.9
			spot.Angle = 60
			spot.Shadows = false
			spot.Color = Color3.fromRGB(255, 245, 210)
			spot.Parent = chassis
		elseif name == "Luces_Traseras" then
			setAllDescendantsPhysics(child, false, true, nil, Enum.Material.Neon, Color3.fromRGB(140, 20, 20))
			child:SetAttribute("IsBrakeLight", true)
			child.Parent = bodyModel
			weldAllBaseParts(chassis, child)
		elseif name == "Volante" and child:IsA("BasePart") then
			setAllDescendantsPhysics(child, false, true)
			child.Parent = bodyModel
			-- Usar Motor6D para permitir rotación visual del volante al doblar
			local motor = Instance.new("Motor6D")
			motor.Name = "SteeringWheelMotor"
			motor.Part0 = chassis
			motor.Part1 = child
			motor.C0 = chassis.CFrame:ToObjectSpace(child.CFrame)
			motor.C1 = CFrame.new()
			motor.Parent = chassis
		elseif name == "Arma_Especial" then
			-- Estructura independiente del arma especial: oculta hasta que el vehículo adquiera munición especial
			setAllDescendantsPhysics(child, false, true, 1)
			child.Parent = bodyModel
			if child:IsA("BasePart") then
				weldParts(chassis, child)
				table.insert(specialWeaponParts, child)
			else
				for _, bp in ipairs(child:GetDescendants()) do
					if bp:IsA("BasePart") then
						weldParts(chassis, bp)
						table.insert(specialWeaponParts, bp)
					end
				end
			end
		else
			-- Carroceria, Cabina_Interior y cualquier subpieza adicional
			setAllDescendantsPhysics(child, false, true)
			child.Parent = bodyModel

			if name == "Cabina_Interior" then
				local cabPos = if child:IsA("BasePart") then child.Position elseif child:IsA("Model") then child:GetPivot().Position else chassis.Position
				cabinCenterLocal = chassis.CFrame:PointToObjectSpace(cabPos)
			end

			if child:IsA("BasePart") then
				weldParts(chassis, child)
			else
				for _, bp in ipairs(child:GetDescendants()) do
					if bp:IsA("BasePart") then
						weldParts(chassis, bp)
					end
				end
			end
		end
	end

	if meshClone:IsA("Model") then
		meshClone:Destroy()
	end

	-- Crear los 4 Attachments de suspensión (SpringFL..RR)
	for _, info in pairs(wheelMap) do
		local att = Instance.new("Attachment")
		att.Name = info.Spring
		att.Position = foundSprings[info.Spring] or info.DefaultPos
		att.Parent = chassis
	end

	-- Calcular BoundingBox de la carrocería (sin ruedas/antenas) para anclar armas pegadas al cuerpo
	local bodyPart = bodyModel:FindFirstChild("Carroceria")
	local bodyCF, bodySize = boxCF, boxSize
	if bodyPart then
		if bodyPart:IsA("BasePart") then
			bodyCF, bodySize = bodyPart.CFrame, bodyPart.Size
		elseif bodyPart:IsA("Model") then
			bodyCF, bodySize = bodyPart:GetBoundingBox()
		end
	end
	local bodyLocalCenter = chassis.CFrame:PointToObjectSpace(bodyCF.Position)
	local bodyTopY = bodyLocalCenter.Y + bodySize.Y * 0.44
	local bodyMidY = bodyLocalCenter.Y + 0.1
	local bodyHalfX = bodySize.X * 0.46
	local bodyHalfZ = bodySize.Z * 0.46

	-- Lastre inferior invisible para bajar el centro de gravedad y evitar vuelcos
	local ballast = Instance.new("Part")
	ballast.Name = "Ballast"
	ballast.Size = Vector3.new(chassis.Size.X * 0.8, 0.7, chassis.Size.Z * 0.8)
	ballast.CFrame = chassis.CFrame * CFrame.new(0, -1.6, 0)
	ballast.Anchored = false
	ballast.CanCollide = false
	ballast.Transparency = 1
	ballast.CustomPhysicalProperties = PhysicalProperties.new(3.5, 0.0, 0.0)
	ballast.Parent = model
	weldParts(chassis, ballast)

	-- Crear los 5 puntos de montaje de armas pegados a la carrocería real del .fbx
	local mountPoints = {
		{ Name = "RoofMount", Pos = Vector3.new(0, bodyTopY, bodyLocalCenter.Z) },
		{ Name = "LeftSideMount", Pos = Vector3.new(-bodyHalfX, bodyMidY, bodyLocalCenter.Z) },
		{ Name = "RightSideMount", Pos = Vector3.new(bodyHalfX, bodyMidY, bodyLocalCenter.Z) },
		{ Name = "FrontMount", Pos = Vector3.new(0, bodyMidY + 0.35, bodyLocalCenter.Z - bodyHalfZ * 0.65) },
		{ Name = "RearMount", Pos = Vector3.new(0, bodyMidY, bodyLocalCenter.Z + bodyHalfZ) },
	}
	for _, mp in ipairs(mountPoints) do
		local att = Instance.new("Attachment")
		att.Name = mp.Name
		att.Position = mp.Pos
		att.Parent = chassis
	end

	-- Asiento del conductor dentro de Cabina_Interior
	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2, 1, 2)
	seat.Transparency = 1
	seat.CanCollide = false
	seat.HeadsUpDisplay = false
	seat.MaxSpeed = maxSpeed
	seat.Torque = Config.VEHICLE.TORQUE
	seat.TurnSpeed = Config.VEHICLE.STEER_SPEED
	local seatLocalPos = profile.SeatOffset or (if cabinCenterLocal then Vector3.new(cabinCenterLocal.X, cabinCenterLocal.Y - boxSize.Y * 0.14, cabinCenterLocal.Z + 0.2) else Vector3.new(0, -boxSize.Y * 0.12, 0.4))
	seat.CFrame = chassis.CFrame * CFrame.new(seatLocalPos)
	seat.Parent = model
	weldParts(chassis, seat)

	model:SetAttribute("MeshWheelRadius", wheelRadiusEstimate)
	if profile.SuspensionRestLength then
		model:SetAttribute("MeshSuspensionRestLength", profile.SuspensionRestLength)
	end

	-- Visibilidad dinámica de Arma_Especial según ExclusiveSpecialAmmo (Cajas Verdes Especiales)
	if #specialWeaponParts > 0 then
		local mountedFolder = model:FindFirstChild("MountedWeapons") :: Folder?
		if not mountedFolder then
			mountedFolder = Instance.new("Folder")
			mountedFolder.Name = "MountedWeapons"
			mountedFolder.Parent = model
		end
		local refPart = specialWeaponParts[1]
		local muzzleCore = Instance.new("Part")
		muzzleCore.Name = "ExclusiveCore"
		muzzleCore.Size = Vector3.new(0.5, 0.5, 0.5)
		muzzleCore.Transparency = 1
		muzzleCore.CanCollide = false
		muzzleCore.CanQuery = false
		muzzleCore.Massless = true
		muzzleCore.CFrame = CFrame.new(refPart.Position) * chassis.CFrame.Rotation * CFrame.new(0, 0.4, -refPart.Size.Z * 0.5)
		muzzleCore.Parent = mountedFolder
		weldParts(chassis, muzzleCore)

		local function applySpecialVisibility(visible: boolean)
			for _, part in ipairs(specialWeaponParts) do
				if part.Parent then
					part.Transparency = if visible then 0 else 1
				end
			end
		end

		local function syncSpecialWeaponVisibility(immediate: boolean?)
			local ammo = (model:GetAttribute("ExclusiveSpecialAmmo") :: number?) or 0
			if ammo > 0 then
				applySpecialVisibility(true)
			elseif immediate then
				applySpecialVisibility(false)
			else
				-- Esperar a que termine la ráfaga del último disparo antes de ocultar el arma
				task.delay(1.0, function()
					if model.Parent and ((model:GetAttribute("ExclusiveSpecialAmmo") :: number?) or 0) <= 0 then
						applySpecialVisibility(false)
					end
				end)
			end
		end

		syncSpecialWeaponVisibility(true)
		model:GetAttributeChangedSignal("ExclusiveSpecialAmmo"):Connect(function()
			syncSpecialWeaponVisibility(false)
		end)
	end

	return chassis, seat
end

return MeshVehicleAdapter
