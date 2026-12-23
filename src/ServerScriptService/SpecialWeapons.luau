local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local AudioBus = require(ServerScriptService:WaitForChild("AudioBus"))

local SpecialWeapons = {}

export type CombatContext = {
	ShooterCar: Model,
	Character: Model,
	Player: Player,
	MuzzlePos: Vector3,
	AimDir: Vector3,
	ApplyDamage: (targetCar: Model, amount: number, attacker: Player?) -> (),
	ExplodeAt: (pos: Vector3, radius: number, damage: number, ignoreCar: Model?, attacker: Player?, knockback: number?) -> (),
	FindNearestEnemy: (shooterCar: Model, origin: Vector3, forward: Vector3) -> Model?,
	SpawnProjectile: (opts: { [string]: any }) -> (),
	BulletEffect: RemoteEvent,
}

local function spawnBeam(startPos: Vector3, endPos: Vector3, color: Color3, thickness: number, duration: number)
	local dist = (endPos - startPos).Magnitude
	if dist < 0.1 then
		return
	end
	local beam = Instance.new("Part")
	beam.Name = "SpecialBeam"
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.Material = Enum.Material.Neon
	beam.Color = color
	beam.Size = Vector3.new(thickness, thickness, dist)
	beam.CFrame = CFrame.lookAt(startPos, endPos) * CFrame.new(0, 0, -dist / 2)
	beam.Parent = Workspace
	Debris:AddItem(beam, duration)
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

local function raycastBeam(ctx: CombatContext, origin: Vector3, dir: Vector3, range: number, damage: number, color: Color3, thickness: number, duration: number, explodeRadius: number?)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { ctx.ShooterCar, ctx.Character }

	local res = Workspace:Raycast(origin, dir * range, rayParams)
	local endPos = if res then res.Position else origin + dir * range
	spawnBeam(origin, endPos, color, thickness, duration)

	if res and res.Instance then
		if res.Instance:GetAttribute("IsExplosiveBarrel") then
			res.Instance:SetAttribute("Detonated", true)
		end
		local target = findVehicleModel(res.Instance)
		if target and target ~= ctx.ShooterCar then
			ctx.ApplyDamage(target, damage, ctx.Player)
		end
		if explodeRadius and explodeRadius > 0 then
			ctx.ExplodeAt(endPos, explodeRadius, damage * 0.4, ctx.ShooterCar, ctx.Player, 0)
		end
	end
end

local handlers: { [string]: (ctx: CombatContext) -> () } = {}

-- 1. Rattler (Chassey Blue) - Gridlock: Inmoviliza al rival
handlers.Rattler = function(ctx)
	local startPos = ctx.MuzzlePos
	AudioBus.Emit("Special_Rattler", startPos)
	local dir = ctx.AimDir
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { ctx.ShooterCar, ctx.Character }

	local res = Workspace:Raycast(startPos, dir * 180, rayParams)
	local endPos = if res then res.Position else startPos + dir * 180
	spawnBeam(startPos, endPos, Color3.fromRGB(45, 210, 255), 0.7, 0.25)

	if res and res.Instance then
		local target = findVehicleModel(res.Instance)
		if target and target ~= ctx.ShooterCar and target.PrimaryPart then
			ctx.ApplyDamage(target, 30, ctx.Player)
			local tChassis = target.PrimaryPart
			local origColor = tChassis.Color
			tChassis.Anchored = true
			tChassis.Color = Color3.fromRGB(90, 225, 255)
			task.delay(2.5, function()
				if tChassis.Parent then
					tChassis.Anchored = false
					if not target:GetAttribute("Destroyed") then
						tChassis.Color = origColor
					end
				end
			end)
		end
	end
end

-- 2. Clydesdale (Slick Clyde) - Lightning Bolt: Rayo eléctrico de largo alcance
handlers.Clydesdale = function(ctx)
	AudioBus.Emit("Special_Clydesdale", ctx.MuzzlePos)
	raycastBeam(ctx, ctx.MuzzlePos, ctx.AimDir, 240, 48, Color3.fromRGB(160, 225, 255), 0.65, 0.22, 8)
