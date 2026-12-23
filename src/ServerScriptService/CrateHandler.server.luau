local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local ProgressionConfig = require(Shared:WaitForChild("ProgressionConfig"))
local AudioBus = require(ServerScriptService:WaitForChild("AudioBus"))
local ProgressionService = require(ServerScriptService:WaitForChild("ProgressionService"))

local pickupFolder = Instance.new("Folder")
pickupFolder.Name = "Pickups"
pickupFolder.Parent = Workspace

type PickupType = "Repair" | "SpecialCrate" | "Interceptor" | "Rockets" | "Mortar" | "Cannon" | "Mines"

type PickupStyle = {
	Color: Color3,
	Label: string,
}

local STYLES: { [PickupType]: PickupStyle } = {
	Repair = {
		Color = Color3.fromRGB(115, 240, 255),
		Label = "+45 HP",
	},
	SpecialCrate = {
		Color = Color3.fromRGB(45, 255, 85),
		Label = "ESPECIAL +4",
	},
	Interceptor = {
		Color = Config.WEAPONS.CATALOG.Interceptor.Color,
		Label = "MISILES x" .. Config.WEAPONS.CATALOG.Interceptor.Ammo,
	},
	Rockets = {
		Color = Config.WEAPONS.CATALOG.Rockets.Color,
		Label = "COHETES x" .. Config.WEAPONS.CATALOG.Rockets.Ammo,
	},
	Mortar = {
		Color = Config.WEAPONS.CATALOG.Mortar.Color,
		Label = "MORTERO x" .. Config.WEAPONS.CATALOG.Mortar.Ammo,
	},
	Cannon = {
		Color = Config.WEAPONS.CATALOG.Cannon.Color,
		Label = "CAÑÓN x" .. Config.WEAPONS.CATALOG.Cannon.Ammo,
	},
	Mines = {
		Color = Config.WEAPONS.CATALOG.Mines.Color,
		Label = "MINAS x" .. Config.WEAPONS.CATALOG.Mines.Ammo,
	},
}

local activePads: { Part } = {}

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

local function giveWeaponToCar(car: Model, weaponId: string)
	local cfg = Config.WEAPONS.CATALOG[weaponId]
	if not cfg then
		return
	end

	local activeSlot = (car:GetAttribute("ActiveSlot") :: number?) or 1

	-- 1. Si ya tiene esta arma en algún slot, recargar munición
	for slot = 1, Config.WEAPONS.MAX_SLOTS do
		local w = car:GetAttribute("Slot" .. slot .. "Weapon")
		if w == weaponId then
			local curAmmo = (car:GetAttribute("Slot" .. slot .. "Ammo") :: number?) or 0
			car:SetAttribute("Slot" .. slot .. "Ammo", math.min(cfg.Ammo * 2, curAmmo + cfg.Ammo))
			return
		end
	end

	-- 2. Si hay un slot vacío, guardarla ahí y seleccionarlo
	for slot = 1, Config.WEAPONS.MAX_SLOTS do
		local w = car:GetAttribute("Slot" .. slot .. "Weapon")
		if not w or w == "" then
			car:SetAttribute("Slot" .. slot .. "Weapon", weaponId)
			car:SetAttribute("Slot" .. slot .. "Ammo", cfg.Ammo)
			car:SetAttribute("ActiveSlot", slot)
			return
		end
	end

	-- 3. Si los 3 slots están llenos, reemplazar el slot activo
	car:SetAttribute("Slot" .. activeSlot .. "Weapon", weaponId)
	car:SetAttribute("Slot" .. activeSlot .. "Ammo", cfg.Ammo)
end

