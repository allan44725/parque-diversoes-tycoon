--!strict
-- WorldBuilder.server.luau
-- Constrói a Praça Central do Parque de Diversões, paisagismo, fonte e iluminação atmosférica

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

-- Remove prévia usada apenas no modo de edição do Studio para evitar duplicação
local editorPreview = Workspace:FindFirstChild("EditorPreview")
if editorPreview then
	editorPreview:Destroy()
end

-- ==========================================
-- ILUMINAÇÃO & PÓS-PROCESSAMENTO FESTIVO
-- ==========================================
Lighting.ClockTime = 11.5
Lighting.Brightness = 2.4
Lighting.Ambient = Color3.fromRGB(130, 145, 165)
Lighting.OutdoorAmbient = Color3.fromRGB(155, 175, 195)
Lighting.GlobalShadows = true
Lighting.EnvironmentDiffuseScale = 0.6
Lighting.EnvironmentSpecularScale = 0.4

if not Lighting:FindFirstChildOfClass("Sky") then
	local sky = Instance.new("Sky")
	sky.CelestialBodiesShown = true
	sky.StarCount = 3000
	sky.Parent = Lighting
end

local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
if not atmosphere then
	atmosphere = Instance.new("Atmosphere")
	atmosphere.Parent = Lighting
end
atmosphere.Density = 0.22
atmosphere.Offset = 0.2
atmosphere.Color = Color3.fromRGB(190, 224, 255)
atmosphere.Decay = Color3.fromRGB(125, 175, 235)
atmosphere.Glare = 0.1
atmosphere.Haze = 0.8

local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
if not bloom then
	bloom = Instance.new("BloomEffect")
	bloom.Parent = Lighting
end
bloom.Intensity = 0.3
bloom.Size = 20
bloom.Threshold = 1.4

local colorCorrection = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
if not colorCorrection then
	colorCorrection = Instance.new("ColorCorrectionEffect")
	colorCorrection.Parent = Lighting
end
colorCorrection.Saturation = 0.12
colorCorrection.Contrast = 0.04

-- ==========================================
-- MAPA CENTRAL DO PARQUE
-- ==========================================
local mapFolder = Workspace:FindFirstChild("WorldMap") or Instance.new("Folder")
mapFolder.Name = "WorldMap"
mapFolder.Parent = Workspace
mapFolder:ClearAllChildren()

local function makePart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	Parent: Instance?,
}): Part
	local p = Instance.new("Part")
	p.Name = props.Name
	p.Size = props.Size
	p.CFrame = props.CFrame
	p.Color = props.Color
	p.Material = props.Material or Enum.Material.SmoothPlastic
	if props.Shape then
		p.Shape = props.Shape
	end
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = props.Parent or mapFolder
	return p
end

-- Gramado principal ampliado do mundo
makePart({
	Name = "Ground",
	Size = Vector3.new(660, 2, 660),
	CFrame = CFrame.new(0, -1, 0),
	Color = Color3.fromRGB(88, 177, 82),
	Material = Enum.Material.Grass,
})

-- Meio-fio decorativo ao redor da Praça Central
makePart({
	Name = "PlazaCurb",
	Size = Vector3.new(1.6, 68, 68),
	CFrame = CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)),
	Color = Color3.fromRGB(190, 196, 204),
	Material = Enum.Material.Concrete,
	Shape = Enum.PartType.Cylinder,
})

-- Praça Central circular
makePart({
	Name = "CentralPlaza",
	Size = Vector3.new(2, 64, 64),
	CFrame = CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, math.rad(90)),
	Color = Color3.fromRGB(238, 240, 242),
	Material = Enum.Material.Cobblestone,
	Shape = Enum.PartType.Cylinder,
})

-- Calçadas principais e avenidas ligando a praça às entradas dos 4 terrenos (Z = ±58)
makePart({
	Name = "PathNorthSouth",
	Size = Vector3.new(18, 0.65, 320),
	CFrame = CFrame.new(0, 0.35, 0),
	Color = Color3.fromRGB(224, 218, 204),
	Material = Enum.Material.Concrete,
})