end

-- 3. Strider (Sheila) - Tantrum Gun: Ametralladora pesada de altísima cadencia
handlers.Strider = function(ctx)
	task.spawn(function()
		for i = 1, 12 do
			if not ctx.ShooterCar.Parent or not ctx.ShooterCar.PrimaryPart or ctx.ShooterCar:GetAttribute("Destroyed") then
				break
			end
			local c = ctx.ShooterCar.PrimaryPart
			local scale = (ctx.ShooterCar:GetAttribute("VehicleScale") :: number?) or 1.35
			local mounted = ctx.ShooterCar:FindFirstChild("MountedWeapons")
			local core = mounted and mounted:FindFirstChild("ExclusiveCore") :: BasePart?
			local startPos = if core then core.Position else c.Position + Vector3.new(0, 2.0 * scale, 0) + c.CFrame.LookVector * (5.5 * scale)
			local spread = Vector3.new((math.random() - 0.5) * 0.05, (math.random() - 0.5) * 0.02, (math.random() - 0.5) * 0.05)
			local dir = (c.CFrame.LookVector + spread).Unit
			AudioBus.Emit("Special_StriderShot", startPos)
			raycastBeam(ctx, startPos, dir, 210, 7, Color3.fromRGB(255, 115, 175), 0.25, 0.08)
			task.wait(0.07)
		end
	end)
end

-- 4. Jefferson (John Torque) - Bass Quake: Onda expansiva sónica alrededor del auto
handlers.Jefferson = function(ctx)
	local chassis = ctx.ShooterCar.PrimaryPart :: BasePart
	local pos = chassis.Position
	AudioBus.Emit("Special_Jefferson", pos)

	local ring = Instance.new("Part")
	ring.Name = "BassQuakeRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(1.2, 12, 12)
	ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(175, 75, 255)
	ring.Transparency = 0.25
	ring.Parent = Workspace

	task.spawn(function()
		for step = 1, 10 do
			if not ring.Parent then
				break
			end
			local s = 12 + step * 5.5
			ring.Size = Vector3.new(1.2, s, s)
			ring.Transparency = 0.25 + step * 0.07
			task.wait(0.03)
		end
		ring:Destroy()
	end)

	ctx.ExplodeAt(pos, 34, 45, ctx.ShooterCar, ctx.Player, 15000)
end