local function addVisualPart(model: Model, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?, transparency: number?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.Plastic
	p.Shape = shape or Enum.PartType.Block
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = transparency or 0
	p:SetAttribute("OrigTransparency", p.Transparency)
	p.CFrame = offset
	p.Parent = model
	return p
end

local function buildPickupVisual(pickupType: PickupType, color: Color3, centerPos: Vector3): Model
	local visual = Instance.new("Model")
	visual.Name = "VisualModel"
	local root = addVisualPart(visual, Vector3.new(0.2, 0.2, 0.2), CFrame.new(centerPos), color, Enum.Material.SmoothPlastic, Enum.PartType.Block, 1)
	root.Name = "Pivot"
	visual.PrimaryPart = root

	local base = CFrame.new(centerPos)
	if pickupType == "Repair" then
		-- Cruz médica 3D verde/blanca flotante
		addVisualPart(visual, Vector3.new(3.2, 1.0, 1.0), base, Color3.fromRGB(90, 245, 130), Enum.Material.Neon)
		addVisualPart(visual, Vector3.new(1.0, 3.2, 1.0), base, Color3.fromRGB(90, 245, 130), Enum.Material.Neon)
		addVisualPart(visual, Vector3.new(3.6, 3.6, 0.5), base, Color3.fromRGB(240, 250, 245), Enum.Material.Glass, Enum.PartType.Cylinder, 0.65)
	elseif pickupType == "SpecialCrate" then
		-- Caja verde militar 3D con franjas doradas
		addVisualPart(visual, Vector3.new(3.2, 2.6, 3.2), base, Color3.fromRGB(40, 165, 65), Enum.Material.Metal)
		addVisualPart(visual, Vector3.new(3.4, 0.45, 3.4), base * CFrame.new(0, 0.7, 0), Color3.fromRGB(245, 215, 65), Enum.Material.Neon)
		addVisualPart(visual, Vector3.new(3.4, 0.45, 3.4), base * CFrame.new(0, -0.7, 0), Color3.fromRGB(245, 215, 65), Enum.Material.Neon)
	elseif pickupType == "Interceptor" then
		-- Misil 3D estilizado con aletas y punta amarilla
		addVisualPart(visual, Vector3.new(0.95, 0.95, 3.6), base * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(210, 215, 225), Enum.Material.Metal, Enum.PartType.Cylinder)
		addVisualPart(visual, Vector3.new(1.0, 1.0, 1.1), base * CFrame.new(0, 0, -2.0) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(255, 105, 55), Enum.Material.Neon, Enum.PartType.Cylinder)
		addVisualPart(visual, Vector3.new(2.2, 0.2, 1.0), base * CFrame.new(0, 0, 1.2), Color3.fromRGB(245, 200, 45))
		addVisualPart(visual, Vector3.new(0.2, 2.2, 1.0), base * CFrame.new(0, 0, 1.2), Color3.fromRGB(245, 200, 45))
	elseif pickupType == "Rockets" then
		-- Pod lanzacohetes 3D con 4 tubos
		addVisualPart(visual, Vector3.new(2.6, 2.0, 2.8), base, Color3.fromRGB(70, 75, 85), Enum.Material.Metal)
		for _, off in ipairs({ Vector3.new(-0.6, 0.45, -1.4), Vector3.new(0.6, 0.45, -1.4), Vector3.new(-0.6, -0.45, -1.4), Vector3.new(0.6, -0.45, -1.4) }) do
			addVisualPart(visual, Vector3.new(0.65, 0.65, 0.5), base * CFrame.new(off) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(255, 165, 45), Enum.Material.Neon, Enum.PartType.Cylinder)
		end
	elseif pickupType == "Mortar" then
		-- Proyectil de mortero 3D morado/plateado
		addVisualPart(visual, Vector3.new(1.8, 1.8, 3.2), base * CFrame.Angles(math.rad(25), 0, 0), Color3.fromRGB(165, 170, 185), Enum.Material.Metal, Enum.PartType.Cylinder)
		addVisualPart(visual, Vector3.new(2.0, 2.0, 0.7), base * CFrame.Angles(math.rad(25), 0, 0) * CFrame.new(0, 0, -1.4), Color3.fromRGB(190, 95, 255), Enum.Material.Neon, Enum.PartType.Cylinder)
	elseif pickupType == "Cannon" then
		-- Cañón pesado 3D con boca brillante celeste
		addVisualPart(visual, Vector3.new(1.6, 1.4, 2.4), base, Color3.fromRGB(75, 85, 105), Enum.Material.Metal)
		addVisualPart(visual, Vector3.new(0.85, 0.85, 2.8), base * CFrame.new(0, 0.1, -1.8), Color3.fromRGB(35, 38, 45), Enum.Material.Metal)
		addVisualPart(visual, Vector3.new(1.0, 1.0, 0.55), base * CFrame.new(0, 0.1, -3.2), Color3.fromRGB(85, 195, 255), Enum.Material.Neon)
	else -- Mines
		-- Mina terrestre 3D con púas y núcleo ámbar
		addVisualPart(visual, Vector3.new(0.9, 3.0, 3.0), base * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(55, 58, 65), Enum.Material.Metal, Enum.PartType.Cylinder)
		addVisualPart(visual, Vector3.new(1.1, 1.3, 1.3), base * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 195, 45), Enum.Material.Neon, Enum.PartType.Cylinder)
		for a = 0, 3 do
			local ang = math.rad(a * 90)
			addVisualPart(visual, Vector3.new(0.45, 0.45, 3.8), base * CFrame.Angles(0, ang, 0), Color3.fromRGB(210, 215, 220), Enum.Material.Metal)
		end
	end

	return visual
