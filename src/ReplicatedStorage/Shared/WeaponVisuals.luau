local Config = require(script.Parent:WaitForChild("Config"))
local WeaponVisuals = {}
local currentScale = Config.VEHICLE.SCALE or 1.35

local function getMountOffset(chassis: BasePart, attName: string, fallback: Vector3): Vector3
	local att = chassis:FindFirstChild(attName)
	if att and att:IsA("Attachment") then
		return att.Position
	end
	return fallback * currentScale
end

local function addPartAt(parent: Instance, chassis: BasePart, name: string, size: Vector3, localCFrame: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.Plastic
	p.Shape = shape or Enum.PartType.Block
	p.TopSurface = Enum.SurfaceType.Studs
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.Massless = true
	p.CFrame = chassis.CFrame * localCFrame
	p.Parent = parent

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = chassis
	weld.Part1 = p
	weld.Parent = p
	return p
end

local function addLegoPart(parent: Instance, chassis: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	return addPartAt(parent, chassis, name, size * currentScale, CFrame.new(offset.Position * currentScale) * (offset - offset.Position), color, material, shape)
end

local function buildRocketsPod(folder: Instance, chassis: BasePart)
	local base = getMountOffset(chassis, "FrontMount", Vector3.new(0, 1.8, -6.2))
	local s = if chassis.Parent and chassis.Parent:FindFirstChild("Body") then 0.85 else currentScale
	addPartAt(folder, chassis, "RocketsPodBase", Vector3.new(2.6, 1.5, 1.8) * s, CFrame.new(base + Vector3.new(0, 0.5 * s, 0)), Color3.fromRGB(75, 78, 84))
	for row = 0, 1 do
		for col = -1, 1 do
			addPartAt(folder, chassis, "RocketTube", Vector3.new(0.55, 0.55, 1.9) * s, CFrame.new(base + Vector3.new(col * 0.72 * s, (0.2 + row * 0.7) * s, -0.1 * s)), Color3.fromRGB(25, 25, 28))
		end
	end
end

local function buildInterceptorRack(folder: Instance, chassis: BasePart)
	local base = getMountOffset(chassis, "RightSideMount", Vector3.new(4.7, 1.2, 2.0))
	local s = if chassis.Parent and chassis.Parent:FindFirstChild("Body") then 0.75 else currentScale
	addPartAt(folder, chassis, "MissileRack", Vector3.new(0.5, 1.4, 2.4) * s, CFrame.new(base), Color3.fromRGB(245, 200, 45))
	for _, mOff in ipairs({ Vector3.new(0.45, 0.35, 0), Vector3.new(0.45, -0.35, 0.4), Vector3.new(0.45, -0.35, -0.4) }) do
		local pos = base + mOff * s
		addPartAt(folder, chassis, "MissileBody", Vector3.new(0.6, 0.6, 2.3) * s, CFrame.new(pos) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(165, 170, 175), Enum.Material.Plastic, Enum.PartType.Cylinder)
		addPartAt(folder, chassis, "MissileTip", Vector3.new(0.62, 0.62, 0.8) * s, CFrame.new(pos + Vector3.new(0, 0, -1.3 * s)) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(245, 200, 45), Enum.Material.Plastic, Enum.PartType.Cylinder)
	end
end

local function buildBruiserCannon(folder: Instance, chassis: BasePart)
	local base = getMountOffset(chassis, "RoofMount", Vector3.new(0, 3.6, 1.0))
	local s = if chassis.Parent and chassis.Parent:FindFirstChild("Body") then 0.8 else currentScale
	addPartAt(folder, chassis, "CannonMount", Vector3.new(1.6, 0.8, 1.6) * s, CFrame.new(base + Vector3.new(0, 0.35 * s, 0)), Color3.fromRGB(130, 134, 140))
	addPartAt(folder, chassis, "CannonHead", Vector3.new(2.0, 1.0, 2.8) * s, CFrame.new(base + Vector3.new(0, 1.0 * s, -0.1 * s)), Color3.fromRGB(245, 200, 45))
	addPartAt(folder, chassis, "CannonTop", Vector3.new(1.6, 0.45, 2.0) * s, CFrame.new(base + Vector3.new(0, 1.65 * s, 0.2 * s)), Color3.fromRGB(210, 214, 220))
	addPartAt(folder, chassis, "CannonBarrel", Vector3.new(0.42, 0.42, 4.2) * s, CFrame.new(base + Vector3.new(0, 1.0 * s, -3.2 * s)), Color3.fromRGB(25, 25, 28))
	addPartAt(folder, chassis, "CannonMuzzle", Vector3.new(0.75, 0.75, 0.55) * s, CFrame.new(base + Vector3.new(0, 1.0 * s, -5.3 * s)), Color3.fromRGB(245, 200, 45))
end

local function buildMortarLauncher(folder: Instance, chassis: BasePart)
	local base = getMountOffset(chassis, "LeftSideMount", Vector3.new(-5.2, 1.7, 0.5))
	local s = if chassis.Parent and chassis.Parent:FindFirstChild("Body") then 0.75 else currentScale
	addPartAt(folder, chassis, "MortarDrum", Vector3.new(1.7, 1.7, 2.8) * s, CFrame.new(base + Vector3.new(-0.4 * s, 0.2 * s, 0)) * CFrame.Angles(math.rad(20), 0, 0), Color3.fromRGB(165, 170, 175), Enum.Material.Plastic, Enum.PartType.Cylinder)
	addPartAt(folder, chassis, "MortarRing", Vector3.new(1.9, 1.9, 0.55) * s, CFrame.new(base + Vector3.new(-0.4 * s, 0.65 * s, -1.1 * s)) * CFrame.Angles(math.rad(20), 0, 0), Color3.fromRGB(245, 200, 45), Enum.Material.Plastic, Enum.PartType.Cylinder)
end

local function buildMinesDispenser(folder: Instance, chassis: BasePart)
	local base = getMountOffset(chassis, "RearMount", Vector3.new(0, 0.6, 7.8))
	local s = if chassis.Parent and chassis.Parent:FindFirstChild("Body") then 0.8 else currentScale
	addPartAt(folder, chassis, "MineTray", Vector3.new(2.8, 0.65, 1.7) * s, CFrame.new(base), Color3.fromRGB(245, 200, 45))
	addPartAt(folder, chassis, "MineDisc", Vector3.new(0.45, 1.4, 1.4) * s, CFrame.new(base + Vector3.new(0, 0.35 * s, 0.1 * s)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(170, 175, 180), Enum.Material.Plastic, Enum.PartType.Cylinder)
end

local function buildExclusiveMount(folder: Instance, chassis: BasePart)
	local base = getMountOffset(chassis, "FrontMount", Vector3.new(-1.5, 2.1, -3.5))
	local s = if chassis.Parent and chassis.Parent:FindFirstChild("Body") then 0.8 else currentScale
	local offset = if chassis.Parent and chassis.Parent:FindFirstChild("Body") then base + Vector3.new(-1.0 * s, -0.35 * s, 0.4 * s) else base
	addPartAt(folder, chassis, "ExclusiveBarrel", Vector3.new(0.85, 0.85, 2.6) * s, CFrame.new(offset), Color3.fromRGB(165, 170, 175))
	addPartAt(folder, chassis, "ExclusiveCore", Vector3.new(1.0, 1.0, 0.65) * s, CFrame.new(offset + Vector3.new(0, 0, -1.2 * s)), Color3.fromRGB(65, 225, 255), Enum.Material.Neon)
end

function WeaponVisuals.Refresh(car: Model)
	local chassis = car.PrimaryPart
	if not chassis then
		return
	end
	currentScale = (car:GetAttribute("VehicleScale") :: number?) or Config.VEHICLE.SCALE or 1.35

	local old = car:FindFirstChild("MountedWeapons")
	if old then
		old:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "MountedWeapons"
	folder.Parent = car

	local equipped: { [string]: boolean } = {}
	for slot = 1, 3 do
		local wId = car:GetAttribute("Slot" .. slot .. "Weapon") :: string?
		local ammo = (car:GetAttribute("Slot" .. slot .. "Ammo") :: number?) or 0
		if wId and ammo > 0 then
			equipped[wId] = true
		end
	end

	if equipped.Rockets then
		buildRocketsPod(folder, chassis)
	end
	if equipped.Interceptor then
		buildInterceptorRack(folder, chassis)
	end
	if equipped.Cannon then
		buildBruiserCannon(folder, chassis)
	end
	if equipped.Mortar then
		buildMortarLauncher(folder, chassis)
	end
	if equipped.Mines then
		buildMinesDispenser(folder, chassis)
	end

	local exAmmo = (car:GetAttribute("ExclusiveSpecialAmmo") :: number?) or 0
	if exAmmo > 0 then
		buildExclusiveMount(folder, chassis)
	end
end

return WeaponVisuals