-- Helper para crear piezas 3D ligeras ancladas al Model (movidas en bloque con Model:PivotTo sin costo físico)
local function addModelPart(
	parentModel: Model,
	root: BasePart,
	name: string,
	shape: Enum.PartType,
	size: Vector3,
	localCF: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = material
	p.Transparency = transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CFrame = root.CFrame * localCF
	p.Parent = parentModel
	return p
end

local function buildMiniFlyingSaucer(initialPos: Vector3): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = "InvasionSaucer"

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = CFrame.new(initialPos)
	root.Parent = model
	model.PrimaryPart = root

	-- Disco metálico principal y anillos escalonados de platillo clásico
	local cylUp = CFrame.Angles(0, 0, math.rad(90))
	addModelPart(model, root, "MainDisc", Enum.PartType.Cylinder, Vector3.new(0.68, 6.6, 6.6), cylUp, Color3.fromRGB(172, 182, 198), Enum.Material.Metal)
	addModelPart(model, root, "OuterRim", Enum.PartType.Cylinder, Vector3.new(0.28, 7.1, 7.1), cylUp, Color3.fromRGB(115, 126, 142), Enum.Material.Metal)
	addModelPart(model, root, "UpperCollar", Enum.PartType.Cylinder, Vector3.new(0.95, 4.3, 4.3), CFrame.new(0, 0.24, 0) * cylUp, Color3.fromRGB(84, 94, 110), Enum.Material.Metal)
	addModelPart(model, root, "LowerDish", Enum.PartType.Cylinder, Vector3.new(0.85, 3.3, 3.3), CFrame.new(0, -0.34, 0) * cylUp, Color3.fromRGB(72, 80, 94), Enum.Material.Metal)

	-- Núcleo inferior emisor de rayos láser
	local core = addModelPart(model, root, "TractorCore", Enum.PartType.Ball, Vector3.new(1.7, 0.95, 1.7), CFrame.new(0, -0.62, 0), Color3.fromRGB(75, 255, 130), Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(85, 255, 135)
	light.Range = 14
	light.Brightness = 1.8
	light.Parent = core

	-- Cúpula de cristal con mini piloto alienígena dentro
	addModelPart(model, root, "AlienHead", Enum.PartType.Ball, Vector3.new(0.95, 1.15, 0.95), CFrame.new(0, 1.02, 0), Color3.fromRGB(105, 235, 85), Enum.Material.SmoothPlastic)
	addModelPart(model, root, "AlienEyeL", Enum.PartType.Ball, Vector3.new(0.26, 0.36, 0.22), CFrame.new(-0.23, 1.10, -0.38), Color3.fromRGB(15, 18, 22), Enum.Material.SmoothPlastic)
	addModelPart(model, root, "AlienEyeR", Enum.PartType.Ball, Vector3.new(0.26, 0.36, 0.22), CFrame.new(0.23, 1.10, -0.38), Color3.fromRGB(15, 18, 22), Enum.Material.SmoothPlastic)
	addModelPart(model, root, "GlassDome", Enum.PartType.Ball, Vector3.new(2.95, 2.55, 2.95), CFrame.new(0, 0.72, 0), Color3.fromRGB(135, 245, 255), Enum.Material.Glass, 0.34)

	-- Anillo de 6 luces perimetrales estilo OVNI
	for idx = 0, 5 do
		local ang = math.rad(idx * 60)
		local rimColor = if idx % 2 == 0 then Color3.fromRGB(85, 255, 130) else Color3.fromRGB(65, 225, 255)
		local lPos = CFrame.new(math.cos(ang) * 3.25, 0.05, math.sin(ang) * 3.25)
		addModelPart(model, root, "RimLight" .. idx, Enum.PartType.Ball, Vector3.new(0.56, 0.44, 0.56), lPos, rimColor, Enum.Material.Neon)
	end

	model.Parent = Workspace
	return model, core
end

-- 5. Van (Dave) - Invasion: Invoca mini platillos voladores 3D que orbitan la Van y atacan con láser
handlers.Van = function(ctx)
	local chassis = ctx.ShooterCar.PrimaryPart :: BasePart
	AudioBus.Emit("Special_VanDeploy", chassis.Position)

	for ufoIdx, side in ipairs({ -7.5, 7.5 }) do
		local initPos = (chassis.CFrame * CFrame.new(side, 11, -1.5)).Position
		local ufoModel, ufoCore = buildMiniFlyingSaucer(initPos)
		local spawnedAt = os.clock()
		local duration = 5.4
		local lastLaserAt = spawnedAt + (ufoIdx - 1) * 0.25
		local phaseOffset = (ufoIdx - 1) * math.pi
		local conn: RBXScriptConnection

		conn = RunService.Heartbeat:Connect(function()
			local now = os.clock()
			local elapsed = now - spawnedAt
			if elapsed >= duration or not ufoModel.Parent or not ctx.ShooterCar.Parent or ctx.ShooterCar:GetAttribute("Destroyed") then
				conn:Disconnect()
				if ufoModel.Parent then
					ufoModel:Destroy()
				end
				return
			end

			local c = ctx.ShooterCar.PrimaryPart
			if not c then
				return
			end

			-- Escolta fluida a 60 FPS con rotación propia, flotación e inclinación
			local wobbleX = math.sin(now * 2.6 + phaseOffset) * 2.4
			local bobY = math.sin(now * 4.2 + phaseOffset) * 0.85
			local wobbleZ = math.cos(now * 2.2 + phaseOffset) * 2.2
			local worldTarget = (c.CFrame * CFrame.new(side + wobbleX, 10.8 + bobY, -1.5 + wobbleZ)).Position
			local bankX = math.sin(now * 3.1 + phaseOffset) * math.rad(10)
			local bankZ = math.cos(now * 2.8 + phaseOffset) * math.rad(12)
			local spinY = now * 4.8 * (if side > 0 then 1 else -1)

			ufoModel:PivotTo(CFrame.new(worldTarget) * CFrame.Angles(bankX, spinY, bankZ))

			if now - lastLaserAt >= 0.80 then
				lastLaserAt = now
				local muzzle = ufoCore.Position
				local target = ctx.FindNearestEnemy(ctx.ShooterCar, muzzle, c.CFrame.LookVector)
				if target and target.PrimaryPart then
					local dir = (target.PrimaryPart.Position - muzzle).Unit
					AudioBus.Emit("Special_VanLaser", muzzle)
					raycastBeam(ctx, muzzle, dir, 185, 10, Color3.fromRGB(85, 255, 130), 0.36, 0.14)
				end
			end
		end)
	end
end

-- 6. MothTruck (Convoy) - Steel Belted: Neumáticos explosivos que rebotan
handlers.MothTruck = function(ctx)
	local chassis = ctx.ShooterCar.PrimaryPart :: BasePart
	AudioBus.Emit("Special_SteelBelted", chassis.Position)
	for _, xOff in ipairs({ -2.5, 2.5 }) do
		local tire = Instance.new("Part")
		tire.Name = "SteelBeltedTire"
		tire.Shape = Enum.PartType.Cylinder
		tire.Size = Vector3.new(1.6, 4.2, 4.2)
		tire.Color = Color3.fromRGB(30, 30, 35)
		tire.Material = Enum.Material.Rubber
		tire.CustomPhysicalProperties = PhysicalProperties.new(1.0, 0.2, 0.9)
		tire.CFrame = chassis.CFrame * CFrame.new(xOff, 1.5, -8)
		tire.Parent = Workspace
		tire.AssemblyLinearVelocity = chassis.CFrame.LookVector * 120 + Vector3.new(0, 18, 0)

		local exploded = false
		tire.Touched:Connect(function(hit: BasePart)
			if exploded then
				return
			end
			local car = findVehicleModel(hit)
			if car and car ~= ctx.ShooterCar then
				exploded = true
				ctx.ExplodeAt(tire.Position, 16, 50, ctx.ShooterCar, ctx.Player, 10000)
				tire:Destroy()
			elseif hit.CanCollide and not hit:IsDescendantOf(ctx.ShooterCar) then
				AudioBus.Emit("TireBounce", tire.Position, 1.0, "tb_" .. tostring(tire), 0.18)
			end
		end)

		task.delay(3.2, function()
			if not exploded and tire.Parent then
				exploded = true
				ctx.ExplodeAt(tire.Position, 15, 45, ctx.ShooterCar, ctx.Player, 8000)
				tire:Destroy()
			end
		end)
	end
end

-- 7. Glenn4x4 (Loki) - Scatter Missiles: Tres misiles crucero con ojivas de racimo
handlers.Glenn4x4 = function(ctx)
	local chassis = ctx.ShooterCar.PrimaryPart :: BasePart
	local startPos = ctx.MuzzlePos
	AudioBus.Emit("Special_Glenn4x4", startPos)
	for _, ang in ipairs({ -0.25, 0, 0.25 }) do
		local dir = (ctx.AimDir + chassis.CFrame.RightVector * ang).Unit
		ctx.SpawnProjectile({
			Name = "ScatterMissile",
			Size = Vector3.new(1.0, 1.0, 3.4),
			Color = Color3.fromRGB(115, 225, 95),
			StartPos = startPos,
			Velocity = dir * 115,
			Lifetime = 4.5,
			BlastRadius = 18,
			Damage = 26,
			HomingTurnRate = 4.2,
			ShooterCar = ctx.ShooterCar,
			Character = ctx.Character,
			Attacker = ctx.Player,
		})
	end
end

-- 8. Palomino (Houston 3) - Super Fantastic Death Ray: Rayo láser concentrado
handlers.Palomino = function(ctx)
	AudioBus.Emit("Special_Palomino", ctx.MuzzlePos)
	raycastBeam(ctx, ctx.MuzzlePos, ctx.AimDir, 220, 65, Color3.fromRGB(255, 50, 50), 1.3, 0.35, 14)
end

-- 9. Leprechaun (Boogie) - Disco Inferno: Bola disco flotante que dispara rayos láser
handlers.Leprechaun = function(ctx)
	local chassis = ctx.ShooterCar.PrimaryPart :: BasePart
	AudioBus.Emit("Special_LeprechaunDeploy", chassis.Position)
	local ball = Instance.new("Part")
	ball.Name = "DiscoBall"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(4.2, 4.2, 4.2)
	ball.Material = Enum.Material.Neon
	ball.Color = Color3.fromRGB(255, 215, 90)
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.Position = chassis.Position + Vector3.new(0, 9.5, 0)
	ball.Parent = Workspace

	local discoColors = {
		Color3.fromRGB(255, 70, 190),
		Color3.fromRGB(70, 235, 255),
		Color3.fromRGB(120, 255, 90),
		Color3.fromRGB(255, 225, 65),
	}

	task.spawn(function()
		for i = 1, 8 do
			if not ball.Parent or not ctx.ShooterCar.Parent then
				break
			end
			local c = ctx.ShooterCar.PrimaryPart
			if c then
				ball.Position = c.Position + Vector3.new(0, 9.5, 0)
				ball.Color = discoColors[((i - 1) % #discoColors) + 1]
				local target = ctx.FindNearestEnemy(ctx.ShooterCar, ball.Position, c.CFrame.LookVector)
				if target and target.PrimaryPart then
					local dir = (target.PrimaryPart.Position - ball.Position).Unit
					AudioBus.Emit("Special_DiscoLaser", ball.Position)
					raycastBeam(ctx, ball.Position, dir, 170, 9, ball.Color, 0.4, 0.14)
				end
			end
			task.wait(0.55)
		end
		if ball.Parent then
			ball:Destroy()
		end
	end)
end

local function buildGammaBeeModel(startPos: Vector3, lookDir: Vector3): (Model, BasePart, Part, Part)
	local bee = Instance.new("Model")
	bee.Name = "GammaBee"

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = CFrame.lookAt(startPos, startPos + lookDir)
	root.Parent = bee
	bee.PrimaryPart = root

	local cylSpine = CFrame.Angles(0, math.rad(90), 0)
	local beeYellow = Color3.fromRGB(255, 215, 28)
	local beeGlow = Color3.fromRGB(195, 255, 45)
	local beeBlack = Color3.fromRGB(22, 22, 28)

	-- Cabeza, ojos compuestos radiactivos y antenas
	addModelPart(bee, root, "Head", Enum.PartType.Ball, Vector3.new(1.02, 0.96, 0.92), CFrame.new(0, 0.04, -1.14), beeBlack, Enum.Material.SmoothPlastic)
	addModelPart(bee, root, "EyeL", Enum.PartType.Ball, Vector3.new(0.34, 0.44, 0.34), CFrame.new(-0.36, 0.14, -1.40), beeGlow, Enum.Material.Neon)
	addModelPart(bee, root, "EyeR", Enum.PartType.Ball, Vector3.new(0.34, 0.44, 0.34), CFrame.new(0.36, 0.14, -1.40), beeGlow, Enum.Material.Neon)
	addModelPart(bee, root, "AntennaL", Enum.PartType.Block, Vector3.new(0.10, 0.62, 0.10), CFrame.new(-0.22, 0.62, -1.42) * CFrame.Angles(math.rad(-32), 0, math.rad(14)), beeBlack, Enum.Material.SmoothPlastic)
	addModelPart(bee, root, "AntennaR", Enum.PartType.Block, Vector3.new(0.10, 0.62, 0.10), CFrame.new(0.22, 0.62, -1.42) * CFrame.Angles(math.rad(-32), 0, math.rad(-14)), beeBlack, Enum.Material.SmoothPlastic)

	-- Tórax y abdomen con franjas amarillas y negras + franja central radiactiva
	addModelPart(bee, root, "Stripe1", Enum.PartType.Cylinder, Vector3.new(0.42, 1.28, 1.28), CFrame.new(0, 0, -0.58) * cylSpine, beeYellow, Enum.Material.SmoothPlastic)
	addModelPart(bee, root, "Stripe2", Enum.PartType.Cylinder, Vector3.new(0.38, 1.44, 1.44), CFrame.new(0, 0, -0.20) * cylSpine, beeBlack, Enum.Material.SmoothPlastic)
	addModelPart(bee, root, "Stripe3Glow", Enum.PartType.Cylinder, Vector3.new(0.42, 1.48, 1.48), CFrame.new(0, 0, 0.20) * cylSpine, beeGlow, Enum.Material.Neon)
	addModelPart(bee, root, "Stripe4", Enum.PartType.Cylinder, Vector3.new(0.36, 1.32, 1.32), CFrame.new(0, 0, 0.58) * cylSpine, beeBlack, Enum.Material.SmoothPlastic)
	addModelPart(bee, root, "AbdomenTip", Enum.PartType.Ball, Vector3.new(1.06, 1.06, 1.12), CFrame.new(0, 0, 0.90), beeYellow, Enum.Material.SmoothPlastic)

	-- Aguijón verde neón + estela radiactiva
	local stinger = addModelPart(bee, root, "Stinger", Enum.PartType.Cylinder, Vector3.new(0.75, 0.24, 0.24), CFrame.new(0, -0.04, 1.54) * cylSpine, Color3.fromRGB(135, 255, 40), Enum.Material.Neon)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.22, 0)
	a0.Parent = stinger
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.22, 0)
	a1.Parent = stinger
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.28
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Color = ColorSequence.new(Color3.fromRGB(175, 255, 50))
	trail.Parent = stinger

	-- Dos alas translúcidas animadas por CFrame (0 física desanclada)
	local wingL = addModelPart(bee, root, "WingL", Enum.PartType.Block, Vector3.new(1.75, 0.08, 0.82), CFrame.new(-1.06, 0.72, -0.14), Color3.fromRGB(215, 250, 255), Enum.Material.Neon, 0.36)
	local wingR = addModelPart(bee, root, "WingR", Enum.PartType.Block, Vector3.new(1.75, 0.08, 0.82), CFrame.new(1.06, 0.72, -0.14), Color3.fromRGB(215, 250, 255), Enum.Material.Neon, 0.36)

	bee.Parent = Workspace
	return bee, root, wingL, wingR
end

-- 10. StagPickup (Beezwax) - Gamma Swarm: Enjambre de abejas 3D radiactivas teledirigidas
handlers.StagPickup = function(ctx)
	local chassis = ctx.ShooterCar.PrimaryPart :: BasePart
	local startPos = ctx.MuzzlePos
	AudioBus.Emit("Special_StagPickup", startPos)

	for i = 1, 6 do
		local spread = (i - 3.5) * 0.20
		local initDir = (ctx.AimDir + chassis.CFrame.RightVector * spread + Vector3.new(0, 0.14 + (i % 2) * 0.08, 0)).Unit
		local beeSpawnPos = startPos + chassis.CFrame.RightVector * ((i - 3.5) * 0.55) + Vector3.new(0, (i % 2) * 0.45, 0)
		local beeModel, beeRoot, wingL, wingR = buildGammaBeeModel(beeSpawnPos, initDir)

		local speed = 108
		local vel = initDir * speed
		local lifetime = 5.0
		local turnRate = 7.0
		local spawnedAt = os.clock()
		local buzzSeed = i * 1.37
		local conn: RBXScriptConnection

		conn = RunService.Heartbeat:Connect(function(dt: number)
			local now = os.clock()
			if not beeModel.Parent or (now - spawnedAt) > lifetime then
				conn:Disconnect()
				if beeModel.Parent then
					ctx.ExplodeAt(beeRoot.Position, 8, 13, ctx.ShooterCar, ctx.Player, 0)
					beeModel:Destroy()
				end
				return
			end

			-- Persecución teledirigida con zig-zag orgánico de enjambre de abejas
			local target = ctx.FindNearestEnemy(ctx.ShooterCar, beeRoot.Position, vel.Unit)
			local weave = Vector3.new(
				math.sin(now * 19 + buzzSeed) * 0.22,
				math.cos(now * 23 + buzzSeed * 1.3) * 0.16,
				math.cos(now * 17 + buzzSeed) * 0.22
			)
			if target and target.PrimaryPart then
				local desired = ((target.PrimaryPart.Position + Vector3.new(0, 1.4, 0) - beeRoot.Position).Unit + weave).Unit
				vel = vel.Unit:Lerp(desired, math.clamp(dt * turnRate, 0, 1)).Unit * speed
			else
				vel = (vel.Unit + weave * dt * 5).Unit * speed
			end

			local step = vel * dt
			local rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
			rayParams.FilterDescendantsInstances = { ctx.ShooterCar, ctx.Character, beeModel }

			local hit = Workspace:Raycast(beeRoot.Position, step + vel.Unit * 1.6, rayParams)
			if hit then
				conn:Disconnect()
				ctx.ExplodeAt(hit.Position, 9, 13, ctx.ShooterCar, ctx.Player, 1800)
				beeModel:Destroy()
				return
			end

			local nextPos = beeRoot.Position + step
			local beeCF = CFrame.lookAt(nextPos, nextPos + vel)
			beeModel:PivotTo(beeCF)

			-- Aleteo articulado desde el lomo de la abeja
			local flap = math.sin(now * 56 + buzzSeed) * math.rad(36)
			wingL.CFrame = beeCF * CFrame.new(-0.24, 0.68, -0.14) * CFrame.Angles(0, math.rad(14), -flap) * CFrame.new(-0.82, 0, 0)
			wingR.CFrame = beeCF * CFrame.new(0.24, 0.68, -0.14) * CFrame.Angles(0, math.rad(-14), flap) * CFrame.new(0.82, 0, 0)
		end)
	end
end

-- 11. SchoolBus (Molo) - Smog Check: Nube tóxica que daña y desorienta
handlers.SchoolBus = function(ctx)
	local chassis = ctx.ShooterCar.PrimaryPart :: BasePart
	local cloudPos = chassis.Position - chassis.CFrame.LookVector * 14
	AudioBus.Emit("Special_SchoolBus", cloudPos)

	local cloud = Instance.new("Part")
	cloud.Name = "SmogCloud"
	cloud.Shape = Enum.PartType.Ball
	cloud.Size = Vector3.new(26, 14, 26)
	cloud.Position = cloudPos
	cloud.Anchored = true
	cloud.CanCollide = false
	cloud.CanQuery = false
	cloud.Material = Enum.Material.SmoothPlastic
	cloud.Color = Color3.fromRGB(105, 165, 65)
	cloud.Transparency = 0.55
	cloud.Parent = Workspace

	task.spawn(function()
		for _ = 1, 10 do
			if not cloud.Parent then
				break
			end
			local vehiclesFolder = Workspace:FindFirstChild("ActiveVehicles")
			if vehiclesFolder then
				for _, car in ipairs(vehiclesFolder:GetChildren()) do
					if car:IsA("Model") and car ~= ctx.ShooterCar and car:GetAttribute("IsVehicle") and not car:GetAttribute("Destroyed") then
						if car.PrimaryPart and (car.PrimaryPart.Position - cloudPos).Magnitude <= 16 then
							ctx.ApplyDamage(car, 7, ctx.Player)
							car.PrimaryPart:ApplyAngularImpulse(Vector3.new(0, (math.random() - 0.5) * 4000, 0))
						end
					end
				end
			end
			task.wait(0.5)
		end
		if cloud.Parent then
			cloud:Destroy()
		end
	end)
end

-- 12. Manta (Sid Burn) - Scorcher: Lanzallamas frontal de corto alcance
handlers.Manta = function(ctx)
	task.spawn(function()
		for _ = 1, 8 do
			if not ctx.ShooterCar.Parent or not ctx.ShooterCar.PrimaryPart or ctx.ShooterCar:GetAttribute("Destroyed") then
				break
			end
			local c = ctx.ShooterCar.PrimaryPart
			local startPos = c.Position + Vector3.new(0, 2.2, 0) + c.CFrame.LookVector * 6
			AudioBus.Emit("Special_MantaFlame", startPos)
			local flame = Instance.new("Part")
			flame.Name = "ScorcherFlame"
			flame.Shape = Enum.PartType.Ball
			flame.Size = Vector3.new(6, 5, 10)
			flame.CFrame = CFrame.lookAt(startPos + c.CFrame.LookVector * 14, startPos + c.CFrame.LookVector * 30)
			flame.Anchored = true
			flame.CanCollide = false
			flame.CanQuery = false
			flame.Material = Enum.Material.Neon
			flame.Color = Color3.fromRGB(255, 115, 30)
			flame.Transparency = 0.35
			flame.Parent = Workspace
			Debris:AddItem(flame, 0.14)

			local vehiclesFolder = Workspace:FindFirstChild("ActiveVehicles")
			if vehiclesFolder then
				for _, car in ipairs(vehiclesFolder:GetChildren()) do
					if car:IsA("Model") and car ~= ctx.ShooterCar and car:GetAttribute("IsVehicle") and not car:GetAttribute("Destroyed") then
						if car.PrimaryPart then
							local offset = car.PrimaryPart.Position - c.Position
							if offset.Magnitude <= 45 and c.CFrame.LookVector:Dot(offset.Unit) > 0.6 then
								ctx.ApplyDamage(car, 8, ctx.Player)
							end
						end
					end
				end
			end
			task.wait(0.15)
		end
	end)
end

-- 13. LuxoSaucer (Y The Alien) - Cosmic Rays: Descarga alienígena de rayos cósmicos
handlers.LuxoSaucer = function(ctx)
	local chassis = ctx.ShooterCar.PrimaryPart :: BasePart
	local startPos = ctx.MuzzlePos
	AudioBus.Emit("Special_LuxoSaucer", startPos)
	local colors = {
		Color3.fromRGB(110, 255, 240),
		Color3.fromRGB(220, 100, 255),
		Color3.fromRGB(120, 255, 140),
		Color3.fromRGB(220, 100, 255),
		Color3.fromRGB(110, 255, 240),
	}
	for i, ang in ipairs({ -0.32, -0.16, 0, 0.16, 0.32 }) do
		local dir = (ctx.AimDir + chassis.CFrame.RightVector * ang).Unit
		raycastBeam(ctx, startPos, dir, 195, 18, colors[i], 0.55, 0.25)
	end
end

function SpecialWeapons.Fire(vehicleId: string, ctx: CombatContext): boolean
	local handler = handlers[vehicleId]
	if not handler then
		return false
	end
	handler(ctx)
	return true
end

return SpecialWeapons