end

local function setVisualVisible(visual: Model, ring: Part, visible: boolean)
	ring.Transparency = if visible then 0.35 else 1
	for _, desc in ipairs(visual:GetDescendants()) do
		if desc:IsA("BasePart") then
			if visible then
				desc.Transparency = (desc:GetAttribute("OrigTransparency") :: number?) or 0
			else
				desc.Transparency = 1
			end
		end
	end
end

local function createPickup(pickupType: PickupType, position: Vector3)
	local style = STYLES[pickupType]

	local pad = Instance.new("Part")
	pad.Name = "Pickup_" .. pickupType
	pad.Size = Vector3.new(6.0, 6.0, 6.0)
	pad.CFrame = CFrame.new(position)
	pad.Anchored = true
	pad.CanCollide = false
	pad.Transparency = 1
	pad:SetAttribute("PickupType", pickupType)
	pad:SetAttribute("Available", true)
	pad:SetAttribute("BaseY", position.Y)
	pad:SetAttribute("OrigX", position.X)
	pad:SetAttribute("OrigZ", position.Z)
	pad.Parent = pickupFolder

	-- Anillo luminoso en el suelo para marcar el checkpoint
	local baseRing = Instance.new("Part")
	baseRing.Name = "BaseRing"
	baseRing.Shape = Enum.PartType.Cylinder
	baseRing.Size = Vector3.new(0.25, 6.5, 6.5)
	baseRing.CFrame = CFrame.new(position.X, math.max(0.2, position.Y - 3.2), position.Z) * CFrame.Angles(0, 0, math.rad(90))
	baseRing.Anchored = true
	baseRing.CanCollide = false
	baseRing.CanQuery = false
	baseRing.CanTouch = false
	baseRing.Material = Enum.Material.Neon
	baseRing.Color = style.Color
	baseRing.Transparency = 0.35
	baseRing.Parent = pad

	-- Modelo 3D giratorio de arma/reparación
	local visualModel = buildPickupVisual(pickupType, style.Color, position)
	visualModel.Parent = pad

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "LabelGui"
	billboard.Size = UDim2.new(0, 128, 0, 28)
	billboard.StudsOffset = Vector3.new(0, 4.8, 0)
	billboard.AlwaysOnTop = true
	billboard.Adornee = pad
	billboard.Parent = pad

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(15, 18, 24)
	label.BackgroundTransparency = 0.25
	label.TextColor3 = style.Color
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Text = style.Label
	label.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 5)
	corner.Parent = label

	pad.Touched:Connect(function(hit: BasePart)
		if not pad:GetAttribute("Available") then
			return
		end
		local car = findVehicleModel(hit)
		if not car or car:GetAttribute("Destroyed") then
			return
		end
		if car:GetAttribute("IsBot") and pickupType == "SpecialCrate" then
			return
		end

		local consumed = false
		if pickupType == "Repair" then
			local hp = (car:GetAttribute("Health") :: number?) or Config.VEHICLE.MAX_HEALTH
			local maxHp = (car:GetAttribute("MaxHealth") :: number?) or Config.VEHICLE.MAX_HEALTH
			if hp < maxHp then
				car:SetAttribute("Health", math.min(maxHp, hp + Config.WEAPONS.REPAIR_AMOUNT))
				consumed = true
			end
		elseif pickupType == "SpecialCrate" then
			local cur = (car:GetAttribute("ExclusiveSpecialAmmo") :: number?) or 0
			car:SetAttribute("ExclusiveSpecialAmmo", math.min(8, cur + 4))
			consumed = true
		else
			giveWeaponToCar(car, pickupType)
			consumed = true
		end

		if consumed then
			if not car:GetAttribute("IsBot") then
				local ownerName = car:GetAttribute("OwnerName") :: string?
				local ownerPlayer = if ownerName then Players:FindFirstChild(ownerName) else nil
				if ownerPlayer then
					ProgressionService.RecordEvent(ownerPlayer, "Pickups", 1)
				end
			end
			local sfxKey = if pickupType == "Repair"
				then "PickupRepair"
				elseif pickupType == "SpecialCrate" then "PickupSpecial"
				else "PickupWeapon"
			AudioBus.Emit(sfxKey, pad.Position)
			pad:SetAttribute("Available", false)
			setVisualVisible(visualModel, baseRing, false)
			billboard.Enabled = false

			task.delay(Config.WEAPONS.PICKUP_RESPAWN, function()
				if pad.Parent then
					pad:SetAttribute("Available", true)
					setVisualVisible(visualModel, baseRing, true)
					billboard.Enabled = true
				end
			end)
		end
	end)

	table.insert(activePads, pad)
