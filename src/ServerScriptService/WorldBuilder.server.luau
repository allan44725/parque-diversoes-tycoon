--!strict
-- WorldBuilder.server.luau
-- Constrói a Praça Central do Parque de Diversões, calçadas e iluminação festiva

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

-- Iluminação alegre de parque de diversões
Lighting.ClockTime = 14.5
Lighting.Brightness = 2.2
Lighting.Ambient = Color3.fromRGB(115, 130, 150)
Lighting.OutdoorAmbient = Color3.fromRGB(140, 160, 180)
Lighting.GlobalShadows = true

local mapFolder = Workspace:FindFirstChild("WorldMap") or Instance.new("Folder")
mapFolder.Name = "WorldMap"
mapFolder.Parent = Workspace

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

-- Gramado principal do mundo
makePart({
	Name = "Ground",
	Size = Vector3.new(420, 2, 420),
	CFrame = CFrame.new(0, -1, 0),
	Color = Color3.fromRGB(88, 177, 82),
	Material = Enum.Material.Grass,
})

-- Praça Central circular
makePart({
	Name = "CentralPlaza",
	Size = Vector3.new(2, 64, 64),
	CFrame = CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
	Color = Color3.fromRGB(236, 240, 241),
	Material = Enum.Material.Cobblestone,
	Shape = Enum.PartType.Cylinder,
})

-- Calçadas conectando a praça aos 4 terrenos
makePart({
	Name = "PathNorthSouth",
	Size = Vector3.new(16, 0.6, 220),
	CFrame = CFrame.new(0, 0.3, 0),
	Color = Color3.fromRGB(220, 215, 200),
	Material = Enum.Material.Concrete,
})

makePart({
	Name = "PathEastWest",
	Size = Vector3.new(220, 0.6, 16),
	CFrame = CFrame.new(0, 0.3, 0),
	Color = Color3.fromRGB(220, 215, 200),
	Material = Enum.Material.Concrete,
})

-- Fonte Central Decorativa
local fountainModel = Instance.new("Model")
fountainModel.Name = "FonteCentral"
fountainModel.Parent = mapFolder

makePart({
	Name = "Bacia",
	Size = Vector3.new(3, 16, 16),
	CFrame = CFrame.new(0, 1.8, 0) * CFrame.Angles(0, 0, math.rad(90)),
	Color = Color3.fromRGB(200, 205, 215),
	Material = Enum.Material.Marble,
	Shape = Enum.PartType.Cylinder,
	Parent = fountainModel,
})

makePart({
	Name = "Agua",
	Size = Vector3.new(2.2, 13.5, 13.5),
	CFrame = CFrame.new(0, 2.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
	Color = Color3.fromRGB(52, 190, 235),
	Material = Enum.Material.Neon,
	Shape = Enum.PartType.Cylinder,
	Parent = fountainModel,
})

makePart({
	Name = "Coluna",
	Size = Vector3.new(9, 3, 3),
	CFrame = CFrame.new(0, 5.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
	Color = Color3.fromRGB(245, 245, 250),
	Material = Enum.Material.Marble,
	Shape = Enum.PartType.Cylinder,
	Parent = fountainModel,
})

-- Placa de Boas-Vindas no topo da fonte
local signPart = makePart({
	Name = "PlacaBoasVindas",
	Size = Vector3.new(18, 4, 1),
	CFrame = CFrame.new(0, 12.5, 0),
	Color = Color3.fromRGB(41, 128, 185),
	Material = Enum.Material.SmoothPlastic,
	Parent = fountainModel,
})

for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.Parent = signPart

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = "🎢 PARQUE DE DIVERSÕES TYCOON 🎡"
	lbl.TextColor3 = Color3.fromRGB(255, 235, 100)
	lbl.TextScaled = true
	lbl.Font = Enum.Font.FredokaOne
	lbl.Parent = sg
end

-- SpawnLocation na Praça Central
local spawnLoc = Workspace:FindFirstChildOfClass("SpawnLocation")
if not spawnLoc then
	spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Parent = Workspace
end
spawnLoc.Size = Vector3.new(10, 1, 10)
spawnLoc.CFrame = CFrame.new(0, 1, 20)
spawnLoc.Anchored = true
spawnLoc.Color = Color3.fromRGB(46, 204, 113)
spawnLoc.Material = Enum.Material.Neon
spawnLoc.Neutral = true
spawnLoc.Duration = 0
