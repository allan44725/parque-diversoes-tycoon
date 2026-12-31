--!strict
-- AttractionBuilder.luau
-- Construtor procedural 3D esculpido (formas arredondadas, sem blocos genéricos)
-- Todas as 12 atrações + 8 skins + ProximityPrompts interativos + bicos de dropper em pórtico.
-- Política anti-poluição: ZERO BillboardGui em atrações construídas; usa apenas SurfaceGui físicos.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TycoonConfig = require(Shared:WaitForChild("TycoonConfig"))
local NumberFormat = require(Shared:WaitForChild("NumberFormat"))
local CoasterTrack = require(Shared:WaitForChild("CoasterTrack"))

local AttractionBuilder = {}

-- Posição única na esteira (Z = -15..+47) para cada atração que gera fichas
local UNIQUE_DROP_Z: { [string]: number } = {
	BilheteriaInicial = 36,
	BarracaPipoca = 30,
	BarracaAlgodaoDoce = 24,
	Carrossel = 18,
	BateBate = 12,
	RodaGigante = 6,
	CasaDoTerror = 0,
	TorreQuedaLivre = -6,
	MontanhaRussa = -10,
	CasteloDoParque = -14,
}

-- ==========================================
-- PRIMITIVAS DE GEOMETRIA 3D
-- ==========================================
local function makePart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	Transparency: number?,
	CanCollide: boolean?,
	Parent: Instance,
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
	p.Transparency = props.Transparency or 0
	p.CanCollide = if props.CanCollide == nil then true else props.CanCollide
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = props.Parent
	return p
end

local function makeWedge(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	Parent: Instance,
}): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = props.Name
	w.Size = props.Size
	w.CFrame = props.CFrame
	w.Color = props.Color
	w.Material = props.Material or Enum.Material.SmoothPlastic
	w.Transparency = props.Transparency or 0
	w.CanCollide = if props.CanCollide == nil then true else props.CanCollide
	w.Anchored = true
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Parent = props.Parent
	return w
end

local function makeSeat(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Parent: Instance,
}): Seat
	local s = Instance.new("Seat")
	s.Name = props.Name
	s.Size = props.Size
	s.CFrame = props.CFrame
	s.Color = props.Color
	s.Material = Enum.Material.SmoothPlastic
	s.Anchored = true
	s.CanCollide = false
	s.TopSurface = Enum.SurfaceType.Smooth
	s.BottomSurface = Enum.SurfaceType.Smooth
	s.Parent = props.Parent
	return s
end

local function makePivot(parent: Instance, name: string, cf: CFrame): Part
	return makePart({
		Name = name,
		Size = Vector3.new(0.5, 0.5, 0.5),
		CFrame = cf,
		Color = Color3.fromRGB(255, 255, 255),
		Transparency = 1,
		CanCollide = false,
		Parent = parent,
	})
end