end

-- Distribuir armas estándar, reparaciones y cajas verdes por toda la arena amplia (2000x2000)
local spawnLayout: { { Type: PickupType, Pos: Vector3 } } = {
	{ Type = "SpecialCrate", Pos = Vector3.new(0, 6, 0) },
	{ Type = "SpecialCrate", Pos = Vector3.new(-460, 6, -420) },
	{ Type = "SpecialCrate", Pos = Vector3.new(460, 6, 420) },
	{ Type = "SpecialCrate", Pos = Vector3.new(0, 6, -640) },
	{ Type = "Interceptor", Pos = Vector3.new(-260, 6, -90) },
	{ Type = "Interceptor", Pos = Vector3.new(340, 6, 260) },
	{ Type = "Interceptor", Pos = Vector3.new(-580, 6, 180) },
	{ Type = "Rockets", Pos = Vector3.new(260, 6, -90) },
	{ Type = "Rockets", Pos = Vector3.new(-340, 6, 280) },
	{ Type = "Rockets", Pos = Vector3.new(580, 6, -180) },
	{ Type = "Mortar", Pos = Vector3.new(0, 6, -340) },
	{ Type = "Mortar", Pos = Vector3.new(-480, 6, 120) },
	{ Type = "Mortar", Pos = Vector3.new(420, 6, -440) },
	{ Type = "Cannon", Pos = Vector3.new(0, 6, 340) },
	{ Type = "Cannon", Pos = Vector3.new(480, 6, -120) },
	{ Type = "Cannon", Pos = Vector3.new(-420, 6, 440) },
	{ Type = "Mines", Pos = Vector3.new(-220, 6, -490) },
	{ Type = "Mines", Pos = Vector3.new(220, 6, 490) },
	{ Type = "Repair", Pos = Vector3.new(-410, 6, -160) },
	{ Type = "Repair", Pos = Vector3.new(410, 6, 160) },
	{ Type = "Repair", Pos = Vector3.new(0, 6, 620) },
	{ Type = "Repair", Pos = Vector3.new(0, 6, -220) },
}

for _, item in ipairs(spawnLayout) do
	createPickup(item.Type, item.Pos)
end

local UNREACHABLE_NAME_PATTERNS = {
	"Saucer", "DamWall", "DamRoadTop", "Roof", "Tunnel", "Tree", "Pine", "Cactus",
	"Derrick", "Radar", "Hangar", "Airliner", "Fountain", "Hotel", "Casino",
	"Barn", "Lodge", "Western", "RockOutcrop", "Tank", "Hopper", "Lift",
	"WaterTower", "HalfPipe", "Gondola", "Windmill", "HayBale", "Fuselage",
	"StoneArch", "Geyser", "Pumpjack", "PipeBridge", "WelcomeArch", "Palm",
	"Pylon", "Spillway", "Excavator", "BucketWheel", "Container", "CryoPod",
	"Hoodoo", "Bunker", "Crystal", "Turbine", "Pipeline", "Outcrop", "Tombstone",
	"Irrigation", "Silo",
}

local function isInvalidPickupHit(hit: RaycastResult, arena: Instance, arenaId: string): boolean
	if hit.Position.Y > 19.5 or hit.Normal.Y < 0.85 then
		return true
	end
	if arenaId == "GhostTown" and math.abs(hit.Position.Z) < 22 then
		return true
	end
	local current: Instance? = hit.Instance
	while current and current ~= arena and current ~= Workspace do
		if CollectionService:HasTag(current, "ExplosiveBarrel") or CollectionService:HasTag(current, "DestructibleStructure") then
			return true
		end
		local name = current.Name
		for _, pat in ipairs(UNREACHABLE_NAME_PATTERNS) do
			if string.find(name, pat, 1, true) then
				return true
			end
		end
		current = current.Parent
	end
	return false