makePart({
	Name = "PathEastWest",
	Size = Vector3.new(320, 0.65, 18),
	CFrame = CFrame.new(0, 0.35, 0),
	Color = Color3.fromRGB(224, 218, 204),
	Material = Enum.Material.Concrete,
})

for _, bz in ipairs({ -58, 58 }) do
	makePart({
		Name = "Boulevard_" .. tostring(bz),
		Size = Vector3.new(240, 0.65, 16),
		CFrame = CFrame.new(0, 0.35, bz),
		Color = Color3.fromRGB(224, 218, 204),
		Material = Enum.Material.Concrete,
	})
end

-- Árvores e canteiros nos 4 cantos da Praça Central
local function buildTree(pos: Vector3, parent: Instance)
	local tree = Instance.new("Model")
	tree.Name = "PlazaTree"
	tree.Parent = parent

	makePart({
		Name = "Trunk",
		Size = Vector3.new(8.5, 2.0, 2.0),
		CFrame = CFrame.new(pos + Vector3.new(0, 4.25, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(122, 82, 52),
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		Parent = tree,
	})
	makePart({
		Name = "CanopyMain",
		Size = Vector3.new(7.5, 7.5, 7.5),
		CFrame = CFrame.new(pos + Vector3.new(0, 9.5, 0)),
		Color = Color3.fromRGB(58, 168, 72),
		Material = Enum.Material.Grass,
		Shape = Enum.PartType.Ball,
		Parent = tree,
	})
	makePart({
		Name = "CanopyTop",
		Size = Vector3.new(5.2, 5.2, 5.2),
		CFrame = CFrame.new(pos + Vector3.new(1.5, 11.4, -1.0)),
		Color = Color3.fromRGB(78, 192, 88),
		Material = Enum.Material.Grass,
		Shape = Enum.PartType.Ball,
		Parent = tree,
	})
	makePart({
		Name = "CanopySide",
		Size = Vector3.new(4.8, 4.8, 4.8),
		CFrame = CFrame.new(pos + Vector3.new(-1.8, 8.8, 1.4)),
		Color = Color3.fromRGB(48, 148, 62),
		Material = Enum.Material.Grass,
		Shape = Enum.PartType.Ball,
		Parent = tree,
	})
end

local treeSpots = {
	Vector3.new(-26, 0, -26),
	Vector3.new(26, 0, -26),
	Vector3.new(-26, 0, 26),
	Vector3.new(26, 0, 26),
	Vector3.new(-42, 0, -18),
	Vector3.new(42, 0, -18),
	Vector3.new(-42, 0, 18),
	Vector3.new(42, 0, 18),
}
for _, spot in ipairs(treeSpots) do
	buildTree(spot, mapFolder)
end

-- Canteiros floridos próximos à fonte
local flowerColors = {
	Color3.fromRGB(255, 107, 129),
	Color3.fromRGB(255, 221, 87),
	Color3.fromRGB(162, 155, 254),
	Color3.fromRGB(255, 159, 67),
}
for i, deg in ipairs({ 45, 135, 225, 315 }) do
	local rad = math.rad(deg)
	local bx, bz = math.cos(rad) * 18, math.sin(rad) * 18
	makePart({
		Name = "Planter_" .. tostring(i),
		Size = Vector3.new(1.2, 5.2, 5.2),
		CFrame = CFrame.new(bx, 1.2, bz) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(130, 88, 56),
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
	})
	makePart({
		Name = "Bush_" .. tostring(i),
		Size = Vector3.new(3.4, 2.4, 3.4),
		CFrame = CFrame.new(bx, 2.3, bz),
		Color = Color3.fromRGB(64, 178, 76),
		Shape = Enum.PartType.Ball,
	})
	for f = 1, 4 do
		local fa = (f / 4) * math.pi * 2
		makePart({
			Name = "Flower",
			Size = Vector3.new(0.8, 0.8, 0.8),
			CFrame = CFrame.new(bx + math.cos(fa) * 1.1, 3.1, bz + math.sin(fa) * 1.1),
			Color = flowerColors[(i + f) % #flowerColors + 1],
			Shape = Enum.PartType.Ball,
		})
	end
end

-- Fonte Central Decorativa em Camadas com Água Cintilante
local fountainModel = Instance.new("Model")
fountainModel.Name = "FonteCentral"
fountainModel.Parent = mapFolder

makePart({
	Name = "Bacia",
	Size = Vector3.new(2.6, 17, 17),
	CFrame = CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
	Color = Color3.fromRGB(220, 224, 232),
	Material = Enum.Material.Marble,
	Shape = Enum.PartType.Cylinder,
	Parent = fountainModel,
})

makePart({
	Name = "Agua",
	Size = Vector3.new(2.0, 14.2, 14.2),
	CFrame = CFrame.new(0, 2.3, 0) * CFrame.Angles(0, 0, math.rad(90)),
	Color = Color3.fromRGB(52, 195, 240),
	Material = Enum.Material.Neon,
	Shape = Enum.PartType.Cylinder,
	Parent = fountainModel,
})

makePart({
	Name = "BaciaSup",
	Size = Vector3.new(1.5, 8.2, 8.2),
	CFrame = CFrame.new(0, 5.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
	Color = Color3.fromRGB(235, 238, 244),
	Material = Enum.Material.Marble,
	Shape = Enum.PartType.Cylinder,
	Parent = fountainModel,
})

makePart({
	Name = "Coluna",
	Size = Vector3.new(8.2, 2.8, 2.8),
	CFrame = CFrame.new(0, 5.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
	Color = Color3.fromRGB(245, 247, 250),
	Material = Enum.Material.Marble,
	Shape = Enum.PartType.Cylinder,
	Parent = fountainModel,
})

local spout = makePart({
	Name = "WaterSpout",
	Size = Vector3.new(1.4, 1.4, 1.4),
	CFrame = CFrame.new(0, 9.6, 0),
	Color = Color3.fromRGB(120, 230, 255),
	Material = Enum.Material.Neon,
	Shape = Enum.PartType.Ball,
	Parent = fountainModel,
})
local spray = Instance.new("ParticleEmitter")
spray.Color = ColorSequence.new(Color3.fromRGB(190, 245, 255), Color3.fromRGB(65, 190, 245))
spray.Size = NumberSequence.new(0.45, 0.15)
spray.Transparency = NumberSequence.new(0.15, 0.85)
spray.Lifetime = NumberRange.new(0.9, 1.4)
spray.Rate = 28
spray.Speed = NumberRange.new(9, 13)
spray.SpreadAngle = Vector2.new(32, 32)
spray.Acceleration = Vector3.new(0, -24, 0)
spray.Parent = spout

-- Placa de Boas-Vindas elegante sobre a fonte
local signPart = makePart({
	Name = "PlacaBoasVindas",
	Size = Vector3.new(18, 3.6, 1.0),
	CFrame = CFrame.new(0, 12.6, 0),
	Color = Color3.fromRGB(32, 92, 160),
	Material = Enum.Material.SmoothPlastic,
	Parent = fountainModel,
})

for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.LightInfluence = 0.2
	sg.Parent = signPart

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(0.94, 0.86)
	lbl.Position = UDim2.fromScale(0.03, 0.07)
	lbl.BackgroundTransparency = 1
	lbl.Text = "🎢 PARQUE DE DIVERSÕES TYCOON 🎡"
	lbl.TextColor3 = Color3.fromRGB(255, 235, 110)
	lbl.TextScaled = true
	lbl.Font = Enum.Font.FredokaOne
	lbl.Parent = sg
end

-- SpawnLocation circular discreto na Praça Central
local spawnLoc = Workspace:FindFirstChildOfClass("SpawnLocation")
if not spawnLoc then
	spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Parent = Workspace
end
spawnLoc.Size = Vector3.new(9, 0.6, 9)
spawnLoc.CFrame = CFrame.new(0, 1.15, 20)
spawnLoc.Anchored = true
spawnLoc.Color = Color3.fromRGB(46, 204, 113)
spawnLoc.Material = Enum.Material.Neon
spawnLoc.Transparency = 0.35
spawnLoc.Neutral = true
spawnLoc.Duration = 0
