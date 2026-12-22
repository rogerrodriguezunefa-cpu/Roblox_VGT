--!strict
-- ServerScriptService/ArenaProps.luau
-- Librería modular de biomas, atmósfera, perímetros orgánicos, carreteras y landmarks multi-pieza para las 10 arenas.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local ArenaProps = {}

local function makePart(props: {
	Name: string?,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	Anchored: boolean?,
	CanCollide: boolean?,
	CanQuery: boolean?,
	Transparency: number?,
	Parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.Name or "Part"
	p.Size = props.Size
	p.CFrame = props.CFrame
	p.Color = props.Color
	p.Material = props.Material or Enum.Material.Concrete
	p.Shape = props.Shape or Enum.PartType.Block
	p.Anchored = if props.Anchored ~= nil then props.Anchored else true
	p.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	p.CanQuery = if props.CanQuery ~= nil then props.CanQuery else p.CanCollide
	p.Transparency = props.Transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = props.Parent
	return p
end

local function makeWedge(props: {
	Name: string?,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Anchored: boolean?,
	CanCollide: boolean?,
	Transparency: number?,
	Parent: Instance,
}): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = props.Name or "Wedge"
	w.Size = props.Size
	w.CFrame = props.CFrame
	w.Color = props.Color
	w.Material = props.Material or Enum.Material.Rock
	w.Anchored = if props.Anchored ~= nil then props.Anchored else true
	w.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	w.Transparency = props.Transparency or 0
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Parent = props.Parent
	return w
end

local function addSignGui(part: BasePart, text: string, bgColor: Color3, textColor: Color3, face: Enum.NormalId?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Parent = part

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = bgColor
	lbl.BorderSizePixel = 0
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextColor3 = textColor
	lbl.TextScaled = true
	lbl.Text = text
	lbl.Parent = gui
end

-- =========================================================================
-- 1. ATMÓSFERA E ILUMINACIÓN POR BIOMA
-- =========================================================================
local function getOrCreateEffect(className: string, name: string): Instance
	local existing = Lighting:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = Lighting
	return inst
end

function ArenaProps.ApplyAtmosphere(arenaId: string, clockTime: number)
	Lighting.ClockTime = clockTime
	Lighting.GlobalShadows = true
	Lighting.Ambient = Color3.fromRGB(70, 70, 70)

	local atmo = getOrCreateEffect("Atmosphere", "V8_Atmosphere") :: Atmosphere
	local bloom = getOrCreateEffect("BloomEffect", "V8_Bloom") :: BloomEffect
	local sunRays = getOrCreateEffect("SunRaysEffect", "V8_SunRays") :: SunRaysEffect
	local cc = getOrCreateEffect("ColorCorrectionEffect", "V8_ColorCorrection") :: ColorCorrectionEffect

	bloom.Threshold = 1.4
	bloom.Size = 20
	bloom.Intensity = 0.3
	sunRays.Intensity = 0.14
	sunRays.Spread = 0.7
	cc.Brightness = 0.02
	cc.Contrast = 0.08
	cc.Saturation = 0.1
	cc.TintColor = Color3.fromRGB(255, 255, 255)

	if arenaId == "SkiResort" then
		Lighting.Brightness = 2.6
		Lighting.OutdoorAmbient = Color3.fromRGB(130, 150, 175)
		atmo.Density = 0.32
		atmo.Offset = 0.2
		atmo.Color = Color3.fromRGB(210, 230, 250)
		atmo.Decay = Color3.fromRGB(145, 175, 215)
		atmo.Glare = 0.25
		atmo.Haze = 1.2
		cc.TintColor = Color3.fromRGB(240, 248, 255)
	elseif arenaId == "ValleyFarms" then
		Lighting.Brightness = 2.5
		Lighting.OutdoorAmbient = Color3.fromRGB(128, 122, 102)
		atmo.Density = 0.24
		atmo.Offset = 0.15
		atmo.Color = Color3.fromRGB(220, 215, 185)
		atmo.Decay = Color3.fromRGB(165, 145, 110)
		atmo.Glare = 0.2
		atmo.Haze = 0.7
	elseif arenaId == "OilFields" then
		Lighting.Brightness = 2.2
		Lighting.OutdoorAmbient = Color3.fromRGB(115, 92, 72)
		atmo.Density = 0.38
		atmo.Offset = 0.1
		atmo.Color = Color3.fromRGB(185, 145, 105)
		atmo.Decay = Color3.fromRGB(110, 72, 48)
		atmo.Glare = 0.15
		atmo.Haze = 1.8
		cc.Contrast = 0.14
		cc.TintColor = Color3.fromRGB(255, 235, 210)
	elseif arenaId == "CasinoCity" then
		Lighting.Brightness = 1.4
		Lighting.OutdoorAmbient = Color3.fromRGB(48, 42, 75)
		atmo.Density = 0.28
		atmo.Offset = 0.05
		atmo.Color = Color3.fromRGB(65, 48, 110)
		atmo.Decay = Color3.fromRGB(28, 20, 48)
		atmo.Glare = 0.1
		atmo.Haze = 1.5
		bloom.Threshold = 0.85
		bloom.Intensity = 0.65
		bloom.Size = 28
		sunRays.Intensity = 0
		cc.Saturation = 0.22
	elseif arenaId == "SecretBase" then
		Lighting.Brightness = 2.0
		Lighting.OutdoorAmbient = Color3.fromRGB(92, 118, 128)
		Lighting.Ambient = Color3.fromRGB(64, 84, 92)
		atmo.Density = 0.22
		atmo.Offset = 0.1
		atmo.Color = Color3.fromRGB(95, 138, 135)
		atmo.Decay = Color3.fromRGB(42, 62, 74)
		atmo.Glare = 0.05
		atmo.Haze = 0.9
		bloom.Threshold = 0.95
		bloom.Intensity = 0.45
		sunRays.Intensity = 0
		cc.Brightness = 0.08
		cc.Contrast = 0.08
		cc.TintColor = Color3.fromRGB(228, 248, 240)
	elseif arenaId == "HooverDam" then
		Lighting.Brightness = 2.7
		Lighting.OutdoorAmbient = Color3.fromRGB(122, 128, 138)
		atmo.Density = 0.24
		atmo.Offset = 0.2
		atmo.Color = Color3.fromRGB(205, 218, 235)
		atmo.Decay = Color3.fromRGB(130, 145, 165)
		atmo.Glare = 0.2
		atmo.Haze = 0.9
	else
		-- GhostTown, Canyonlands, AircraftGraveyard, SandFactory (Desierto/Cañón)
		Lighting.Brightness = 2.6
		Lighting.OutdoorAmbient = Color3.fromRGB(132, 108, 86)
		atmo.Density = 0.30
		atmo.Offset = 0.15
		atmo.Color = Color3.fromRGB(228, 185, 140)
		atmo.Decay = Color3.fromRGB(165, 105, 65)
		atmo.Glare = 0.32
		atmo.Haze = 1.3
		cc.TintColor = Color3.fromRGB(255, 242, 225)
	end
end

-- =========================================================================
-- 2. PERÍMETRO NATURAL ORGÁNICO + BARRERA INVISIBLE SUAVE (SIN CAJA CUADRADA)
-- =========================================================================
function ArenaProps.BuildNaturalPerimeter(arena: Folder, biome: string, radius: number, clearRailZ: boolean?)
	local folder = Instance.new("Folder")
	folder.Name = "NaturalPerimeter"
	folder.Parent = arena

	-- Barrera invisible poligonal de 16 lados dentro del borde natural para deslizar suavemente
	local boundSides = 16
	local innerR = radius - 35
	local segLen = 2 * innerR * math.tan(math.pi / boundSides) + 12
	for i = 1, boundSides do
		local ang = (i / boundSides) * math.pi * 2
		local pos = Vector3.new(math.cos(ang) * innerR, 40, math.sin(ang) * innerR)
		local cf = CFrame.lookAt(pos, Vector3.new(0, 40, 0))
		makePart({
			Name = "BoundarySeg_" .. i,
			Size = Vector3.new(segLen, 80, 6),
			CFrame = cf,
			Color = Color3.fromRGB(0, 0, 0),
			Transparency = 1,
			CanCollide = true,
			CanQuery = false,
			Parent = folder,
		})
	end

	-- 36 formaciones naturales/arquitectónicas alrededor del perímetro
	local count = 36
	local neonColors = {
		Color3.fromRGB(255, 65, 175),
		Color3.fromRGB(65, 225, 255),
		Color3.fromRGB(255, 205, 55),
		Color3.fromRGB(120, 255, 110),
	}
	for i = 1, count do
		local ang = (i / count) * math.pi * 2
		local jitterR = radius + ((i * 37) % 70) - 10
		local posX = math.cos(ang) * jitterR
		local posZ = math.sin(ang) * jitterR
		local faceCenter = CFrame.lookAt(Vector3.new(posX, 0, posZ), Vector3.new(0, 0, 0))
		local h = 62 + ((i * 53) % 78)
		local w = 165 + ((i * 29) % 55)
		local d = 85 + ((i * 17) % 45)

		if biome == "snow" then
			makePart({
				Name = "PeakBase_" .. i,
				Size = Vector3.new(w, h * 0.55, d),
				CFrame = faceCenter * CFrame.new(0, h * 0.275 - 4, 0) * CFrame.Angles(0, math.rad(((i * 13) % 24) - 12), 0),
				Color = Color3.fromRGB(78, 86, 98),
				Material = Enum.Material.Slate,
				CanCollide = false,
				Parent = folder,
			})
			makeWedge({
				Name = "PeakRidge_" .. i,
				Size = Vector3.new(w * 0.85, h * 0.72, d * 0.85),
				CFrame = faceCenter * CFrame.new(0, h * 0.7, 0) * CFrame.Angles(0, math.rad(((i * 19) % 40) - 20), 0),
				Color = Color3.fromRGB(238, 245, 252),
				Material = Enum.Material.Snow,
				CanCollide = false,
				Parent = folder,
			})
		elseif biome == "farm" then
			makeWedge({
				Name = "FarmHill_" .. i,
				Size = Vector3.new(w * 1.15, h * 0.5, d * 1.1),
				CFrame = faceCenter * CFrame.new(0, h * 0.22 - 2, 0),
				Color = Color3.fromRGB(76 + (i % 3) * 8, 128 + (i % 2) * 10, 56),
				Material = Enum.Material.Grass,
				CanCollide = false,
				Parent = folder,
			})
			-- Cerca rústica de madera a lo largo del borde interior
			local fencePos = CFrame.lookAt(Vector3.new(math.cos(ang) * (innerR - 4), 2.5, math.sin(ang) * (innerR - 4)), Vector3.new(0, 2.5, 0))
			makePart({
				Name = "PerimeterFence_" .. i,
				Size = Vector3.new(125, 4.5, 1.4),
				CFrame = fencePos,
				Color = Color3.fromRGB(122, 86, 52),
				Material = Enum.Material.WoodPlanks,
				CanCollide = false,
				Parent = folder,
			})
		elseif biome == "city" then
			local bH = 80 + ((i * 61) % 140)
			local bW = 95 + ((i * 23) % 45)
			local bD = 75 + ((i * 19) % 35)
			local tower = makePart({
				Name = "SkylineTower_" .. i,
				Size = Vector3.new(bW, bH, bD),
				CFrame = faceCenter * CFrame.new(0, bH * 0.5, 25),
				Color = Color3.fromRGB(28 + (i % 3) * 8, 30 + (i % 3) * 6, 46 + (i % 2) * 12),
				Material = Enum.Material.Concrete,
				CanCollide = false,
				Parent = folder,
			})
			makePart({
				Name = "RoofTrim_" .. i,
				Size = Vector3.new(bW + 2, 2.8, bD + 2),
				CFrame = tower.CFrame * CFrame.new(0, bH * 0.5, 0),
				Color = neonColors[(i % #neonColors) + 1],
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = folder,
			})
			for strip = 1, 3 do
				makePart({
					Name = "WinBand_" .. i .. "_" .. strip,
					Size = Vector3.new(bW + 0.8, 3.2, 2),
					CFrame = tower.CFrame * CFrame.new(0, -bH * 0.25 + strip * (bH * 0.2), -bD * 0.5 - 0.2),
					Color = Color3.fromRGB(255, 226, 155),
					Material = Enum.Material.Neon,
					CanCollide = false,
					Parent = folder,
				})
			end
		elseif biome == "military" then
			makePart({
				Name = "BlastWall_" .. i,
				Size = Vector3.new(w * 0.9, 26, 12),
				CFrame = faceCenter * CFrame.new(0, 12, -22),
				Color = Color3.fromRGB(92, 96, 102),
				Material = Enum.Material.Concrete,
				CanCollide = false,
				Parent = folder,
			})
			makeWedge({
				Name = "DesertRidge_" .. i,
				Size = Vector3.new(w, h * 0.85, d * 1.1),
				CFrame = faceCenter * CFrame.new(0, h * 0.4, 55),
				Color = Color3.fromRGB(108, 92, 78),
				Material = Enum.Material.Rock,
				CanCollide = false,
				Parent = folder,
			})
		elseif biome == "industrial" or biome == "dam" then
			makePart({
				Name = "CanyonWall_" .. i,
				Size = Vector3.new(w, h, d),
				CFrame = faceCenter * CFrame.new(0, h * 0.5 - 4, 10) * CFrame.Angles(0, math.rad(((i * 11) % 20) - 10), 0),
				Color = if biome == "dam" then Color3.fromRGB(122, 118, 112) else Color3.fromRGB(132, 98, 72),
				Material = Enum.Material.Rock,
				CanCollide = false,
				Parent = folder,
			})
			makeWedge({
				Name = "CliffSlope_" .. i,
				Size = Vector3.new(w * 0.8, h * 0.42, d * 0.6),
				CFrame = faceCenter * CFrame.new(0, h * 0.21, -d * 0.5),
				Color = if biome == "dam" then Color3.fromRGB(138, 134, 126) else Color3.fromRGB(152, 115, 84),
				Material = Enum.Material.Sandstone,
				CanCollide = false,
				Parent = folder,
			})
		else
			-- desert / canyon (acantilados escalonados y laderas de arenisca)
			local isRed = biome == "canyon"
			local baseColor = if isRed then Color3.fromRGB(158, 78, 52) else Color3.fromRGB(156, 118, 78)
			local topColor = if isRed then Color3.fromRGB(182, 98, 66) else Color3.fromRGB(178, 138, 92)
			local isRailGap = clearRailZ == true and math.abs(posZ) < 65
			makePart({
				Name = "MesaCliff_" .. i,
				Size = Vector3.new(w, h * 0.72, d),
				CFrame = faceCenter * CFrame.new(0, h * 0.36 - 4, if isRailGap then 65 else 12) * CFrame.Angles(0, math.rad(((i * 15) % 26) - 13), 0),
				Color = baseColor,
				Material = Enum.Material.Sandstone,
				CanCollide = false,
				Parent = folder,
			})
			if not isRailGap then
				makeWedge({
					Name = "MesaSkirt_" .. i,
					Size = Vector3.new(w * 0.9, h * 0.42, d * 0.55),
					CFrame = faceCenter * CFrame.new(0, h * 0.2, -d * 0.48),
					Color = topColor,
					Material = Enum.Material.Rock,
					CanCollide = false,
					Parent = folder,
				})
			end
		end
	end
end

-- =========================================================================
-- 3. RELIEVE SUAVE (DUNAS / COLINAS CONDUCIBLES Y AFLORAMIENTOS ROCOSOS)
-- =========================================================================
function ArenaProps.BuildTerrainFeatures(arena: Folder, biome: string, clearRailZ: boolean?)
	local folder = Instance.new("Folder")
	folder.Name = "TerrainFeatures"
	folder.Parent = arena

	local moundColor = Color3.fromRGB(176, 138, 92)
	local moundMat = Enum.Material.Sand
	local rockColor = Color3.fromRGB(122, 98, 76)

	if biome == "snow" then
		moundColor = Color3.fromRGB(238, 245, 252)
		moundMat = Enum.Material.Snow
		rockColor = Color3.fromRGB(85, 92, 104)
	elseif biome == "farm" then
		moundColor = Color3.fromRGB(82, 138, 60)
		moundMat = Enum.Material.Grass
		rockColor = Color3.fromRGB(115, 118, 115)
	elseif biome == "canyon" then
		moundColor = Color3.fromRGB(168, 86, 56)
		moundMat = Enum.Material.Sandstone
		rockColor = Color3.fromRGB(142, 68, 44)
	elseif biome == "dam" or biome == "city" or biome == "military" then
		moundColor = Color3.fromRGB(115, 115, 118)
		moundMat = Enum.Material.Rock
		rockColor = Color3.fromRGB(88, 90, 96)
	end

	-- Dunas/colinas suaves (pendiente ~10°, anchas para saltar o rodear con fluidez)
	local moundSpots = {
		{ Pos = Vector3.new(-320, 0, -560), Yaw = 20, W = 75, H = 9, L = 60 },
		{ Pos = Vector3.new(360, 0, -540), Yaw = -35, W = 80, H = 10, L = 62 },
		{ Pos = Vector3.new(-580, 0, 290), Yaw = 65, W = 72, H = 8.5, L = 58 },
		{ Pos = Vector3.new(570, 0, 310), Yaw = -55, W = 78, H = 9.5, L = 60 },
		{ Pos = Vector3.new(-160, 0, 620), Yaw = 12, W = 85, H = 10, L = 65 },
		{ Pos = Vector3.new(210, 0, 630), Yaw = -18, W = 70, H = 8, L = 55 },
	}
	if biome ~= "city" then
		for i, m in ipairs(moundSpots) do
			if clearRailZ and math.abs(m.Pos.Z) < 42 then
				continue
			end
			local base = CFrame.new(m.Pos) * CFrame.Angles(0, math.rad(m.Yaw), 0)
			makeWedge({
				Name = "HillFront_" .. i,
				Size = Vector3.new(m.W, m.H, m.L),
				CFrame = base * CFrame.new(0, m.H * 0.5, -m.L * 0.5),
				Color = moundColor,
				Material = moundMat,
				Parent = folder,
			})
			makeWedge({
				Name = "HillBack_" .. i,
				Size = Vector3.new(m.W, m.H, m.L),
				CFrame = base * CFrame.new(0, m.H * 0.5, m.L * 0.5) * CFrame.Angles(0, math.pi, 0),
				Color = moundColor,
				Material = moundMat,
				Parent = folder,
			})
		end
	end

	-- Afloramientos rocosos naturales en el anillo exterior
	if biome ~= "city" then
		for i = 1, 16 do
			local ang = (i / 16) * math.pi * 2 + 0.19
			local dist = 540 + (i % 3) * 95
			local cx = math.cos(ang) * dist
			local cz = math.sin(ang) * dist
			if (clearRailZ and math.abs(cz) < 42) or math.abs(cx) < 34 or math.abs(cz) < 34 then
				continue
			end
			for r = 1, 3 do
				local ox = ((i * 7 + r * 11) % 24) - 12
				local oz = ((i * 5 + r * 13) % 24) - 12
				local sx = 12 + (r * 4)
				local sy = 9 + ((i + r) % 4) * 5
				local sz = 11 + ((i * 3 + r) % 8)
				makePart({
					Name = "RockOutcrop_" .. i .. "_" .. r,
					Size = Vector3.new(sx, sy, sz),
					CFrame = CFrame.new(cx + ox, sy * 0.42, cz + oz) * CFrame.Angles(math.rad((r % 2) * 8), math.rad(i * 37 + r * 25), math.rad((i % 3) * 5 - 5)),
					Color = rockColor,
					Material = Enum.Material.Rock,
					Parent = folder,
				})
			end
		end
	end
end

-- =========================================================================
-- 4. RED DE CARRETERAS CIRCULAR + AVENIDAS + LÍNEAS + FAROLAS
-- =========================================================================
function ArenaProps.BuildRoadNetwork(arena: Folder, style: string, ringRadius: number, skipEW: boolean?)
	local folder = Instance.new("Folder")
	folder.Name = "RoadNetwork"
	folder.Parent = arena

	local roadColor = if style == "dirt" then Color3.fromRGB(132, 98, 66) elseif style == "tarmac" then Color3.fromRGB(68, 72, 78) else Color3.fromRGB(46, 48, 54)
	local roadMat = if style == "dirt" then Enum.Material.Ground elseif style == "tarmac" then Enum.Material.Concrete else Enum.Material.Asphalt
	local lineColor = if style == "strip" then Color3.fromRGB(255, 215, 70) else Color3.fromRGB(235, 195, 55)
	local roadWidth = if style == "strip" then 48 else 38

	-- Avenidas cruzadas N-S y E-O (al ras del suelo, CanCollide = false)
	makePart({ Name = "AveNS", Size = Vector3.new(roadWidth, 0.2, 1680), CFrame = CFrame.new(0, 0.08, 0), Color = roadColor, Material = roadMat, CanCollide = false, Parent = folder })
	if not skipEW then
		makePart({ Name = "AveEW", Size = Vector3.new(1680, 0.2, roadWidth), CFrame = CFrame.new(0, 0.09, 0), Color = roadColor, Material = roadMat, CanCollide = false, Parent = folder })
	end

	if style ~= "dirt" then
		for d = -760, 760, 56 do
			if math.abs(d) > 40 then
				makePart({ Name = "DashNS", Size = Vector3.new(1.1, 0.24, 24), CFrame = CFrame.new(0, 0.11, d), Color = lineColor, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = folder })
				if not skipEW then
					makePart({ Name = "DashEW", Size = Vector3.new(24, 0.24, 1.1), CFrame = CFrame.new(d, 0.11, 0), Color = lineColor, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = folder })
				end
			end
		end
	end

	-- Carretera circular poligonal de 16 tramos
	local sides = 16
	local segLen = 2 * ringRadius * math.tan(math.pi / sides) + roadWidth * 0.45
	for i = 1, sides do
		local ang = (i / sides) * math.pi * 2
		local pos = Vector3.new(math.cos(ang) * ringRadius, 0.07, math.sin(ang) * ringRadius)
		local cf = CFrame.lookAt(pos, Vector3.new(0, 0.07, 0))
		makePart({
			Name = "RingRoad_" .. i,
			Size = Vector3.new(segLen, 0.2, roadWidth * 0.85),
			CFrame = cf,
			Color = roadColor,
			Material = roadMat,
			CanCollide = false,
			Parent = folder,
		})

		if style ~= "dirt" then
			makePart({
				Name = "RingDash_" .. i,
				Size = Vector3.new(segLen * 0.45, 0.24, 1.1),
				CFrame = cf * CFrame.new(0, 0.03, 0),
				Color = lineColor,
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				Parent = folder,
			})
		end

		-- Farolas exteriores cada 2 tramos en highway/strip
		if (style == "strip" or style == "highway") and i % 2 == 0 then
			local lampCF = cf * CFrame.new(0, 0, -roadWidth * 0.65)
			makePart({ Name = "LampPole_" .. i, Size = Vector3.new(1.0, 22, 1.0), CFrame = lampCF * CFrame.new(0, 11, 0), Color = Color3.fromRGB(58, 62, 68), Material = Enum.Material.Metal, Parent = folder })
			makePart({ Name = "LampArm_" .. i, Size = Vector3.new(1.0, 0.8, 6.5), CFrame = lampCF * CFrame.new(0, 21.5, 2.8), Color = Color3.fromRGB(58, 62, 68), Material = Enum.Material.Metal, CanCollide = false, Parent = folder })
			local bulb = makePart({
				Name = "LampBulb_" .. i,
				Size = Vector3.new(2.2, 0.7, 2.6),
				CFrame = lampCF * CFrame.new(0, 21.0, 5.2),
				Color = if style == "strip" then Color3.fromRGB(255, 232, 170) else Color3.fromRGB(255, 240, 200),
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = folder,
			})
			local pl = Instance.new("PointLight")
			pl.Color = bulb.Color
			pl.Range = 55
			pl.Brightness = if style == "strip" then 2.4 else 1.4
			pl.Parent = bulb
		end
	end
end

-- =========================================================================
-- 5. LANDMARKS MULTI-PIEZA REALISTAS (DESTRUCTIBLES / CON AMBIENTE)
-- =========================================================================

-- Edificio del Lejano Oeste con porche, columnas, fachada falsa y techo inclinado
function ArenaProps.BuildWesternBuilding(parent: Instance, cf: CFrame, title: string, accentColor: Color3): Model
	local m = Instance.new("Model")
	m.Name = "Western_" .. title
	m.Parent = parent

	local body = makePart({ Name = "MainHall", Size = Vector3.new(30, 18, 22), CFrame = cf * CFrame.new(0, 9, 0), Color = Color3.fromRGB(132, 92, 56), Material = Enum.Material.WoodPlanks, Parent = m })
	m.PrimaryPart = body
	-- Fachada falsa superior
	makePart({ Name = "Parapet", Size = Vector3.new(30.6, 8, 2.2), CFrame = cf * CFrame.new(0, 21, -10.4), Color = accentColor, Material = Enum.Material.WoodPlanks, Parent = m })
	local sign = makePart({ Name = "SignBoard", Size = Vector3.new(24, 5, 0.8), CFrame = cf * CFrame.new(0, 21.5, -11.7), Color = Color3.fromRGB(36, 26, 20), Material = Enum.Material.Wood, CanCollide = false, Parent = m })
	addSignGui(sign, title, Color3.fromRGB(36, 26, 20), Color3.fromRGB(255, 215, 110), Enum.NormalId.Front)
	-- Techo a dos aguas
	makeWedge({ Name = "RoofL", Size = Vector3.new(32, 6, 13), CFrame = cf * CFrame.new(0, 21, -5.5), Color = Color3.fromRGB(78, 52, 34), Material = Enum.Material.WoodPlanks, Parent = m })
	makeWedge({ Name = "RoofR", Size = Vector3.new(32, 6, 13), CFrame = cf * CFrame.new(0, 21, 5.5) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(78, 52, 34), Material = Enum.Material.WoodPlanks, Parent = m })
	-- Porche con postes y toldo
	makePart({ Name = "PorchDeck", Size = Vector3.new(31, 1.4, 8), CFrame = cf * CFrame.new(0, 0.7, -14.5), Color = Color3.fromRGB(108, 74, 44), Material = Enum.Material.WoodPlanks, Parent = m })
	makePart({ Name = "PorchRoof", Size = Vector3.new(31.5, 1.0, 9), CFrame = cf * CFrame.new(0, 11.5, -14.5) * CFrame.Angles(math.rad(-10), 0, 0), Color = Color3.fromRGB(82, 54, 34), Material = Enum.Material.WoodPlanks, CanCollide = false, Parent = m })
	for _, px in ipairs({ -14, -5, 5, 14 }) do
		makePart({ Name = "PorchPost", Size = Vector3.new(1.1, 11, 1.1), CFrame = cf * CFrame.new(px, 6.0, -17.8), Color = Color3.fromRGB(88, 60, 36), Material = Enum.Material.Wood, Parent = m })
	end
	-- Ventanas cálidas
	for _, wx in ipairs({ -9.5, 9.5 }) do
		makePart({ Name = "WinGlow", Size = Vector3.new(5.5, 5.5, 0.4), CFrame = cf * CFrame.new(wx, 6.8, -11.1), Color = Color3.fromRGB(255, 215, 120), Material = Enum.Material.Neon, CanCollide = false, Parent = m })
		makePart({ Name = "WinUp", Size = Vector3.new(5.0, 5.0, 0.4), CFrame = cf * CFrame.new(wx, 14.5, -11.1), Color = Color3.fromRGB(255, 215, 120), Material = Enum.Material.Neon, CanCollide = false, Parent = m })
	end
	makePart({ Name = "DoorFrame", Size = Vector3.new(5.5, 8.2, 0.6), CFrame = cf * CFrame.new(0, 5.0, -11.1), Color = Color3.fromRGB(68, 42, 24), Material = Enum.Material.Wood, CanCollide = false, Parent = m })

	m:SetAttribute("Health", 65)
	CollectionService:AddTag(m, "DestructibleStructure")
	return m
end

-- Locomotora a vapor detallada con ténder de carbón
function ArenaProps.BuildSteamLocomotive(parent: Instance, startPos: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "GhostLocomotive"
	m.Parent = parent

	local base = makePart({ Name = "LocoFrame", Size = Vector3.new(30, 3.0, 11), CFrame = CFrame.new(startPos), Color = Color3.fromRGB(38, 38, 42), Material = Enum.Material.Metal, Parent = m })
	m.PrimaryPart = base

	local function weldToBase(p: BasePart)
		p.Anchored = false
		local w = Instance.new("WeldConstraint")
		w.Part0 = base
		w.Part1 = p
		w.Parent = p
	end

	-- Caldera cilíndrica
	local boiler = makePart({ Name = "Boiler", Size = Vector3.new(20, 8.5, 8.5), CFrame = base.CFrame * CFrame.new(4, 5.5, 0), Color = Color3.fromRGB(30, 32, 36), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Parent = m })
	weldToBase(boiler)
	for _, bx in ipairs({ -1, 5, 11 }) do
		local band = makePart({ Name = "BrassBand", Size = Vector3.new(0.8, 8.8, 8.8), CFrame = base.CFrame * CFrame.new(bx, 5.5, 0), Color = Color3.fromRGB(205, 165, 65), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
		weldToBase(band)
	end
	-- Chimenea con humo
	local stack = makePart({ Name = "Smokestack", Size = Vector3.new(5.5, 2.8, 2.8), CFrame = base.CFrame * CFrame.new(11, 11.5, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(25, 25, 28), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
	weldToBase(stack)
	local smoke = Instance.new("Smoke")
	smoke.Size = 7
	smoke.RiseVelocity = 14
	smoke.Opacity = 0.55
	smoke.Color = Color3.fromRGB(165, 160, 155)
	smoke.Parent = stack
	-- Cabina del maquinista
	local cab = makePart({ Name = "Cab", Size = Vector3.new(10, 10, 11.5), CFrame = base.CFrame * CFrame.new(-9.5, 6.2, 0), Color = Color3.fromRGB(130, 35, 32), Material = Enum.Material.Metal, Parent = m })
	weldToBase(cab)
	local cabRoof = makePart({ Name = "CabRoof", Size = Vector3.new(12, 1.2, 13), CFrame = base.CFrame * CFrame.new(-9.5, 11.6, 0), Color = Color3.fromRGB(45, 45, 50), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	weldToBase(cabRoof)
	-- Quitanieves frontal (Cowcatcher)
	local catcher = makeWedge({ Name = "Cowcatcher", Size = Vector3.new(11, 4.5, 6), CFrame = base.CFrame * CFrame.new(18, 0.2, 0) * CFrame.Angles(0, math.rad(-90), 0), Color = Color3.fromRGB(160, 45, 35), Material = Enum.Material.Metal, Parent = m })
	weldToBase(catcher)
	-- Faro frontal (SpotLight anclado al PrimaryPart para evitar retraso visual al moverse)
	local lamp = makePart({ Name = "Headlamp", Size = Vector3.new(1.5, 2.8, 2.8), CFrame = base.CFrame * CFrame.new(14.5, 7.5, 0), Color = Color3.fromRGB(255, 240, 180), Material = Enum.Material.Neon, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
	weldToBase(lamp)
	local spot = Instance.new("SpotLight")
	spot.Name = "TrainHeadlightSpot"
	spot.Face = Enum.NormalId.Right
	spot.Range = 60
	spot.Brightness = 2.8
	spot.Angle = 55
	spot.Shadows = false
	spot.Color = Color3.fromRGB(255, 235, 175)
	spot.Parent = base
	-- 6 ruedas de hierro
	for _, wx in ipairs({ -10, 0, 9 }) do
		for _, wz in ipairs({ -5.6, 5.6 }) do
			local wh = makePart({ Name = "LocoWheel", Size = Vector3.new(1.1, 4.4, 4.4), CFrame = base.CFrame * CFrame.new(wx, -1.6, wz) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(65, 65, 72), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
			weldToBase(wh)
		end
	end
	return m
end

-- Vagón ferroviario independiente (permite aparecer/desaparecer vagón por vagón)
function ArenaProps.BuildTrainCar(parent: Instance?, carKind: string, startPos: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "TrainCar_" .. carKind
	if parent then
		m.Parent = parent
	end

	local base = makePart({ Name = "CarFrame", Size = Vector3.new(26, 2.4, 10.5), CFrame = CFrame.new(startPos), Color = Color3.fromRGB(40, 38, 38), Material = Enum.Material.Metal, Parent = m })
	m.PrimaryPart = base

	local function weldToBase(p: BasePart)
		p.Anchored = false
		local w = Instance.new("WeldConstraint")
		w.Part0 = base
		w.Part1 = p
		w.Parent = p
	end

	-- 4 ruedas de hierro
	for _, wx in ipairs({ -9.5, 9.5 }) do
		for _, wz in ipairs({ -5.3, 5.3 }) do
			local wh = makePart({ Name = "CarWheel", Size = Vector3.new(1.1, 3.8, 3.8), CFrame = base.CFrame * CFrame.new(wx, -1.6, wz) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(65, 65, 72), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
			weldToBase(wh)
		end
	end

	-- Topes de acople en ambos extremos
	for _, cx in ipairs({ -14, 14 }) do
		local coupler = makePart({ Name = "Coupler", Size = Vector3.new(2.2, 1.0, 2.0), CFrame = base.CFrame * CFrame.new(cx, -0.2, 0), Color = Color3.fromRGB(52, 52, 58), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
		weldToBase(coupler)
	end

	if carKind == "Tender" then
		local body = makePart({ Name = "TenderBody", Size = Vector3.new(23, 6.2, 10.2), CFrame = base.CFrame * CFrame.new(0, 4.1, 0), Color = Color3.fromRGB(42, 38, 36), Material = Enum.Material.Metal, Parent = m })
		weldToBase(body)
		local coal = makePart({ Name = "CoalPile", Size = Vector3.new(19, 2.4, 8.6), CFrame = base.CFrame * CFrame.new(0, 7.6, 0), Color = Color3.fromRGB(22, 22, 24), Material = Enum.Material.Slate, CanCollide = false, Parent = m })
		weldToBase(coal)
	elseif carKind == "BoxcarRed" or carKind == "BoxcarGreen" then
		local bodyColor = if carKind == "BoxcarRed" then Color3.fromRGB(132, 46, 36) else Color3.fromRGB(48, 86, 52)
		local body = makePart({ Name = "BoxBody", Size = Vector3.new(25, 10.0, 10.6), CFrame = base.CFrame * CFrame.new(0, 6.0, 0), Color = bodyColor, Material = Enum.Material.WoodPlanks, Parent = m })
		weldToBase(body)
		local roof = makePart({ Name = "BoxRoof", Size = Vector3.new(25.8, 1.0, 11.2), CFrame = base.CFrame * CFrame.new(0, 11.2, 0), Color = Color3.fromRGB(62, 58, 56), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
		weldToBase(roof)
		for _, dz in ipairs({ -5.45, 5.45 }) do
			local door = makePart({ Name = "SlidingDoor", Size = Vector3.new(6.8, 7.6, 0.5), CFrame = base.CFrame * CFrame.new(0, 5.6, dz), Color = Color3.fromRGB(78, 38, 30), Material = Enum.Material.Wood, CanCollide = false, Parent = m })
			weldToBase(door)
		end
	elseif carKind == "Flatcar" then
		local deck = makePart({ Name = "WoodDeck", Size = Vector3.new(25.5, 0.8, 10.6), CFrame = base.CFrame * CFrame.new(0, 1.4, 0), Color = Color3.fromRGB(118, 84, 52), Material = Enum.Material.WoodPlanks, Parent = m })
		weldToBase(deck)
		-- Troncos y cajas amarradas
		for _, lz in ipairs({ -2.8, 0, 2.8 }) do
			local log1 = makePart({ Name = "LogBottom", Size = Vector3.new(21, 2.4, 2.4), CFrame = base.CFrame * CFrame.new(-1.5, 3.0, lz), Color = Color3.fromRGB(96, 62, 36), Material = Enum.Material.Wood, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
			weldToBase(log1)
		end
		for _, lz in ipairs({ -1.4, 1.4 }) do
			local log2 = makePart({ Name = "LogTop", Size = Vector3.new(21, 2.4, 2.4), CFrame = base.CFrame * CFrame.new(-1.5, 5.1, lz), Color = Color3.fromRGB(106, 70, 42), Material = Enum.Material.Wood, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
			weldToBase(log2)
		end
		for _, sx in ipairs({ -7, 4 }) do
			local strap = makePart({ Name = "Strap", Size = Vector3.new(0.8, 5.0, 9.0), CFrame = base.CFrame * CFrame.new(sx, 4.0, 0), Color = Color3.fromRGB(45, 45, 48), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
			weldToBase(strap)
		end
	elseif carKind == "Tanker" then
		local tank = makePart({ Name = "TankBody", Size = Vector3.new(23, 8.2, 8.2), CFrame = base.CFrame * CFrame.new(0, 5.4, 0), Color = Color3.fromRGB(145, 150, 156), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Parent = m })
		weldToBase(tank)
		for _, bx in ipairs({ -7, 0, 7 }) do
			local band = makePart({ Name = "TankBand", Size = Vector3.new(0.9, 8.5, 8.5), CFrame = base.CFrame * CFrame.new(bx, 5.4, 0), Color = Color3.fromRGB(48, 50, 56), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
			weldToBase(band)
		end
		local dome = makePart({ Name = "TankDome", Size = Vector3.new(2.2, 3.6, 3.6), CFrame = base.CFrame * CFrame.new(0, 9.8, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(122, 126, 132), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
		weldToBase(dome)
	elseif carKind == "Caboose" then
		local body = makePart({ Name = "CabooseBody", Size = Vector3.new(22, 9.0, 10.4), CFrame = base.CFrame * CFrame.new(0, 5.5, 0), Color = Color3.fromRGB(168, 36, 32), Material = Enum.Material.WoodPlanks, Parent = m })
		weldToBase(body)
		local roof = makePart({ Name = "CabooseRoof", Size = Vector3.new(25.2, 1.0, 11.2), CFrame = base.CFrame * CFrame.new(0, 10.4, 0), Color = Color3.fromRGB(52, 46, 44), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
		weldToBase(roof)
		local cupola = makePart({ Name = "Cupola", Size = Vector3.new(7.5, 4.0, 7.5), CFrame = base.CFrame * CFrame.new(0, 12.6, 0), Color = Color3.fromRGB(152, 34, 30), Material = Enum.Material.WoodPlanks, CanCollide = false, Parent = m })
		weldToBase(cupola)
		local cupolaRoof = makePart({ Name = "CupolaRoof", Size = Vector3.new(8.6, 0.9, 8.6), CFrame = base.CFrame * CFrame.new(0, 14.9, 0), Color = Color3.fromRGB(48, 44, 42), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
		weldToBase(cupolaRoof)
		for _, wz in ipairs({ -5.3, 5.3 }) do
			local win = makePart({ Name = "CabooseWin", Size = Vector3.new(4.2, 3.0, 0.4), CFrame = base.CFrame * CFrame.new(-5.5, 6.4, wz), Color = Color3.fromRGB(255, 222, 135), Material = Enum.Material.Neon, CanCollide = false, Parent = m })
			weldToBase(win)
		end
		local tailLamp = makePart({ Name = "TailLamp", Size = Vector3.new(1.2, 2.2, 2.2), CFrame = base.CFrame * CFrame.new(-12.2, 5.2, 0), Color = Color3.fromRGB(255, 40, 40), Material = Enum.Material.Neon, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
		weldToBase(tailLamp)
	end

	return m
end

-- Boca de túnel ferroviario realista del Oeste con interior hueco oscuro y portal iluminado
-- xPos es la boca frontal del túnel; facingDir = 1 apunta hacia +X (Oeste), -1 hacia -X (Este)
function ArenaProps.BuildRailTunnel(parent: Instance, xPos: number, facingDir: number): Model
	local m = Instance.new("Model")
	m.Name = "RailTunnel_" .. (if facingDir > 0 then "West" else "East")
	m.Parent = parent

	local dirIn = -facingDir
	local tunnelLen = 84
	local centerX = xPos + dirIn * (tunnelLen * 0.5)

	-- Paredes laterales gruesas de roca (abertura despejada Z en [-9, 9])
	local sideL = makePart({ Name = "TunnelSideL", Size = Vector3.new(tunnelLen, 34, 24), CFrame = CFrame.new(centerX, 17, -21), Color = Color3.fromRGB(132, 98, 72), Material = Enum.Material.Rock, CanCollide = true, Parent = m })
	m.PrimaryPart = sideL
	makePart({ Name = "TunnelSideR", Size = Vector3.new(tunnelLen, 34, 24), CFrame = CFrame.new(centerX, 17, 21), Color = Color3.fromRGB(132, 98, 72), Material = Enum.Material.Rock, CanCollide = true, Parent = m })

	-- Techo grueso de roca / mesa sobre la abertura (Y en [20, 42])
	makePart({ Name = "TunnelRoof", Size = Vector3.new(tunnelLen + 4, 22, 66), CFrame = CFrame.new(centerX, 31, 0), Color = Color3.fromRGB(156, 118, 78), Material = Enum.Material.Sandstone, CanCollide = true, Parent = m })

	-- Muros de contención / ladera a los costados para fundirse con el perímetro sin huecos
	for _, zSide in ipairs({ -42, 42 }) do
		makePart({ Name = "WingWall", Size = Vector3.new(70, 42, 22), CFrame = CFrame.new(centerX + dirIn * 8, 21, zSide), Color = Color3.fromRGB(146, 108, 74), Material = Enum.Material.Sandstone, CanCollide = true, Parent = m })
	end

	-- Revestimiento interior oscuro hueco (no colisiona para que el tren entre suavemente)
	local darkColor = Color3.fromRGB(10, 10, 12)
	makePart({ Name = "InnerWallL", Size = Vector3.new(tunnelLen - 2, 20.5, 0.8), CFrame = CFrame.new(centerX, 10.25, -9.2), Color = darkColor, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
	makePart({ Name = "InnerWallR", Size = Vector3.new(tunnelLen - 2, 20.5, 0.8), CFrame = CFrame.new(centerX, 10.25, 9.2), Color = darkColor, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
	makePart({ Name = "InnerCeiling", Size = Vector3.new(tunnelLen - 2, 0.8, 19.2), CFrame = CFrame.new(centerX, 20.2, 0), Color = darkColor, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
	makePart({ Name = "TunnelBackWall", Size = Vector3.new(2, 22, 22), CFrame = CFrame.new(xPos + dirIn * 82, 11, 0), Color = darkColor, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })

	-- Portal frontal de mampostería de arenisca (sobresale en xPos)
	local archColor = Color3.fromRGB(168, 128, 88)
	makePart({ Name = "PortalColL", Size = Vector3.new(5.5, 24, 6.0), CFrame = CFrame.new(xPos + facingDir * 1.2, 12, -12.0), Color = archColor, Material = Enum.Material.Sandstone, CanCollide = false, Parent = m })
	makePart({ Name = "PortalColR", Size = Vector3.new(5.5, 24, 6.0), CFrame = CFrame.new(xPos + facingDir * 1.2, 12, 12.0), Color = archColor, Material = Enum.Material.Sandstone, CanCollide = false, Parent = m })
	makePart({ Name = "PortalLintel", Size = Vector3.new(6.0, 6.5, 30.0), CFrame = CFrame.new(xPos + facingDir * 1.4, 23.25, 0), Color = archColor, Material = Enum.Material.Sandstone, CanCollide = false, Parent = m })

	-- Marco frontal de vigas de madera oscura y traviesas diagonales en las esquinas
	local woodColor = Color3.fromRGB(78, 48, 30)
	local fx = xPos + facingDir * 3.2
	makePart({ Name = "TimberL", Size = Vector3.new(2.2, 20.4, 2.2), CFrame = CFrame.new(fx, 10.2, -9.0), Color = woodColor, Material = Enum.Material.Wood, CanCollide = false, Parent = m })
	makePart({ Name = "TimberR", Size = Vector3.new(2.2, 20.4, 2.2), CFrame = CFrame.new(fx, 10.2, 9.0), Color = woodColor, Material = Enum.Material.Wood, CanCollide = false, Parent = m })
	makePart({ Name = "TimberBeam", Size = Vector3.new(2.6, 2.4, 20.8), CFrame = CFrame.new(fx, 20.4, 0), Color = woodColor, Material = Enum.Material.Wood, CanCollide = false, Parent = m })
	makePart({ Name = "BraceL", Size = Vector3.new(1.6, 1.6, 6.2), CFrame = CFrame.new(fx, 17.5, -7.2) * CFrame.Angles(math.rad(-45), 0, 0), Color = woodColor, Material = Enum.Material.Wood, CanCollide = false, Parent = m })
	makePart({ Name = "BraceR", Size = Vector3.new(1.6, 1.6, 6.2), CFrame = CFrame.new(fx, 17.5, 7.2) * CFrame.Angles(math.rad(45), 0, 0), Color = woodColor, Material = Enum.Material.Wood, CanCollide = false, Parent = m })

	-- Dos faroles de hierro con luz ámbar cálida a los lados de la boca del túnel
	local lx = xPos + facingDir * 4.2
	for _, lz in ipairs({ -10.8, 10.8 }) do
		makePart({ Name = "LanternBracket", Size = Vector3.new(1.8, 0.5, 0.5), CFrame = CFrame.new(lx - facingDir * 0.6, 14.8, lz), Color = Color3.fromRGB(36, 36, 40), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
		local lantern = makePart({ Name = "TunnelLantern", Size = Vector3.new(1.2, 1.8, 1.2), CFrame = CFrame.new(lx, 14.0, lz), Color = Color3.fromRGB(255, 195, 95), Material = Enum.Material.Neon, CanCollide = false, Parent = m })
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 185, 85)
		light.Range = 28
		light.Brightness = 2.2
		light.Parent = lantern
	end

	return m
end

-- Granero rojo con techo a dos aguas, silos plateados y molino de viento
function ArenaProps.BuildRedBarn(parent: Instance, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "ValleyRedBarn"
	m.Parent = parent

	local main = makePart({ Name = "BarnBody", Size = Vector3.new(44, 22, 34), CFrame = cf * CFrame.new(0, 11, 0), Color = Color3.fromRGB(168, 38, 34), Material = Enum.Material.WoodPlanks, Parent = m })
	m.PrimaryPart = main
	-- Techo gambrel doble
	makeWedge({ Name = "BarnRoofL", Size = Vector3.new(36, 12, 23.5), CFrame = cf * CFrame.new(-11.5, 28, 0) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(68, 62, 58), Material = Enum.Material.Slate, Parent = m })
	makeWedge({ Name = "BarnRoofR", Size = Vector3.new(36, 12, 23.5), CFrame = cf * CFrame.new(11.5, 28, 0) * CFrame.Angles(0, math.rad(-90), 0), Color = Color3.fromRGB(68, 62, 58), Material = Enum.Material.Slate, Parent = m })
	-- Puerta blanca con cruceta
	makePart({ Name = "DoorBg", Size = Vector3.new(15, 13, 0.7), CFrame = cf * CFrame.new(0, 6.6, -17.1), Color = Color3.fromRGB(240, 236, 225), Material = Enum.Material.WoodPlanks, CanCollide = false, Parent = m })
	makePart({ Name = "DoorInner", Size = Vector3.new(13, 11, 0.9), CFrame = cf * CFrame.new(0, 6.6, -17.1), Color = Color3.fromRGB(152, 34, 30), Material = Enum.Material.WoodPlanks, CanCollide = false, Parent = m })
	makePart({ Name = "HayLoft", Size = Vector3.new(7, 6, 0.7), CFrame = cf * CFrame.new(0, 17, -17.1), Color = Color3.fromRGB(35, 28, 22), Material = Enum.Material.Wood, CanCollide = false, Parent = m })
	-- Silos plateados
	for i, sx in ipairs({ 30, 46 }) do
		makePart({ Name = "Silo_" .. i, Size = Vector3.new(34, 14, 14), CFrame = cf * CFrame.new(sx, 17, 6) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(192, 198, 205), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Parent = m })
		makePart({ Name = "SiloDome_" .. i, Size = Vector3.new(14.5, 12, 14.5), CFrame = cf * CFrame.new(sx, 34, 6), Color = Color3.fromRGB(170, 176, 185), Material = Enum.Material.Metal, Shape = Enum.PartType.Ball, CanCollide = false, Parent = m })
	end

	m:SetAttribute("Health", 85)
	CollectionService:AddTag(m, "DestructibleStructure")
	return m
end

-- Cabaña alpina estilo A-Frame con chimenea humeante
function ArenaProps.BuildAlpineLodge(parent: Instance, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "AlpineLodge"
	m.Parent = parent

	local base = makePart({ Name = "LodgeBase", Size = Vector3.new(38, 16, 28), CFrame = cf * CFrame.new(0, 8, 0), Color = Color3.fromRGB(115, 74, 44), Material = Enum.Material.WoodPlanks, Parent = m })
	m.PrimaryPart = base
	makePart({ Name = "Deck", Size = Vector3.new(44, 1.8, 12), CFrame = cf * CFrame.new(0, 0.9, -19), Color = Color3.fromRGB(98, 66, 40), Material = Enum.Material.WoodPlanks, Parent = m })
	makeWedge({ Name = "RoofSnowL", Size = Vector3.new(42, 16, 18), CFrame = cf * CFrame.new(0, 24, -8.5), Color = Color3.fromRGB(240, 248, 255), Material = Enum.Material.Snow, Parent = m })
	makeWedge({ Name = "RoofSnowR", Size = Vector3.new(42, 16, 18), CFrame = cf * CFrame.new(0, 24, 8.5) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(240, 248, 255), Material = Enum.Material.Snow, Parent = m })
	-- Chimenea de piedra con humo
	local chimney = makePart({ Name = "Chimney", Size = Vector3.new(5.5, 22, 5.5), CFrame = cf * CFrame.new(13, 22, 6), Color = Color3.fromRGB(110, 114, 120), Material = Enum.Material.Cobblestone, Parent = m })
	local smoke = Instance.new("Smoke")
	smoke.Size = 5
	smoke.RiseVelocity = 10
	smoke.Opacity = 0.35
	smoke.Parent = chimney
	for _, wx in ipairs({ -11, 0, 11 }) do
		makePart({ Name = "LodgeWin", Size = Vector3.new(7, 6.5, 0.5), CFrame = cf * CFrame.new(wx, 8.5, -14.2), Color = Color3.fromRGB(255, 215, 110), Material = Enum.Material.Neon, CanCollide = false, Parent = m })
	end
	return m
end

-- Pino realista de 3 niveles (soporta tag AvalancheTree)
function ArenaProps.BuildRealisticPine(parent: Instance, pos: Vector3, isSnowy: boolean, isAvalancheTrigger: boolean?): Model
	local m = Instance.new("Model")
	m.Name = if isAvalancheTrigger then "AvalanchePine" else "PineTree"
	m.Parent = parent

	local trunk = makePart({ Name = "Trunk", Size = Vector3.new(if isAvalancheTrigger then 14 else 11, 3.0, 3.0), CFrame = CFrame.new(pos.X, 5.5, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(98, 65, 38), Material = Enum.Material.Wood, Shape = Enum.PartType.Cylinder, Parent = m })
	m.PrimaryPart = trunk
	local leafColor = if isAvalancheTrigger then Color3.fromRGB(48, 138, 62) else Color3.fromRGB(38, 98, 48)
	local tiers = {
		{ Y = 11, W = 16, H = 9 },
		{ Y = 17.5, W = 12, H = 8.5 },
		{ Y = 23.5, W = 7.5, H = 7.5 },
	}
	for idx, tier in ipairs(tiers) do
		makePart({
			Name = "Foliage_" .. idx,
			Size = Vector3.new(tier.W, tier.H * 0.72, tier.W),
			CFrame = CFrame.new(pos.X, tier.Y, pos.Z) * CFrame.Angles(0, math.rad(idx * 25), 0),
			Color = leafColor,
			Material = Enum.Material.Grass,
			CanCollide = false,
			Parent = m,
		})
		if isSnowy then
			makePart({
				Name = "SnowCap_" .. idx,
				Size = Vector3.new(tier.W * 0.92, 1.4, tier.W * 0.92),
				CFrame = CFrame.new(pos.X, tier.Y + tier.H * 0.36, pos.Z) * CFrame.Angles(0, math.rad(idx * 25), 0),
				Color = Color3.fromRGB(238, 246, 255),
				Material = Enum.Material.Snow,
				CanCollide = false,
				Parent = m,
			})
		end
	end

	if isAvalancheTrigger then
		trunk:SetAttribute("IsShootableTrigger", true)
		trunk:SetAttribute("Triggered", false)
		m:SetAttribute("Health", 25)
		CollectionService:AddTag(m, "AvalancheTree")
		CollectionService:AddTag(m, "DestructibleStructure")
	end
	return m
end

-- Cactus saguaro realista con 2 brazos asimétricos
function ArenaProps.BuildSaguaroCactus(parent: Instance, pos: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "SaguaroCactus"
	m.Parent = parent

	local main = makePart({ Name = "CactusMain", Size = Vector3.new(13, 2.3, 2.3), CFrame = CFrame.new(pos.X, 6.5, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(56, 128, 56), Material = Enum.Material.Grass, Shape = Enum.PartType.Cylinder, Parent = m })
	m.PrimaryPart = main
	local armColor = Color3.fromRGB(56, 128, 56)
	makePart({ Name = "ArmLH", Size = Vector3.new(4.0, 1.7, 1.7), CFrame = CFrame.new(pos.X - 2.6, 7.2, pos.Z), Color = armColor, Material = Enum.Material.Grass, CanCollide = false, Parent = m })
	makePart({ Name = "ArmLV", Size = Vector3.new(5.0, 1.7, 1.7), CFrame = CFrame.new(pos.X - 4.1, 9.5, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = armColor, Material = Enum.Material.Grass, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
	makePart({ Name = "ArmRH", Size = Vector3.new(3.6, 1.6, 1.6), CFrame = CFrame.new(pos.X + 2.4, 5.8, pos.Z), Color = armColor, Material = Enum.Material.Grass, CanCollide = false, Parent = m })
	makePart({ Name = "ArmRV", Size = Vector3.new(4.4, 1.6, 1.6), CFrame = CFrame.new(pos.X + 3.8, 7.8, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = armColor, Material = Enum.Material.Grass, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
	return m
end

-- Avión comercial abandonado con alas tipo rampa y cola alta
function ArenaProps.BuildWreckedAirliner(parent: Instance, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "WreckedAirliner"
	m.Parent = parent

	local fuse = makePart({ Name = "Fuselage", Size = Vector3.new(72, 14, 14), CFrame = cf * CFrame.new(0, 7, 0), Color = Color3.fromRGB(192, 196, 202), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Parent = m })
	m.PrimaryPart = fuse
	makePart({ Name = "NoseCone", Size = Vector3.new(13, 13.5, 13.5), CFrame = cf * CFrame.new(36, 7, 0), Color = Color3.fromRGB(178, 182, 188), Material = Enum.Material.Metal, Shape = Enum.PartType.Ball, Parent = m })
	makePart({ Name = "CockpitGlass", Size = Vector3.new(4.5, 3.2, 8.5), CFrame = cf * CFrame.new(37.5, 9.8, 0), Color = Color3.fromRGB(35, 58, 78), Material = Enum.Material.Glass, Transparency = 0.2, CanCollide = false, Parent = m })
	-- Aleta caudal
	makeWedge({ Name = "TailFin", Size = Vector3.new(2.2, 22, 18), CFrame = cf * CFrame.new(-30, 21, 0) * CFrame.Angles(0, math.rad(-90), 0), Color = Color3.fromRGB(185, 65, 45), Material = Enum.Material.Metal, Parent = m })
	-- Alas inclinadas como rampas conducibles
	makeWedge({ Name = "WingL", Size = Vector3.new(28, 7.5, 34), CFrame = cf * CFrame.new(2, 3.8, -22), Color = Color3.fromRGB(165, 170, 176), Material = Enum.Material.Metal, Parent = m })
	makeWedge({ Name = "WingR", Size = Vector3.new(28, 7.5, 34), CFrame = cf * CFrame.new(2, 3.8, 22) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(165, 170, 176), Material = Enum.Material.Metal, Parent = m })
	-- Turbinas bajo las alas
	for _, ez in ipairs({ -16, 16 }) do
		makePart({ Name = "Engine", Size = Vector3.new(10, 5.2, 5.2), CFrame = cf * CFrame.new(11, 5.5, ez), Color = Color3.fromRGB(85, 90, 96), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
	end
	return m
end

-- Meseta escalonada de roca roja (Canyonlands)
function ArenaProps.BuildCanyonButte(parent: Instance, pos: Vector3, baseSize: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "CanyonButte"
	m.Parent = parent

	local tier1 = makePart({ Name = "ButteBase", Size = baseSize, CFrame = CFrame.new(pos.X, baseSize.Y * 0.5, pos.Z), Color = Color3.fromRGB(162, 78, 52), Material = Enum.Material.Sandstone, Parent = m })
	m.PrimaryPart = tier1
	makePart({ Name = "ButteMid", Size = Vector3.new(baseSize.X * 0.86, baseSize.Y * 0.55, baseSize.Z * 0.86), CFrame = CFrame.new(pos.X, baseSize.Y + baseSize.Y * 0.275, pos.Z), Color = Color3.fromRGB(178, 92, 60), Material = Enum.Material.Rock, Parent = m })
	makePart({ Name = "ButteCap", Size = Vector3.new(baseSize.X * 0.78, 3.5, baseSize.Z * 0.78), CFrame = CFrame.new(pos.X, baseSize.Y * 1.55 + 1.5, pos.Z), Color = Color3.fromRGB(145, 68, 46), Material = Enum.Material.Sandstone, Parent = m })
	return m
end

-- Torre petrolera de celosía abierta + tanque esférico explosivo
function ArenaProps.BuildOilDerrick(parent: Instance, pos: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "OilDerrick"
	m.Parent = parent

	local deck = makePart({ Name = "BasePad", Size = Vector3.new(26, 2, 26), CFrame = CFrame.new(pos.X, 1, pos.Z), Color = Color3.fromRGB(78, 76, 74), Material = Enum.Material.Concrete, Parent = m })
	m.PrimaryPart = deck
	-- 4 patas de acero inclinadas
	for _, sx in ipairs({ -8, 8 }) do
		for _, sz in ipairs({ -8, 8 }) do
			local legCF = CFrame.lookAt(Vector3.new(pos.X + sx * 0.75, 22, pos.Z + sz * 0.75), Vector3.new(pos.X, 46, pos.Z))
			makePart({ Name = "DerrickLeg", Size = Vector3.new(1.8, 1.8, 44), CFrame = legCF, Color = Color3.fromRGB(62, 64, 68), Material = Enum.Material.Metal, Parent = m })
		end
	end
	makePart({ Name = "CrownPlatform", Size = Vector3.new(12, 2, 12), CFrame = CFrame.new(pos.X, 44, pos.Z), Color = Color3.fromRGB(95, 72, 48), Material = Enum.Material.DiamondPlate, Parent = m })
	-- Tanque esférico presurizado etiquetado como ExplosiveTank
	local tank = makePart({ Name = "FuelSphere", Size = Vector3.new(18, 18, 18), CFrame = CFrame.new(pos.X + 26, 12, pos.Z), Color = Color3.fromRGB(225, 215, 200), Material = Enum.Material.Metal, Shape = Enum.PartType.Ball, Parent = m })
	makePart({ Name = "TankStripe", Size = Vector3.new(18.4, 2.8, 18.4), CFrame = tank.CFrame, Color = Color3.fromRGB(235, 115, 30), Material = Enum.Material.Neon, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = tank })
	tank:SetAttribute("Health", 30)
	CollectionService:AddTag(tank, "ExplosiveTank")
	return m
end

-- Hotel Casino de Las Vegas con neón y pórtico
function ArenaProps.BuildCasinoHotel(parent: Instance, cf: CFrame, neonColor: Color3, title: string): Model
	local m = Instance.new("Model")
	m.Name = "Casino_" .. title
	m.Parent = parent

	local podium = makePart({ Name = "Podium", Size = Vector3.new(66, 22, 48), CFrame = cf * CFrame.new(0, 11, 0), Color = Color3.fromRGB(46, 40, 62), Material = Enum.Material.Concrete, Parent = m })
	m.PrimaryPart = podium
	local tower = makePart({ Name = "Tower", Size = Vector3.new(44, 72, 28), CFrame = cf * CFrame.new(0, 56, 8), Color = Color3.fromRGB(36, 32, 54), Material = Enum.Material.SmoothPlastic, Parent = m })
	-- Bandas luminosas de ventanas
	for floor = 1, 5 do
		makePart({ Name = "WinBand_" .. floor, Size = Vector3.new(45, 3.0, 29), CFrame = cf * CFrame.new(0, 24 + floor * 12, 8), Color = Color3.fromRGB(255, 225, 145), Material = Enum.Material.Neon, CanCollide = false, Parent = m })
	end
	makePart({ Name = "CrownNeon", Size = Vector3.new(46, 3.2, 30), CFrame = tower.CFrame * CFrame.new(0, 36, 0), Color = neonColor, Material = Enum.Material.Neon, CanCollide = false, Parent = m })
	-- Pórtico de entrada
	makePart({ Name = "Canopy", Size = Vector3.new(36, 2.5, 18), CFrame = cf * CFrame.new(0, 14, -31), Color = neonColor, Material = Enum.Material.Neon, CanCollide = false, Parent = m })
	for _, cx in ipairs({ -15, 15 }) do
		makePart({ Name = "CanopyCol", Size = Vector3.new(2.5, 14, 2.5), CFrame = cf * CFrame.new(cx, 7, -38), Color = Color3.fromRGB(220, 215, 200), Material = Enum.Material.Marble, Parent = m })
	end
	local marquee = makePart({ Name = "Marquee", Size = Vector3.new(42, 10, 1.5), CFrame = cf * CFrame.new(0, 27, -24.5), Color = Color3.fromRGB(20, 16, 32), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
	addSignGui(marquee, title, Color3.fromRGB(22, 18, 34), neonColor, Enum.NormalId.Front)
	return m
end

-- Hangar militar abierto (se puede atravesar manejando)
function ArenaProps.BuildDriveThroughHangar(parent: Instance, cf: CFrame, width: number, height: number, length: number): Model
	local m = Instance.new("Model")
	m.Name = "MilitaryHangar"
	m.Parent = parent

	local wallT = 4
	local sideL = makePart({ Name = "WallL", Size = Vector3.new(wallT, height, length), CFrame = cf * CFrame.new(-width * 0.5, height * 0.5, 0), Color = Color3.fromRGB(78, 84, 92), Material = Enum.Material.CorrugatedMetal, Parent = m })
	m.PrimaryPart = sideL
	makePart({ Name = "WallR", Size = Vector3.new(wallT, height, length), CFrame = cf * CFrame.new(width * 0.5, height * 0.5, 0), Color = Color3.fromRGB(78, 84, 92), Material = Enum.Material.CorrugatedMetal, Parent = m })
	makePart({ Name = "Roof", Size = Vector3.new(width + wallT, 3.5, length), CFrame = cf * CFrame.new(0, height + 1.5, 0), Color = Color3.fromRGB(62, 68, 76), Material = Enum.Material.Metal, Parent = m })
	-- Costillas exteriores del techo
	for z = -length * 0.4, length * 0.4, length * 0.2 do
		makePart({ Name = "ArchRib", Size = Vector3.new(width + wallT + 3, 2.2, 3.2), CFrame = cf * CFrame.new(0, height + 3.5, z), Color = Color3.fromRGB(115, 120, 128), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	end
	return m
end

-- Torre de radar rotativa / antena
function ArenaProps.BuildRadarTower(parent: Instance, pos: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "RadarTower"
	m.Parent = parent
	local base = makePart({ Name = "TowerStem", Size = Vector3.new(10, 42, 10), CFrame = CFrame.new(pos.X, 21, pos.Z), Color = Color3.fromRGB(92, 96, 102), Material = Enum.Material.Concrete, Parent = m })
	m.PrimaryPart = base
	makePart({ Name = "DishMount", Size = Vector3.new(14, 4, 14), CFrame = CFrame.new(pos.X, 43, pos.Z), Color = Color3.fromRGB(65, 70, 76), Material = Enum.Material.Metal, Parent = m })
	makePart({ Name = "RadarDish", Size = Vector3.new(26, 16, 2.5), CFrame = CFrame.new(pos.X, 52, pos.Z) * CFrame.Angles(math.rad(-25), 0, 0), Color = Color3.fromRGB(220, 224, 230), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	return m
end

-- Silo / tolva industrial de áridos multi-pieza para Sand Factory
function ArenaProps.BuildSandSilo(parent: Instance, pos: Vector3, title: string): Model
	local m = Instance.new("Model")
	m.Name = "SandSilo_" .. title:gsub("%s+", "_")
	m.Parent = parent

	local steelDark = Color3.fromRGB(64, 68, 76)
	local steelBody = Color3.fromRGB(142, 146, 152)
	local steelTrim = Color3.fromRGB(48, 52, 58)
	local hazardYellow = Color3.fromRGB(235, 185, 40)

	local body = makePart({
		Name = "SiloCylinder",
		Size = Vector3.new(28, 24, 24),
		CFrame = CFrame.new(pos.X, 27, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = steelBody,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = m,
	})
	m.PrimaryPart = body

	-- 4 patas de acero con zapata de concreto y franja amarilla de seguridad
	for _, lx in ipairs({ -10, 10 }) do
		for _, lz in ipairs({ -10, 10 }) do
			makePart({ Name = "FootPad", Size = Vector3.new(4.8, 1.4, 4.8), CFrame = CFrame.new(pos.X + lx, 0.7, pos.Z + lz), Color = Color3.fromRGB(110, 108, 102), Material = Enum.Material.Concrete, Parent = m })
			makePart({ Name = "LegPost", Size = Vector3.new(3.2, 14, 3.2), CFrame = CFrame.new(pos.X + lx, 7.5, pos.Z + lz), Color = steelDark, Material = Enum.Material.Metal, Parent = m })
			makePart({ Name = "LegStripe", Size = Vector3.new(3.4, 1.8, 3.4), CFrame = CFrame.new(pos.X + lx, 4.0, pos.Z + lz), Color = hazardYellow, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
		end
	end

	-- Vigas horizontales uniendo las patas
	for _, bz in ipairs({ -10, 10 }) do
		makePart({ Name = "CrossBeamX", Size = Vector3.new(23, 2.0, 2.0), CFrame = CFrame.new(pos.X, 12.5, pos.Z + bz), Color = steelDark, Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	end
	for _, bx in ipairs({ -10, 10 }) do
		makePart({ Name = "CrossBeamZ", Size = Vector3.new(2.0, 2.0, 23), CFrame = CFrame.new(pos.X + bx, 12.5, pos.Z), Color = steelDark, Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	end

	-- Embudo/tolva inferior cónica escalonada y montículo de arena debajo
	makePart({ Name = "HopperUpper", Size = Vector3.new(3.0, 19, 19), CFrame = CFrame.new(pos.X, 12.5, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = steelDark, Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
	makePart({ Name = "HopperMid", Size = Vector3.new(3.0, 12.5, 12.5), CFrame = CFrame.new(pos.X, 10.0, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = steelTrim, Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
	makePart({ Name = "HopperSpout", Size = Vector3.new(3.5, 5.2, 5.2), CFrame = CFrame.new(pos.X, 7.5, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = steelDark, Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
	makePart({ Name = "SandPile", Size = Vector3.new(2.8, 13.5, 13.5), CFrame = CFrame.new(pos.X, 1.4, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(205, 172, 118), Material = Enum.Material.Sand, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })

	-- 3 anillos metálicos de refuerzo alrededor del cilindro
	for _, ry in ipairs({ 18, 27, 36 }) do
		makePart({ Name = "SiloRing", Size = Vector3.new(1.4, 24.9, 24.9), CFrame = CFrame.new(pos.X, ry, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = steelTrim, Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
	end

	-- Cúpula superior achatada + barandilla perimetral
	makePart({ Name = "SiloDome", Size = Vector3.new(24.5, 9, 24.5), CFrame = CFrame.new(pos.X, 42, pos.Z), Color = Color3.fromRGB(118, 122, 130), Material = Enum.Material.Metal, Shape = Enum.PartType.Ball, CanCollide = false, Parent = m })
	makePart({ Name = "TopRailRing", Size = Vector3.new(0.6, 25.4, 25.4), CFrame = CFrame.new(pos.X, 42.6, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = hazardYellow, Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
	for i = 0, 7 do
		local ang = (i / 8) * math.pi * 2
		makePart({ Name = "TopPost", Size = Vector3.new(0.6, 3.2, 0.6), CFrame = CFrame.new(pos.X + math.cos(ang) * 12.2, 41.6, pos.Z + math.sin(ang) * 12.2), Color = hazardYellow, Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	end

	-- Escalera lateral metálica
	for _, rx in ipairs({ -1.3, 1.3 }) do
		makePart({ Name = "LadderRail", Size = Vector3.new(0.4, 40, 0.4), CFrame = CFrame.new(pos.X + rx, 21, pos.Z - 12.8), Color = hazardYellow, Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	end
	for ry = 3, 39, 3.2 do
		makePart({ Name = "LadderRung", Size = Vector3.new(2.6, 0.3, 0.3), CFrame = CFrame.new(pos.X, ry, pos.Z - 12.8), Color = steelTrim, Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	end

	-- Ducto inclinado lateral de descarga
	makePart({ Name = "DischargeChute", Size = Vector3.new(18, 3.6, 3.6), CFrame = CFrame.new(pos.X + 14.5, 22, pos.Z) * CFrame.Angles(0, 0, math.rad(-35)), Color = steelDark, Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })

	-- Letrero industrial frontal en el cilindro
	local signPart = makePart({ Name = "SiloSign", Size = Vector3.new(16, 4.5, 0.6), CFrame = CFrame.new(pos.X, 27, pos.Z + 12.6) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(32, 34, 38), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	addSignGui(signPart, title, Color3.fromRGB(32, 34, 38), Color3.fromRGB(255, 205, 55), Enum.NormalId.Front)

	return m
end

return ArenaProps