end

local function findSafePickupSpot(origX: number, origZ: number, arena: Instance, arenaId: string, rayParams: RaycastParams): (number, number, number)
	local hit = Workspace:Raycast(Vector3.new(origX, 95, origZ), Vector3.new(0, -110, 0), rayParams)
	if hit and not isInvalidPickupHit(hit, arena, arenaId) then
		return origX, hit.Position.Y, origZ
	end

	local radii = { 28, 52, 78, 108 }
	for _, r in ipairs(radii) do
		for dir = 0, 7 do
			local ang = dir * (math.pi / 4)
			local cx = origX + math.cos(ang) * r
			local cz = origZ + math.sin(ang) * r
			if arenaId == "GhostTown" and math.abs(cz) < 22 then
				continue
			end
			local testHit = Workspace:Raycast(Vector3.new(cx, 95, cz), Vector3.new(0, -110, 0), rayParams)
			if testHit and not isInvalidPickupHit(testHit, arena, arenaId) then
				return cx, testHit.Position.Y, cz
			end
		end
	end

	local safeZ = if arenaId == "GhostTown" and math.abs(origZ) < 22 then 48 else origZ
	return origX, 0, safeZ
end

local function snapPickupsToGround()
	task.wait(0.15)
	local arena = Workspace:FindFirstChild("TestArena")
	if not arena then
		return
	end
	local matchState = ReplicatedStorage:FindFirstChild("MatchState")
	local currentArenaVal = matchState and matchState:FindFirstChild("CurrentArena") :: StringValue?
	local arenaId = if currentArenaVal then currentArenaVal.Value else ""

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = { arena }
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true

	for _, pad in ipairs(activePads) do
		if pad.Parent then
			local origX = (pad:GetAttribute("OrigX") :: number?) or pad.Position.X
			local origZ = (pad:GetAttribute("OrigZ") :: number?) or pad.Position.Z
			local chosenX, groundY, chosenZ = findSafePickupSpot(origX, origZ, arena, arenaId, rayParams)
			local newY = groundY + 4.8
			pad:SetAttribute("BaseY", newY)
			pad.Position = Vector3.new(chosenX, newY, chosenZ)
			local ring = pad:FindFirstChild("BaseRing")
			if ring and ring:IsA("BasePart") then
				ring.CFrame = CFrame.new(chosenX, groundY + 0.18, chosenZ) * CFrame.Angles(0, 0, math.rad(90))
			end
			local visual = pad:FindFirstChild("VisualModel")
			if visual and visual:IsA("Model") then
				visual:PivotTo(CFrame.new(chosenX, newY, chosenZ))
			end
		end
	end
end

Workspace.ChildAdded:Connect(function(child: Instance)
	if child.Name == "TestArena" then
		snapPickupsToGround()
	end
end)
task.spawn(snapPickupsToGround)

-- Animación de giro y flotación de los modelos 3D de armas + Monedas Radiactivas raras
local rareRadCoins: { { Pad: Part, Model: Model, BaseY: number, ExpiresAt: number } } = {}

local RARE_COIN_SPOTS = {
	Vector2.new(-380, -340),
	Vector2.new(380, -340),
	Vector2.new(-380, 340),
	Vector2.new(380, 340),
	Vector2.new(-620, 40),
	Vector2.new(620, -40),
	Vector2.new(45, -560),
	Vector2.new(-45, 560),
	Vector2.new(-185, 290),
	Vector2.new(185, -290),
}

