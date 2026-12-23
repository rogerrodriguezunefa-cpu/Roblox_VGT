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
		-- Atardecer cálido de Las Vegas (alta visibilidad, sin oscuridad cerrada ni deslumbramiento LED)
		Lighting.Brightness = 2.4
		Lighting.Ambient = Color3.fromRGB(118, 112, 124)
		Lighting.OutdoorAmbient = Color3.fromRGB(148, 134, 138)
		atmo.Density = 0.20
		atmo.Offset = 0.12
		atmo.Color = Color3.fromRGB(235, 190, 155)
		atmo.Decay = Color3.fromRGB(145, 112, 135)
		atmo.Glare = 0.12
		atmo.Haze = 0.85
		bloom.Threshold = 1.5
		bloom.Intensity = 0.16
		bloom.Size = 16
		sunRays.Intensity = 0.08
		cc.Brightness = 0.04
		cc.Contrast = 0.07
		cc.Saturation = 0.08
		cc.TintColor = Color3.fromRGB(255, 246, 236)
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
			local bH = 75 + ((i * 53) % 120)
			local bW = 95 + ((i * 23) % 45)
			local bD = 75 + ((i * 19) % 35)
			local facadeTones = {
				Color3.fromRGB(178, 166, 148),
				Color3.fromRGB(158, 150, 142),
				Color3.fromRGB(168, 148, 134),
				Color3.fromRGB(144, 152, 164),
			}
			local trimTones = {
				Color3.fromRGB(198, 148, 68),
				Color3.fromRGB(175, 92, 68),
				Color3.fromRGB(92, 138, 162),
				Color3.fromRGB(132, 122, 108),
			}
			local tower = makePart({
				Name = "SkylineTower_" .. i,
				Size = Vector3.new(bW, bH, bD),
				CFrame = faceCenter * CFrame.new(0, bH * 0.5, 25),
				Color = facadeTones[(i % #facadeTones) + 1],
				Material = Enum.Material.Concrete,
				CanCollide = false,
				Parent = folder,
			})
			makePart({
				Name = "RoofCornice_" .. i,
				Size = Vector3.new(bW + 2.4, 3.0, bD + 2.4),
				CFrame = tower.CFrame * CFrame.new(0, bH * 0.5, 0),
				Color = trimTones[(i % #trimTones) + 1],
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				Parent = folder,
			})
			for strip = 1, 3 do
				makePart({
					Name = "WinBand_" .. i .. "_" .. strip,
					Size = Vector3.new(bW + 0.6, 3.4, 1.4),
					CFrame = tower.CFrame * CFrame.new(0, -bH * 0.25 + strip * (bH * 0.2), -bD * 0.5 - 0.15),
					Color = Color3.fromRGB(125, 152, 178),
					Material = Enum.Material.Glass,
					Transparency = 0.2,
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
-- 3. RELIEVE Y FORMACIONES ÚNICAS POR ARENA (EVITA REPETICIÓN ENTRE MAPAS)
-- =========================================================================
function ArenaProps.BuildTerrainFeatures(arena: Folder, biome: string, clearRailZ: boolean?, arenaId: string?)
	local folder = Instance.new("Folder")
	folder.Name = "TerrainFeatures"
	folder.Parent = arena

	local id = arenaId or biome
	local seed = 0
	for idx = 1, #id do
		seed = (seed * 31 + string.byte(id, idx)) % 9973
	end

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

	-- Dunas/lomas sólo en biomas naturales, con ángulos y radios propios de cada mapa
	if biome == "desert" or biome == "snow" or biome == "farm" then
		local hillCount = if id == "SandFactory" then 7 elseif biome == "snow" then 6 else 4
		for i = 1, hillCount do
			local ang = ((i / hillCount) * math.pi * 2) + ((seed % 100) * 0.031)
			local dist = 480 + ((seed + i * 73) % 175)
			local px = math.cos(ang) * dist
			local pz = math.sin(ang) * dist
			if (clearRailZ and math.abs(pz) < 52) or math.abs(px) < 48 or math.abs(pz) < 48 then
				continue
			end
			local yaw = ((seed + i * 47) % 180) - 90
			local w = 68 + ((seed + i * 19) % 28)
			local h = if biome == "farm" then 6.5 else 8.5 + (i % 3) * 1.5
			local l = 54 + ((seed + i * 23) % 20)
			local base = CFrame.new(px, 0, pz) * CFrame.Angles(0, math.rad(yaw), 0)
			makeWedge({
				Name = "HillFront_" .. i,
				Size = Vector3.new(w, h, l),
				CFrame = base * CFrame.new(0, h * 0.5, -l * 0.5),
				Color = moundColor,
				Material = moundMat,
				Parent = folder,
			})
			makeWedge({
				Name = "HillBack_" .. i,
				Size = Vector3.new(w, h, l),
				CFrame = base * CFrame.new(0, h * 0.5, l * 0.5) * CFrame.Angles(0, math.pi, 0),
				Color = moundColor,
				Material = moundMat,
				Parent = folder,
			})
		end
	end

	-- Formaciones exteriores específicas de cada arena (evita repetir los mismos 16 cubos)
	if id == "Canyonlands" then
		-- Agujas rocosas (Hoodoos) escalonadas típicas de Utah
		for i = 1, 14 do
			local ang = (i / 14) * math.pi * 2 + 0.28
			local dist = 520 + (i % 3) * 105
			local cx, cz = math.cos(ang) * dist, math.sin(ang) * dist
			if math.abs(cx) >= 42 and math.abs(cz) >= 42 then
				local h1 = 18 + (i % 4) * 7
				makePart({ Name = "HoodooBase_" .. i, Size = Vector3.new(18, h1, 18), CFrame = CFrame.new(cx, h1 * 0.5, cz) * CFrame.Angles(0, ang, 0), Color = rockColor, Material = Enum.Material.Sandstone, Parent = folder })
				makePart({ Name = "HoodooMid_" .. i, Size = Vector3.new(11, 12, 11), CFrame = CFrame.new(cx, h1 + 6, cz) * CFrame.Angles(0, ang + 0.4, 0), Color = moundColor, Material = Enum.Material.Sandstone, Parent = folder })
				makePart({ Name = "HoodooCap_" .. i, Size = Vector3.new(16, 4.5, 15), CFrame = CFrame.new(cx, h1 + 13.5, cz) * CFrame.Angles(0, ang + 0.2, math.rad(3)), Color = rockColor, Material = Enum.Material.Rock, Parent = folder })
			end
		end
	elseif id == "SkiResort" then
		-- Circuito de puertas de Slalom de esquí (rojas y azules)
		for i = 1, 10 do
			local side = if i % 2 == 0 then 1 else -1
			local gz = -380 + i * 70
			local gx = -165 + side * 34
			local flagColor = if i % 2 == 0 then Color3.fromRGB(235, 55, 55) else Color3.fromRGB(55, 135, 245)
			for _, offX in ipairs({ -11, 11 }) do
				makePart({ Name = "SlalomPole_" .. i, Size = Vector3.new(0.6, 8.5, 0.6), CFrame = CFrame.new(gx + offX, 4.25, gz), Color = flagColor, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = folder })
			end
			makePart({ Name = "SlalomBanner_" .. i, Size = Vector3.new(22, 2.2, 0.25), CFrame = CFrame.new(gx, 6.8, gz), Color = flagColor, Material = Enum.Material.Neon, Transparency = 0.2, CanCollide = false, Parent = folder })
		end
	elseif id == "AircraftGraveyard" then
		-- Turbinas de avión abandonadas dispersas en el desierto
		for i = 1, 10 do
			local ang = (i / 10) * math.pi * 2 + 0.42
			local dist = 510 + (i % 3) * 85
			local cx, cz = math.cos(ang) * dist, math.sin(ang) * dist
			local pod = makePart({ Name = "ScrapTurbine_" .. i, Size = Vector3.new(15, 8.5, 8.5), CFrame = CFrame.new(cx, 4.2, cz) * CFrame.Angles(0, ang * 1.7, 0), Color = Color3.fromRGB(148, 152, 158), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Parent = folder })
			makePart({ Name = "TurbineIntake_" .. i, Size = Vector3.new(1.2, 6.8, 6.8), CFrame = pod.CFrame * CFrame.new(7.2, 0, 0), Color = Color3.fromRGB(28, 30, 34), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = folder })
		end
	elseif id == "OilFields" then
		-- Tramos de oleoducto superficial en el anillo exterior
		for i = 1, 8 do
			local ang = (i / 8) * math.pi * 2 + 0.38
			local dist = 545
			local cx, cz = math.cos(ang) * dist, math.sin(ang) * dist
			local cf = CFrame.lookAt(Vector3.new(cx, 3.2, cz), Vector3.new(0, 3.2, 0))
			makePart({ Name = "PipelineSeg_" .. i, Size = Vector3.new(74, 4.6, 4.6), CFrame = cf * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(152, 92, 46), Material = Enum.Material.CorrugatedMetal, Shape = Enum.PartType.Cylinder, Parent = folder })
			for _, sx in ipairs({ -24, 24 }) do
				makePart({ Name = "PipeSaddle_" .. i, Size = Vector3.new(3.2, 3.6, 6.2), CFrame = cf * CFrame.new(sx, -1.4, 0), Color = Color3.fromRGB(88, 90, 96), Material = Enum.Material.Concrete, Parent = folder })
			end
		end
	elseif id == "SecretBase" then
		-- Cristales alienígenas luminosos y búnkeres angulares furtivos
		for i = 1, 10 do
			local ang = (i / 10) * math.pi * 2 + 0.31
			local dist = 540 + (i % 2) * 75
			local cx, cz = math.cos(ang) * dist, math.sin(ang) * dist
			if i % 2 == 0 then
				for c = 1, 3 do
					local h = 11 + c * 4
					makePart({
						Name = "AlienCrystal_" .. i .. "_" .. c,
						Size = Vector3.new(3.4, h, 3.4),
						CFrame = CFrame.new(cx + (c - 2) * 4.2, h * 0.45, cz) * CFrame.Angles(math.rad((c - 2) * 14), ang + c, math.rad(10)),
						Color = Color3.fromRGB(55, 245, 195),
						Material = Enum.Material.Neon,
						Parent = folder,
					})
				end
			else
				local cf = CFrame.lookAt(Vector3.new(cx, 0, cz), Vector3.new(0, 0, 0))
				makeWedge({ Name = "StealthBunker_" .. i, Size = Vector3.new(38, 12, 26), CFrame = cf * CFrame.new(0, 6, 0), Color = Color3.fromRGB(52, 58, 68), Material = Enum.Material.Concrete, Parent = folder })
				makePart({ Name = "BunkerSlit_" .. i, Size = Vector3.new(24, 1.4, 0.8), CFrame = cf * CFrame.new(0, 8.5, -13.1), Color = Color3.fromRGB(95, 255, 210), Material = Enum.Material.Neon, CanCollide = false, Parent = folder })
			end
		end
	elseif id == "GhostTown" then
		-- Mesetas bajas escalonadas de arenisca en el horizonte del Viejo Oeste
		for i = 1, 10 do
			local ang = (i / 10) * math.pi * 2 + 0.33
			local dist = 560 + (i % 3) * 80
			local cx, cz = math.cos(ang) * dist, math.sin(ang) * dist
			if math.abs(cz) >= 58 and math.abs(cx) >= 40 then
				makePart({ Name = "OutcropMesa_" .. i, Size = Vector3.new(32, 11, 24), CFrame = CFrame.new(cx, 5.5, cz) * CFrame.Angles(0, ang, 0), Color = rockColor, Material = Enum.Material.Sandstone, Parent = folder })
				makePart({ Name = "OutcropTop_" .. i, Size = Vector3.new(22, 6, 16), CFrame = CFrame.new(cx, 14, cz) * CFrame.Angles(0, ang + 0.3, 0), Color = moundColor, Material = Enum.Material.Sandstone, Parent = folder })
			end
		end
	end
end

-- =========================================================================
-- 4. TRAZADOS VIALES VARIADOS POR ARENA (PISTAS, BOULEVARDS, CAMINOS SERPENTEANTES)
-- =========================================================================
function ArenaProps.BuildRoadNetwork(arena: Folder, style: string, ringRadius: number, skipEW: boolean?, layoutType: string?)
	local folder = Instance.new("Folder")
	folder.Name = "RoadNetwork"
	folder.Parent = arena

	local layout = layoutType or "standard"
	local roadColor = if style == "dirt" then Color3.fromRGB(132, 98, 66) elseif style == "tarmac" then Color3.fromRGB(68, 72, 78) else Color3.fromRGB(46, 48, 54)
	local roadMat = if style == "dirt" then Enum.Material.Ground elseif style == "tarmac" then Enum.Material.Concrete else Enum.Material.Asphalt
	local lineColor = if style == "strip" then Color3.fromRGB(255, 215, 70) else Color3.fromRGB(235, 195, 55)
	local roadWidth = if style == "strip" then 56 elseif layout == "runway" then 64 else 38

	if layout == "runway" then
		-- Pista de aterrizaje principal ancha con marcas "Piano Key" blancas, calle diagonal y helipuerto
		makePart({ Name = "MainRunway", Size = Vector3.new(roadWidth, 0.2, 1620), CFrame = CFrame.new(0, 0.08, 0), Color = roadColor, Material = roadMat, CanCollide = false, Parent = folder })
		for d = -700, 700, 64 do
			makePart({ Name = "RunwayCenterLine", Size = Vector3.new(1.8, 0.24, 30), CFrame = CFrame.new(0, 0.11, d), Color = Color3.fromRGB(240, 242, 245), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = folder })
		end
		for _, tz in ipairs({ -740, 740 }) do
			for k = -3, 3 do
				if k ~= 0 then
					makePart({ Name = "ThresholdKey", Size = Vector3.new(4.2, 0.24, 34), CFrame = CFrame.new(k * 7.5, 0.11, tz), Color = Color3.fromRGB(240, 242, 245), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = folder })
				end
			end
		end
		makePart({ Name = "TaxiwayDiag1", Size = Vector3.new(34, 0.18, 1280), CFrame = CFrame.new(0, 0.07, 0) * CFrame.Angles(0, math.rad(52), 0), Color = roadColor, Material = roadMat, CanCollide = false, Parent = folder })
		local heliPad = makePart({ Name = "HelipadCircle", Size = Vector3.new(0.22, 58, 58), CFrame = CFrame.new(360, 0.1, 310) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(58, 62, 68), Material = Enum.Material.Concrete, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = folder })
		makePart({ Name = "HeliH_L", Size = Vector3.new(3.2, 0.25, 22), CFrame = heliPad.CFrame * CFrame.Angles(0, 0, math.rad(-90)) * CFrame.new(-7, 0.04, 0), Color = Color3.fromRGB(245, 205, 55), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = folder })
		makePart({ Name = "HeliH_R", Size = Vector3.new(3.2, 0.25, 22), CFrame = heliPad.CFrame * CFrame.Angles(0, 0, math.rad(-90)) * CFrame.new(7, 0.04, 0), Color = Color3.fromRGB(245, 205, 55), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = folder })
		makePart({ Name = "HeliH_Mid", Size = Vector3.new(14, 0.25, 3.2), CFrame = heliPad.CFrame * CFrame.Angles(0, 0, math.rad(-90)) * CFrame.new(0, 0.04, 0), Color = Color3.fromRGB(245, 205, 55), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = folder })
		return
	elseif layout == "canyon" then
		-- Senderos diagonales naturales entre las mesetas (sin cruce urbano de 90°)
		makePart({ Name = "CanyonTrailA", Size = Vector3.new(34, 0.18, 1580), CFrame = CFrame.new(0, 0.08, 0) * CFrame.Angles(0, math.rad(36), 0), Color = roadColor, Material = roadMat, CanCollide = false, Parent = folder })
		makePart({ Name = "CanyonTrailB", Size = Vector3.new(34, 0.18, 1580), CFrame = CFrame.new(0, 0.07, 0) * CFrame.Angles(0, math.rad(-42), 0), Color = roadColor, Material = roadMat, CanCollide = false, Parent = folder })
	elseif layout == "dam" then
		-- Dos calzadas paralelas hacia la presa norte + avenida transversal sur
		for _, ax in ipairs({ -150, 150 }) do
			makePart({ Name = "DamCauseway", Size = Vector3.new(38, 0.2, 1180), CFrame = CFrame.new(ax, 0.08, 40), Color = roadColor, Material = roadMat, CanCollide = false, Parent = folder })
			for d = -480, 560, 58 do
				makePart({ Name = "CausewayDash", Size = Vector3.new(1.1, 0.24, 24), CFrame = CFrame.new(ax, 0.11, d), Color = lineColor, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = folder })
			end
		end
		makePart({ Name = "SouthCrossway", Size = Vector3.new(1380, 0.2, 38), CFrame = CFrame.new(0, 0.09, -180), Color = roadColor, Material = roadMat, CanCollide = false, Parent = folder })
		return
	else
		makePart({ Name = "AveNS", Size = Vector3.new(roadWidth, 0.2, 1680), CFrame = CFrame.new(0, 0.08, 0), Color = roadColor, Material = roadMat, CanCollide = false, Parent = folder })
		if not skipEW then
			makePart({ Name = "AveEW", Size = Vector3.new(1680, 0.2, roadWidth), CFrame = CFrame.new(0, 0.09, 0), Color = roadColor, Material = roadMat, CanCollide = false, Parent = folder })
		elseif layout == "western" then
			makePart({ Name = "StagecoachTrail", Size = Vector3.new(30, 0.16, 1520), CFrame = CFrame.new(0, 0.06, 0) * CFrame.Angles(0, math.rad(34), 0), Color = roadColor, Material = roadMat, CanCollide = false, Parent = folder })
		end

		if style == "strip" then
			for _, mz in ipairs({ -310, -170, 170, 310 }) do
				makePart({ Name = "StripMedian", Size = Vector3.new(6, 0.8, 86), CFrame = CFrame.new(0, 0.4, mz), Color = Color3.fromRGB(192, 184, 172), Material = Enum.Material.Marble, CanCollide = false, Parent = folder })
				makePart({ Name = "StripMedianGrass", Size = Vector3.new(4.2, 0.25, 82), CFrame = CFrame.new(0, 0.85, mz), Color = Color3.fromRGB(84, 152, 74), Material = Enum.Material.Grass, CanCollide = false, Parent = folder })
			end
			for d = -720, 720, 64 do
				if math.abs(d) > 48 then
					makePart({ Name = "DashEW", Size = Vector3.new(24, 0.24, 1.1), CFrame = CFrame.new(d, 0.11, 0), Color = lineColor, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = folder })
				end
			end
		elseif style ~= "dirt" then
			for d = -760, 760, 56 do
				if math.abs(d) > 40 then
					makePart({ Name = "DashNS", Size = Vector3.new(1.1, 0.24, 24), CFrame = CFrame.new(0, 0.11, d), Color = lineColor, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = folder })
					if not skipEW then
						makePart({ Name = "DashEW", Size = Vector3.new(24, 0.24, 1.1), CFrame = CFrame.new(d, 0.11, 0), Color = lineColor, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = folder })
					end
				end
			end
		end
	end

	-- Anillo vial exterior: elíptico en refinería/cantera, circular en el resto
	local scaleX = if layout == "refinery" then 1.22 elseif layout == "quarry" then 0.86 else 1.0
	local scaleZ = if layout == "refinery" then 0.82 elseif layout == "quarry" then 1.18 else 1.0
	local sides = 16
	for i = 1, sides do
		local ang1 = ((i - 1) / sides) * math.pi * 2
		local ang2 = (i / sides) * math.pi * 2
		local p1 = Vector3.new(math.cos(ang1) * ringRadius * scaleX, 0.07, math.sin(ang1) * ringRadius * scaleZ)
		local p2 = Vector3.new(math.cos(ang2) * ringRadius * scaleX, 0.07, math.sin(ang2) * ringRadius * scaleZ)
		local mid = (p1 + p2) * 0.5
		local segLen = (p2 - p1).Magnitude + roadWidth * 0.38
		local cf = CFrame.lookAt(mid, p2) * CFrame.Angles(0, math.rad(90), 0)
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

		if (style == "strip" or style == "highway") and i % 2 == 0 then
			local lampCF = cf * CFrame.new(0, 0, -roadWidth * 0.65)
			makePart({ Name = "LampPole_" .. i, Size = Vector3.new(1.0, 22, 1.0), CFrame = lampCF * CFrame.new(0, 11, 0), Color = Color3.fromRGB(58, 62, 68), Material = Enum.Material.Metal, Parent = folder })
			makePart({ Name = "LampArm_" .. i, Size = Vector3.new(1.0, 0.8, 6.5), CFrame = lampCF * CFrame.new(0, 21.5, 2.8), Color = Color3.fromRGB(58, 62, 68), Material = Enum.Material.Metal, CanCollide = false, Parent = folder })
			local bulb = makePart({
				Name = "LampBulb_" .. i,
				Size = Vector3.new(2.2, 0.6, 2.4),
				CFrame = lampCF * CFrame.new(0, 21.0, 5.2),
				Color = Color3.fromRGB(255, 240, 205),
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				Parent = folder,
			})
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(255, 236, 195)
			pl.Range = 52
			pl.Brightness = 1.2
			pl.Shadows = false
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

-- Hotel Casino clásico estilo años 70 (arquitectura cálida de travertino y cristal, sin exceso de neón)
function ArenaProps.BuildCasinoHotel(parent: Instance, cf: CFrame, accentColor: Color3, title: string): Model
	local m = Instance.new("Model")
	m.Name = "Casino_" .. title
	m.Parent = parent

	local podium = makePart({ Name = "Podium", Size = Vector3.new(66, 22, 48), CFrame = cf * CFrame.new(0, 11, 0), Color = Color3.fromRGB(198, 186, 168), Material = Enum.Material.Marble, Parent = m })
	m.PrimaryPart = podium
	local tower = makePart({ Name = "Tower", Size = Vector3.new(44, 72, 28), CFrame = cf * CFrame.new(0, 56, 8), Color = Color3.fromRGB(178, 168, 154), Material = Enum.Material.Concrete, Parent = m })
	-- Bandas arquitectónicas de cristal bronce/dorado (sin brillo LED)
	for floor = 1, 5 do
		makePart({ Name = "WinBand_" .. floor, Size = Vector3.new(44.8, 3.0, 28.8), CFrame = cf * CFrame.new(0, 24 + floor * 12, 8), Color = Color3.fromRGB(142, 166, 188), Material = Enum.Material.Glass, Transparency = 0.2, CanCollide = false, Parent = m })
	end
	makePart({ Name = "CrownCornice", Size = Vector3.new(46, 3.2, 30), CFrame = tower.CFrame * CFrame.new(0, 36, 0), Color = accentColor, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
	-- Pórtico de entrada en metal/mármol pintado
	makePart({ Name = "Canopy", Size = Vector3.new(36, 2.5, 18), CFrame = cf * CFrame.new(0, 14, -31), Color = accentColor, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
	for _, cx in ipairs({ -15, 15 }) do
		makePart({ Name = "CanopyCol", Size = Vector3.new(2.5, 14, 2.5), CFrame = cf * CFrame.new(cx, 7, -38), Color = Color3.fromRGB(228, 222, 210), Material = Enum.Material.Marble, Parent = m })
	end
	local marquee = makePart({ Name = "Marquee", Size = Vector3.new(42, 10, 1.5), CFrame = cf * CFrame.new(0, 27, -24.5), Color = Color3.fromRGB(34, 28, 42), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
	addSignGui(marquee, title, Color3.fromRGB(34, 28, 42), accentColor, Enum.NormalId.Front)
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

-- =========================================================================
-- 6. OBSTÁCULOS TEMÁTICOS ÚNICOS E INTERACTIVOS POR ARENA
-- =========================================================================

-- Ghost Town: Torre de agua de madera del Viejo Oeste (destructible)
function ArenaProps.BuildWaterTower(parent: Instance, pos: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "WesternWaterTower"
	m.Parent = parent

	local woodLeg = Color3.fromRGB(98, 66, 42)
	local tankWood = Color3.fromRGB(134, 92, 58)
	local tank = makePart({ Name = "WaterTank", Size = Vector3.new(16, 18, 18), CFrame = CFrame.new(pos.X, 27, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = tankWood, Material = Enum.Material.WoodPlanks, Shape = Enum.PartType.Cylinder, Parent = m })
	m.PrimaryPart = tank
	for _, ry in ipairs({ 22, 27, 32 }) do
		makePart({ Name = "IronHoop", Size = Vector3.new(0.6, 18.6, 18.6), CFrame = CFrame.new(pos.X, ry, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(48, 48, 52), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
	end
	makePart({ Name = "ConicalCap", Size = Vector3.new(19.5, 5, 19.5), CFrame = CFrame.new(pos.X, 36.5, pos.Z), Color = Color3.fromRGB(82, 54, 34), Material = Enum.Material.Wood, Shape = Enum.PartType.Ball, CanCollide = false, Parent = m })
	for _, lx in ipairs({ -6.5, 6.5 }) do
		for _, lz in ipairs({ -6.5, 6.5 }) do
			makePart({ Name = "TowerLeg", Size = Vector3.new(1.8, 19.5, 1.8), CFrame = CFrame.new(pos.X + lx, 9.75, pos.Z + lz), Color = woodLeg, Material = Enum.Material.Wood, Parent = m })
		end
	end
	makePart({ Name = "PlatformDeck", Size = Vector3.new(19, 1.2, 19), CFrame = CFrame.new(pos.X, 18.6, pos.Z), Color = woodLeg, Material = Enum.Material.WoodPlanks, Parent = m })
	makePart({ Name = "SpoutPipe", Size = Vector3.new(1.4, 9, 1.4), CFrame = CFrame.new(pos.X + 11, 21, pos.Z) * CFrame.Angles(0, 0, math.rad(68)), Color = Color3.fromRGB(72, 74, 78), Material = Enum.Material.Metal, CanCollide = false, Parent = m })

	local sign = makePart({ Name = "TowerSign", Size = Vector3.new(14, 3.8, 0.5), CFrame = CFrame.new(pos.X, 27, pos.Z - 9.4), Color = Color3.fromRGB(42, 28, 18), Material = Enum.Material.Wood, CanCollide = false, Parent = m })
	addSignGui(sign, "GHOST SPRINGS", Color3.fromRGB(42, 28, 18), Color3.fromRGB(245, 212, 145), Enum.NormalId.Front)

	m:SetAttribute("Health", 45)
	CollectionService:AddTag(m, "DestructibleStructure")
	return m
end

-- Ghost Town: Cementerio fronterizo con cripta-rampa y lápidas destructibles
function ArenaProps.BuildFrontierGraveyard(parent: Instance, center: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "FrontierGraveyard"
	m.Parent = parent

	local crypt = makePart({ Name = "StoneCrypt", Size = Vector3.new(18, 9, 24), CFrame = CFrame.new(center.X, 4.5, center.Z), Color = Color3.fromRGB(132, 124, 112), Material = Enum.Material.Cobblestone, Parent = m })
	m.PrimaryPart = crypt
	makeWedge({ Name = "CryptRoofRamp", Size = Vector3.new(18, 9, 28), CFrame = CFrame.new(center.X, 4.5, center.Z + 26) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(122, 114, 102), Material = Enum.Material.Cobblestone, Parent = m })

	for row = -1, 1 do
		for col = -2, 2 do
			if not (row == 0 and math.abs(col) <= 1) then
				local tx = center.X + col * 14
				local tz = center.Z + row * 18 - 18
				local stone = makePart({ Name = "Tombstone", Size = Vector3.new(3.2, 5.2, 1.0), CFrame = CFrame.new(tx, 2.6, tz), Color = Color3.fromRGB(152, 148, 140), Material = Enum.Material.Slate, Parent = parent })
				stone:SetAttribute("Health", 15)
				CollectionService:AddTag(stone, "DestructibleStructure")
			end
		end
	end
	return m
end

-- Ski Resort: Half-Pipe de nieve para acrobacias y cabina móvil de teleférico
function ArenaProps.BuildSkiHalfPipe(parent: Instance, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "SkiHalfPipe"
	m.Parent = parent

	local floor = makePart({ Name = "PipeFloor", Size = Vector3.new(64, 1.4, 130), CFrame = cf * CFrame.new(0, 0.7, 0), Color = Color3.fromRGB(232, 242, 255), Material = Enum.Material.Ice, Parent = m })
	m.PrimaryPart = floor
	makeWedge({ Name = "PipeWallL", Size = Vector3.new(130, 14, 24), CFrame = cf * CFrame.new(-32, 7.5, 0) * CFrame.Angles(0, math.rad(-90), 0), Color = Color3.fromRGB(240, 248, 255), Material = Enum.Material.Snow, Parent = m })
	makeWedge({ Name = "PipeWallR", Size = Vector3.new(130, 14, 24), CFrame = cf * CFrame.new(32, 7.5, 0) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(240, 248, 255), Material = Enum.Material.Snow, Parent = m })
	makePart({ Name = "PipeDeckL", Size = Vector3.new(10, 14.5, 130), CFrame = cf * CFrame.new(-49, 7.25, 0), Color = Color3.fromRGB(228, 238, 250), Material = Enum.Material.Snow, Parent = m })
	makePart({ Name = "PipeDeckR", Size = Vector3.new(10, 14.5, 130), CFrame = cf * CFrame.new(49, 7.25, 0), Color = Color3.fromRGB(228, 238, 250), Material = Enum.Material.Snow, Parent = m })
	return m
end

function ArenaProps.BuildGondolaCabin(parent: Instance, pos: Vector3, color: Color3): Model
	local m = Instance.new("Model")
	m.Name = "SkiGondola"
	m.Parent = parent

	local cabin = makePart({ Name = "CabinBody", Size = Vector3.new(7, 7.5, 9), CFrame = CFrame.new(pos), Color = color, Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	m.PrimaryPart = cabin

	local function weld(p: BasePart)
		p.Anchored = false
		local w = Instance.new("WeldConstraint")
		w.Part0 = cabin
		w.Part1 = p
		w.Parent = p
	end

	local glass = makePart({ Name = "CabinWin", Size = Vector3.new(7.2, 3.2, 7.2), CFrame = cabin.CFrame * CFrame.new(0, 0.5, 0), Color = Color3.fromRGB(185, 235, 255), Material = Enum.Material.Glass, Transparency = 0.25, CanCollide = false, Parent = m })
	weld(glass)
	local hanger = makePart({ Name = "HangerArm", Size = Vector3.new(0.8, 7.5, 0.8), CFrame = cabin.CFrame * CFrame.new(0, 7.2, 0), Color = Color3.fromRGB(52, 56, 62), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	weld(hanger)
	return m
end

-- Valley Farms: Molino de viento rústico con aspas giratorias y pirámides de pacas redondas
function ArenaProps.BuildFarmWindmill(parent: Instance, pos: Vector3): (Model, Model, CFrame)
	local m = Instance.new("Model")
	m.Name = "FarmWindmill"
	m.Parent = parent

	local wood = Color3.fromRGB(118, 82, 48)
	for _, lx in ipairs({ -5.5, 5.5 }) do
		for _, lz in ipairs({ -5.5, 5.5 }) do
			makePart({ Name = "MillLeg", Size = Vector3.new(1.6, 36, 1.6), CFrame = CFrame.new(pos.X + lx * 0.7, 18, pos.Z + lz * 0.7) * CFrame.Angles(math.rad(-lz * 1.3), 0, math.rad(lx * 1.3)), Color = wood, Material = Enum.Material.Wood, Parent = m })
		end
	end
	local topBox = makePart({ Name = "MillHead", Size = Vector3.new(6, 5, 8), CFrame = CFrame.new(pos.X, 36, pos.Z), Color = Color3.fromRGB(158, 42, 36), Material = Enum.Material.Metal, Parent = m })
	m.PrimaryPart = topBox

	local rotor = Instance.new("Model")
	rotor.Name = "WindmillRotor"
	rotor.Parent = m
	local hubCF = CFrame.new(pos.X, 36, pos.Z - 4.8)
	local hub = makePart({ Name = "RotorHub", Size = Vector3.new(2.4, 2.4, 2.4), CFrame = hubCF, Color = Color3.fromRGB(58, 60, 65), Material = Enum.Material.Metal, CanCollide = false, Parent = rotor })
	rotor.PrimaryPart = hub
	for b = 0, 3 do
		local ang = math.rad(b * 90)
		local blade = makePart({
			Name = "Blade_" .. b,
			Size = Vector3.new(3.2, 15, 0.4),
			CFrame = hubCF * CFrame.Angles(0, 0, ang) * CFrame.new(0, 8.5, 0) * CFrame.Angles(0, math.rad(16), 0),
			Color = Color3.fromRGB(232, 226, 210),
			Material = Enum.Material.WoodPlanks,
			CanCollide = false,
			Parent = rotor,
		})
		blade.Anchored = false
		local w = Instance.new("WeldConstraint")
		w.Part0 = hub
		w.Part1 = blade
		w.Parent = blade
	end

	return m, rotor, hubCF
end

function ArenaProps.BuildHayBalePyramid(parent: Instance, pos: Vector3, yawDeg: number)
	local baseCF = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local hayColor = Color3.fromRGB(224, 186, 72)
	local offsets = {
		Vector3.new(-4.8, 3.6, 0),
		Vector3.new(4.8, 3.6, 0),
		Vector3.new(0, 9.8, 0),
	}
	for i, off in ipairs(offsets) do
		local bale = makePart({
			Name = "HayBale_" .. i,
			Size = Vector3.new(6.8, 7.2, 7.2),
			CFrame = baseCF * CFrame.new(off),
			Color = hayColor,
			Material = Enum.Material.Grass,
			Shape = Enum.PartType.Cylinder,
			Parent = parent,
		})
		bale:SetAttribute("Health", 20)
		CollectionService:AddTag(bale, "DestructibleStructure")
	end
end

-- Aircraft Graveyard: Fuselaje gigante hueco de avión de carga (se puede atravesar por dentro y saltar)
function ArenaProps.BuildHollowFuselageTunnel(parent: Instance, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "CargoFuselageTunnel"
	m.Parent = parent

	local skin = Color3.fromRGB(168, 174, 180)
	local interior = Color3.fromRGB(74, 80, 86)
	local stripe = Color3.fromRGB(195, 58, 42)
	local length = 115
	local width = 26

	local floor = makePart({ Name = "CargoDeck", Size = Vector3.new(width, 1.8, length), CFrame = cf * CFrame.new(0, 1.2, 0), Color = interior, Material = Enum.Material.DiamondPlate, Parent = m })
	m.PrimaryPart = floor
	-- Rampas de carga abatidas en ambos extremos para entrar/salir a toda velocidad
	makeWedge({ Name = "TailCargoRamp", Size = Vector3.new(width, 2.2, 18), CFrame = cf * CFrame.new(0, 1.1, length * 0.5 + 9) * CFrame.Angles(0, math.pi, 0), Color = interior, Material = Enum.Material.DiamondPlate, Parent = m })
	makeWedge({ Name = "NoseCargoRamp", Size = Vector3.new(width, 2.2, 18), CFrame = cf * CFrame.new(0, 1.1, -length * 0.5 - 9), Color = interior, Material = Enum.Material.DiamondPlate, Parent = m })

	-- Paredes curvas segmentadas y techo hueco (altura libre 16 studs)
	makePart({ Name = "HullLeft", Size = Vector3.new(2.6, 15, length), CFrame = cf * CFrame.new(-width * 0.5 - 1, 8.5, 0), Color = skin, Material = Enum.Material.Metal, Parent = m })
	makePart({ Name = "HullRight", Size = Vector3.new(2.6, 15, length), CFrame = cf * CFrame.new(width * 0.5 + 1, 8.5, 0), Color = skin, Material = Enum.Material.Metal, Parent = m })
	makePart({ Name = "HullStripeL", Size = Vector3.new(2.8, 2.4, length), CFrame = cf * CFrame.new(-width * 0.5 - 1, 10, 0), Color = stripe, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
	makePart({ Name = "HullStripeR", Size = Vector3.new(2.8, 2.4, length), CFrame = cf * CFrame.new(width * 0.5 + 1, 10, 0), Color = stripe, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
	makePart({ Name = "HullCeiling", Size = Vector3.new(width + 4.5, 2.6, length), CFrame = cf * CFrame.new(0, 17.2, 0), Color = skin, Material = Enum.Material.Metal, Parent = m })

	-- Costillas estructurales internas con luces ámbar de emergencia
	for z = -44, 44, 22 do
		makePart({ Name = "CargoRib", Size = Vector3.new(width + 0.5, 1.2, 1.6), CFrame = cf * CFrame.new(0, 15.3, z), Color = Color3.fromRGB(52, 56, 62), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
		local lamp = makePart({ Name = "CargoBeacon", Size = Vector3.new(3.0, 0.6, 1.2), CFrame = cf * CFrame.new(0, 14.5, z), Color = Color3.fromRGB(255, 185, 65), Material = Enum.Material.Neon, CanCollide = false, Parent = m })
		if z == 0 then
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(255, 195, 95)
			pl.Range = 55
			pl.Brightness = 1.8
			pl.Shadows = false
			pl.Parent = lamp
		end
	end
	return m
end

-- Canyonlands: Arco monumental natural de roca roja (se pasa manejando por debajo) y Géiser de vapor
function ArenaProps.BuildNaturalStoneArch(parent: Instance, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "NaturalStoneArch"
	m.Parent = parent

	local redRock = Color3.fromRGB(168, 82, 52)
	local darkRock = Color3.fromRGB(142, 66, 42)
	local pillarL = makePart({ Name = "ArchPillarL", Size = Vector3.new(22, 30, 24), CFrame = cf * CFrame.new(-36, 15, 0), Color = darkRock, Material = Enum.Material.Sandstone, Parent = m })
	m.PrimaryPart = pillarL
	makePart({ Name = "ArchPillarR", Size = Vector3.new(22, 30, 24), CFrame = cf * CFrame.new(36, 15, 0), Color = darkRock, Material = Enum.Material.Sandstone, Parent = m })
	makeWedge({ Name = "ArchButtressL", Size = Vector3.new(22, 22, 18), CFrame = cf * CFrame.new(-54, 11, 0) * CFrame.Angles(0, math.rad(90), 0), Color = redRock, Material = Enum.Material.Sandstone, Parent = m })
	makeWedge({ Name = "ArchButtressR", Size = Vector3.new(22, 22, 18), CFrame = cf * CFrame.new(54, 11, 0) * CFrame.Angles(0, math.rad(-90), 0), Color = redRock, Material = Enum.Material.Sandstone, Parent = m })
	makePart({ Name = "ArchCorbelL", Size = Vector3.new(24, 9, 21), CFrame = cf * CFrame.new(-22, 31, 0) * CFrame.Angles(0, 0, math.rad(-22)), Color = redRock, Material = Enum.Material.Sandstone, Parent = m })
	makePart({ Name = "ArchCorbelR", Size = Vector3.new(24, 9, 21), CFrame = cf * CFrame.new(22, 31, 0) * CFrame.Angles(0, 0, math.rad(22)), Color = redRock, Material = Enum.Material.Sandstone, Parent = m })
	makePart({ Name = "ArchSpanTop", Size = Vector3.new(64, 9.5, 22), CFrame = cf * CFrame.new(0, 36, 0), Color = redRock, Material = Enum.Material.Sandstone, Parent = m })
	return m
end

function ArenaProps.BuildSteamGeyser(parent: Instance, pos: Vector3): (Part, ParticleEmitter)
	local rim = makePart({
		Name = "GeyserCrater",
		Size = Vector3.new(2.2, 16, 16),
		CFrame = CFrame.new(pos.X, 1.1, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(128, 76, 54),
		Material = Enum.Material.Rock,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = parent,
	})
	local vent = makePart({
		Name = "GeyserVent",
		Size = Vector3.new(2.5, 9.5, 9.5),
		CFrame = CFrame.new(pos.X, 1.25, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(85, 215, 235),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = parent,
	})
	local steam = Instance.new("ParticleEmitter")
	steam.Name = "GeyserSteam"
	steam.Color = ColorSequence.new(Color3.fromRGB(235, 248, 255))
	steam.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3.5),
		NumberSequenceKeypoint.new(0.5, 9),
		NumberSequenceKeypoint.new(1, 16),
	})
	steam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	steam.Lifetime = NumberRange.new(0.9, 1.5)
	steam.Rate = 55
	steam.Speed = NumberRange.new(38, 56)
	steam.EmissionDirection = Enum.NormalId.Right
	steam.SpreadAngle = Vector2.new(14, 14)
	steam.Enabled = false
	steam.Parent = vent
	local _ = rim
	return vent, steam
end

-- Oil Fields: "Caballito de petróleo" animado (Pumpjack) y puente de tuberías con antorcha de gas
function ArenaProps.BuildAnimatedPumpjack(parent: Instance, cf: CFrame): (Model, Model, CFrame)
	local m = Instance.new("Model")
	m.Name = "OilPumpjack"
	m.Parent = parent

	local rustDark = Color3.fromRGB(52, 54, 60)
	local indYellow = Color3.fromRGB(232, 168, 38)
	local pad = makePart({ Name = "PumpPad", Size = Vector3.new(16, 1.6, 32), CFrame = cf * CFrame.new(0, 0.8, 0), Color = Color3.fromRGB(110, 108, 104), Material = Enum.Material.Concrete, Parent = m })
	m.PrimaryPart = pad
	makePart({ Name = "SampsonPostL", Size = Vector3.new(1.8, 17, 1.8), CFrame = cf * CFrame.new(-3.2, 9, 0) * CFrame.Angles(0, 0, math.rad(-10)), Color = rustDark, Material = Enum.Material.Metal, Parent = m })
	makePart({ Name = "SampsonPostR", Size = Vector3.new(1.8, 17, 1.8), CFrame = cf * CFrame.new(3.2, 9, 0) * CFrame.Angles(0, 0, math.rad(10)), Color = rustDark, Material = Enum.Material.Metal, Parent = m })
	makePart({ Name = "Wellhead", Size = Vector3.new(3.2, 6, 3.2), CFrame = cf * CFrame.new(0, 4, -12), Color = Color3.fromRGB(185, 48, 36), Material = Enum.Material.Metal, Parent = m })

	local beamModel = Instance.new("Model")
	beamModel.Name = "WalkingBeam"
	beamModel.Parent = m
	local pivotCF = cf * CFrame.new(0, 17.5, 0)
	local beam = makePart({ Name = "MainBeam", Size = Vector3.new(2.8, 3.2, 26), CFrame = pivotCF, Color = indYellow, Material = Enum.Material.Metal, CanCollide = false, Parent = beamModel })
	beamModel.PrimaryPart = beam
	local horseHead = makePart({ Name = "HorseHead", Size = Vector3.new(3.4, 8.5, 4.8), CFrame = pivotCF * CFrame.new(0, -1.8, -12.5) * CFrame.Angles(math.rad(18), 0, 0), Color = indYellow, Material = Enum.Material.Metal, CanCollide = false, Parent = beamModel })
	horseHead.Anchored = false
	local w1 = Instance.new("WeldConstraint")
	w1.Part0 = beam
	w1.Part1 = horseHead
	w1.Parent = horseHead
	local counterWeight = makePart({ Name = "CounterWeight", Size = Vector3.new(5.2, 5.2, 6.5), CFrame = pivotCF * CFrame.new(0, -1.5, 11.5), Color = rustDark, Material = Enum.Material.Metal, CanCollide = false, Parent = beamModel })
	counterWeight.Anchored = false
	local w2 = Instance.new("WeldConstraint")
	w2.Part0 = beam
	w2.Part1 = counterWeight
	w2.Parent = counterWeight

	return m, beamModel, pivotCF
end

function ArenaProps.BuildPipeBridgeWithFlare(parent: Instance, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "RefineryPipeBridge"
	m.Parent = parent

	local steel = Color3.fromRGB(76, 80, 88)
	local pipeCol = Color3.fromRGB(168, 172, 178)
	local colL = makePart({ Name = "BridgeColL", Size = Vector3.new(5, 22, 8), CFrame = cf * CFrame.new(-32, 11, 0), Color = steel, Material = Enum.Material.Metal, Parent = m })
	m.PrimaryPart = colL
	makePart({ Name = "BridgeColR", Size = Vector3.new(5, 22, 8), CFrame = cf * CFrame.new(32, 11, 0), Color = steel, Material = Enum.Material.Metal, Parent = m })
	for _, pz in ipairs({ -2.4, 2.4 }) do
		makePart({ Name = "OverheadPipe", Size = Vector3.new(70, 3.6, 3.6), CFrame = cf * CFrame.new(0, 21, pz), Color = pipeCol, Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Parent = m })
	end
	local flareStack = makePart({ Name = "FlareStack", Size = Vector3.new(26, 2.4, 2.4), CFrame = cf * CFrame.new(32, 34, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = steel, Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = m })
	local flareTip = makePart({ Name = "FlareTip", Size = Vector3.new(3, 3, 3), CFrame = cf * CFrame.new(32, 47.5, 0), Color = Color3.fromRGB(255, 145, 35), Material = Enum.Material.Neon, Shape = Enum.PartType.Ball, CanCollide = false, Parent = m })
	local fire = Instance.new("Fire")
	fire.Size = 14
	fire.Heat = 18
	fire.Parent = flareTip
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 155, 55)
	light.Range = 65
	light.Brightness = 2.4
	light.Shadows = false
	light.Parent = flareTip
	local _ = flareStack
	return m
end

-- Casino City: Arco clásico retro de bienvenida sobre el Strip y palmeras naturales de boulevard
function ArenaProps.BuildVegasWelcomeArch(parent: Instance, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "VegasWelcomeArch"
	m.Parent = parent

	local colL = makePart({ Name = "ArchTowerL", Size = Vector3.new(5.5, 28, 5.5), CFrame = cf * CFrame.new(-34, 14, 0), Color = Color3.fromRGB(212, 174, 82), Material = Enum.Material.Metal, Parent = m })
	m.PrimaryPart = colL
	makePart({ Name = "ArchTowerR", Size = Vector3.new(5.5, 28, 5.5), CFrame = cf * CFrame.new(34, 14, 0), Color = Color3.fromRGB(212, 174, 82), Material = Enum.Material.Metal, Parent = m })
	makePart({ Name = "ArchTrimL", Size = Vector3.new(6.0, 26, 1.2), CFrame = cf * CFrame.new(-34, 14, 0), Color = Color3.fromRGB(185, 62, 58), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
	makePart({ Name = "ArchTrimR", Size = Vector3.new(6.0, 26, 1.2), CFrame = cf * CFrame.new(34, 14, 0), Color = Color3.fromRGB(185, 62, 58), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
	local banner = makePart({ Name = "WelcomeBanner", Size = Vector3.new(74, 9, 3.2), CFrame = cf * CFrame.new(0, 27, 0), Color = Color3.fromRGB(36, 30, 48), Material = Enum.Material.SmoothPlastic, Parent = m })
	makePart({ Name = "BannerFrame", Size = Vector3.new(75.5, 10.4, 2.4), CFrame = cf * CFrame.new(0, 27, 0), Color = Color3.fromRGB(218, 178, 72), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	addSignGui(banner, "FABULOUS CASINO CITY", Color3.fromRGB(36, 30, 48), Color3.fromRGB(248, 215, 105), Enum.NormalId.Front)
	addSignGui(banner, "GOOD LUCK DRIVERS!", Color3.fromRGB(36, 30, 48), Color3.fromRGB(235, 238, 245), Enum.NormalId.Back)
	return m
end

function ArenaProps.BuildNeonPalmTree(parent: Instance, pos: Vector3, _frondNeon: Color3): Model
	local m = Instance.new("Model")
	m.Name = "BoulevardPalmTree"
	m.Parent = parent

	local trunk = makePart({ Name = "PalmTrunk", Size = Vector3.new(18, 2.2, 2.2), CFrame = CFrame.new(pos.X, 9, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(132, 96, 62), Material = Enum.Material.Wood, Shape = Enum.PartType.Cylinder, Parent = m })
	m.PrimaryPart = trunk
	makePart({ Name = "PalmCrown", Size = Vector3.new(2.8, 2.4, 2.8), CFrame = CFrame.new(pos.X, 17.6, pos.Z), Color = Color3.fromRGB(98, 128, 56), Material = Enum.Material.Grass, Shape = Enum.PartType.Ball, CanCollide = false, Parent = m })
	for f = 0, 5 do
		local ang = math.rad(f * 60)
		makePart({
			Name = "PalmFrond_" .. f,
			Size = Vector3.new(2.2, 0.45, 9.5),
			CFrame = CFrame.new(pos.X, 18, pos.Z) * CFrame.Angles(0, ang, 0) * CFrame.new(0, -0.8, -4.6) * CFrame.Angles(math.rad(-22), 0, 0),
			Color = Color3.fromRGB(58, 158, 72),
			Material = Enum.Material.Grass,
			CanCollide = false,
			Parent = m,
		})
	end
	return m
end

-- Hoover Dam: Torres eléctricas de alta tensión y vertederos gigantes con cascada de espuma
function ArenaProps.BuildHighVoltagePylon(parent: Instance, pos: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "HighVoltagePylon"
	m.Parent = parent

	local steel = Color3.fromRGB(88, 96, 106)
	local core = makePart({ Name = "PylonMast", Size = Vector3.new(4.5, 44, 4.5), CFrame = CFrame.new(pos.X, 22, pos.Z), Color = steel, Material = Enum.Material.Metal, Parent = m })
	m.PrimaryPart = core
	for _, ay in ipairs({ 30, 40 }) do
		local span = if ay == 30 then 24 else 18
		makePart({ Name = "CrossArm", Size = Vector3.new(span, 1.6, 1.6), CFrame = CFrame.new(pos.X, ay, pos.Z), Color = steel, Material = Enum.Material.Metal, CanCollide = false, Parent = m })
		for _, sx in ipairs({ -span * 0.46, span * 0.46 }) do
			makePart({ Name = "Insulator", Size = Vector3.new(1.1, 3.2, 1.1), CFrame = CFrame.new(pos.X + sx, ay - 2.0, pos.Z), Color = Color3.fromRGB(135, 225, 255), Material = Enum.Material.Neon, CanCollide = false, Parent = m })
		end
	end
	return m
end

function ArenaProps.BuildDamSpillwayPipe(parent: Instance, pos: Vector3)
	local pipe = makePart({
		Name = "SpillwayPipe",
		Size = Vector3.new(18, 12, 12),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(90), math.rad(-18)),
		Color = Color3.fromRGB(72, 78, 86),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = parent,
	})
	local jet = Instance.new("ParticleEmitter")
	jet.Name = "SpillwayWaterfall"
	jet.Color = ColorSequence.new(Color3.fromRGB(215, 244, 255), Color3.fromRGB(120, 198, 245))
	jet.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 5),
		NumberSequenceKeypoint.new(0.6, 9),
		NumberSequenceKeypoint.new(1, 14),
	})
	jet.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.8, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	jet.Lifetime = NumberRange.new(1.1, 1.6)
	jet.Rate = 50
	jet.Speed = NumberRange.new(42, 58)
	jet.EmissionDirection = Enum.NormalId.Right
	jet.Acceleration = Vector3.new(0, -48, 0)
	jet.SpreadAngle = Vector2.new(10, 10)
	jet.Parent = pipe
end

-- Sand Factory: Excavadora monumental de rueda de cangilones giratoria y chicanas de contenedores
function ArenaProps.BuildBucketWheelExcavator(parent: Instance, cf: CFrame): (Model, Model, CFrame)
	local m = Instance.new("Model")
	m.Name = "BucketWheelExcavator"
	m.Parent = parent

	local indYellow = Color3.fromRGB(228, 168, 38)
	local darkSteel = Color3.fromRGB(54, 58, 64)

	-- Orugas gigantes de acero
	local treadL = makePart({ Name = "TrackL", Size = Vector3.new(7, 8, 36), CFrame = cf * CFrame.new(-11, 4, 0), Color = darkSteel, Material = Enum.Material.Metal, Parent = m })
	m.PrimaryPart = treadL
	makePart({ Name = "TrackR", Size = Vector3.new(7, 8, 36), CFrame = cf * CFrame.new(11, 4, 0), Color = darkSteel, Material = Enum.Material.Metal, Parent = m })
	-- Cabina y cuerpo giratorio
	makePart({ Name = "TurretDeck", Size = Vector3.new(24, 12, 28), CFrame = cf * CFrame.new(0, 14, 2), Color = indYellow, Material = Enum.Material.Metal, Parent = m })
	makePart({ Name = "OperatorCab", Size = Vector3.new(8, 8, 9), CFrame = cf * CFrame.new(-9, 22, -8), Color = Color3.fromRGB(165, 215, 240), Material = Enum.Material.Glass, Transparency = 0.2, CanCollide = false, Parent = m })
	-- Brazo largo hacia la rueda excavadora
	makePart({ Name = "ExcavatorBoom", Size = Vector3.new(7, 6.5, 48), CFrame = cf * CFrame.new(0, 18, -32) * CFrame.Angles(math.rad(-8), 0, 0), Color = darkSteel, Material = Enum.Material.Metal, Parent = m })

	local wheelModel = Instance.new("Model")
	wheelModel.Name = "BucketWheel"
	wheelModel.Parent = m
	local wheelCF = cf * CFrame.new(0, 15, -58)
	local disk = makePart({ Name = "WheelCore", Size = Vector3.new(4.5, 26, 26), CFrame = wheelCF, Color = indYellow, Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Parent = wheelModel })
	wheelModel.PrimaryPart = disk
	for b = 0, 7 do
		local ang = math.rad(b * 45)
		local bucket = makePart({
			Name = "Scoop_" .. b,
			Size = Vector3.new(5.5, 4.2, 4.8),
			CFrame = wheelCF * CFrame.Angles(ang, 0, 0) * CFrame.new(0, 13.5, 0),
			Color = darkSteel,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = wheelModel,
		})
		bucket.Anchored = false
		local w = Instance.new("WeldConstraint")
		w.Part0 = disk
		w.Part1 = bucket
		w.Parent = bucket
	end

	return m, wheelModel, wheelCF
end

function ArenaProps.BuildContainerChicane(parent: Instance, cf: CFrame, colorBottom: Color3, colorTop: Color3): Model
	local m = Instance.new("Model")
	m.Name = "ShippingContainers"
	m.Parent = parent

	local c1 = makePart({ Name = "ContainerA", Size = Vector3.new(11, 11, 32), CFrame = cf * CFrame.new(-6.2, 5.5, 0), Color = colorBottom, Material = Enum.Material.CorrugatedMetal, Parent = m })
	m.PrimaryPart = c1
	makePart({ Name = "ContainerB", Size = Vector3.new(11, 11, 32), CFrame = cf * CFrame.new(6.2, 5.5, 0), Color = Color3.fromRGB(58, 92, 136), Material = Enum.Material.CorrugatedMetal, Parent = m })
	makePart({ Name = "ContainerTop", Size = Vector3.new(11, 11, 32), CFrame = cf * CFrame.new(0, 16.5, 0) * CFrame.Angles(0, math.rad(6), 0), Color = colorTop, Material = Enum.Material.CorrugatedMetal, Parent = m })
	return m
end

-- Secret Base: Cápsula criogénica alienígena luminosa (destructible)
function ArenaProps.BuildCryoContainmentPod(parent: Instance, pos: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "AlienCryoPod"
	m.Parent = parent

	local metal = Color3.fromRGB(62, 70, 82)
	local base = makePart({ Name = "PodBase", Size = Vector3.new(3.0, 12, 12), CFrame = CFrame.new(pos.X, 1.5, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = metal, Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Parent = m })
	m.PrimaryPart = base
	makePart({ Name = "PodGlass", Size = Vector3.new(15, 9.5, 9.5), CFrame = CFrame.new(pos.X, 10.5, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(95, 245, 215), Material = Enum.Material.Glass, Transparency = 0.35, Shape = Enum.PartType.Cylinder, Parent = m })
	makePart({ Name = "PodCore", Size = Vector3.new(4.5, 6.5, 4.5), CFrame = CFrame.new(pos.X, 10.5, pos.Z), Color = Color3.fromRGB(65, 255, 175), Material = Enum.Material.Neon, Shape = Enum.PartType.Ball, CanCollide = false, Parent = m })
	makePart({ Name = "PodCap", Size = Vector3.new(2.6, 12, 12), CFrame = CFrame.new(pos.X, 19.2, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = metal, Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Parent = m })

	m:SetAttribute("Health", 35)
	CollectionService:AddTag(m, "DestructibleStructure")
	return m
end

return ArenaProps
