--!strict
-- ServerScriptService/ArenaSetup.server.luau
-- Construye las 10 arenas amplias (2000x2000) con perímetros naturales, relieve, carreteras y landmarks multi-pieza.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ArenaProps = require(ServerScriptService:WaitForChild("ArenaProps"))

local buildArenaEvent = Instance.new("BindableEvent")
buildArenaEvent.Name = "BuildArenaEvent"
buildArenaEvent.Parent = ServerScriptService

local arenaToken = 0

local function createBlock(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Anchored: boolean?,
	CanCollide: boolean?,
	Transparency: number?,
	Parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.Concrete
	part.Anchored = if props.Anchored ~= nil then props.Anchored else true
	part.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	part.Transparency = props.Transparency or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = props.Parent
	return part
end

local function createRamp(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance, material: Enum.Material?): WedgePart
	local wedge = Instance.new("WedgePart")
	wedge.Name = name
	wedge.Size = size
	wedge.CFrame = cframe
	wedge.Color = color
	wedge.Material = material or Enum.Material.Concrete
	wedge.Anchored = true
	wedge.TopSurface = Enum.SurfaceType.Smooth
	wedge.BottomSurface = Enum.SurfaceType.Smooth
	wedge.Parent = parent
	return wedge
end

local function createExplosiveBarrel(pos: Vector3, parent: Instance, sizeScale: number?, color: Color3?)
	local sc = sizeScale or 1
	local barrel = Instance.new("Part")
	barrel.Name = "ExplosiveBarrel"
	barrel.Shape = Enum.PartType.Cylinder
	barrel.Size = Vector3.new(4.4 * sc, 3.0 * sc, 3.0 * sc)
	barrel.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	barrel.Anchored = true
	barrel.Material = Enum.Material.Metal
	barrel.Color = color or Color3.fromRGB(215, 45, 35)
	barrel:SetAttribute("IsExplosiveBarrel", true)
	barrel:SetAttribute("Detonated", false)
	CollectionService:AddTag(barrel, "ExplosiveBarrel")
	barrel.Parent = parent

	local stripe = Instance.new("Part")
	stripe.Name = "WarningStripe"
	stripe.Shape = Enum.PartType.Cylinder
	stripe.Size = Vector3.new(0.8 * sc, 3.08 * sc, 3.08 * sc)
	stripe.CFrame = barrel.CFrame
	stripe.Anchored = true
	stripe.CanCollide = false
	stripe.CanQuery = false
	stripe.Material = Enum.Material.Neon
	stripe.Color = Color3.fromRGB(255, 195, 35)
	stripe.Parent = barrel

	local function detonate()
		if not barrel.Parent or barrel.Transparency >= 1 then
			return
		end
		barrel:SetAttribute("Detonated", true)
		barrel.Transparency = 1
		barrel.CanCollide = false
		barrel.CanQuery = false
		stripe.Transparency = 1

		local exp = Instance.new("Explosion")
		exp.Position = barrel.Position
		exp.BlastRadius = 24 * sc
		exp.BlastPressure = 0
		exp.DestroyJointRadiusPercent = 0
		exp.Parent = Workspace

		local damageEvent = ServerScriptService:FindFirstChild("DamageVehicleEvent") :: BindableEvent?
		local vehiclesFolder = Workspace:FindFirstChild("ActiveVehicles")
		if damageEvent and vehiclesFolder then
			for _, car in ipairs(vehiclesFolder:GetChildren()) do
				if car:IsA("Model") and car:GetAttribute("IsVehicle") and not car:GetAttribute("Destroyed") then
					if car.PrimaryPart and (car.PrimaryPart.Position - barrel.Position).Magnitude <= 26 * sc then
						damageEvent:Fire(car, 45)
					end
				end
			end
		end

		for _, obj in ipairs(parent:GetChildren()) do
			if obj:IsA("BasePart") and obj ~= barrel and obj:GetAttribute("IsExplosiveBarrel") and not obj:GetAttribute("Detonated") then
				if (obj.Position - barrel.Position).Magnitude <= 26 * sc then
					task.delay(0.15, function()
						if obj.Parent then
							obj:SetAttribute("Detonated", true)
						end
					end)
				end
			end
		end

		task.delay(18, function()
			if barrel.Parent then
				barrel:SetAttribute("Detonated", false)
				barrel.Transparency = 0
				barrel.CanCollide = true
				barrel.CanQuery = true
				stripe.Transparency = 0
			end
		end)
	end

	barrel:GetAttributeChangedSignal("Detonated"):Connect(function()
		if barrel:GetAttribute("Detonated") then
			detonate()
		end
	end)

	barrel.Touched:Connect(function(hit: BasePart)
		if barrel:GetAttribute("Detonated") then
			return
		end
		if hit.AssemblyLinearVelocity.Magnitude > 22 then
			barrel:SetAttribute("Detonated", true)
		end
	end)
end

local function createBreakableCluster(center: Vector3, parent: Instance, color: Color3, material: Enum.Material)
	local offsets = {
		Vector3.new(-2.4, 1.5, 0),
		Vector3.new(2.4, 1.5, 0),
		Vector3.new(0, 4.5, 0),
	}
	for i, off in ipairs(offsets) do
		local prop = createBlock({
			Name = "BreakableProp_" .. i,
			Size = Vector3.new(3.4, 3.0, 3.4),
			CFrame = CFrame.new(center + off),
			Color = color,
			Material = material,
			Anchored = false,
			Parent = parent,
		})
		prop.CustomPhysicalProperties = PhysicalProperties.new(0.25, 0.5, 0.2)
	end
end

type WaterZone = { X: number, Z: number, R: number }

local function clearTerrainFromWater(arena: Instance, zones: { WaterZone })
	local tf = arena:FindFirstChild("TerrainFeatures")
	if not tf then
		return
	end
	for _, child in ipairs(tf:GetChildren()) do
		if child:IsA("BasePart") then
			local pos = child.Position
			for _, z in ipairs(zones) do
				local dx = pos.X - z.X
				local dz = pos.Z - z.Z
				if (dx * dx + dz * dz) <= (z.R + 28) * (z.R + 28) then
					child:Destroy()
					break
				end
			end
		end
	end
end

local function isNearWater(zones: { WaterZone }, x: number, z: number, margin: number): boolean
	for _, wz in ipairs(zones) do
		local dx = x - wz.X
		local dz = z - wz.Z
		local lim = wz.R + margin
		if (dx * dx + dz * dz) <= lim * lim then
			return true
		end
	end
	return false
end

local function makeOvalDisc(props: {
	Name: string,
	SizeX: number,
	SizeZ: number,
	Thickness: number,
	Y: number,
	Pos: Vector3,
	Color: Color3,
	Material: Enum.Material,
	Transparency: number?,
	Reflectance: number?,
	CanCollide: boolean?,
	Parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.Name
	p.Size = Vector3.new(props.Thickness, props.SizeZ, props.SizeX)
	p.CFrame = CFrame.new(props.Pos.X, props.Y, props.Pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	p.Anchored = true
	p.CanCollide = props.CanCollide == true
	p.CanQuery = props.CanCollide == true
	p.Color = props.Color
	p.Material = props.Material
	p.Transparency = props.Transparency or 0
	p.Reflectance = props.Reflectance or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth

	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Cylinder
	mesh.Scale = Vector3.new(1, 1, 1)
	mesh.Parent = p

	p.Parent = props.Parent
	return p
end

local WATER_PALETTES: { [string]: {
	BankColor: Color3,
	BankMat: Enum.Material,
	ShallowColor: Color3,
	DeepColor: Color3,
	SurfColor: Color3,
	SurfMat: Enum.Material,
	RockColor: Color3,
	SurfTransparency: number,
	Reflectance: number,
	HasBushes: boolean,
	WaterTopY: number,
} } = {
	desert = {
		BankColor = Color3.fromRGB(116, 92, 62), BankMat = Enum.Material.Mud,
		ShallowColor = Color3.fromRGB(52, 118, 134), DeepColor = Color3.fromRGB(14, 58, 86),
		SurfColor = Color3.fromRGB(38, 146, 208), SurfMat = Enum.Material.Glass,
		RockColor = Color3.fromRGB(122, 104, 82), SurfTransparency = 0.44, Reflectance = 0.38, HasBushes = true, WaterTopY = 1.35,
	},
	canyon = {
		BankColor = Color3.fromRGB(138, 72, 48), BankMat = Enum.Material.Sandstone,
		ShallowColor = Color3.fromRGB(48, 126, 124), DeepColor = Color3.fromRGB(14, 62, 74),
		SurfColor = Color3.fromRGB(34, 152, 178), SurfMat = Enum.Material.Glass,
		RockColor = Color3.fromRGB(152, 78, 52), SurfTransparency = 0.42, Reflectance = 0.40, HasBushes = true, WaterTopY = 1.35,
	},
	snow = {
		BankColor = Color3.fromRGB(185, 208, 226), BankMat = Enum.Material.Snow,
		ShallowColor = Color3.fromRGB(152, 208, 236), DeepColor = Color3.fromRGB(110, 172, 212),
		SurfColor = Color3.fromRGB(178, 228, 248), SurfMat = Enum.Material.Ice,
		RockColor = Color3.fromRGB(108, 118, 130), SurfTransparency = 0.12, Reflectance = 0.28, HasBushes = false, WaterTopY = 0.28,
	},
	farm = {
		BankColor = Color3.fromRGB(98, 106, 68), BankMat = Enum.Material.Ground,
		ShallowColor = Color3.fromRGB(64, 124, 98), DeepColor = Color3.fromRGB(22, 68, 62),
		SurfColor = Color3.fromRGB(46, 148, 156), SurfMat = Enum.Material.Glass,
		RockColor = Color3.fromRGB(112, 110, 98), SurfTransparency = 0.44, Reflectance = 0.36, HasBushes = true, WaterTopY = 1.35,
	},
	airfield = {
		BankColor = Color3.fromRGB(106, 102, 92), BankMat = Enum.Material.Concrete,
		ShallowColor = Color3.fromRGB(78, 98, 86), DeepColor = Color3.fromRGB(32, 48, 44),
		SurfColor = Color3.fromRGB(62, 112, 118), SurfMat = Enum.Material.Glass,
		RockColor = Color3.fromRGB(98, 94, 86), SurfTransparency = 0.42, Reflectance = 0.32, HasBushes = false, WaterTopY = 1.25,
	},
	industrial = {
		BankColor = Color3.fromRGB(74, 72, 68), BankMat = Enum.Material.Concrete,
		ShallowColor = Color3.fromRGB(38, 52, 54), DeepColor = Color3.fromRGB(16, 24, 28),
		SurfColor = Color3.fromRGB(32, 72, 82), SurfMat = Enum.Material.Glass,
		RockColor = Color3.fromRGB(64, 64, 68), SurfTransparency = 0.34, Reflectance = 0.52, HasBushes = false, WaterTopY = 1.35,
	},
	city = {
		BankColor = Color3.fromRGB(205, 208, 214), BankMat = Enum.Material.Marble,
		ShallowColor = Color3.fromRGB(26, 98, 158), DeepColor = Color3.fromRGB(12, 42, 92),
		SurfColor = Color3.fromRGB(58, 205, 255), SurfMat = Enum.Material.Glass,
		RockColor = Color3.fromRGB(185, 190, 200), SurfTransparency = 0.36, Reflectance = 0.55, HasBushes = false, WaterTopY = 1.25,
	},
	dam = {
		BankColor = Color3.fromRGB(98, 102, 108), BankMat = Enum.Material.Concrete,
		ShallowColor = Color3.fromRGB(48, 108, 134), DeepColor = Color3.fromRGB(16, 52, 82),
		SurfColor = Color3.fromRGB(36, 132, 192), SurfMat = Enum.Material.Glass,
		RockColor = Color3.fromRGB(96, 100, 106), SurfTransparency = 0.42, Reflectance = 0.40, HasBushes = false, WaterTopY = 1.55,
	},
	factory = {
		BankColor = Color3.fromRGB(124, 114, 96), BankMat = Enum.Material.Ground,
		ShallowColor = Color3.fromRGB(92, 122, 112), DeepColor = Color3.fromRGB(38, 66, 68),
		SurfColor = Color3.fromRGB(68, 138, 152), SurfMat = Enum.Material.Glass,
		RockColor = Color3.fromRGB(118, 112, 98), SurfTransparency = 0.44, Reflectance = 0.34, HasBushes = false, WaterTopY = 1.30,
	},
	military = {
		BankColor = Color3.fromRGB(62, 68, 72), BankMat = Enum.Material.Concrete,
		ShallowColor = Color3.fromRGB(28, 118, 98), DeepColor = Color3.fromRGB(12, 58, 52),
		SurfColor = Color3.fromRGB(46, 224, 178), SurfMat = Enum.Material.Glass,
		RockColor = Color3.fromRGB(58, 64, 70), SurfTransparency = 0.36, Reflectance = 0.48, HasBushes = false, WaterTopY = 1.35,
	},
}

local function createWaterPond(pos: Vector3, size: Vector3, isFrozen: boolean, parent: Instance, isDamWater: boolean?, biomeStyle: string?): { WaterZone }
	local pondModel = Instance.new("Model")
	pondModel.Name = if isDamWater then "DamWaterBasin" else "ArenaPond"
	pondModel.Parent = parent

	local styleKey = biomeStyle or (if isFrozen then "snow" elseif isDamWater then "dam" else "desert")
	local pal = WATER_PALETTES[styleKey] or WATER_PALETTES.desert

	local sizeX = size.X
	local sizeZ = size.Z
	local halfX = sizeX * 0.5
	local halfZ = sizeZ * 0.5
	local maxR = math.max(halfX, halfZ)
	local zones: { WaterZone } = { { X = pos.X, Z = pos.Z, R = maxR + 14 } }

	local waterTopY = pal.WaterTopY

	-- 1. Orilla húmeda / borde del bioma ovalado sin costuras
	makeOvalDisc({
		Name = "PondBank",
		SizeX = sizeX + 24,
		SizeZ = sizeZ + 24,
		Thickness = 0.22,
		Y = 0.08,
		Pos = pos,
		Color = pal.BankColor,
		Material = pal.BankMat,
		CanCollide = false,
		Parent = pondModel,
	})

	-- 2. Lecho poco profundo (opaco, sin efecto lente)
	makeOvalDisc({
		Name = "PondShallowBed",
		SizeX = sizeX,
		SizeZ = sizeZ,
		Thickness = 0.2,
		Y = 0.14,
		Pos = pos,
		Color = pal.ShallowColor,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = pondModel,
	})

	-- 3. Fosa profunda central (opaca, simula subnivel de profundidad real)
	makeOvalDisc({
		Name = "PondDeepBed",
		SizeX = sizeX * 0.62,
		SizeZ = sizeZ * 0.62,
		Thickness = 0.2,
		Y = 0.20,
		Pos = pos,
		Color = pal.DeepColor,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = pondModel,
	})

	-- 4. Superficie vadeable única y reflectante (cubre hasta la mitad de las ruedas sin hundir el auto)
	local surf = makeOvalDisc({
		Name = if isDamWater then "DamWater" else "PondSurface",
		SizeX = sizeX + 2,
		SizeZ = sizeZ + 2,
		Thickness = if isFrozen then 0.22 else waterTopY - 0.18,
		Y = if isFrozen then 0.28 else 0.18 + (waterTopY - 0.18) * 0.5,
		Pos = pos,
		Color = pal.SurfColor,
		Material = pal.SurfMat,
		Transparency = pal.SurfTransparency,
		Reflectance = pal.Reflectance,
		CanCollide = isFrozen,
		Parent = pondModel,
	})
	if not isFrozen then
		surf:SetAttribute("WaterRX", halfX + 1)
		surf:SetAttribute("WaterRZ", halfZ + 1)
		surf:SetAttribute("WaterTopY", waterTopY)
		surf:SetAttribute("WaterCenterX", pos.X)
		surf:SetAttribute("WaterCenterZ", pos.Z)
		CollectionService:AddTag(surf, "ShallowWater")
	end
	if isDamWater then
		CollectionService:AddTag(surf, "DamWater")
	end

	-- 5. Rocas de ribera y vegetación alrededor del contorno elíptico exterior
	local rimCount = if isDamWater then 14 elseif styleKey == "city" then 0 else 10
	for r = 1, rimCount do
		local ang = (r / rimCount) * math.pi * 2 + 0.25
		local rx = pos.X + math.cos(ang) * (halfX + 8)
		local rz = pos.Z + math.sin(ang) * (halfZ + 8)
		local sx = 6 + (r % 3) * 3.5
		local sy = 2.6 + (r % 2) * 1.6
		local sz = 5.5 + ((r + 1) % 3) * 2.8
		createBlock({
			Name = "ShoreRock_" .. r,
			Size = Vector3.new(sx, sy, sz),
			CFrame = CFrame.new(rx, sy * 0.36, rz) * CFrame.Angles(0, ang * 1.7, math.rad((r % 3) * 6 - 6)),
			Color = pal.RockColor,
			Material = Enum.Material.Rock,
			CanCollide = false,
			Parent = pondModel,
		})
		if pal.HasBushes and r % 2 == 0 then
			local bush = createBlock({
				Name = "ShoreBush_" .. r,
				Size = Vector3.new(5.5, 2.8, 5.5),
				CFrame = CFrame.new(rx + math.cos(ang + 0.35) * 5.5, 1.3, rz + math.sin(ang + 0.35) * 5.5),
				Color = Color3.fromRGB(64, 124, 52),
				Material = Enum.Material.Grass,
				CanCollide = false,
				Parent = pondModel,
			})
			bush.Shape = Enum.PartType.Ball
		end
	end

	clearTerrainFromWater(parent, zones)
	return zones
end

local function findVehicleModel(instance: Instance?): Model?
	local current: Instance? = instance
	while current and current ~= Workspace do
		if current:IsA("Model") and current:GetAttribute("IsVehicle") then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function getBiomeForArena(arenaId: string): string
	if arenaId == "SkiResort" then return "snow"
	elseif arenaId == "ValleyFarms" then return "farm"
	elseif arenaId == "Canyonlands" then return "canyon"
	elseif arenaId == "OilFields" then return "industrial"
	elseif arenaId == "CasinoCity" then return "city"
	elseif arenaId == "HooverDam" then return "dam"
	elseif arenaId == "SecretBase" then return "military"
	else return "desert"
	end
end

-- ==========================================
-- CONSTRUCTORES DE LAS 10 ARENAS
-- ==========================================
local arenaBuilders: { [string]: (arena: Folder, token: number) -> () } = {}

-- 1. Ghost Town (Nuevo México): Calle oeste, tren de carga con túneles, tornado y oasis
arenaBuilders.GhostTown = function(arena, token)
	ArenaProps.BuildRoadNetwork(arena, "dirt", 440, true)

	-- Calle principal del pueblo oeste
	local townBuildings = {
		{ CF = CFrame.new(-145, 0, -130) * CFrame.Angles(0, math.rad(0), 0), Title = "SALOON", Color = Color3.fromRGB(152, 62, 42) },
		{ CF = CFrame.new(145, 0, -130) * CFrame.Angles(0, math.rad(0), 0), Title = "SHERIFF", Color = Color3.fromRGB(122, 86, 52) },
		{ CF = CFrame.new(-155, 0, 130) * CFrame.Angles(0, math.rad(180), 0), Title = "GENERAL", Color = Color3.fromRGB(115, 102, 72) },
		{ CF = CFrame.new(155, 0, 130) * CFrame.Angles(0, math.rad(180), 0), Title = "BANK", Color = Color3.fromRGB(140, 98, 62) },
		{ CF = CFrame.new(-420, 0, -210) * CFrame.Angles(0, math.rad(90), 0), Title = "HOTEL", Color = Color3.fromRGB(158, 84, 54) },
		{ CF = CFrame.new(420, 0, 210) * CFrame.Angles(0, math.rad(-90), 0), Title = "STABLE", Color = Color3.fromRGB(118, 82, 48) },
	}
	for _, b in ipairs(townBuildings) do
		ArenaProps.BuildWesternBuilding(arena, b.CF, b.Title, b.Color)
	end

	-- Vía ferroviaria extendida hasta el fondo de ambos túneles (-910 a +910)
	createBlock({ Name = "RailBed", Size = Vector3.new(1820, 0.28, 13), CFrame = CFrame.new(0, 0.14, 0), Color = Color3.fromRGB(88, 66, 48), Material = Enum.Material.WoodPlanks, CanCollide = false, Parent = arena })
	createBlock({ Name = "RailL", Size = Vector3.new(1820, 0.35, 0.9), CFrame = CFrame.new(0, 0.28, -4.2), Color = Color3.fromRGB(125, 128, 135), Material = Enum.Material.Metal, CanCollide = false, Parent = arena })
	createBlock({ Name = "RailR", Size = Vector3.new(1820, 0.35, 0.9), CFrame = CFrame.new(0, 0.28, 4.2), Color = Color3.fromRGB(125, 128, 135), Material = Enum.Material.Metal, CanCollide = false, Parent = arena })
	ArenaProps.BuildRailTunnel(arena, -812, 1)
	ArenaProps.BuildRailTunnel(arena, 812, -1)

	-- Tren de carga largo (7 unidades) que cruza cada 60s en un solo sentido y aparece/desaparece vagón por vagón
	local trainFolder = Instance.new("Folder")
	trainFolder.Name = "TrainCars"
	trainFolder.Parent = arena

	local trainKinds = { "Tender", "BoxcarRed", "Flatcar", "Tanker", "BoxcarGreen", "Caboose" }
	local trainUnits: { Model } = {}
	table.insert(trainUnits, ArenaProps.BuildSteamLocomotive(arena, Vector3.new(-920, 4.2, 0)))
	trainUnits[1].Parent = nil
	for _, kind in ipairs(trainKinds) do
		local carModel = ArenaProps.BuildTrainCar(nil, kind, Vector3.new(-920, 4.2, 0))
		table.insert(trainUnits, carModel)
	end

	local trainHitCd: { [Model]: number } = {}
	for _, unit in ipairs(trainUnits) do
		if unit.PrimaryPart then
			unit.PrimaryPart.Touched:Connect(function(hit: BasePart)
				local car = findVehicleModel(hit)
				local dmg = ServerScriptService:FindFirstChild("DamageVehicleEvent") :: BindableEvent?
				if car and car.PrimaryPart and not car:GetAttribute("Destroyed") then
					local now = os.clock()
					if not trainHitCd[car] or now - trainHitCd[car] > 1.8 then
						trainHitCd[car] = now
						car.PrimaryPart:ApplyImpulse(Vector3.new(0, 4500, 6500))
						if dmg then
							dmg:Fire(car, 28)
						end
					end
				end
			end)
		end
	end

	-- Tornado móvil (volumen invisible para física + partículas de polvo pegadas al suelo)
	local tornado = createBlock({ Name = "TornadoZone", Size = Vector3.new(64, 24, 24), CFrame = CFrame.new(240, 32, 240) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(198, 174, 140), Material = Enum.Material.Sand, CanCollide = false, Transparency = 1, Parent = arena })
	tornado.Shape = Enum.PartType.Cylinder
	CollectionService:AddTag(tornado, "TornadoZone")

	local tornadoDustAtt = Instance.new("Attachment")
	tornadoDustAtt.Name = "DustBase"
	tornadoDustAtt.Position = Vector3.new(-29, 0, 0) -- Base del cilindro rotado 90° en Z (Y = 3 aprox.)
	tornadoDustAtt.Parent = tornado

	local dustEmitter = Instance.new("ParticleEmitter")
	dustEmitter.Name = "TornadoDust"
	dustEmitter.Color = ColorSequence.new(Color3.fromRGB(205, 178, 138), Color3.fromRGB(165, 136, 98))
	dustEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 6),
		NumberSequenceKeypoint.new(0.5, 13),
		NumberSequenceKeypoint.new(1, 22),
	})
	dustEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.6, 0.65),
		NumberSequenceKeypoint.new(1, 1),
	})
	dustEmitter.Lifetime = NumberRange.new(1.4, 2.4)
	dustEmitter.Rate = 45
	dustEmitter.Speed = NumberRange.new(18, 28)
	dustEmitter.EmissionDirection = Enum.NormalId.Right -- Apunta hacia +Y al estar rotado 90° en Z
	dustEmitter.SpreadAngle = Vector2.new(22, 22)
	dustEmitter.RotSpeed = NumberRange.new(-180, 180)
	dustEmitter.Rotation = NumberRange.new(0, 360)
	dustEmitter.Parent = tornadoDustAtt

	local groundSmoke = Instance.new("Smoke")
	groundSmoke.Size = 14
	groundSmoke.RiseVelocity = 16
	groundSmoke.Opacity = 0.28
	groundSmoke.Color = Color3.fromRGB(185, 158, 120)
	groundSmoke.Parent = tornadoDustAtt

	-- Oasis orgánico dentro del anillo vial y cactus (evitando la vía, avenida y agua)
	local waterZones = createWaterPond(Vector3.new(-260, 0, 260), Vector3.new(128, 0.35, 108), false, arena)
	for i = 1, 24 do
		local ang = (i / 24) * math.pi * 2
		local r = 240 + (i % 4) * 140
		local cx = math.cos(ang) * r
		local cz = math.sin(ang) * r
		if math.abs(cz) >= 34 and math.abs(cx) >= 28 and not isNearWater(waterZones, cx, cz, 26) then
			ArenaProps.BuildSaguaroCactus(arena, Vector3.new(cx, 0, cz))
		end
	end

	createExplosiveBarrel(Vector3.new(-95, 2.2, -90), arena)
	createExplosiveBarrel(Vector3.new(95, 2.2, 90), arena)

	task.spawn(function()
		local TRAIN_INTERVAL = 60
		local FIRST_TRAIN_DELAY = 8
		local TRAIN_SPEED = 115
		local CAR_SPACING = 33
		local MIN_VISIBLE_X = -872
		local MAX_VISIBLE_X = 872
		local END_HEAD_X = MAX_VISIBLE_X + (#trainUnits * CAR_SPACING) + 40

		local t = 0
		local nextTrainTime = FIRST_TRAIN_DELAY
		local trainActive = false
		local headX = MIN_VISIBLE_X - 20

		while arena.Parent and arenaToken == token do
			local dt = math.min(RunService.Heartbeat:Wait(), 0.05)
			t += dt

			if not trainActive then
				if t >= nextTrainTime then
					trainActive = true
					headX = MIN_VISIBLE_X - 20
				end
			else
				headX += TRAIN_SPEED * dt
				for i, unit in ipairs(trainUnits) do
					local carX = headX - (i - 1) * CAR_SPACING
					if carX >= MIN_VISIBLE_X and carX <= MAX_VISIBLE_X then
						if unit.Parent ~= trainFolder then
							unit.Parent = trainFolder
						end
						unit:PivotTo(CFrame.new(carX, 4.2, 0))
					elseif unit.Parent ~= nil then
						unit.Parent = nil
					end
				end

				if headX >= END_HEAD_X then
					trainActive = false
					nextTrainTime = t + TRAIN_INTERVAL
					for _, unit in ipairs(trainUnits) do
						if unit.Parent ~= nil then
							unit.Parent = nil
						end
					end
				end
			end

			tornado.CFrame = CFrame.new(math.cos(t * 0.38) * 320, 32, math.sin(t * 0.38) * 320 + 60) * CFrame.Angles(0, 0, math.rad(90))
		end

		-- Limpiar vagones que hayan quedado con Parent = nil al cambiar de arena
		for _, unit in ipairs(trainUnits) do
			if unit and unit.Parent == nil then
				unit:Destroy()
			end
		end
	end)
end

-- 2. Ski Resort (Colorado): Valle alpino, cabaña, lago helado y avalancha
arenaBuilders.SkiResort = function(arena)
	ArenaProps.BuildAlpineLodge(arena, CFrame.new(-210, 0, -210) * CFrame.Angles(0, math.rad(30), 0))
	ArenaProps.BuildAlpineLodge(arena, CFrame.new(260, 0, 240) * CFrame.Angles(0, math.rad(-145), 0))

	local waterZones = createWaterPond(Vector3.new(-290, 0, 210), Vector3.new(175, 0.4, 130), true, arena)
	createRamp("SkiJumpW", Vector3.new(36, 11, 48), CFrame.new(-90, 5.5, -80), Color3.fromRGB(238, 246, 255), arena, Enum.Material.Snow)
	createRamp("SkiJumpE", Vector3.new(36, 11, 48), CFrame.new(90, 5.5, 80) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(238, 246, 255), arena, Enum.Material.Snow)
	createRamp("SkiJumpN", Vector3.new(40, 12, 52), CFrame.new(10, 6, -320), Color3.fromRGB(238, 246, 255), arena, Enum.Material.Snow)

	-- 3 pinos disparables en la ladera norte que activan la avalancha (ArenaEventsHandler)
	for _, pos in ipairs({ Vector3.new(-55, 0, -490), Vector3.new(0, 0, -510), Vector3.new(55, 0, -490) }) do
		ArenaProps.BuildRealisticPine(arena, pos, true, true)
	end
	for b = -2, 2 do
		local boulder = Instance.new("Part")
		boulder.Name = "AvalancheBoulder_" .. (b + 3)
		boulder.Shape = Enum.PartType.Ball
		boulder.Size = Vector3.new(22, 22, 22)
		boulder.Color = Color3.fromRGB(240, 248, 255)
		boulder.Material = Enum.Material.Snow
		boulder.Anchored = true
		boulder.Position = Vector3.new(b * 48, 18, -560)
		boulder.Parent = arena
		CollectionService:AddTag(boulder, "AvalancheBoulder")
	end

	-- Postes de telesilla con cable
	for i = -2, 2 do
		local pz = i * 165
		createBlock({ Name = "LiftPole_" .. i, Size = Vector3.new(2.8, 34, 2.8), CFrame = CFrame.new(175, 17, pz), Color = Color3.fromRGB(72, 76, 82), Material = Enum.Material.Metal, Parent = arena })
		createBlock({ Name = "LiftArm_" .. i, Size = Vector3.new(18, 1.8, 1.8), CFrame = CFrame.new(175, 32, pz), Color = Color3.fromRGB(190, 52, 42), Material = Enum.Material.Metal, CanCollide = false, Parent = arena })
	end
	createBlock({ Name = "LiftCable", Size = Vector3.new(0.6, 0.6, 680), CFrame = CFrame.new(168, 32, 0), Color = Color3.fromRGB(30, 32, 36), Material = Enum.Material.Metal, CanCollide = false, Parent = arena })

	-- Bosques de pinos nevados alrededor del valle (evitando ejes principales y lago)
	for i = 1, 26 do
		local ang = (i / 26) * math.pi * 2
		local r = 340 + (i % 4) * 115
		local px = math.cos(ang) * r
		local pz = math.sin(ang) * r
		if math.abs(px) >= 28 and math.abs(pz) >= 28 and not isNearWater(waterZones, px, pz, 26) then
			ArenaProps.BuildRealisticPine(arena, Vector3.new(px, 0, pz), true, false)
		end
	end
	createExplosiveBarrel(Vector3.new(38, 2.2, -32), arena)
end

-- 3. Valley Farms (California): Granja amplia con granero, silos, laguna y cercas destructibles
arenaBuilders.ValleyFarms = function(arena)
	ArenaProps.BuildRoadNetwork(arena, "dirt", 450)
	ArenaProps.BuildRedBarn(arena, CFrame.new(-195, 0, -185) * CFrame.Angles(0, math.rad(20), 0))
	ArenaProps.BuildRedBarn(arena, CFrame.new(240, 0, 210) * CFrame.Angles(0, math.rad(-160), 0))

	local waterZones = createWaterPond(Vector3.new(260, 0, -230), Vector3.new(170, 0.35, 130), false, arena, false, "farm")
	createRamp("HayRamp1", Vector3.new(30, 8, 36), CFrame.new(0, 4, -120), Color3.fromRGB(218, 188, 72), arena, Enum.Material.Grass)
	createRamp("HayRamp2", Vector3.new(30, 8, 36), CFrame.new(0, 4, 120) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(218, 188, 72), arena, Enum.Material.Grass)

	-- Pacas de heno y cercas destructibles
	for i = 1, 4 do
		local x = -320 + i * 130
		local fence = createBlock({ Name = "FarmFence_" .. i, Size = Vector3.new(40, 5.5, 1.8), CFrame = CFrame.new(x, 2.75, 290), Color = Color3.fromRGB(132, 94, 58), Material = Enum.Material.WoodPlanks, Parent = arena })
		fence:SetAttribute("Health", 25)
		CollectionService:AddTag(fence, "DestructibleStructure")
	end

	createBreakableCluster(Vector3.new(-75, 0, 75), arena, Color3.fromRGB(165, 118, 68), Enum.Material.WoodPlanks)
	createBreakableCluster(Vector3.new(85, 0, -85), arena, Color3.fromRGB(165, 118, 68), Enum.Material.WoodPlanks)
	createExplosiveBarrel(Vector3.new(-155, 2.2, -145), arena)
	createExplosiveBarrel(Vector3.new(185, 2.2, 165), arena)

	for i = 1, 24 do
		local ang = (i / 24) * math.pi * 2
		local r = 320 + (i % 4) * 120
		local px = math.cos(ang) * r
		local pz = math.sin(ang) * r
		if math.abs(px) >= 28 and math.abs(pz) >= 28 and not isNearWater(waterZones, px, pz, 26) then
			ArenaProps.BuildRealisticPine(arena, Vector3.new(px, 0, pz), false, false)
		end
	end
end

-- 4. Aircraft Graveyard (Arizona): Pista, aviones abandonados con alas rampa y hangares abiertos
arenaBuilders.AircraftGraveyard = function(arena)
	ArenaProps.BuildRoadNetwork(arena, "tarmac", 460)
	ArenaProps.BuildDriveThroughHangar(arena, CFrame.new(-260, 0, -250) * CFrame.Angles(0, math.rad(25), 0), 54, 28, 95)
	ArenaProps.BuildDriveThroughHangar(arena, CFrame.new(280, 0, 250) * CFrame.Angles(0, math.rad(-25), 0), 54, 28, 95)

	local planes = {
		CFrame.new(-120, 0, 140) * CFrame.Angles(0, math.rad(35), 0),
		CFrame.new(150, 0, -140) * CFrame.Angles(0, math.rad(-140), 0),
		CFrame.new(-350, 0, 110) * CFrame.Angles(0, math.rad(82), 0),
		CFrame.new(360, 0, -90) * CFrame.Angles(0, math.rad(-72), 0),
	}
	for _, pCF in ipairs(planes) do
		ArenaProps.BuildWreckedAirliner(arena, pCF)
	end

	-- Torre de control
	ArenaProps.BuildRadarTower(arena, Vector3.new(-30, 0, -340))

	-- Cuenca de drenaje árida del aeródromo (estilo bioma airfield)
	local waterZones = createWaterPond(Vector3.new(-260, 0, -90), Vector3.new(140, 0.35, 105), false, arena, false, "airfield")

	for i = 1, 14 do
		local ang = (i / 14) * math.pi * 2
		local r = 310 + (i % 3) * 135
		local cx = math.cos(ang) * r
		local cz = math.sin(ang) * r
		if math.abs(cx) >= 28 and math.abs(cz) >= 28 and not isNearWater(waterZones, cx, cz, 26) then
			ArenaProps.BuildSaguaroCactus(arena, Vector3.new(cx, 0, cz))
		end
	end
	createExplosiveBarrel(Vector3.new(-80, 2.2, 65), arena, 1.3)
	createExplosiveBarrel(Vector3.new(80, 2.2, -65), arena, 1.3)
	createBreakableCluster(Vector3.new(0, 0, 240), arena, Color3.fromRGB(150, 120, 80), Enum.Material.WoodPlanks)
end

-- 5. Canyonlands (Utah): Mesetas escalonadas, puente colgante y portal alienígena
arenaBuilders.Canyonlands = function(arena)
	ArenaProps.BuildRoadNetwork(arena, "dirt", 460)

	ArenaProps.BuildCanyonButte(arena, Vector3.new(-155, 0, 0), Vector3.new(95, 16, 110))
	ArenaProps.BuildCanyonButte(arena, Vector3.new(155, 0, 0), Vector3.new(95, 16, 110))
	ArenaProps.BuildCanyonButte(arena, Vector3.new(0, 0, -330), Vector3.new(115, 18, 95))

	-- Puente de madera conectando las dos mesetas centrales
	createBlock({ Name = "CanyonBridge", Size = Vector3.new(230, 2.6, 26), CFrame = CFrame.new(0, 16, 0), Color = Color3.fromRGB(142, 94, 58), Material = Enum.Material.WoodPlanks, Parent = arena })
	for _, rz in ipairs({ -12.5, 12.5 }) do
		createBlock({ Name = "BridgeRail", Size = Vector3.new(230, 2.8, 1.2), CFrame = CFrame.new(0, 18.5, rz), Color = Color3.fromRGB(98, 66, 40), Material = Enum.Material.Wood, CanCollide = false, Parent = arena })
	end
	createRamp("MesaRampW", Vector3.new(30, 16, 64), CFrame.new(-155, 8, 86) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(158, 78, 52), arena, Enum.Material.Sandstone)
	createRamp("MesaRampE", Vector3.new(30, 16, 64), CFrame.new(155, 8, -86), Color3.fromRGB(158, 78, 52), arena, Enum.Material.Sandstone)
	createRamp("MesaRampN", Vector3.new(30, 18, 68), CFrame.new(0, 9, -249) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(158, 78, 52), arena, Enum.Material.Sandstone)

	-- Círculo de piedra teletransportador (tag AlienTeleporter + TeleporterExit)
	local portal = createBlock({ Name = "AlienTeleporter", Size = Vector3.new(1.2, 22, 22), CFrame = CFrame.new(0, 0.6, 210) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(85, 225, 255), Material = Enum.Material.Neon, CanCollide = false, Parent = arena })
	portal.Shape = Enum.PartType.Cylinder
	CollectionService:AddTag(portal, "AlienTeleporter")

	for i, ep in ipairs({ Vector3.new(-155, 16.4, 0), Vector3.new(155, 16.4, 0), Vector3.new(0, 18.4, -330) }) do
		local exitPad = createBlock({ Name = "TeleporterExit_" .. i, Size = Vector3.new(12, 0.8, 12), CFrame = CFrame.new(ep), Color = Color3.fromRGB(120, 255, 160), Material = Enum.Material.Neon, CanCollide = false, Transparency = 0.45, Parent = arena })
		CollectionService:AddTag(exitPad, "TeleporterExit")
	end

	-- Oasis turquesa de cañón rojo (estilo bioma canyon)
	local waterZones = createWaterPond(Vector3.new(260, 0, 240), Vector3.new(140, 0.35, 105), false, arena, false, "canyon")

	for i = 1, 22 do
		local ang = (i / 22) * math.pi * 2
		local r = 300 + (i % 4) * 125
		local cx = math.cos(ang) * r
		local cz = math.sin(ang) * r
		if math.abs(cx) >= 28 and math.abs(cz) >= 28 and not isNearWater(waterZones, cx, cz, 26) then
			ArenaProps.BuildSaguaroCactus(arena, Vector3.new(cx, 0, cz))
		end
	end
	createExplosiveBarrel(Vector3.new(42, 19.5, 0), arena)
end

-- 6. Oil Fields (Nuevo México): Refinería con torres de celosía y esferas explosivas en cadena
arenaBuilders.OilFields = function(arena)
	ArenaProps.BuildRoadNetwork(arena, "highway", 460)
	local derrickPositions = {
		Vector3.new(-210, 0, -210),
		Vector3.new(210, 0, -210),
		Vector3.new(-210, 0, 210),
		Vector3.new(210, 0, 210),
		Vector3.new(-420, 0, 0),
		Vector3.new(420, 0, 0),
	}
	for _, pos in ipairs(derrickPositions) do
		ArenaProps.BuildOilDerrick(arena, pos)
		createExplosiveBarrel(pos + Vector3.new(-22, 2.2, 16), arena, 1.5, Color3.fromRGB(235, 120, 30))
	end

	-- Fosa industrial oscura de enfriamiento/petróleo (estilo bioma industrial)
	createWaterPond(Vector3.new(300, 0, -300), Vector3.new(135, 0.35, 100), false, arena, false, "industrial")

	createRamp("OilRampN", Vector3.new(30, 9, 40), CFrame.new(0, 4.5, -150), Color3.fromRGB(95, 98, 105), arena, Enum.Material.DiamondPlate)
	createRamp("OilRampS", Vector3.new(30, 9, 40), CFrame.new(0, 4.5, 150) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(95, 98, 105), arena, Enum.Material.DiamondPlate)
end

-- 7. Casino City (Nevada): Boulevard nocturno de Las Vegas con hoteles neón
arenaBuilders.CasinoCity = function(arena)
	ArenaProps.BuildRoadNetwork(arena, "strip", 470)

	local hotels = {
		{ CF = CFrame.new(-240, 0, -240) * CFrame.Angles(0, math.rad(135), 0), Color = Color3.fromRGB(255, 65, 175), Title = "STARDUST" },
		{ CF = CFrame.new(240, 0, -240) * CFrame.Angles(0, math.rad(-135), 0), Color = Color3.fromRGB(65, 225, 255), Title = "MIRAGE" },
		{ CF = CFrame.new(-240, 0, 240) * CFrame.Angles(0, math.rad(45), 0), Color = Color3.fromRGB(255, 210, 55), Title = "LUCKY 8" },
		{ CF = CFrame.new(240, 0, 240) * CFrame.Angles(0, math.rad(-45), 0), Color = Color3.fromRGB(120, 255, 110), Title = "GOLDEN V8" },
		{ CF = CFrame.new(0, 0, -490) * CFrame.Angles(0, math.rad(180), 0), Color = Color3.fromRGB(255, 125, 55), Title = "NEON PALMS" },
		{ CF = CFrame.new(0, 0, 490) * CFrame.Angles(0, math.rad(0), 0), Color = Color3.fromRGB(185, 85, 255), Title = "ROYAL" },
	}
	for _, h in ipairs(hotels) do
		ArenaProps.BuildCasinoHotel(arena, h.CF, h.Color, h.Title)
	end

	-- Estanque iluminado de mármol estilo Las Vegas (vadeable)
	createWaterPond(Vector3.new(0, 0, 0), Vector3.new(72, 0.35, 72), false, arena, false, "city")

	createRamp("StripRamp1", Vector3.new(28, 8, 36), CFrame.new(-110, 4, 0) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(68, 72, 85), arena, Enum.Material.Asphalt)
	createRamp("StripRamp2", Vector3.new(28, 8, 36), CFrame.new(110, 4, 0) * CFrame.Angles(0, math.rad(-90), 0), Color3.fromRGB(68, 72, 85), arena, Enum.Material.Asphalt)
end

-- 8. Hoover Dam (Arizona - Nevada): Presa monumental, torres y cuenca electrificable
arenaBuilders.HooverDam = function(arena)
	ArenaProps.BuildRoadNetwork(arena, "highway", 460)

	-- Muro monumental de la presa al norte
	createBlock({ Name = "DamWall", Size = Vector3.new(1380, 58, 44), CFrame = CFrame.new(0, 29, -560), Color = Color3.fromRGB(158, 162, 168), Material = Enum.Material.Concrete, Parent = arena })
	createBlock({ Name = "DamRoadTop", Size = Vector3.new(1380, 2, 48), CFrame = CFrame.new(0, 59, -560), Color = Color3.fromRGB(52, 56, 62), Material = Enum.Material.Asphalt, Parent = arena })
	for i = -2, 2 do
		local tower = createBlock({ Name = "IntakeTower_" .. (i + 3), Size = Vector3.new(72, 26, 26), CFrame = CFrame.new(i * 195, 36, -530) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(178, 182, 188), Material = Enum.Material.Concrete, Parent = arena })
		tower.Shape = Enum.PartType.Cylinder
	end

	-- Cuenca de agua electrificable (tag DamWater, estilo bioma dam)
	createWaterPond(Vector3.new(0, 0, 120), Vector3.new(460, 0.5, 240), false, arena, true, "dam")

	-- Interruptor / transformador destructible (tag DamSwitch + IsShootableTrigger)
	local switch = createBlock({ Name = "DamSwitch", Size = Vector3.new(10, 16, 10), CFrame = CFrame.new(-210, 8, -90), Color = Color3.fromRGB(255, 215, 45), Material = Enum.Material.Neon, Parent = arena })
	switch:SetAttribute("IsShootableTrigger", true)
	switch:SetAttribute("Triggered", false)
	switch:SetAttribute("Health", 25)
	CollectionService:AddTag(switch, "DamSwitch")
	CollectionService:AddTag(switch, "DestructibleStructure")

	createRamp("DamRampW", Vector3.new(30, 9, 40), CFrame.new(-150, 4.5, -180), Color3.fromRGB(150, 152, 156), arena)
	createRamp("DamRampE", Vector3.new(30, 9, 40), CFrame.new(150, 4.5, -180), Color3.fromRGB(150, 152, 156), arena)
end

-- 9. Sand Factory (Utah): Planta industrial de áridos con cubierta elevada y ascensor
arenaBuilders.SandFactory = function(arena)
	ArenaProps.BuildRoadNetwork(arena, "dirt", 460)

	-- Plataforma elevada sobre columnas de acero con franjas industriales amarillas
	createBlock({ Name = "UpperDeck", Size = Vector3.new(140, 3, 105), CFrame = CFrame.new(0, 16, 0), Color = Color3.fromRGB(122, 114, 102), Material = Enum.Material.DiamondPlate, Parent = arena })
	createBlock({ Name = "DeckStripeN", Size = Vector3.new(140, 0.4, 2.6), CFrame = CFrame.new(0, 17.6, -51.2), Color = Color3.fromRGB(235, 185, 40), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = arena })
	createBlock({ Name = "DeckStripeW", Size = Vector3.new(2.6, 0.4, 105), CFrame = CFrame.new(-68.7, 17.6, 0), Color = Color3.fromRGB(235, 185, 40), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = arena })
	for _, px in ipairs({ -62, 62 }) do
		for _, pz in ipairs({ -44, 44 }) do
			createBlock({ Name = "DeckCol", Size = Vector3.new(6, 16, 6), CFrame = CFrame.new(px, 8, pz), Color = Color3.fromRGB(72, 74, 80), Material = Enum.Material.Metal, Parent = arena })
		end
	end
	createRamp("ConveyorRampS", Vector3.new(34, 17.5, 72), CFrame.new(0, 8.75, 88) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(115, 110, 100), arena, Enum.Material.Metal)
	createRamp("ConveyorRampE", Vector3.new(34, 17.5, 72), CFrame.new(105, 8.75, 0) * CFrame.Angles(0, math.rad(-90), 0), Color3.fromRGB(115, 110, 100), arena, Enum.Material.Metal)

	-- Silos/tolvas industriales detallados de áridos
	ArenaProps.BuildSandSilo(arena, Vector3.new(-210, 0, -160), "SAND SILO 01")
	ArenaProps.BuildSandSilo(arena, Vector3.new(210, 0, -160), "SAND SILO 02")

	local elevator = createBlock({ Name = "CargoElevator", Size = Vector3.new(34, 2.5, 34), CFrame = CFrame.new(0, 15, -69), Color = Color3.fromRGB(235, 180, 45), Material = Enum.Material.DiamondPlate, Parent = arena })
	createBlock({ Name = "ElevatorPedestal", Size = Vector3.new(7.5, 9, 7.5), CFrame = CFrame.new(-48, 4.5, -69), Color = Color3.fromRGB(68, 72, 78), Material = Enum.Material.Metal, Parent = arena })
	createBlock({ Name = "ElevatorStripe", Size = Vector3.new(7.8, 1.4, 7.8), CFrame = CFrame.new(-48, 2.2, -69), Color = Color3.fromRGB(235, 185, 40), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = arena })
	local post = createBlock({ Name = "ElevatorPost", Size = Vector3.new(4.8, 4.8, 4.8), CFrame = CFrame.new(-48, 11.4, -69), Color = Color3.fromRGB(255, 95, 45), Material = Enum.Material.Neon, Parent = arena })
	post:SetAttribute("IsShootableTrigger", true)
	post:SetAttribute("Triggered", false)

	local postGui = Instance.new("BillboardGui")
	postGui.Name = "ElevatorHint"
	postGui.Size = UDim2.new(0, 156, 0, 28)
	postGui.StudsOffset = Vector3.new(0, 5.2, 0)
	postGui.MaxDistance = 120
	postGui.AlwaysOnTop = false
	postGui.Adornee = post
	postGui.Parent = post

	local postLbl = Instance.new("TextLabel")
	postLbl.Size = UDim2.fromScale(1, 1)
	postLbl.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	postLbl.BackgroundTransparency = 0.25
	postLbl.Font = Enum.Font.GothamBlack
	postLbl.TextColor3 = Color3.fromRGB(255, 185, 65)
	postLbl.TextScaled = true
	postLbl.Text = "ASCENSOR [DISPARAR]"
	postLbl.Parent = postGui
	Instance.new("UICorner", postLbl).CornerRadius = UDim.new(0, 5)

	local isDown = false
	post:GetAttributeChangedSignal("Triggered"):Connect(function()
		if post:GetAttribute("Triggered") then
			post:SetAttribute("Triggered", false)
			isDown = not isDown
			elevator.CFrame = CFrame.new(0, if isDown then 1.25 else 15, -69)
		end
	end)
	-- Estanque de lavado de áridos (estilo bioma factory)
	createWaterPond(Vector3.new(260, 0, 240), Vector3.new(145, 0.35, 110), false, arena, false, "factory")
	createExplosiveBarrel(Vector3.new(-38, 20, -24), arena, 1.3)
end

-- 10. Secret Base (Nevada - Área 51): Hangares abiertos, OVNI flotante, radares y propulsores
arenaBuilders.SecretBase = function(arena)
	ArenaProps.BuildRoadNetwork(arena, "tarmac", 470)

	ArenaProps.BuildDriveThroughHangar(arena, CFrame.new(-250, 0, -220), 62, 32, 120)
	ArenaProps.BuildDriveThroughHangar(arena, CFrame.new(250, 0, 220), 62, 32, 120)
	ArenaProps.BuildRadarTower(arena, Vector3.new(-320, 0, 240))
	ArenaProps.BuildRadarTower(arena, Vector3.new(320, 0, -240))

	-- Platillo alienígena flotante en el centro con iluminación inferior hacia la pista
	local saucer = createBlock({ Name = "AlienSaucerProp", Size = Vector3.new(10, 62, 62), CFrame = CFrame.new(0, 26, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(115, 132, 144), Material = Enum.Material.Metal, Parent = arena })
	saucer.Shape = Enum.PartType.Cylinder
	local ring = createBlock({ Name = "SaucerRing", Size = Vector3.new(3, 66, 66), CFrame = CFrame.new(0, 25, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(95, 255, 210), Material = Enum.Material.Neon, CanCollide = false, Parent = arena })
	ring.Shape = Enum.PartType.Cylinder
	local saucerLight = Instance.new("PointLight")
	saucerLight.Color = Color3.fromRGB(115, 255, 225)
	saucerLight.Range = 110
	saucerLight.Brightness = 2.6
	saucerLight.Shadows = false
	saucerLight.Parent = ring
	local dome = createBlock({ Name = "SaucerDome", Size = Vector3.new(26, 18, 26), CFrame = CFrame.new(0, 32, 0), Color = Color3.fromRGB(130, 255, 235), Material = Enum.Material.Glass, Transparency = 0.25, CanCollide = false, Parent = arena })
	dome.Shape = Enum.PartType.Ball

	-- 4 torres de reflectores militares iluminando la zona central
	for i, flPos in ipairs({
		Vector3.new(-190, 0, -190),
		Vector3.new(190, 0, -190),
		Vector3.new(-190, 0, 190),
		Vector3.new(190, 0, 190),
	}) do
		createBlock({ Name = "FloodPole_" .. i, Size = Vector3.new(2.2, 42, 2.2), CFrame = CFrame.new(flPos.X, 21, flPos.Z), Color = Color3.fromRGB(72, 78, 86), Material = Enum.Material.Metal, Parent = arena })
		local head = createBlock({ Name = "FloodHead_" .. i, Size = Vector3.new(12, 3.2, 3.2), CFrame = CFrame.lookAt(Vector3.new(flPos.X, 42.5, flPos.Z), Vector3.new(0, 42.5, 0)), Color = Color3.fromRGB(220, 248, 255), Material = Enum.Material.Neon, CanCollide = false, Parent = arena })
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(205, 242, 255)
		pl.Range = 95
		pl.Brightness = 2.0
		pl.Shadows = false
		pl.Parent = head
	end

	-- Luces interiores de ambos hangares abiertos
	for i, hPos in ipairs({ Vector3.new(-250, 24, -220), Vector3.new(250, 24, 220) }) do
		local hLamp = createBlock({ Name = "HangarLamp_" .. i, Size = Vector3.new(18, 1.2, 6), CFrame = CFrame.new(hPos), Color = Color3.fromRGB(210, 245, 255), Material = Enum.Material.Neon, CanCollide = false, Parent = arena })
		local hl = Instance.new("PointLight")
		hl.Color = Color3.fromRGB(200, 240, 255)
		hl.Range = 80
		hl.Brightness = 1.9
		hl.Shadows = false
		hl.Parent = hLamp
	end

	-- 4 propulsores alienígenas en la pista
	for i, bPos in ipairs({ Vector3.new(-130, 0.4, 0), Vector3.new(130, 0.4, 0), Vector3.new(0, 0.4, -130), Vector3.new(0, 0.4, 130) }) do
		local boost = createBlock({ Name = "AlienBoost_" .. i, Size = Vector3.new(18, 0.8, 18), CFrame = CFrame.new(bPos), Color = Color3.fromRGB(185, 75, 255), Material = Enum.Material.Neon, CanCollide = false, Parent = arena })
		boost.Touched:Connect(function(hit: BasePart)
			local car = findVehicleModel(hit)
			if car and car.PrimaryPart then
				car.PrimaryPart:ApplyImpulse(car.PrimaryPart.CFrame.LookVector * 8500 + Vector3.new(0, 3200, 0))
			end
		end)
	end
	-- Cuenca de refrigerante alienígena luminoso (estilo bioma military)
	createWaterPond(Vector3.new(-290, 0, 90), Vector3.new(130, 0.35, 100), false, arena, false, "military")
	createExplosiveBarrel(Vector3.new(0, 2.2, -260), arena, 1.3, Color3.fromRGB(160, 85, 255))
	createExplosiveBarrel(Vector3.new(0, 2.2, 260), arena, 1.3, Color3.fromRGB(160, 85, 255))
end

local function buildArena(arenaId: string)
	local cfg = Config.ARENAS[arenaId] or Config.ARENAS.GhostTown
	arenaToken += 1
	local myToken = arenaToken

	local old = Workspace:FindFirstChild("TestArena")
	if old then
		old:Destroy()
	end

	local matchState = ReplicatedStorage:FindFirstChild("MatchState")
	local currentArenaVal = matchState and matchState:FindFirstChild("CurrentArena") :: StringValue?
	if currentArenaVal then
		currentArenaVal.Value = cfg.Id
	end

	ArenaProps.ApplyAtmosphere(cfg.Id, cfg.ClockTime or 14)

	local arena = Instance.new("Folder")
	arena.Name = "TestArena"
	arena.Parent = Workspace

	-- Suelo extenso 2000x2000
	createBlock({
		Name = "ArenaFloor",
		Size = Vector3.new(Config.ARENA_SIZE, 2, Config.ARENA_SIZE),
		CFrame = CFrame.new(0, -1, 0),
		Color = cfg.FloorColor,
		Material = cfg.FloorMaterial,
		Parent = arena,
	})

	local biome = getBiomeForArena(cfg.Id)
	ArenaProps.BuildNaturalPerimeter(arena, biome, 900, cfg.Id == "GhostTown")
	ArenaProps.BuildTerrainFeatures(arena, biome, cfg.Id == "GhostTown")

	local builder = arenaBuilders[cfg.Id]
	if builder then
		builder(arena, myToken)
	end
end

buildArenaEvent.Event:Connect(function(arenaId: string)
	if typeof(arenaId) == "string" then
		buildArena(arenaId)
	end
end)

buildArena("GhostTown")