local function trySpawnRareRadCoin()
	local matchState = ReplicatedStorage:FindFirstChild("MatchState")
	local phaseVal = matchState and matchState:FindFirstChild("Phase") :: StringValue?
	if not phaseVal or phaseVal.Value ~= "EnPartida" then
		return
	end
	if #rareRadCoins >= 2 then
		return
	end
	-- Probabilidad baja (28% cada 20s) estilo diamantes raros de 99 Noches
	if math.random() > 0.28 then
		return
	end

	local arena = Workspace:FindFirstChild("TestArena")
	if not arena then
		return
	end
	local currentArenaVal = matchState and matchState:FindFirstChild("CurrentArena") :: StringValue?
	local arenaId = if currentArenaVal then currentArenaVal.Value else ""

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = { arena }
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true

	local candidate = RARE_COIN_SPOTS[math.random(1, #RARE_COIN_SPOTS)]
	local cx, groundY, cz = findSafePickupSpot(candidate.X, candidate.Y, arena, arenaId, rayParams)
	local spawnPos = Vector3.new(cx, groundY + 4.4, cz)

	local pad = Instance.new("Part")
	pad.Name = "RareRadCoinPad"
	pad.Size = Vector3.new(7, 7, 7)
	pad.Position = spawnPos
	pad.Anchored = true
	pad.CanCollide = false
	pad.Transparency = 1
	pad.Parent = pickupFolder

	local ring = Instance.new("Part")
	ring.Name = "RadBaseRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.25, 6.2, 6.2)
	ring.CFrame = CFrame.new(cx, groundY + 0.2, cz) * CFrame.Angles(0, 0, math.rad(90))
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(185, 250, 45)
	ring.Transparency = 0.35
	ring.Parent = pad

	local coinModel = ProgressionConfig.Build3DRadCoinModel(spawnPos, 1.05)
	coinModel.Parent = pad

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 145, 0, 26)
	bb.StudsOffset = Vector3.new(0, 4.6, 0)
	bb.MaxDistance = 260
	bb.AlwaysOnTop = false
	bb.Adornee = pad
	bb.Parent = pad

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(18, 24, 16)
	lbl.BackgroundTransparency = 0.2
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextColor3 = Color3.fromRGB(195, 255, 52)
	lbl.TextScaled = true
	lbl.Text = "MONEDA RAD"
	lbl.Parent = bb
	local lc = Instance.new("UICorner")
	lc.CornerRadius = UDim.new(0, 5)
	lc.Parent = lbl

	local entry = {
		Pad = pad,
		Model = coinModel,
		BaseY = spawnPos.Y,
		ExpiresAt = os.clock() + 38,
	}
	table.insert(rareRadCoins, entry)

	local collected = false
	pad.Touched:Connect(function(hit: BasePart)
		if collected then
			return
		end
		local car = findVehicleModel(hit)
		if not car or car:GetAttribute("Destroyed") or car:GetAttribute("IsBot") then
			return
		end
		local ownerName = car:GetAttribute("OwnerName") :: string?
		local ownerPlayer = if ownerName then Players:FindFirstChild(ownerName) else nil
		if not ownerPlayer then
			return
		end
		collected = true
		local reward = math.random(3, 5)
		AudioBus.Emit("PickupRadCoin", pad.Position)
		ProgressionService.AddCoins(ownerPlayer, reward, "Hallazgo en la Arena")
		local idx = table.find(rareRadCoins, entry)
		if idx then
			table.remove(rareRadCoins, idx)
		end
		pad:Destroy()
	end)
end

task.spawn(function()
	while true do
		task.wait(20)
		trySpawnRareRadCoin()
	end
end)

RunService.Heartbeat:Connect(function()
	local t = os.clock()
	for i, pad in ipairs(activePads) do
		if pad.Parent and pad:GetAttribute("Available") then
			local baseY = (pad:GetAttribute("BaseY") :: number?) or 4.5
			local bob = math.sin(t * 2.5 + i) * 0.65
			local visual = pad:FindFirstChild("VisualModel")
			if visual and visual:IsA("Model") then
				visual:PivotTo(CFrame.new(pad.Position.X, baseY + bob, pad.Position.Z) * CFrame.Angles(0, t * 2.1, math.rad(14)))
			end
		end
	end

	for idx = #rareRadCoins, 1, -1 do
		local rc = rareRadCoins[idx]
		if not rc.Pad.Parent or t >= rc.ExpiresAt then
			if rc.Pad.Parent then
				rc.Pad:Destroy()
			end
			table.remove(rareRadCoins, idx)
		elseif rc.Model.Parent then
			local bob = math.sin(t * 3.0 + idx) * 0.6
			rc.Model:PivotTo(CFrame.new(rc.Pad.Position.X, rc.BaseY + bob, rc.Pad.Position.Z) * CFrame.Angles(0, t * 2.8, 0))
		end
	end
end)