-- Painel elétrico compacto ao lado da entrada para sabotar atrações de OUTROS jogadores
local function addSabotagePanel(parent: Model, cf: CFrame, attractionId: string, attractionName: string)
	makePart({
		Name = "SabotagePost",
		Size = Vector3.new(2.2, 0.35, 0.35),
		CFrame = cf * CFrame.new(0, 1.1, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(40, 44, 54),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = parent,
	})
	local box = makePart({
		Name = "SabotagePanel",
		Size = Vector3.new(1.15, 1.35, 0.65),
		CFrame = cf * CFrame.new(0, 2.35, 0),
		Color = Color3.fromRGB(46, 50, 62),
		Material = Enum.Material.Metal,
		Parent = parent,
	})
	makePart({
		Name = "SabotageStrip",
		Size = Vector3.new(1.2, 0.28, 0.7),
		CFrame = cf * CFrame.new(0, 3.05, 0),
		Color = Color3.fromRGB(255, 140, 0),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = parent,
	})

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SabotagePrompt"
	prompt.ActionText = "Sabotar (Manutenção 30s)"
	prompt.ObjectText = attractionName
	prompt.HoldDuration = 1.5
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("ActionType", "Sabotage")
	prompt:SetAttribute("AttractionId", attractionId)
	prompt:SetAttribute("AttractionName", attractionName)
	prompt.Parent = box
end

-- Poste discreto com ProximityPrompt acessível a pé na entrada da atração
local function addInteractionPost(
	parent: Model,
	cf: CFrame,
	accentColor: Color3,
	actionText: string,
	objectText: string,
	actionType: string,
	attractionId: string,
	extraAttrs: { [string]: any }?,
	sabotageOffset: Vector3?
): Part
	makePart({
		Name = "InteractBase",
		Size = Vector3.new(0.5, 1.8, 1.8),
		CFrame = cf * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(45, 52, 68),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = parent,
	})
	makePart({
		Name = "InteractPole",
		Size = Vector3.new(3.0, 0.45, 0.45),
		CFrame = cf * CFrame.new(0, 1.75, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(235, 238, 245),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = parent,
	})
	local post = makePart({
		Name = "InteractionPost",
		Size = Vector3.new(1.1, 1.1, 1.1),
		CFrame = cf * CFrame.new(0, 3.4, 0),
		Color = accentColor,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		Parent = parent,
	})

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.MaxActivationDistance = 14
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("ActionType", actionType)
	prompt:SetAttribute("AttractionId", attractionId)
	if extraAttrs then
		for k, v in pairs(extraAttrs) do
			prompt:SetAttribute(k, v)
		end
	end
	prompt.Parent = post

	local itemDef = TycoonConfig.ItemsById[attractionId]
	local panelName = if itemDef then itemDef.Name else objectText
	addSabotagePanel(parent, cf * CFrame.new(sabotageOffset or Vector3.new(2.4, 0, 0)), attractionId, panelName)

	return post
end

local function addFacadeSign(
	part: BasePart,
	face: Enum.NormalId,
	title: string,
	subtitle: string?,
	bgColor: Color3,
	textColor: Color3
)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.LightInfluence = 0.25
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 36
	sg.Parent = part

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = bgColor
	bg.BackgroundTransparency = 0.1
	bg.BorderSizePixel = 0
	bg.Parent = sg

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.06, 0)
	pad.PaddingRight = UDim.new(0.06, 0)
	pad.PaddingTop = UDim.new(0.1, 0)
	pad.PaddingBottom = UDim.new(0.1, 0)
	pad.Parent = bg

	local t1 = Instance.new("TextLabel")
	t1.Name = "TitleLabel"
	t1.Size = if subtitle then UDim2.fromScale(1, 0.58) else UDim2.fromScale(1, 1)
	t1.BackgroundTransparency = 1
	t1.Text = title
	t1.TextColor3 = textColor
	t1.TextScaled = true
	t1.Font = Enum.Font.FredokaOne
	t1.Parent = bg

	if subtitle then
		local t2 = Instance.new("TextLabel")
		t2.Name = "SubtitleLabel"
		t2.Size = UDim2.fromScale(1, 0.4)
		t2.Position = UDim2.fromScale(0, 0.6)
		t2.BackgroundTransparency = 1
		t2.Text = subtitle
		t2.TextColor3 = Color3.fromRGB(240, 245, 255)
		t2.TextScaled = true
		t2.Font = Enum.Font.GothamBold
		t2.Parent = bg
	end
end

-- Telhado cônico listrado sem frestas usando WedgeParts radiais
local function buildConeRoof(
	parent: Instance,
	centerCF: CFrame,
	radius: number,
	height: number,
	segments: number,
	colorA: Color3,
	colorB: Color3,
	material: Enum.Material?,
	transparency: number?
)
	local width = 2 * radius * math.tan(math.pi / segments) * 1.14
	for i = 1, segments do
		local theta = (i / segments) * math.pi * 2
		local col = if i % 2 == 0 then colorA else colorB
		makeWedge({
			Name = "ConeSeg_" .. tostring(i),
			Size = Vector3.new(width, height, radius),
			CFrame = centerCF * CFrame.Angles(0, theta, 0) * CFrame.new(0, height / 2, -radius / 2),
			Color = col,
			Material = material,
			Transparency = transparency,
			Parent = parent,
		})
	end
end

-- Capivara 3D arredondada e fofa com laranja e folhinha na cabeça!
local function buildCapybara(parent: Model, centerCF: CFrame, scale: number)
	local fur = Color3.fromRGB(165, 112, 74)
	local lightFur = Color3.fromRGB(188, 134, 92)
	local snoutCol = Color3.fromRGB(92, 60, 42)
	local eyeCol = Color3.fromRGB(22, 22, 26)

	-- Corpo cilíndrico arredondado (sem aspecto de caixa)
	local body = makePart({
		Name = "Body",
		Size = Vector3.new(2.2 * scale, 1.85 * scale, 1.85 * scale),
		CFrame = centerCF * CFrame.Angles(0, math.rad(90), 0),
		Color = fur,
		Shape = Enum.PartType.Cylinder,
		Parent = parent,
	})
	parent.PrimaryPart = body

	-- Peito e garupa esféricos para suavizar a silhueta
	makePart({
		Name = "Chest",
		Size = Vector3.new(1.85 * scale, 1.85 * scale, 1.85 * scale),
		CFrame = centerCF * CFrame.new(0, 0, -1.05 * scale),
		Color = fur,
		Shape = Enum.PartType.Ball,
		Parent = parent,
	})
	makePart({
		Name = "Rump",
		Size = Vector3.new(1.9 * scale, 1.88 * scale, 1.9 * scale),
		CFrame = centerCF * CFrame.new(0, 0, 1.05 * scale),
		Color = fur,
		Shape = Enum.PartType.Ball,
		Parent = parent,
	})

	-- Patinhas arredondadas
	for _, xSign in ipairs({ -0.58, 0.58 }) do
		for _, zSign in ipairs({ -0.85, 0.85 }) do
			makePart({
				Name = "Leg",
				Size = Vector3.new(0.85 * scale, 0.5 * scale, 0.5 * scale),
				CFrame = centerCF * CFrame.new(xSign * scale, -0.95 * scale, zSign * scale) * CFrame.Angles(0, 0, math.rad(90)),
				Color = snoutCol,
				Shape = Enum.PartType.Cylinder,
				Parent = parent,
			})
		end
	end

	-- Cabeça arredondada
	makePart({
		Name = "Head",
		Size = Vector3.new(1.42 * scale, 1.3 * scale, 1.65 * scale),
		CFrame = centerCF * CFrame.new(0, 0.65 * scale, -1.75 * scale),
		Color = lightFur,
		Shape = Enum.PartType.Ball,
		Parent = parent,
	})
	makePart({
		Name = "Snout",
		Size = Vector3.new(1.0 * scale, 0.82 * scale, 0.9 * scale),
		CFrame = centerCF * CFrame.new(0, 0.5 * scale, -2.35 * scale),
		Color = snoutCol,
		Shape = Enum.PartType.Ball,
		Parent = parent,
	})

	-- Olhos e orelhas redondas
	for _, xSign in ipairs({ -1, 1 }) do
		makePart({
			Name = "Eye",
			Size = Vector3.new(0.2 * scale, 0.2 * scale, 0.2 * scale),
			CFrame = centerCF * CFrame.new(xSign * 0.58 * scale, 0.86 * scale, -2.18 * scale),
			Color = eyeCol,
			Shape = Enum.PartType.Ball,
			Parent = parent,
		})
		makePart({
			Name = "Ear",
			Size = Vector3.new(0.36 * scale, 0.36 * scale, 0.3 * scale),
			CFrame = centerCF * CFrame.new(xSign * 0.5 * scale, 1.24 * scale, -1.42 * scale),
			Color = snoutCol,
			Shape = Enum.PartType.Ball,
			Parent = parent,
		})
	end

	-- Laranja com folhinha equilibrada na cabeça!
	makePart({
		Name = "Laranja",
		Size = Vector3.new(0.68 * scale, 0.68 * scale, 0.68 * scale),
		CFrame = centerCF * CFrame.new(0, 1.54 * scale, -1.65 * scale),
		Color = Color3.fromRGB(255, 145, 0),
		Shape = Enum.PartType.Ball,
		Parent = parent,
	})
	makeWedge({
		Name = "Leaf",
		Size = Vector3.new(0.18 * scale, 0.28 * scale, 0.4 * scale),
		CFrame = centerCF * CFrame.new(0.18 * scale, 1.92 * scale, -1.65 * scale) * CFrame.Angles(0, 0, math.rad(-25)),
		Color = Color3.fromRGB(56, 192, 78),
		Parent = parent,
	})
end

-- Cavalinho 3D arredondado de carrossel
local function buildHorse(parent: Model, centerCF: CFrame, bodyColor: Color3, maneColor: Color3)
	-- Tronco cilíndrico + peito/garupa esféricos
	local body = makePart({
		Name = "Body",
		Size = Vector3.new(2.1, 1.35, 1.35),
		CFrame = centerCF * CFrame.Angles(0, math.rad(90), 0),
		Color = bodyColor,
		Shape = Enum.PartType.Cylinder,
		Parent = parent,
	})
	parent.PrimaryPart = body

	makePart({
		Name = "Chest",
		Size = Vector3.new(1.38, 1.38, 1.38),
		CFrame = centerCF * CFrame.new(0, 0, -1.0),
		Color = bodyColor,
		Shape = Enum.PartType.Ball,
		Parent = parent,
	})
	makePart({
		Name = "Rump",
		Size = Vector3.new(1.42, 1.42, 1.42),
		CFrame = centerCF * CFrame.new(0, 0, 1.0),
		Color = bodyColor,
		Shape = Enum.PartType.Ball,
		Parent = parent,
	})

	-- Pescoço cilíndrico inclinado + cabeça arredondada
	makePart({
		Name = "Neck",
		Size = Vector3.new(1.65, 0.88, 0.88),
		CFrame = centerCF * CFrame.new(0, 0.95, -1.25) * CFrame.Angles(math.rad(-26), 0, math.rad(90)),
		Color = bodyColor,
		Shape = Enum.PartType.Cylinder,
		Parent = parent,
	})
	makePart({
		Name = "Head",
		Size = Vector3.new(0.92, 0.92, 1.35),
		CFrame = centerCF * CFrame.new(0, 1.65, -1.85) * CFrame.Angles(math.rad(16), 0, 0),
		Color = bodyColor,
		Shape = Enum.PartType.Ball,
		Parent = parent,
	})
	makePart({
		Name = "Muzzle",
		Size = Vector3.new(0.65, 0.65, 0.82),
		CFrame = centerCF * CFrame.new(0, 1.48, -2.35),
		Color = maneColor,
		Shape = Enum.PartType.Ball,
		Parent = parent,
	})

	-- Crina em WedgePart
	makeWedge({
		Name = "Mane",
		Size = Vector3.new(0.32, 1.35, 0.68),
		CFrame = centerCF * CFrame.new(0, 1.25, -0.9) * CFrame.Angles(math.rad(-24), 0, 0),
		Color = maneColor,
		Parent = parent,
	})

	-- Sela dourada arredondada
	makePart({
		Name = "Saddle",
		Size = Vector3.new(1.5, 0.35, 1.15),
		CFrame = centerCF * CFrame.new(0, 0.68, 0),
		Color = Color3.fromRGB(241, 196, 15),
		Parent = parent,
	})

	-- Cauda fluida
	makeWedge({
		Name = "Tail",
		Size = Vector3.new(0.35, 1.2, 0.55),
		CFrame = centerCF * CFrame.new(0, 0.05, 1.68) * CFrame.Angles(math.rad(155), 0, 0),
		Color = maneColor,
		Parent = parent,
	})

	-- 4 pernas cilíndricas
	for _, xSign in ipairs({ -0.45, 0.45 }) do
		for _, zSign in ipairs({ -0.95, 0.95 }) do
			local pitch = if zSign < 0 then -12 else 12
			makePart({
				Name = "Leg",
				Size = Vector3.new(1.35, 0.38, 0.38),
				CFrame = centerCF * CFrame.new(xSign, -1.02, zSign) * CFrame.Angles(math.rad(pitch), 0, math.rad(90)),
				Color = bodyColor,
				Shape = Enum.PartType.Cylinder,
				Parent = parent,
			})
		end
	end
end

-- Dispenser em pórtico preso à lateral da esteira (ZERO peças flutuando!)
local function buildDropperNozzle(model: Model, plotOrigin: CFrame, dropZ: number, accentColor: Color3): Vector3
	local railX = -3.45
	local topY = 5.9

	-- Coluna vertical presa ao trilho esquerdo da esteira
	makePart({
		Name = "GantryPillar",
		Size = Vector3.new(4.9, 0.52, 0.52),
		CFrame = plotOrigin * CFrame.new(railX, 3.45, dropZ) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(58, 66, 82),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})
	-- Braço horizontal até o centro da esteira
	makePart({
		Name = "GantryArm",
		Size = Vector3.new(3.8, 0.45, 0.45),
		CFrame = plotOrigin * CFrame.new(railX / 2, topY, dropZ),
		Color = Color3.fromRGB(72, 82, 102),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})
	-- Bico cilíndrico + anel neon
	local spoutCF = plotOrigin * CFrame.new(0, topY - 0.35, dropZ)
	makePart({
		Name = "DropperNozzle",
		Size = Vector3.new(1.15, 1.75, 1.75),
		CFrame = spoutCF * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(48, 56, 70),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})
	makePart({
		Name = "DropperRim",
		Size = Vector3.new(0.32, 2.15, 2.15),
		CFrame = spoutCF * CFrame.new(0, -0.58, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = accentColor,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})

	return (spoutCF * CFrame.new(0, -1.05, 0)).Position
end

-- Curva 3D da Montanha-Russa é fornecida pelo módulo compartilhado CoasterTrack

-- ==========================================
-- CONSTRUTOR PRINCIPAL
-- ==========================================
function AttractionBuilder.build(
	plotOrigin: CFrame,
	item: TycoonConfig.TycoonItem,
	skin: TycoonConfig.CustomSkin?
): (Model, Vector3?)
	local model = Instance.new("Model")
	model.Name = item.Id
	local baseCF = plotOrigin * CFrame.new(item.BuildOffset)
	local spoutWorldPos: Vector3? = nil
	local dropZ = UNIQUE_DROP_Z[item.Id] or math.clamp(item.BuildOffset.Z, -14, 36)

	local effect = if skin then skin.EffectType else nil
	local primaryCol = if skin then skin.PrimaryColor else item.AccentColor
	local subText = if item.DropValue then ("+" .. NumberFormat.formatCash(item.DropValue) .. "/ficha") else nil

	-- ------------------------------------------
	-- 1. BILHETERIA INICIAL (Quiosque cilíndrico vintage)
	-- ------------------------------------------
	if item.BuildType == "Bilheteria" then
		-- Base circular em camadas
		makePart({
			Name = "BoothBase",
			Size = Vector3.new(0.8, 9.6, 9.6),
			CFrame = baseCF * CFrame.new(0, 0.4, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(72, 80, 96),
			Material = Enum.Material.Concrete,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		makePart({
			Name = "BoothBody",
			Size = Vector3.new(3.6, 8.2, 8.2),
			CFrame = baseCF * CFrame.new(0, 2.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = primaryCol,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		makePart({
			Name = "CounterLedge",
			Size = Vector3.new(0.45, 9.0, 9.0),
			CFrame = baseCF * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(248, 244, 232),
			Material = Enum.Material.Marble,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		-- Vidro cilíndrico translúcido + 6 postes finos
		makePart({
			Name = "GlassEnclosure",
			Size = Vector3.new(4.1, 7.6, 7.6),
			CFrame = baseCF * CFrame.new(0, 6.75, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(175, 232, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.58,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		for i = 1, 6 do
			local a = (i / 6) * math.pi * 2
			makePart({
				Name = "Post_" .. tostring(i),
				Size = Vector3.new(4.4, 0.45, 0.45),
				CFrame = baseCF * CFrame.new(math.cos(a) * 3.85, 6.8, math.sin(a) * 3.85) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(248, 244, 232),
				Shape = Enum.PartType.Cylinder,
				Parent = model,
			})
		end
		-- Lâmpada interna acolhedora
		local lamp = makePart({
			Name = "InteriorLamp",
			Size = Vector3.new(1.3, 1.3, 1.3),
			CFrame = baseCF * CFrame.new(0, 8.2, 0),
			Color = Color3.fromRGB(255, 232, 145),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			Parent = model,
		})
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(255, 220, 130)
		pl.Range = 20
		pl.Brightness = 1.6
		pl.Parent = lamp

		-- Telhado cônico listrado + esfera dourada no topo
		buildConeRoof(model, baseCF * CFrame.new(0, 8.9, 0), 5.6, 3.6, 12, Color3.fromRGB(231, 76, 60), Color3.fromRGB(252, 250, 245), Enum.Material.SmoothPlastic, 0)
		makePart({
			Name = "Finial",
			Size = Vector3.new(1.3, 1.3, 1.3),
			CFrame = baseCF * CFrame.new(0, 12.8, 0),
			Color = Color3.fromRGB(255, 215, 0),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			Parent = model,
		})
		local sign = makePart({
			Name = "SignBoard",
			Size = Vector3.new(6.8, 1.6, 0.35),
			CFrame = baseCF * CFrame.new(0, 8.6, 4.35),
			Color = Color3.fromRGB(32, 82, 152),
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, "BILHETERIA", subText, Color3.fromRGB(26, 68, 130), Color3.fromRGB(255, 235, 110))

		addInteractionPost(
			model,
			baseCF * CFrame.new(0, 0, 5.6),
			Color3.fromRGB(255, 221, 87),
			"Emitir Ingresso Bônus",
			"Bilheteria Inicial",
			"BonusTicket",
			item.Id
		)
		spoutWorldPos = buildDropperNozzle(model, plotOrigin, dropZ, primaryCol)

	-- ------------------------------------------
	-- 2. BARRACA DE PIPOCA (Carrinho vintage + Balde gigante 3D + Skin Dourada!)
	-- ------------------------------------------
	elseif item.BuildType == "BarracaPipoca" then
		local isGold = effect == "Gold"
		local bodyMat = if isGold then Enum.Material.Metal else Enum.Material.SmoothPlastic
		local stripeA = if isGold then Color3.fromRGB(255, 215, 0) else Color3.fromRGB(220, 48, 48)
		local stripeB = if isGold then Color3.fromRGB(255, 245, 150) else Color3.fromRGB(252, 250, 245)

		-- 4 rodas raiadas (aro + cubo dourado)
		for _, sx in ipairs({ -3.3, 3.3 }) do
			for _, sz in ipairs({ -2.4, 2.4 }) do
				makePart({
					Name = "Wheel",
					Size = Vector3.new(0.65, 2.3, 2.3),
					CFrame = baseCF * CFrame.new(sx, 1.15, sz),
					Color = if isGold then Color3.fromRGB(255, 195, 0) else Color3.fromRGB(40, 42, 48),
					Material = bodyMat,
					Shape = Enum.PartType.Cylinder,
					Parent = model,
				})
				makePart({
					Name = "Hub",
					Size = Vector3.new(0.78, 0.9, 0.9),
					CFrame = baseCF * CFrame.new(sx, 1.15, sz),
					Color = Color3.fromRGB(255, 215, 0),
					Material = Enum.Material.Metal,
					Shape = Enum.PartType.Cylinder,
					Parent = model,
				})
			end
		end
		-- Alça de empurrar
		makePart({
			Name = "PushBar",
			Size = Vector3.new(0.32, 0.32, 4.4),
			CFrame = baseCF * CFrame.new(-4.4, 3.8, 0),
			Color = Color3.fromRGB(220, 225, 235),
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		-- Base arredondada listrada
		for i = -2, 2 do
			makePart({
				Name = "Stripe_" .. tostring(i),
				Size = Vector3.new(1.5, 3.2, 4.6),
				CFrame = baseCF * CFrame.new(i * 1.5, 3.0, 0),
				Color = if i % 2 == 0 then stripeA else stripeB,
				Material = bodyMat,
				Parent = model,
			})
		end
		-- Vitrine cilíndrica de vidro cheia de pipocas
		local glassBox = makePart({
			Name = "GlassDisplay",
			Size = Vector3.new(3.8, 6.4, 6.4),
			CFrame = baseCF * CFrame.new(0, 6.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = if isGold then Color3.fromRGB(255, 248, 200) else Color3.fromRGB(220, 245, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.62,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		for i = 1, 16 do
			local a = (i / 16) * math.pi * 2
			local rad = 1.1 + (i % 3) * 0.55
			local py = 4.9 + (i % 3) * 0.55
			makePart({
				Name = "Popcorn_" .. tostring(i),
				Size = Vector3.new(0.9, 0.9, 0.9),
				CFrame = baseCF * CFrame.new(math.cos(a) * rad, py, math.sin(a) * rad),
				Color = if isGold then Color3.fromRGB(255, 225, 60) elseif i % 2 == 0 then Color3.fromRGB(255, 242, 155) else Color3.fromRGB(255, 252, 220),
				Material = if isGold then Enum.Material.Neon else Enum.Material.SmoothPlastic,
				Shape = Enum.PartType.Ball,
				Parent = model,
			})
		end
		-- Toldo cônico listrado + balde gigante de pipoca 3D no topo!
		buildConeRoof(model, baseCF * CFrame.new(0, 8.4, 0), 5.6, 2.7, 12, stripeA, stripeB, bodyMat, 0)
		makePart({
			Name = "GiantBucketBot",
			Size = Vector3.new(2.6, 2.4, 2.4),
			CFrame = baseCF * CFrame.new(0, 11.4, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = stripeA,
			Material = bodyMat,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		makePart({
			Name = "GiantBucketTop",
			Size = Vector3.new(0.55, 3.0, 3.0),
			CFrame = baseCF * CFrame.new(0, 12.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = stripeB,
			Material = bodyMat,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		for _, off in ipairs({ Vector3.new(0, 13.4, 0), Vector3.new(-0.8, 13.1, 0.6), Vector3.new(0.8, 13.1, -0.5), Vector3.new(0.5, 13.2, 0.7), Vector3.new(-0.6, 13.2, -0.6) }) do
			makePart({
				Name = "TopPopcorn",
				Size = Vector3.new(1.35, 1.35, 1.35),
				CFrame = baseCF * CFrame.new(off),
				Color = if isGold then Color3.fromRGB(255, 225, 65) else Color3.fromRGB(255, 245, 165),
				Material = if isGold then Enum.Material.Neon else Enum.Material.SmoothPlastic,
				Shape = Enum.PartType.Ball,
				Parent = model,
			})
		end
		if isGold then
			local sp = Instance.new("Sparkles")
			sp.SparkleColor = Color3.fromRGB(255, 235, 100)
			sp.Parent = glassBox
		end

		local sign = makePart({
			Name = "SignBoard",
			Size = Vector3.new(6.8, 1.5, 0.35),
			CFrame = baseCF * CFrame.new(0, 8.6, 3.35),
			Color = stripeA,
			Material = bodyMat,
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, if isGold then "PIPOCA VIP" else "PIPOCA", subText, stripeA, Color3.fromRGB(255, 255, 255))

		addInteractionPost(
			model,
			baseCF * CFrame.new(0, 0, 5.2),
			stripeA,
			"Pegar Pipoca",
			"Barraca de Pipoca",
			"Tool",
			item.Id,
			{ ToolKind = "Popcorn" }
		)
		spoutWorldPos = buildDropperNozzle(model, plotOrigin, dropZ, stripeA)

	-- ------------------------------------------
	-- 3. BARRACA DE ALGODÃO-DOCE
	-- ------------------------------------------
	elseif item.BuildType == "BarracaAlgodao" then
		makePart({
			Name = "Base",
			Size = Vector3.new(3.8, 8.4, 8.4),
			CFrame = baseCF * CFrame.new(0, 1.9, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 159, 243),
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		makePart({
			Name = "Rim",
			Size = Vector3.new(0.45, 9.0, 9.0),
			CFrame = baseCF * CFrame.new(0, 3.9, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 245, 252),
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		makePart({
			Name = "Basin",
			Size = Vector3.new(1.2, 4.4, 4.4),
			CFrame = baseCF * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(220, 228, 235),
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		for _, ang in ipairs({ 45, 135, 225, 315 }) do
			local r = math.rad(ang)
			makePart({
				Name = "Pole",
				Size = Vector3.new(4.8, 0.45, 0.45),
				CFrame = baseCF * CFrame.new(math.cos(r) * 3.6, 6.4, math.sin(r) * 3.6) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(255, 255, 255),
				Shape = Enum.PartType.Cylinder,
				Parent = model,
			})
		end
		buildConeRoof(model, baseCF * CFrame.new(0, 8.8, 0), 5.5, 2.6, 12, Color3.fromRGB(255, 121, 198), Color3.fromRGB(160, 225, 255), Enum.Material.SmoothPlastic, 0)
		makePart({
			Name = "Stick",
			Size = Vector3.new(3.2, 0.5, 0.5),
			CFrame = baseCF * CFrame.new(0, 12.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 250, 240),
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		for i, c in ipairs({
			{ Vector3.new(0, 14.0, 0), 3.4, Color3.fromRGB(255, 150, 220) },
			{ Vector3.new(-1.3, 13.6, 0.6), 2.5, Color3.fromRGB(160, 225, 255) },
			{ Vector3.new(1.3, 13.6, -0.5), 2.5, Color3.fromRGB(255, 185, 235) },
			{ Vector3.new(0, 15.2, -0.3), 2.2, Color3.fromRGB(255, 135, 205) },
		}) do
			makePart({
				Name = "Fluff_" .. tostring(i),
				Size = Vector3.new(c[2], c[2], c[2]),
				CFrame = baseCF * CFrame.new(c[1]),
				Color = c[3],
				Shape = Enum.PartType.Ball,
				Parent = model,
			})
		end
		local sign = makePart({
			Name = "SignBoard",
			Size = Vector3.new(6.8, 1.5, 0.35),
			CFrame = baseCF * CFrame.new(0, 8.6, 3.85),
			Color = Color3.fromRGB(255, 105, 185),
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, "ALGODÃO-DOCE", subText, Color3.fromRGB(225, 78, 165), Color3.fromRGB(255, 255, 255))

		addInteractionPost(
			model,
			baseCF * CFrame.new(0, 0, 5.5),
			Color3.fromRGB(255, 121, 198),
			"Pegar Algodão-Doce",
			"Barraca Doce",
			"Tool",
			item.Id,
			{ ToolKind = "CottonCandy" }
		)
		spoutWorldPos = buildDropperNozzle(model, plotOrigin, dropZ, Color3.fromRGB(255, 121, 198))

	-- ------------------------------------------
	-- 4. ESTEIRA TURBO NEON (4 arcos "U" em Z = -8, 4, 16, 34)
	-- ------------------------------------------
	elseif item.BuildType == "EsteiraTurbo" then
		for _, z in ipairs({ -8, 4, 16, 34 }) do
			local archCF = plotOrigin * CFrame.new(0, 1.2, z)
			for _, sx in ipairs({ -3.9, 3.9 }) do
				makePart({
					Name = "ArchPillar",
					Size = Vector3.new(5.6, 0.65, 0.65),
					CFrame = archCF * CFrame.new(sx, 2.8, 0) * CFrame.Angles(0, 0, math.rad(90)),
					Color = Color3.fromRGB(40, 50, 68),
					Material = Enum.Material.Metal,
					Shape = Enum.PartType.Cylinder,
					Parent = model,
				})
			end
			makePart({
				Name = "ArchBeam",
				Size = Vector3.new(8.6, 0.72, 0.72),
				CFrame = archCF * CFrame.new(0, 5.7, 0),
				Color = Color3.fromRGB(0, 240, 220),
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Cylinder,
				Parent = model,
			})
		end
		for _, sx in ipairs({ -3.3, 3.3 }) do
			makePart({
				Name = "TurboStrip",
				Size = Vector3.new(0.32, 0.32, 62),
				CFrame = plotOrigin * CFrame.new(sx, 3.25, 16),
				Color = Color3.fromRGB(0, 245, 220),
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = model,
			})
		end

	-- ------------------------------------------
	-- 5. PORTAL MULTIPLICADOR (1.5x)
	-- ------------------------------------------
	elseif item.BuildType == "PortalMultiplicador" then
		for _, sx in ipairs({ -4.1, 4.1 }) do
			makePart({
				Name = "Pedestal",
				Size = Vector3.new(1.4, 2.2, 2.2),
				CFrame = baseCF * CFrame.new(sx, 0.7, 0) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(60, 42, 95),
				Material = Enum.Material.Marble,
				Shape = Enum.PartType.Cylinder,
				Parent = model,
			})
			makePart({
				Name = "Pillar",
				Size = Vector3.new(7.6, 1.25, 1.25),
				CFrame = baseCF * CFrame.new(sx, 4.8, 0) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(130, 68, 195),
				Shape = Enum.PartType.Cylinder,
				Parent = model,
			})
			makePart({
				Name = "Orb",
				Size = Vector3.new(1.85, 1.85, 1.85),
				CFrame = baseCF * CFrame.new(sx, 9.2, 0),
				Color = Color3.fromRGB(220, 130, 255),
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				Parent = model,
			})
		end
		local crown = makePart({
			Name = "PortalCrown",
			Size = Vector3.new(9.6, 2.1, 1.5),
			CFrame = baseCF * CFrame.new(0, 8.8, 0),
			Color = Color3.fromRGB(98, 46, 158),
			Parent = model,
		})
		addFacadeSign(crown, Enum.NormalId.Front, "✨ 1.5x ✨", "MULTIPLICADOR", Color3.fromRGB(72, 28, 128), Color3.fromRGB(255, 230, 110))
		addFacadeSign(crown, Enum.NormalId.Back, "✨ 1.5x ✨", "MULTIPLICADOR", Color3.fromRGB(72, 28, 128), Color3.fromRGB(255, 230, 110))

		local beam = makePart({
			Name = "PortalBeam",
			Size = Vector3.new(6.8, 6.8, 0.45),
			CFrame = baseCF * CFrame.new(0, 4.4, 0),
			Color = Color3.fromRGB(195, 95, 255),
			Material = Enum.Material.Neon,
			Transparency = 0.5,
			CanCollide = false,
			Parent = model,
		})
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "PortalParticles"
		pe.Color = ColorSequence.new(Color3.fromRGB(220, 140, 255), Color3.fromRGB(120, 230, 255))
		pe.Size = NumberSequence.new(0.45, 0)
		pe.Lifetime = NumberRange.new(0.8, 1.4)
		pe.Rate = 18
		pe.Speed = NumberRange.new(2, 5)
		pe.Parent = beam

		-- Totem de reativação do Portal 1.5x ($10K por +1 min) ao lado da esteira
		local ctrlCF = baseCF * CFrame.new(-6.2, 0, 0)
		makePart({
			Name = "PortalControlBase",
			Size = Vector3.new(0.55, 2.0, 2.0),
			CFrame = ctrlCF * CFrame.new(0, 0.28, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(52, 38, 86),
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		makePart({
			Name = "PortalControlPole",
			Size = Vector3.new(3.0, 0.48, 0.48),
			CFrame = ctrlCF * CFrame.new(0, 1.75, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(185, 165, 235),
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		local ctrlOrb = makePart({
			Name = "PortalControlOrb",
			Size = Vector3.new(1.25, 1.25, 1.25),
			CFrame = ctrlCF * CFrame.new(0, 3.45, 0),
			Color = Color3.fromRGB(220, 130, 255),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			Parent = model,
		})
		local reactivatePrompt = Instance.new("ProximityPrompt")
		reactivatePrompt.Name = "PortalReactivatePrompt"
		reactivatePrompt.ActionText = "Ativar 1.5x ($10K / 1 min)"
		reactivatePrompt.ObjectText = "Portal Mágico 1.5x"
		reactivatePrompt.MaxActivationDistance = 14
		reactivatePrompt.HoldDuration = 0
		reactivatePrompt.RequiresLineOfSight = false
		reactivatePrompt.Enabled = false
		reactivatePrompt.Parent = ctrlOrb

	-- ------------------------------------------
	-- 6. CARROSSEL (Cavalinhos arredondados / Capivaras 3D + Ride!)
	-- ------------------------------------------
	elseif item.BuildType == "Carrossel" then
		local isCapy = effect == "Capybara"
		local roofA = if isCapy then Color3.fromRGB(46, 175, 95) else Color3.fromRGB(231, 76, 60)
		local roofB = if isCapy then Color3.fromRGB(245, 225, 165) else Color3.fromRGB(252, 250, 245)

		makePart({
			Name = "BaseOuter",
			Size = Vector3.new(0.9, 18.8, 18.8),
			CFrame = baseCF * CFrame.new(0, 0.45, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = if isCapy then Color3.fromRGB(110, 75, 48) else Color3.fromRGB(235, 238, 245),
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		makePart({
			Name = "BaseInner",
			Size = Vector3.new(0.6, 16.5, 16.5),
			CFrame = baseCF * CFrame.new(0, 1.15, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = if isCapy then Color3.fromRGB(218, 185, 128) else Color3.fromRGB(250, 245, 235),
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		makePart({
			Name = "CenterColumn",
			Size = Vector3.new(11, 3.2, 3.2),
			CFrame = baseCF * CFrame.new(0, 6.8, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(241, 196, 15),
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})

		local pivotCF = baseCF * CFrame.new(0, 1.5, 0)
		makePivot(model, "Pivot", pivotCF)

		local spinGroup = Instance.new("Folder")
		spinGroup.Name = "SpinGroup"
		spinGroup.Parent = model

		local roofModel = Instance.new("Model")
		roofModel.Name = "Roof"
		roofModel.Parent = spinGroup
		buildConeRoof(roofModel, pivotCF * CFrame.new(0, 10.6, 0), 9.8, 4.4, 12, roofA, roofB, Enum.Material.SmoothPlastic, 0)
		for i = 1, 12 do
			local ang = (i / 12) * math.pi * 2
			makePart({
				Name = "Bulb_" .. tostring(i),
				Size = Vector3.new(0.7, 0.7, 0.7),
				CFrame = pivotCF * CFrame.new(math.cos(ang) * 9.3, 10.4, math.sin(ang) * 9.3),
				Color = Color3.fromRGB(255, 235, 130),
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				Parent = roofModel,
			})
		end
		makePart({
			Name = "Finial",
			Size = Vector3.new(1.8, 1.8, 1.8),
			CFrame = pivotCF * CFrame.new(0, 15.6, 0),
			Color = Color3.fromRGB(255, 215, 0),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			Parent = roofModel,
		})

		local horseColors = {
			{ Color3.fromRGB(255, 255, 255), Color3.fromRGB(231, 76, 60) },
			{ Color3.fromRGB(255, 215, 120), Color3.fromRGB(160, 90, 40) },
			{ Color3.fromRGB(130, 200, 255), Color3.fromRGB(41, 128, 185) },
			{ Color3.fromRGB(255, 165, 220), Color3.fromRGB(185, 65, 150) },
			{ Color3.fromRGB(170, 240, 175), Color3.fromRGB(46, 175, 95) },
			{ Color3.fromRGB(205, 175, 255), Color3.fromRGB(125, 65, 200) },
		}
		local radius = 6.2
		for i = 1, 6 do
			local ang = ((i - 1) / 6) * math.pi * 2
			local mountCF = pivotCF * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, -radius) * CFrame.Angles(0, math.rad(90), 0)

			local mount = Instance.new("Model")
			mount.Name = "Mount_" .. tostring(i)
			mount.Parent = spinGroup

			makePart({
				Name = "Pole",
				Size = Vector3.new(10.4, 0.35, 0.35),
				CFrame = mountCF * CFrame.new(0, 5.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(255, 210, 60),
				Material = Enum.Material.Metal,
				Shape = Enum.PartType.Cylinder,
				Parent = mount,
			})

			local bodyModel = Instance.new("Model")
			bodyModel.Name = "Figure"
			bodyModel.Parent = mount
			if isCapy then
				buildCapybara(bodyModel, mountCF * CFrame.new(0, 2.5, 0), 1.0)
			else
				local hc = horseColors[i]
				buildHorse(bodyModel, mountCF * CFrame.new(0, 2.6, 0), hc[1], hc[2])
			end

			makeSeat({
				Name = "RideSeat",
				Size = Vector3.new(1.5, 0.4, 1.5),
				CFrame = mountCF * CFrame.new(0, 3.4, 0),
				Color = if isCapy then Color3.fromRGB(46, 204, 113) else Color3.fromRGB(241, 196, 15),
				Parent = bodyModel,
			})
		end

		local sign = makePart({
			Name = "SignBoard",
			Size = Vector3.new(7.5, 1.6, 0.4),
			CFrame = baseCF * CFrame.new(-9.6, 12.6, 0) * CFrame.Angles(0, math.rad(-90), 0),
			Color = roofA,
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, if isCapy then "CAPIVARAS!" else "CARROSSEL", subText, roofA, Color3.fromRGB(255, 255, 255))

		local rideTitle = if isCapy then "Carrossel de Capivaras" else "Carrossel Clássico"
		addInteractionPost(
			model,
			baseCF * CFrame.new(-10.8, 0, 0),
			roofA,
			if isCapy then "Montar na Capivara" else "Andar no Carrossel",
			rideTitle,
			"Ride",
			item.Id,
			{ RideTitle = rideTitle },
			Vector3.new(0, 0, 2.4)
		)

		model:SetAttribute("Radius", radius)
		model:SetAttribute("ExpectedMounts", 6)
		CollectionService:AddTag(model, "Anim_Carousel")
		spoutWorldPos = buildDropperNozzle(model, plotOrigin, dropZ, roofA)

	-- ------------------------------------------
	-- 7. PISTA BATE-BATE (Ringue amplo elevado 30x22 + Carros Esportivos 3D / OVNIs + Ride!)
	-- ------------------------------------------
	elseif item.BuildType == "BateBate" then
		local isUFO = effect == "UFO"
		local accent = if isUFO then Color3.fromRGB(46, 255, 130) else item.AccentColor
		local roofCol = if isUFO then Color3.fromRGB(58, 28, 120) else Color3.fromRGB(36, 42, 58)
		local floorTopY = 1.75 -- Bem acima do ParkFloor (world Y = 2.75 vs 1.325)

		-- Base elevada com moldura + degrau de entrada (nunca abaixo do solo!)
		makePart({
			Name = "ArenaPlinth",
			Size = Vector3.new(31.2, 0.9, 23.2),
			CFrame = baseCF * CFrame.new(0, 0.75, 0),
			Color = Color3.fromRGB(56, 62, 76),
			Material = Enum.Material.Concrete,
			Parent = model,
		})
		makePart({
			Name = "EntryStep",
			Size = Vector3.new(1.6, 0.55, 7.0),
			CFrame = baseCF * CFrame.new(-16.1, 0.55, 0),
			Color = Color3.fromRGB(92, 100, 118),
			Material = Enum.Material.Concrete,
			Parent = model,
		})
		-- Piso metálico da pista (30 x 22)
		makePart({
			Name = "ArenaFloor",
			Size = Vector3.new(29.8, 0.55, 21.8),
			CFrame = baseCF * CFrame.new(0, floorTopY - 0.275, 0),
			Color = if isUFO then Color3.fromRGB(22, 20, 42) else Color3.fromRGB(54, 62, 74),
			Material = Enum.Material.DiamondPlate,
			Parent = model,
		})
		-- Faixa decorativa central neon na pista
		makePart({
			Name = "TrackLineOuter",
			Size = Vector3.new(25.0, 0.08, 17.0),
			CFrame = baseCF * CFrame.new(0, floorTopY + 0.02, 0),
			Color = if isUFO then Color3.fromRGB(140, 82, 255) else Color3.fromRGB(255, 220, 80),
			Material = Enum.Material.Neon,
			Transparency = 0.65,
			CanCollide = false,
			Parent = model,
		})
		-- Muretas acolchoadas ao redor de todo o ringue (30 x 22)
		for i, w in ipairs({
			{ Vector3.new(30.4, 1.35, 1.0), Vector3.new(0, floorTopY + 0.68, 11.0) },
			{ Vector3.new(30.4, 1.35, 1.0), Vector3.new(0, floorTopY + 0.68, -11.0) },
			{ Vector3.new(1.0, 1.35, 21.0), Vector3.new(-15.0, floorTopY + 0.68, 0) },
			{ Vector3.new(1.0, 1.35, 21.0), Vector3.new(15.0, floorTopY + 0.68, 0) },
		}) do
			makePart({
				Name = "Wall_" .. tostring(i),
				Size = w[1],
				CFrame = baseCF * CFrame.new(w[2]),
				Color = accent,
				Material = if isUFO then Enum.Material.Neon else Enum.Material.SmoothPlastic,
				Parent = model,
			})
		end
		-- 6 pilares metálicos (3 de cada lado)
		for _, sx in ipairs({ -14.4, 0, 14.4 }) do
			for _, sz in ipairs({ -10.6, 10.6 }) do
				makePart({
					Name = "Pillar",
					Size = Vector3.new(10.0, 0.95, 0.95),
					CFrame = baseCF * CFrame.new(sx, floorTopY + 5.0, sz) * CFrame.Angles(0, 0, math.rad(90)),
					Color = Color3.fromRGB(205, 214, 228),
					Material = Enum.Material.Metal,
					Shape = Enum.PartType.Cylinder,
					Parent = model,
				})
			end
		end
		-- Cobertura ampla inclinada (31.6 x 23.6) com friso neon
		makeWedge({
			Name = "CanopyF",
			Size = Vector3.new(31.6, 2.5, 11.8),
			CFrame = baseCF * CFrame.new(0, floorTopY + 11.2, 5.9) * CFrame.Angles(0, math.rad(180), 0),
			Color = roofCol,
			Parent = model,
		})
		makeWedge({
			Name = "CanopyB",
			Size = Vector3.new(31.6, 2.5, 11.8),
			CFrame = baseCF * CFrame.new(0, floorTopY + 11.2, -5.9),
			Color = roofCol,
			Parent = model,
		})
		for _, sz in ipairs({ -11.9, 11.9 }) do
			makePart({
				Name = "NeonTrim",
				Size = Vector3.new(31.8, 0.55, 0.5),
				CFrame = baseCF * CFrame.new(0, floorTopY + 10.1, sz),
				Color = if isUFO then Color3.fromRGB(140, 82, 255) else Color3.fromRGB(255, 220, 80),
				Material = Enum.Material.Neon,
				Parent = model,
			})
		end
		local sign = makePart({
			Name = "SignBoard",
			Size = Vector3.new(12.8, 2.1, 0.45),
			CFrame = baseCF * CFrame.new(-15.9, floorTopY + 11.2, 0) * CFrame.Angles(0, math.rad(-90), 0),
			Color = accent,
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, if isUFO then "OVNI ARENA" else "BATE-BATE GT", subText, roofCol, accent)

		-- Pivot exatamente na superfície do piso da pista!
		makePivot(model, "Pivot", baseCF * CFrame.new(0, floorTopY, 0))
		model:SetAttribute("TrackRx", 10.6)
		model:SetAttribute("TrackRz", 6.8)

		local carsFolder = Instance.new("Folder")
		carsFolder.Name = "CarsFolder"
		carsFolder.Parent = model

		local carPalettes = {
			{ Body = Color3.fromRGB(230, 42, 42), Stripe = Color3.fromRGB(255, 255, 255) }, -- Vermelho Ferrari
			{ Body = Color3.fromRGB(32, 138, 245), Stripe = Color3.fromRGB(255, 230, 90) }, -- Azul Turbo
			{ Body = Color3.fromRGB(255, 200, 22), Stripe = Color3.fromRGB(28, 30, 38) }, -- Amarelo GT
			{ Body = Color3.fromRGB(38, 215, 115), Stripe = Color3.fromRGB(255, 255, 255) }, -- Verde Neon
		}
		for i = 1, 4 do
			local car = Instance.new("Model")
			car.Name = "Car_" .. tostring(i)
			car.Parent = carsFolder

			local carBaseCF = baseCF * CFrame.new(0, floorTopY, 0)
			local core = makePivot(car, "Core", carBaseCF)
			car.PrimaryPart = core

			if isUFO then
				makePart({
					Name = "Disc",
					Size = Vector3.new(0.85, 4.4, 4.4),
					CFrame = carBaseCF * CFrame.new(0, 1.25, 0) * CFrame.Angles(0, 0, math.rad(90)),
					Color = Color3.fromRGB(46, 255, 130),
					Material = Enum.Material.Neon,
					Shape = Enum.PartType.Cylinder,
					Parent = car,
				})
				makePart({
					Name = "Dome",
					Size = Vector3.new(2.3, 1.9, 2.3),
					CFrame = carBaseCF * CFrame.new(0, 1.95, 0),
					Color = Color3.fromRGB(185, 130, 255),
					Material = Enum.Material.Glass,
					Transparency = 0.35,
					Shape = Enum.PartType.Ball,
					Parent = car,
				})
				makeSeat({
					Name = "RideSeat",
					Size = Vector3.new(1.5, 0.35, 1.5),
					CFrame = carBaseCF * CFrame.new(0, 1.65, 0),
					Color = Color3.fromRGB(245, 245, 245),
					Parent = car,
				})
			else
				local pal = carPalettes[i]
				-- Para-choque emborrachado esportivo (base do bate-bate, acima do piso!)
				makePart({
					Name = "BumperRing",
					Size = Vector3.new(3.15, 0.55, 5.25),
					CFrame = carBaseCF * CFrame.new(0, 0.55, 0),
					Color = Color3.fromRGB(26, 30, 38),
					Material = Enum.Material.Slate,
					Parent = car,
				})
				-- 4 rodas esportivas apoiadas exatamente sobre o piso (raio 0.45 -> centro Y = 0.45)
				for _, wx in ipairs({ -1.48, 1.48 }) do
					for _, wz in ipairs({ -1.45, 1.45 }) do
						makePart({
							Name = "Wheel",
							Size = Vector3.new(0.45, 0.9, 0.9),
							CFrame = carBaseCF * CFrame.new(wx, 0.45, wz),
							Color = Color3.fromRGB(22, 24, 30),
							Material = Enum.Material.Slate,
							Shape = Enum.PartType.Cylinder,
							Parent = car,
						})
						makePart({
							Name = "Rim",
							Size = Vector3.new(0.48, 0.52, 0.52),
							CFrame = carBaseCF * CFrame.new(wx, 0.45, wz),
							Color = Color3.fromRGB(225, 232, 242),
							Material = Enum.Material.Metal,
							Shape = Enum.PartType.Cylinder,
							Parent = car,
						})
					end
				end
				-- Carroceria esportiva baixa e larga
				makePart({
					Name = "Chassis",
					Size = Vector3.new(2.75, 0.85, 3.6),
					CFrame = carBaseCF * CFrame.new(0, 1.05, 0.45),
					Color = pal.Body,
					Material = Enum.Material.SmoothPlastic,
					Parent = car,
				})
				-- Capô aerodinâmico inclinado (-Z é a frente!)
				makeWedge({
					Name = "AeroHood",
					Size = Vector3.new(2.65, 0.78, 1.85),
					CFrame = carBaseCF * CFrame.new(0, 1.05, -2.1),
					Color = pal.Body,
					Parent = car,
				})
				-- Faixa de corrida central
				makePart({
					Name = "RacingStripe",
					Size = Vector3.new(0.55, 0.08, 3.55),
					CFrame = carBaseCF * CFrame.new(0, 1.5, 0.42),
					Color = pal.Stripe,
					CanCollide = false,
					Parent = car,
				})
				-- Para-brisa esportivo inclinado
				makeWedge({
					Name = "Windshield",
					Size = Vector3.new(2.35, 0.72, 1.05),
					CFrame = carBaseCF * CFrame.new(0, 1.82, -0.75),
					Color = Color3.fromRGB(165, 230, 255),
					Material = Enum.Material.Glass,
					Transparency = 0.3,
					Parent = car,
				})
				-- Volante + Assento do piloto
				makePart({
					Name = "SteeringWheel",
					Size = Vector3.new(0.18, 0.65, 0.65),
					CFrame = carBaseCF * CFrame.new(0, 1.55, -0.35) * CFrame.Angles(0, math.rad(90), 0),
					Color = Color3.fromRGB(34, 38, 46),
					Shape = Enum.PartType.Cylinder,
					CanCollide = false,
					Parent = car,
				})
				makeSeat({
					Name = "RideSeat",
					Size = Vector3.new(1.65, 0.35, 1.6),
					CFrame = carBaseCF * CFrame.new(0, 1.38, 0.45),
					Color = Color3.fromRGB(36, 40, 50),
					Parent = car,
				})
				-- Faróis dianteiros LED + lanternas traseiras vermelhas
				for _, hx in ipairs({ -0.88, 0.88 }) do
					makePart({
						Name = "Headlight",
						Size = Vector3.new(0.52, 0.24, 0.24),
						CFrame = carBaseCF * CFrame.new(hx, 0.92, -2.85),
						Color = Color3.fromRGB(255, 250, 185),
						Material = Enum.Material.Neon,
						CanCollide = false,
						Parent = car,
					})
					makePart({
						Name = "Taillight",
						Size = Vector3.new(0.62, 0.24, 0.2),
						CFrame = carBaseCF * CFrame.new(hx, 1.12, 2.3),
						Color = Color3.fromRGB(255, 45, 55),
						Material = Enum.Material.Neon,
						CanCollide = false,
						Parent = car,
					})
				end
				-- Aerofólio traseiro GT com suportes duplos
				for _, sx in ipairs({ -0.95, 0.95 }) do
					makePart({
						Name = "SpoilerStrut",
						Size = Vector3.new(0.18, 0.85, 0.35),
						CFrame = carBaseCF * CFrame.new(sx, 1.75, 2.05),
						Color = Color3.fromRGB(30, 34, 42),
						Material = Enum.Material.Metal,
						Parent = car,
					})
				end
				makePart({
					Name = "SpoilerWing",
					Size = Vector3.new(2.85, 0.18, 0.78),
					CFrame = carBaseCF * CFrame.new(0, 2.18, 2.15),
					Color = pal.Body,
					Parent = car,
				})
				-- Haste elétrica cromada até o teto
				makePart({
					Name = "SparkPole",
					Size = Vector3.new(7.8, 0.16, 0.16),
					CFrame = carBaseCF * CFrame.new(0, 5.2, 2.25) * CFrame.Angles(0, 0, math.rad(90)),
					Color = Color3.fromRGB(220, 226, 238),
					Material = Enum.Material.Metal,
					Shape = Enum.PartType.Cylinder,
					CanCollide = false,
					Parent = car,
				})
			end
		end

		local rideTitle = if isUFO then "Arena OVNI" else "Pista Bate-Bate GT"
		addInteractionPost(
			model,
			baseCF * CFrame.new(-16.8, 0, 0),
			accent,
			if isUFO then "Pilotar OVNI" else "Dirigir Carro Esportivo",
			rideTitle,
			"Ride",
			item.Id,
			{ RideTitle = rideTitle },
			Vector3.new(0, 0, 2.8)
		)

		CollectionService:AddTag(model, "Anim_BumperCars")
		spoutWorldPos = buildDropperNozzle(model, plotOrigin, dropZ, accent)

	-- ------------------------------------------
	-- 8. RODA-GIGANTE (Aro vazado, raios, cabines com toldo + Ride!)
	-- ------------------------------------------
	elseif item.BuildType == "RodaGigante" then
		local isFire = effect == "Fire"
		local frameCol = if isFire then Color3.fromRGB(52, 34, 30) else Color3.fromRGB(238, 242, 248)
		local rimCol = if isFire then Color3.fromRGB(255, 85, 0) else Color3.fromRGB(46, 204, 113)
		local spokeCol = if isFire then Color3.fromRGB(255, 200, 0) else Color3.fromRGB(255, 255, 255)
		local radius = 12.8
		local axleY = 18.5

		local wheelOrigin = baseCF * CFrame.Angles(0, math.rad(90), 0)
		local pivotCF = wheelOrigin * CFrame.new(0, axleY, 0)
		makePivot(model, "Pivot", pivotCF)

		makePart({
			Name = "BoardingDeck",
			Size = Vector3.new(9.5, 0.9, 15.5),
			CFrame = wheelOrigin * CFrame.new(0, 0.45, 0),
			Color = Color3.fromRGB(68, 76, 92),
			Material = Enum.Material.Concrete,
			Parent = model,
		})

		for _, sideX in ipairs({ -3.8, 3.8 }) do
			for _, dirZ in ipairs({ -1, 1 }) do
				local botPos = wheelOrigin * CFrame.new(sideX, 0.8, dirZ * 8.2)
				local topPos = wheelOrigin * CFrame.new(sideX, axleY, 0)
				local mid = botPos.Position:Lerp(topPos.Position, 0.5)
				local len = (topPos.Position - botPos.Position).Magnitude
				makePart({
					Name = "ALeg",
					Size = Vector3.new(1.05, 1.05, len),
					CFrame = CFrame.lookAt(mid, topPos.Position),
					Color = frameCol,
					Material = Enum.Material.Metal,
					Parent = model,
				})
			end
			makePart({
				Name = "ABrace",
				Size = Vector3.new(0.75, 0.75, 9.2),
				CFrame = wheelOrigin * CFrame.new(sideX, axleY * 0.45, 0),
				Color = frameCol,
				Material = Enum.Material.Metal,
				Parent = model,
			})
		end

		makePart({
			Name = "AxleHub",
			Size = Vector3.new(9.0, 2.8, 2.8),
			CFrame = pivotCF,
			Color = rimCol,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})

		local wheelGroup = Instance.new("Folder")
		wheelGroup.Name = "WheelGroup"
		wheelGroup.Parent = model

		local rimSegs = 16
		local segLen = 2 * radius * math.tan(math.pi / rimSegs) * 1.08
		for i = 1, rimSegs do
			local a = (i / rimSegs) * math.pi * 2
			local segLocal = CFrame.Angles(a, 0, 0) * CFrame.new(0, 0, -radius)
			for _, sideX in ipairs({ -2.1, 2.1 }) do
				local seg = makePart({
					Name = "Rim_" .. tostring(i) .. "_" .. tostring(sideX),
					Size = Vector3.new(0.62, segLen, 0.62),
					CFrame = pivotCF * CFrame.new(sideX, 0, 0) * segLocal,
					Color = rimCol,
					Material = Enum.Material.Neon,
					Parent = wheelGroup,
				})
				if isFire and i % 4 == 0 and sideX > 0 then
					local f = Instance.new("Fire")
					f.Size = 7
					f.Heat = 10
					f.Color = Color3.fromRGB(255, 95, 0)
					f.SecondaryColor = Color3.fromRGB(255, 220, 40)
					f.Parent = seg
				end
			end
		end

		local gondColors = {
			Color3.fromRGB(231, 76, 60),
			Color3.fromRGB(52, 152, 219),
			Color3.fromRGB(241, 196, 15),
			Color3.fromRGB(155, 89, 182),
			Color3.fromRGB(46, 204, 113),
			Color3.fromRGB(255, 121, 198),
			Color3.fromRGB(0, 210, 211),
			Color3.fromRGB(255, 159, 67),
		}
		for i = 1, 8 do
			local a = ((i - 1) / 8) * math.pi * 2
			for _, sideX in ipairs({ -2.1, 2.1 }) do
				makePart({
					Name = "Spoke_" .. tostring(i) .. "_" .. tostring(sideX),
					Size = Vector3.new(0.35, 0.35, radius),
					CFrame = pivotCF * CFrame.Angles(a, 0, 0) * CFrame.new(sideX, 0, -radius / 2),
					Color = spokeCol,
					Material = if isFire then Enum.Material.Neon else Enum.Material.Metal,
					Parent = wheelGroup,
				})
			end
			makePart({
				Name = "CrossBar_" .. tostring(i),
				Size = Vector3.new(4.4, 0.38, 0.38),
				CFrame = pivotCF * CFrame.Angles(a, 0, 0) * CFrame.new(0, 0, -radius),
				Color = spokeCol,
				Material = Enum.Material.Metal,
				Parent = wheelGroup,
			})

			local gondola = Instance.new("Model")
			gondola.Name = "Gondola_" .. tostring(i)
			gondola:SetAttribute("AngleOffset", a)
			gondola.Parent = wheelGroup

			local attachPos = (pivotCF * CFrame.Angles(a, 0, 0) * CFrame.new(0, 0, -radius)).Position
			local gCF = CFrame.new(attachPos) * (wheelOrigin - wheelOrigin.Position)
			local hanger = makePart({
				Name = "Hanger",
				Size = Vector3.new(2.8, 0.4, 0.4),
				CFrame = gCF,
				Color = Color3.fromRGB(200, 205, 215),
				Material = Enum.Material.Metal,
				CanCollide = false,
				Parent = gondola,
			})
			gondola.PrimaryPart = hanger

			local gCol = if isFire then Color3.fromRGB(255, 110, 0) else gondColors[i]
			-- Toldo arredondado da cabine
			makePart({
				Name = "Roof",
				Size = Vector3.new(0.42, 3.0, 3.0),
				CFrame = gCF * CFrame.new(0, -0.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
				Color = gCol,
				Shape = Enum.PartType.Cylinder,
				Parent = gondola,
			})
			for _, sx in ipairs({ -1.1, 1.1 }) do
				makePart({
					Name = "Strut",
					Size = Vector3.new(2.0, 0.2, 0.2),
					CFrame = gCF * CFrame.new(sx, -1.4, 0) * CFrame.Angles(0, 0, math.rad(90)),
					Color = Color3.fromRGB(220, 225, 235),
					Shape = Enum.PartType.Cylinder,
					Parent = gondola,
				})
			end
			-- Cesto circular da cabine
			local cabin = makePart({
				Name = "Floor",
				Size = Vector3.new(0.95, 2.9, 2.9),
				CFrame = gCF * CFrame.new(0, -2.35, 0) * CFrame.Angles(0, 0, math.rad(90)),
				Color = gCol,
				Material = if isFire then Enum.Material.Neon else Enum.Material.SmoothPlastic,
				Shape = Enum.PartType.Cylinder,
				Parent = gondola,
			})
			makeSeat({
				Name = "RideSeat",
				Size = Vector3.new(1.9, 0.35, 1.3),
				CFrame = gCF * CFrame.new(0, -2.0, 0),
				Color = Color3.fromRGB(245, 245, 245),
				Parent = gondola,
			})
			if isFire then
				local f = Instance.new("Fire")
				f.Size = 5
				f.Heat = 8
				f.Color = Color3.fromRGB(255, 100, 0)
				f.SecondaryColor = Color3.fromRGB(255, 220, 50)
				f.Parent = cabin
			end
		end

		local sign = makePart({
			Name = "SignBoard",
			Size = Vector3.new(9.5, 1.9, 0.4),
			CFrame = baseCF * CFrame.new(0, 3.2, 5.4),
			Color = rimCol,
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, if isFire then "RODA DE FOGO" else "RODA-GIGANTE", subText, Color3.fromRGB(28, 30, 42), rimCol)

		local rideTitle = if isFire then "Roda-Gigante de Fogo" else "Roda-Gigante"
		addInteractionPost(
			model,
			baseCF * CFrame.new(0, 0, 6.4),
			rimCol,
			"Embarcar na Roda-Gigante",
			rideTitle,
			"Ride",
			item.Id,
			{ RideTitle = rideTitle }
		)

		model:SetAttribute("Radius", radius)
		model:SetAttribute("ExpectedGondolas", 8)
		CollectionService:AddTag(model, "Anim_FerrisWheel")
		spoutWorldPos = buildDropperNozzle(model, plotOrigin, dropZ, rimCol)

	-- ------------------------------------------
	-- 9. CASA DO TERROR (Gótica com janelas arqueadas e abóboras / Skin Cyber!)
	-- ------------------------------------------
	elseif item.BuildType == "CasaDoTerror" then
		local isCyber = effect == "Cyber"
		local wallCol = if isCyber then Color3.fromRGB(22, 24, 42) else Color3.fromRGB(68, 44, 88)
		local trimCol = if isCyber then Color3.fromRGB(0, 255, 255) else Color3.fromRGB(40, 34, 48)
		local winCol = if isCyber then Color3.fromRGB(255, 65, 210) else Color3.fromRGB(255, 200, 60)

		makePart({
			Name = "MansionBase",
			Size = Vector3.new(15, 10, 12),
			CFrame = baseCF * CFrame.new(0, 5.0, 0),
			Color = wallCol,
			Material = if isCyber then Enum.Material.Metal else Enum.Material.Cobblestone,
			Parent = model,
		})
		makeWedge({
			Name = "RoofF",
			Size = Vector3.new(16.4, 5.0, 6.9),
			CFrame = baseCF * CFrame.new(0, 12.5, 3.45) * CFrame.Angles(0, math.rad(180), 0),
			Color = trimCol,
			Material = if isCyber then Enum.Material.Neon else Enum.Material.Slate,
			Parent = model,
		})
		makeWedge({
			Name = "RoofB",
			Size = Vector3.new(16.4, 5.0, 6.9),
			CFrame = baseCF * CFrame.new(0, 12.5, -3.45),
			Color = trimCol,
			Material = if isCyber then Enum.Material.Neon else Enum.Material.Slate,
			Parent = model,
		})
		-- Torre cilíndrica gótica lateral + agulha cônica
		makePart({
			Name = "SpireTower",
			Size = Vector3.new(18, 5.8, 5.8),
			CFrame = baseCF * CFrame.new(6.2, 9.0, -2.5) * CFrame.Angles(0, 0, math.rad(90)),
			Color = wallCol,
			Material = if isCyber then Enum.Material.Metal else Enum.Material.Cobblestone,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		buildConeRoof(model, baseCF * CFrame.new(6.2, 18.0, -2.5), 4.2, 7.2, 10, trimCol, wallCol, if isCyber then Enum.Material.Neon else Enum.Material.Slate, 0)

		-- Varanda com colunas redondas e telhado inclinado
		makePart({
			Name = "PorchSteps",
			Size = Vector3.new(7.4, 1.0, 3.4),
			CFrame = baseCF * CFrame.new(0, 0.5, 6.8),
			Color = Color3.fromRGB(85, 80, 95),
			Material = Enum.Material.Cobblestone,
			Parent = model,
		})
		for _, sx in ipairs({ -3.0, 3.0 }) do
			makePart({
				Name = "PorchCol",
				Size = Vector3.new(5.8, 0.65, 0.65),
				CFrame = baseCF * CFrame.new(sx, 3.9, 8.0) * CFrame.Angles(0, 0, math.rad(90)),
				Color = trimCol,
				Material = Enum.Material.Metal,
				Shape = Enum.PartType.Cylinder,
				Parent = model,
			})
		end
		makeWedge({
			Name = "PorchRoof",
			Size = Vector3.new(7.8, 1.6, 3.2),
			CFrame = baseCF * CFrame.new(0, 7.4, 7.2) * CFrame.Angles(0, math.rad(180), 0),
			Color = trimCol,
			Material = if isCyber then Enum.Material.Neon else Enum.Material.Slate,
			Parent = model,
		})
		local door = makePart({
			Name = "Door",
			Size = Vector3.new(3.8, 5.4, 0.6),
			CFrame = baseCF * CFrame.new(0, 3.4, 6.1),
			Color = Color3.fromRGB(16, 12, 22),
			Parent = model,
		})
		-- Janelas góticas arqueadas
		for _, sx in ipairs({ -4.8, 4.8 }) do
			for _, sy in ipairs({ 3.8, 7.2 }) do
				makePart({
					Name = "WindowBase",
					Size = Vector3.new(2.0, 1.8, 0.4),
					CFrame = baseCF * CFrame.new(sx, sy, 6.1),
					Color = winCol,
					Material = Enum.Material.Neon,
					Parent = model,
				})
				makePart({
					Name = "WindowArch",
					Size = Vector3.new(0.45, 2.0, 2.0),
					CFrame = baseCF * CFrame.new(sx, sy + 0.9, 6.1) * CFrame.Angles(0, math.rad(90), 0),
					Color = winCol,
					Material = Enum.Material.Neon,
					Shape = Enum.PartType.Cylinder,
					Parent = model,
				})
			end
		end
		-- Abóboras iluminadas (ou nós cyber neon) na escada!
		for _, sx in ipairs({ -2.4, 2.4 }) do
			makePart({
				Name = "Pumpkin",
				Size = Vector3.new(1.3, 1.15, 1.3),
				CFrame = baseCF * CFrame.new(sx, 1.55, 8.2),
				Color = if isCyber then Color3.fromRGB(0, 255, 255) else Color3.fromRGB(255, 125, 20),
				Material = if isCyber then Enum.Material.Neon else Enum.Material.SmoothPlastic,
				Shape = Enum.PartType.Ball,
				Parent = model,
			})
			makePart({
				Name = "Stem",
				Size = Vector3.new(0.45, 0.25, 0.25),
				CFrame = baseCF * CFrame.new(sx, 2.2, 8.2) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(46, 175, 78),
				Shape = Enum.PartType.Cylinder,
				Parent = model,
			})
		end
		-- Cerca pontiaguda
		for i = -6, 6, 2 do
			if math.abs(i) > 3 then
				makePart({
					Name = "FencePost",
					Size = Vector3.new(2.6, 0.3, 0.3),
					CFrame = baseCF * CFrame.new(i, 1.3, 8.6) * CFrame.Angles(0, 0, math.rad(90)),
					Color = trimCol,
					Material = Enum.Material.Metal,
					Shape = Enum.PartType.Cylinder,
					Parent = model,
				})
				makeWedge({
					Name = "Spear",
					Size = Vector3.new(0.32, 0.6, 0.32),
					CFrame = baseCF * CFrame.new(i, 2.9, 8.6),
					Color = trimCol,
					Material = Enum.Material.Metal,
					Parent = model,
				})
			end
		end
		local mist = Instance.new("ParticleEmitter")
		mist.Color = ColorSequence.new(if isCyber then Color3.fromRGB(0, 255, 255) else Color3.fromRGB(160, 80, 220))
		mist.Size = NumberSequence.new(2.2, 4.2)
		mist.Transparency = NumberSequence.new(0.65, 1)
		mist.Lifetime = NumberRange.new(1.5, 2.5)
		mist.Rate = 6
		mist.Speed = NumberRange.new(0.5, 1.5)
		mist.Parent = door

		local sign = makePart({
			Name = "SignBoard",
			Size = Vector3.new(8.8, 1.75, 0.4),
			CFrame = baseCF * CFrame.new(0, 9.2, 6.2),
			Color = Color3.fromRGB(28, 18, 42),
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, if isCyber then "CYBER TERROR" else "CASA DO TERROR", subText, Color3.fromRGB(24, 16, 38), winCol)

		addInteractionPost(
			model,
			baseCF * CFrame.new(0, 0, 9.8),
			winCol,
			"Explorar Casa do Terror",
			"Casa do Terror",
			"HauntedScare",
			item.Id
		)
		spoutWorldPos = buildDropperNozzle(model, plotOrigin, dropZ, winCol)

	-- ------------------------------------------
	-- 10. TORRE QUEDA LIVRE (Treliça metálica vazada + pistão central + Ride!)
	-- ------------------------------------------
	elseif item.BuildType == "TorreQuedaLivre" then
		local isSpace = effect == "Space"
		local trussCol = if isSpace then Color3.fromRGB(80, 28, 160) else Color3.fromRGB(230, 126, 34)
		local accent = if isSpace then Color3.fromRGB(255, 100, 220) else Color3.fromRGB(255, 230, 110)
		local height = 34

		makePart({
			Name = "Base",
			Size = Vector3.new(1.2, 12.2, 12.2),
			CFrame = baseCF * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(58, 64, 78),
			Material = Enum.Material.Concrete,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		-- Coluna central cilíndrica do pistão
		makePart({
			Name = "CenterPiston",
			Size = Vector3.new(height, 1.4, 1.4),
			CFrame = baseCF * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(210, 218, 230),
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		-- 4 colunas cilíndricas da treliça aberta
		for _, sx in ipairs({ -1.9, 1.9 }) do
			for _, sz in ipairs({ -1.9, 1.9 }) do
				makePart({
					Name = "Column",
					Size = Vector3.new(height, 0.68, 0.68),
					CFrame = baseCF * CFrame.new(sx, height / 2, sz) * CFrame.Angles(0, 0, math.rad(90)),
					Color = trussCol,
					Material = if isSpace then Enum.Material.Neon else Enum.Material.Metal,
					Shape = Enum.PartType.Cylinder,
					Parent = model,
				})
			end
		end
		-- Quadros VAZADOS (4 barras finas por nível, sem placa sólida!)
		for y = 5, height - 2, 5 do
			for _, sz in ipairs({ -1.9, 1.9 }) do
				makePart({
					Name = "CrossX",
					Size = Vector3.new(3.8, 0.32, 0.32),
					CFrame = baseCF * CFrame.new(0, y, sz),
					Color = accent,
					Material = Enum.Material.Neon,
					Parent = model,
				})
			end
			for _, sx in ipairs({ -1.9, 1.9 }) do
				makePart({
					Name = "CrossZ",
					Size = Vector3.new(0.32, 0.32, 3.8),
					CFrame = baseCF * CFrame.new(sx, y, 0),
					Color = accent,
					Material = Enum.Material.Neon,
					Parent = model,
				})
			end
		end
		-- Topo + farol esférico
		makePart({
			Name = "Crown",
			Size = Vector3.new(1.2, 7.2, 7.2),
			CFrame = baseCF * CFrame.new(0, height + 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = trussCol,
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		local beacon = makePart({
			Name = "Beacon",
			Size = Vector3.new(3.2, 3.2, 3.2),
			CFrame = baseCF * CFrame.new(0, height + 2.8, 0),
			Color = accent,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			Parent = model,
		})
		if isSpace then
			local sp = Instance.new("Sparkles")
			sp.SparkleColor = accent
			sp.Parent = beacon
		end

		makePivot(model, "Pivot", baseCF * CFrame.new(0, 3.2, 0))
		local gondola = Instance.new("Model")
		gondola.Name = "Gondola"
		gondola.Parent = model

		local gRing = makePart({
			Name = "Ring",
			Size = Vector3.new(0.9, 9.2, 9.2),
			CFrame = baseCF * CFrame.new(0, 3.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = if isSpace then Color3.fromRGB(165, 75, 255) else Color3.fromRGB(231, 76, 60),
			Shape = Enum.PartType.Cylinder,
			Parent = gondola,
		})
		gondola.PrimaryPart = gRing
		for i = 1, 6 do
			local a = (i / 6) * math.pi * 2
			makeSeat({
				Name = "RideSeat",
				Size = Vector3.new(1.5, 0.45, 1.5),
				CFrame = baseCF * CFrame.new(math.cos(a) * 3.8, 3.85, math.sin(a) * 3.8) * CFrame.Angles(0, -a - math.rad(90), 0),
				Color = Color3.fromRGB(255, 235, 120),
				Parent = gondola,
			})
		end

		local sign = makePart({
			Name = "SignBoard",
			Size = Vector3.new(8.2, 1.75, 0.4),
			CFrame = baseCF * CFrame.new(6.2, 2.5, 0) * CFrame.Angles(0, math.rad(90), 0),
			Color = trussCol,
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, if isSpace then "TORRE GALÁXIA" else "QUEDA LIVRE", subText, Color3.fromRGB(32, 32, 48), accent)

		local rideTitle = if isSpace then "Torre Galáxia" else "Torre Queda Livre"
		addInteractionPost(
			model,
			baseCF * CFrame.new(7.2, 0, 0),
			accent,
			"Entrar na Queda Livre",
			rideTitle,
			"Ride",
			item.Id,
			{ RideTitle = rideTitle },
			Vector3.new(0, 0, 2.4)
		)

		model:SetAttribute("MinY", 3.2)
		model:SetAttribute("MaxY", height - 3.2)
		CollectionService:AddTag(model, "Anim_DropTower")
		spoutWorldPos = buildDropperNozzle(model, plotOrigin, dropZ, accent)

	-- ------------------------------------------
	-- 11. MEGA MONTANHA-RUSSA (Percorre o parque todo + Carrinho compacto do tamanho do Foguete!)
	-- ------------------------------------------
	elseif item.BuildType == "MontanhaRussa" then
		local isRocket = effect == "Rocket"
		local railCol = if isRocket then Color3.fromRGB(255, 100, 50) else Color3.fromRGB(238, 82, 83)
		local pillarCol = Color3.fromRGB(205, 212, 224)

		-- Origem no centro do terreno para o trilho contornar TODO o parque (140x160)
		local trackOrigin = plotOrigin * CFrame.new(0, 1, 0)
		makePivot(model, "Pivot", trackOrigin)

		local stationPos = CoasterTrack.getStationLocalPos()
		local stationCenter = Vector3.new(stationPos.X + 2.5, 0, stationPos.Z + 8.2)

		-- Estação de embarque ao lado do trilho baixo (sem ficar dentro da pista)
		makePart({
			Name = "Station",
			Size = Vector3.new(11.0, 1.1, 6.4),
			CFrame = trackOrigin * CFrame.new(stationCenter.X, 0.55, stationCenter.Z),
			Color = Color3.fromRGB(68, 76, 92),
			Material = Enum.Material.Concrete,
			Parent = model,
		})
		for _, sx in ipairs({ -4.8, 4.8 }) do
			for _, sz in ipairs({ -2.5, 2.5 }) do
				makePart({
					Name = "StationCol",
					Size = Vector3.new(6.2, 0.5, 0.5),
					CFrame = trackOrigin * CFrame.new(stationCenter.X + sx, 4.1, stationCenter.Z + sz) * CFrame.Angles(0, 0, math.rad(90)),
					Color = Color3.fromRGB(240, 244, 248),
					Material = Enum.Material.Metal,
					Shape = Enum.PartType.Cylinder,
					Parent = model,
				})
			end
		end
		buildConeRoof(model, trackOrigin * CFrame.new(stationCenter.X, 7.2, stationCenter.Z), 6.5, 2.6, 10, railCol, Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic, 0)
		local sign = makePart({
			Name = "SignBoard",
			Size = Vector3.new(9.8, 1.85, 0.4),
			CFrame = trackOrigin * CFrame.new(stationCenter.X, 6.2, stationCenter.Z + 3.4),
			Color = railCol,
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, if isRocket then "COASTER FOGUETE" else "MONTANHA-RUSSA", subText, Color3.fromRGB(35, 32, 46), Color3.fromRGB(255, 230, 110))

		-- Trilhos DUPLOS paralelos em superelipse dando a volta inteira no parque (72 segmentos)
		local segs = CoasterTrack.Segments
		for i = 1, segs do
			local t1 = ((i - 1) / segs) * math.pi * 2
			local t2 = (i / segs) * math.pi * 2
			local p1 = trackOrigin * CoasterTrack.sample(t1)
			local p2 = trackOrigin * CoasterTrack.sample(t2)
			local mid = p1:Lerp(p2, 0.5)
			local segCF = CFrame.lookAt(mid, p2)
			local dist = (p2 - p1).Magnitude
			for _, sideX in ipairs({ -1.05, 1.05 }) do
				makePart({
					Name = "Rail_" .. tostring(i),
					Size = Vector3.new(0.38, 0.42, dist + 0.4),
					CFrame = segCF * CFrame.new(sideX, 0, 0),
					Color = railCol,
					Material = if isRocket then Enum.Material.Neon else Enum.Material.Metal,
					Parent = model,
				})
			end
			makePart({
				Name = "Tie_" .. tostring(i),
				Size = Vector3.new(2.5, 0.25, 0.5),
				CFrame = segCF * CFrame.new(0, -0.25, 0),
				Color = Color3.fromRGB(64, 72, 86),
				Material = Enum.Material.Metal,
				Parent = model,
			})
			if i % 3 == 1 then
				local groundY = trackOrigin.Position.Y
				local h = math.max(1, p1.Y - groundY)
				makePart({
					Name = "Support_" .. tostring(i),
					Size = Vector3.new(h, 0.72, 0.72),
					CFrame = CFrame.new(p1.X, groundY + h / 2, p1.Z) * CFrame.Angles(0, 0, math.rad(90)),
					Color = pillarCol,
					Material = Enum.Material.Metal,
					Shape = Enum.PartType.Cylinder,
					Parent = model,
				})
			end
		end

		-- Carrinho compacto único (mesmo porte do Foguete) com PrimaryPart invisível "Core"
		local train = Instance.new("Model")
		train.Name = "CoasterTrain"
		train.Parent = model

		local startT = CoasterTrack.StationT
		local startP = trackOrigin * CoasterTrack.sample(startT)
		local nextP = trackOrigin * CoasterTrack.sample(startT + 0.02)
		local startCF = CFrame.lookAt(startP + Vector3.new(0, 1.5, 0), nextP + Vector3.new(0, 1.5, 0))

		local core = makePivot(train, "Core", startCF)
		train.PrimaryPart = core

		if isRocket then
			makePart({
				Name = "RocketBody",
				Size = Vector3.new(5.4, 2.6, 2.6),
				CFrame = startCF * CFrame.Angles(0, math.rad(90), 0),
				Color = Color3.fromRGB(248, 250, 255),
				Shape = Enum.PartType.Cylinder,
				Parent = train,
			})
			makeWedge({
				Name = "NoseTop",
				Size = Vector3.new(2.2, 1.3, 2.6),
				CFrame = startCF * CFrame.new(0, 0.65, -3.9),
				Color = Color3.fromRGB(231, 76, 60),
				Parent = train,
			})
			makeWedge({
				Name = "NoseBot",
				Size = Vector3.new(2.2, 1.3, 2.6),
				CFrame = startCF * CFrame.new(0, -0.65, -3.9) * CFrame.Angles(0, 0, math.rad(180)),
				Color = Color3.fromRGB(231, 76, 60),
				Parent = train,
			})
			makePart({
				Name = "Window",
				Size = Vector3.new(1.25, 1.25, 1.25),
				CFrame = startCF * CFrame.new(0, 1.05, -0.9),
				Color = Color3.fromRGB(100, 220, 255),
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				Parent = train,
			})
			for _, sx in ipairs({ -1.5, 1.5 }) do
				makeWedge({
					Name = "Fin",
					Size = Vector3.new(0.35, 1.9, 1.6),
					CFrame = startCF * CFrame.new(sx, 0, 2.0) * CFrame.Angles(0, math.rad(90), 0),
					Color = Color3.fromRGB(231, 76, 60),
					Parent = train,
				})
			end
			local thruster = makePart({
				Name = "Thruster",
				Size = Vector3.new(1.4, 1.85, 1.85),
				CFrame = startCF * CFrame.new(0, 0, 3.2) * CFrame.Angles(0, math.rad(90), 0),
				Color = Color3.fromRGB(255, 150, 0),
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Cylinder,
				Parent = train,
			})
			makeSeat({
				Name = "RideSeat",
				Size = Vector3.new(1.8, 0.35, 1.8),
				CFrame = startCF * CFrame.new(0, 1.1, 0.3),
				Color = Color3.fromRGB(231, 76, 60),
				Parent = train,
			})
			local f = Instance.new("Fire")
			f.Size = 6
			f.Heat = 11
			f.Parent = thruster
		else
			-- Carrinho único aerodinâmico do tamanho exato do Foguete (~6.4 studs, zero vagões extras!)
			makePart({
				Name = "Body",
				Size = Vector3.new(2.4, 1.2, 4.4),
				CFrame = startCF * CFrame.new(0, 0.05, 0.3),
				Color = Color3.fromRGB(241, 196, 15),
				Parent = train,
			})
			makeWedge({
				Name = "AeroNose",
				Size = Vector3.new(2.4, 1.1, 2.0),
				CFrame = startCF * CFrame.new(0, -0.05, -2.8),
				Color = Color3.fromRGB(231, 76, 60),
				Parent = train,
			})
			makeWedge({
				Name = "Windshield",
				Size = Vector3.new(2.1, 0.65, 0.85),
				CFrame = startCF * CFrame.new(0, 0.85, -1.2),
				Color = Color3.fromRGB(170, 232, 255),
				Material = Enum.Material.Glass,
				Transparency = 0.35,
				Parent = train,
			})
			for _, hx in ipairs({ -0.8, 0.8 }) do
				makePart({
					Name = "Headlight",
					Size = Vector3.new(0.4, 0.4, 0.4),
					CFrame = startCF * CFrame.new(hx, 0.05, -3.5),
					Color = Color3.fromRGB(255, 245, 165),
					Material = Enum.Material.Neon,
					Shape = Enum.PartType.Ball,
					Parent = train,
				})
			end
			makePart({
				Name = "LapBar",
				Size = Vector3.new(2.1, 0.22, 0.22),
				CFrame = startCF * CFrame.new(0, 1.15, -0.4),
				Color = Color3.fromRGB(45, 52, 68),
				Material = Enum.Material.Metal,
				Shape = Enum.PartType.Cylinder,
				Parent = train,
			})
			for _, az in ipairs({ -1.4, 1.4 }) do
				makePart({
					Name = "Axle",
					Size = Vector3.new(2.9, 0.28, 0.28),
					CFrame = startCF * CFrame.new(0, -0.6, az),
					Color = Color3.fromRGB(52, 58, 72),
					Material = Enum.Material.Metal,
					Shape = Enum.PartType.Cylinder,
					Parent = train,
				})
				for _, wx in ipairs({ -1.3, 1.3 }) do
					makePart({
						Name = "Wheel",
						Size = Vector3.new(0.32, 0.85, 0.85),
						CFrame = startCF * CFrame.new(wx, -0.6, az),
						Color = Color3.fromRGB(30, 34, 42),
						Material = Enum.Material.Metal,
						Shape = Enum.PartType.Cylinder,
						Parent = train,
					})
				end
			end
			-- Aerofólio traseiro esportivo
			for _, sx in ipairs({ -0.8, 0.8 }) do
				makePart({
					Name = "SpoilerStrut",
					Size = Vector3.new(0.22, 0.8, 0.35),
					CFrame = startCF * CFrame.new(sx, 0.72, 2.3),
					Color = Color3.fromRGB(45, 52, 68),
					Material = Enum.Material.Metal,
					Parent = train,
				})
			end
			makePart({
				Name = "SpoilerWing",
				Size = Vector3.new(2.6, 0.2, 0.9),
				CFrame = startCF * CFrame.new(0, 1.15, 2.35),
				Color = Color3.fromRGB(231, 76, 60),
				Parent = train,
			})
			makeSeat({
				Name = "RideSeat",
				Size = Vector3.new(1.8, 0.35, 1.8),
				CFrame = startCF * CFrame.new(0, 0.72, 0.3),
				Color = Color3.fromRGB(231, 76, 60),
				Parent = train,
			})
		end

		local rideTitle = if isRocket then "Montanha-Russa Foguete" else "Mega Montanha-Russa"
		addInteractionPost(
			model,
			trackOrigin * CFrame.new(stationCenter.X, 0, stationCenter.Z + 3.8),
			railCol,
			if isRocket then "Decolar no Foguete" else "Embarcar na Montanha-Russa",
			rideTitle,
			"Ride",
			item.Id,
			{ RideTitle = rideTitle }
		)

		CollectionService:AddTag(model, "Anim_RollerCoaster")
		spoutWorldPos = buildDropperNozzle(model, plotOrigin, dropZ, railCol)

	-- ------------------------------------------
	-- 12. CASTELO MÁGICO DO PARQUE (Rosácea, 5 torres cônicas, bandeiras + Fogos!)
	-- ------------------------------------------
	elseif item.BuildType == "CasteloDoParque" then
		local isIce = effect == "Ice"
		local wallCol = if isIce then Color3.fromRGB(165, 232, 255) else Color3.fromRGB(242, 244, 250)
		local roofA = if isIce then Color3.fromRGB(70, 190, 245) else Color3.fromRGB(41, 128, 185)
		local roofB = if isIce then Color3.fromRGB(220, 248, 255) else Color3.fromRGB(52, 172, 224)
		local wallMat = if isIce then Enum.Material.Ice else Enum.Material.Marble
		local roofMat = if isIce then Enum.Material.Glass else Enum.Material.SmoothPlastic
		local roofTrans = if isIce then 0.2 else 0

		makePart({
			Name = "OuterKeep",
			Size = Vector3.new(26, 12, 14),
			CFrame = baseCF * CFrame.new(0, 6, 0),
			Color = wallCol,
			Material = wallMat,
			Parent = model,
		})
		makePart({
			Name = "UpperKeep",
			Size = Vector3.new(14, 10, 10),
			CFrame = baseCF * CFrame.new(0, 16, -1),
			Color = wallCol,
			Material = wallMat,
			Parent = model,
		})
		for x = -11, 11, 3 do
			makePart({
				Name = "Merlon",
				Size = Vector3.new(1.8, 1.8, 1.4),
				CFrame = baseCF * CFrame.new(x, 12.9, 6.4),
				Color = wallCol,
				Material = wallMat,
				Parent = model,
			})
		end
		-- Portão arqueado
		makePart({
			Name = "Gate",
			Size = Vector3.new(6.0, 6.2, 0.8),
			CFrame = baseCF * CFrame.new(0, 3.1, 7.0),
			Color = if isIce then Color3.fromRGB(40, 110, 170) else Color3.fromRGB(52, 42, 68),
			Parent = model,
		})
		makePart({
			Name = "GateArch",
			Size = Vector3.new(0.9, 6.0, 6.0),
			CFrame = baseCF * CFrame.new(0, 6.2, 7.0) * CFrame.Angles(0, math.rad(90), 0),
			Color = if isIce then Color3.fromRGB(40, 110, 170) else Color3.fromRGB(52, 42, 68),
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		-- Rosácea circular brilhante
		makePart({
			Name = "RoseWindow",
			Size = Vector3.new(0.5, 4.4, 4.4),
			CFrame = baseCF * CFrame.new(0, 15.8, 4.1) * CFrame.Angles(0, math.rad(90), 0),
			Color = if isIce then Color3.fromRGB(160, 245, 255) else Color3.fromRGB(255, 215, 110),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		for _, sx in ipairs({ -7.5, 7.5 }) do
			makePart({
				Name = "StainedWindow",
				Size = Vector3.new(2.2, 3.4, 0.5),
				CFrame = baseCF * CFrame.new(sx, 6.6, 7.0),
				Color = if isIce then Color3.fromRGB(130, 240, 255) else Color3.fromRGB(255, 225, 110),
				Material = Enum.Material.Neon,
				Parent = model,
			})
			makePart({
				Name = "StainedArch",
				Size = Vector3.new(0.55, 2.2, 2.2),
				CFrame = baseCF * CFrame.new(sx, 8.3, 7.0) * CFrame.Angles(0, math.rad(90), 0),
				Color = if isIce then Color3.fromRGB(130, 240, 255) else Color3.fromRGB(255, 225, 110),
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Cylinder,
				Parent = model,
			})
		end
		-- 5 torres cilíndricas com telhados cônicos pontudos + bandeiras
		for i, tw in ipairs({
			{ -12, 5, 19, 3.6, 7.5 },
			{ 12, 5, 19, 3.6, 7.5 },
			{ -12, -5, 21, 3.6, 8.0 },
			{ 12, -5, 21, 3.6, 8.0 },
			{ 0, -1, 30, 4.4, 11.2 },
		}) do
			local x, z, h, r, rh = tw[1], tw[2], tw[3], tw[4], tw[5]
			makePart({
				Name = "Tower_" .. tostring(i),
				Size = Vector3.new(h, r * 1.6, r * 1.6),
				CFrame = baseCF * CFrame.new(x, h / 2, z) * CFrame.Angles(0, 0, math.rad(90)),
				Color = wallCol,
				Material = wallMat,
				Shape = Enum.PartType.Cylinder,
				Parent = model,
			})
			buildConeRoof(model, baseCF * CFrame.new(x, h, z), r * 1.05, rh, 10, roofA, roofB, roofMat, roofTrans)
			makeWedge({
				Name = "Flag_" .. tostring(i),
				Size = Vector3.new(0.2, 1.3, 2.4),
				CFrame = baseCF * CFrame.new(x + 1.2, h + rh + 1.5, z) * CFrame.Angles(0, math.rad(90), 0),
				Color = if isIce then Color3.fromRGB(160, 240, 255) else Color3.fromRGB(255, 215, 0),
				Parent = model,
			})
			local finial = makePart({
				Name = "Finial_" .. tostring(i),
				Size = Vector3.new(1.4, 1.4, 1.4),
				CFrame = baseCF * CFrame.new(x, h + rh + 0.5, z),
				Color = if isIce then Color3.fromRGB(200, 250, 255) else Color3.fromRGB(255, 215, 0),
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				Parent = model,
			})
			if i == 5 then
				local sp = Instance.new("Sparkles")
				sp.SparkleColor = if isIce then Color3.fromRGB(160, 240, 255) else Color3.fromRGB(255, 225, 100)
				sp.Parent = finial
			end
		end

		local sign = makePart({
			Name = "SignBoard",
			Size = Vector3.new(12, 2.1, 0.4),
			CFrame = baseCF * CFrame.new(0, 10.6, 7.2),
			Color = roofA,
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, if isIce then "CASTELO DE CRISTAL" else "CASTELO MÁGICO", subText, roofA, Color3.fromRGB(255, 240, 150))

		addInteractionPost(
			model,
			baseCF * CFrame.new(0, 0, 10.6),
			if isIce then Color3.fromRGB(130, 225, 255) else Color3.fromRGB(255, 215, 0),
			"Soltar Fogos do Castelo",
			"Castelo Mágico",
			"CastleFireworks",
			item.Id
		)
		spoutWorldPos = buildDropperNozzle(model, plotOrigin, dropZ, roofA)
	end

	return model, spoutWorldPos
end

return AttractionBuilder
