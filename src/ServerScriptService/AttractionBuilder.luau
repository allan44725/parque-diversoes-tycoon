--!strict
-- AttractionBuilder.luau
-- Construtor procedural 3D para todas as 12 atrações e 8 skins customizáveis do Parque de Diversões
-- Política anti-poluição: ZERO BillboardGui em atrações construídas; usa apenas SurfaceGui físicos.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TycoonConfig = require(Shared:WaitForChild("TycoonConfig"))
local NumberFormat = require(Shared:WaitForChild("NumberFormat"))

local AttractionBuilder = {}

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
	t1.Size = if subtitle then UDim2.fromScale(1, 0.58) else UDim2.fromScale(1, 1)
	t1.BackgroundTransparency = 1
	t1.Text = title
	t1.TextColor3 = textColor
	t1.TextScaled = true
	t1.Font = Enum.Font.FredokaOne
	t1.Parent = bg

	if subtitle then
		local t2 = Instance.new("TextLabel")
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
-- Em WedgePart no Roblox, +Z é a borda vertical alta e -Z é a ponta fina.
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

-- Capivara 3D estilizada com laranja na cabeça
local function buildCapybara(parent: Model, centerCF: CFrame, scale: number)
	local fur = Color3.fromRGB(162, 110, 72)
	local lightFur = Color3.fromRGB(184, 130, 88)
	local snoutCol = Color3.fromRGB(92, 60, 42)
	local eyeCol = Color3.fromRGB(20, 20, 25)

	-- Corpo arredondado
	local body = makePart({
		Name = "Body",
		Size = Vector3.new(1.8 * scale, 1.5 * scale, 2.8 * scale),
		CFrame = centerCF,
		Color = fur,
		Parent = parent,
	})
	parent.PrimaryPart = body

	-- Patinhas
	for _, xSign in ipairs({ -0.6, 0.6 }) do
		for _, zSign in ipairs({ -0.9, 0.9 }) do
			makePart({
				Name = "Leg",
				Size = Vector3.new(0.45 * scale, 0.8 * scale, 0.45 * scale),
				CFrame = centerCF * CFrame.new(xSign * scale, -0.95 * scale, zSign * scale),
				Color = snoutCol,
				Parent = parent,
			})
		end
	end

	-- Cabeça
	makePart({
		Name = "Head",
		Size = Vector3.new(1.35 * scale, 1.15 * scale, 1.45 * scale),
		CFrame = centerCF * CFrame.new(0, 0.55 * scale, -1.65 * scale),
		Color = lightFur,
		Parent = parent,
	})

	-- Focinho
	makePart({
		Name = "Snout",
		Size = Vector3.new(1.0 * scale, 0.72 * scale, 0.55 * scale),
		CFrame = centerCF * CFrame.new(0, 0.42 * scale, -2.5 * scale),
		Color = snoutCol,
		Parent = parent,
	})

	-- Olhos e orelhas
	for _, xSign in ipairs({ -1, 1 }) do
		makePart({
			Name = "Eye",
			Size = Vector3.new(0.18 * scale, 0.18 * scale, 0.18 * scale),
			CFrame = centerCF * CFrame.new(xSign * 0.68 * scale, 0.72 * scale, -1.85 * scale),
			Color = eyeCol,
			Shape = Enum.PartType.Ball,
			Parent = parent,
		})
		makePart({
			Name = "Ear",
			Size = Vector3.new(0.28 * scale, 0.34 * scale, 0.25 * scale),
			CFrame = centerCF * CFrame.new(xSign * 0.52 * scale, 1.18 * scale, -1.3 * scale),
			Color = snoutCol,
			Parent = parent,
		})
	end

	-- Laranja icônica equilibrada na cabeça!
	makePart({
		Name = "Laranja",
		Size = Vector3.new(0.65 * scale, 0.65 * scale, 0.65 * scale),
		CFrame = centerCF * CFrame.new(0, 1.42 * scale, -1.6 * scale),
		Color = Color3.fromRGB(255, 145, 0),
		Shape = Enum.PartType.Ball,
		Parent = parent,
	})
end

-- Cavalinho 3D estilizado de carrossel
local function buildHorse(parent: Model, centerCF: CFrame, bodyColor: Color3, maneColor: Color3)
	local body = makePart({
		Name = "Body",
		Size = Vector3.new(1.4, 1.3, 2.9),
		CFrame = centerCF,
		Color = bodyColor,
		Parent = parent,
	})
	parent.PrimaryPart = body

	-- Pescoço inclinado
	makePart({
		Name = "Neck",
		Size = Vector3.new(0.85, 1.6, 0.9),
		CFrame = centerCF * CFrame.new(0, 1.0, -1.25) * CFrame.Angles(math.rad(-25), 0, 0),
		Color = bodyColor,
		Parent = parent,
	})

	-- Cabeça
	makePart({
		Name = "Head",
		Size = Vector3.new(0.85, 0.85, 1.45),
		CFrame = centerCF * CFrame.new(0, 1.65, -1.85) * CFrame.Angles(math.rad(15), 0, 0),
		Color = bodyColor,
		Parent = parent,
	})

	-- Crina
	makePart({
		Name = "Mane",
		Size = Vector3.new(0.32, 1.4, 0.55),
		CFrame = centerCF * CFrame.new(0, 1.25, -0.9) * CFrame.Angles(math.rad(-25), 0, 0),
		Color = maneColor,
		Parent = parent,
	})

	-- Sela
	makePart({
		Name = "Saddle",
		Size = Vector3.new(1.5, 0.25, 1.2),
		CFrame = centerCF * CFrame.new(0, 0.72, 0),
		Color = Color3.fromRGB(241, 196, 15),
		Parent = parent,
	})

	-- Cauda
	makePart({
		Name = "Tail",
		Size = Vector3.new(0.35, 1.1, 0.4),
		CFrame = centerCF * CFrame.new(0, 0.1, 1.6) * CFrame.Angles(math.rad(25), 0, 0),
		Color = maneColor,
		Parent = parent,
	})

	-- 4 pernas
	for _, xSign in ipairs({ -0.45, 0.45 }) do
		for _, zSign in ipairs({ -0.95, 0.95 }) do
			local pitch = if zSign < 0 then -12 else 12
			makePart({
				Name = "Leg",
				Size = Vector3.new(0.38, 1.35, 0.38),
				CFrame = centerCF * CFrame.new(xSign, -1.05, zSign) * CFrame.Angles(math.rad(pitch), 0, 0),
				Color = bodyColor,
				Parent = parent,
			})
		end
	end
end

-- Dispenser físico sobre a esteira para deixar a queda dos ingressos realista
local function buildDropperNozzle(model: Model, plotOrigin: CFrame, dropZ: number, accentColor: Color3): Vector3
	local spoutCF = plotOrigin * CFrame.new(0, 5.8, dropZ)
	-- Cano horizontal da barra de suporte até a esteira
	makePart({
		Name = "DropperNozzle",
		Size = Vector3.new(2.2, 1.4, 2.2),
		CFrame = spoutCF,
		Color = Color3.fromRGB(52, 60, 74),
		Material = Enum.Material.Metal,
		Parent = model,
	})
	makePart({
		Name = "DropperRim",
		Size = Vector3.new(0.5, 2.5, 2.5),
		CFrame = spoutCF * CFrame.new(0, -0.7, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = accentColor,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})
	return (spoutCF * CFrame.new(0, -1.2, 0)).Position
end

-- Função paramétrica compartilhada entre AttractionBuilder e ClientAnimations
-- para a Montanha-Russa seguir o trilho 3D com precisão milimétrica
local function sampleCoasterLocal(t: number, rx: number, rz: number, hillH: number, baseH: number): Vector3
	local x = math.cos(t) * rx
	local z = math.sin(t) * rz
	local y = baseH + math.max(0, math.sin(t * 2)) * hillH + (math.cos(t) * 0.5 + 0.5) * 3.0
	return Vector3.new(x, y, z)
end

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
	local dropZ = math.clamp(item.BuildOffset.Z, -20, 18)

	local effect = if skin then skin.EffectType else nil
	local primaryCol = if skin then skin.PrimaryColor else item.AccentColor
	local secondaryCol = if skin then skin.SecondaryColor else Color3.fromRGB(255, 255, 255)
	local subText = if item.DropValue then ("+" .. NumberFormat.formatCash(item.DropValue) .. "/ficha") else nil

	-- ------------------------------------------
	-- 1. BILHETERIA INICIAL
	-- ------------------------------------------
	if item.BuildType == "Bilheteria" then
		-- Base elevada
		makePart({
			Name = "BoothBase",
			Size = Vector3.new(9, 1, 7),
			CFrame = baseCF * CFrame.new(0, 0.5, 0),
			Color = Color3.fromRGB(70, 78, 92),
			Material = Enum.Material.Concrete,
			Parent = model,
		})
		-- Balcão frontal/lateral
		local counter = makePart({
			Name = "Counter",
			Size = Vector3.new(8.2, 3.6, 6.2),
			CFrame = baseCF * CFrame.new(0, 2.8, 0),
			Color = primaryCol,
			Parent = model,
		})
		-- Tampo de mármore
		makePart({
			Name = "Shelf",
			Size = Vector3.new(8.8, 0.4, 6.8),
			CFrame = baseCF * CFrame.new(0, 4.7, 0),
			Color = Color3.fromRGB(245, 240, 225),
			Material = Enum.Material.Marble,
			Parent = model,
		})
		-- 4 pilares de canto
		for _, sx in ipairs({ -3.7, 3.7 }) do
			for _, sz in ipairs({ -2.7, 2.7 }) do
				makePart({
					Name = "Post",
					Size = Vector3.new(0.6, 4.6, 0.6),
					CFrame = baseCF * CFrame.new(sx, 7.0, sz),
					Color = Color3.fromRGB(250, 245, 230),
					Parent = model,
				})
			end
		end
		-- Vidros translúcidos
		makePart({
			Name = "GlassBack",
			Size = Vector3.new(7.2, 4.0, 0.25),
			CFrame = baseCF * CFrame.new(0, 6.9, -2.7),
			Color = Color3.fromRGB(170, 230, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.5,
			Parent = model,
		})
		makePart({
			Name = "GlassFront",
			Size = Vector3.new(7.2, 4.0, 0.25),
			CFrame = baseCF * CFrame.new(0, 6.9, 2.7),
			Color = Color3.fromRGB(170, 230, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.55,
			Parent = model,
		})
		-- Luz quente interior
		local lamp = makePart({
			Name = "InteriorLamp",
			Size = Vector3.new(1.2, 0.6, 1.2),
			CFrame = baseCF * CFrame.new(0, 8.8, 0),
			Color = Color3.fromRGB(255, 230, 140),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = model,
		})
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(255, 220, 130)
		pl.Range = 18
		pl.Brightness = 1.6
		pl.Parent = lamp

		-- Telhado inclinado duas águas listrado
		makeWedge({
			Name = "RoofF",
			Size = Vector3.new(10, 2.8, 4.5),
			CFrame = baseCF * CFrame.new(0, 10.6, 2.25) * CFrame.Angles(0, math.rad(180), 0),
			Color = Color3.fromRGB(231, 76, 60),
			Parent = model,
		})
		makeWedge({
			Name = "RoofB",
			Size = Vector3.new(10, 2.8, 4.5),
			CFrame = baseCF * CFrame.new(0, 10.6, -2.25),
			Color = Color3.fromRGB(250, 245, 240),
			Parent = model,
		})
		-- Placa física na fachada
		local sign = makePart({
			Name = "SignBoard",
			Size = Vector3.new(8.2, 2.0, 0.4),
			CFrame = baseCF * CFrame.new(0, 10.1, 3.6),
			Color = Color3.fromRGB(35, 95, 165),
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, "BILHETERIA", subText, Color3.fromRGB(28, 72, 132), Color3.fromRGB(255, 235, 110))
		addFacadeSign(counter, Enum.NormalId.Front, "INGRESSOS", nil, primaryCol, Color3.fromRGB(255, 255, 255))

		spoutWorldPos = buildDropperNozzle(model, plotOrigin, dropZ, primaryCol)

	-- ------------------------------------------
	-- 2. BARRACA DE PIPOCA (e Skin Dourada!)
	-- ------------------------------------------
	elseif item.BuildType == "BarracaPipoca" then
		local isGold = effect == "Gold"
		local bodyMat = if isGold then Enum.Material.Metal else Enum.Material.SmoothPlastic
		local stripeA = if isGold then Color3.fromRGB(255, 215, 0) else Color3.fromRGB(220, 48, 48)
		local stripeB = if isGold then Color3.fromRGB(255, 245, 150) else Color3.fromRGB(252, 250, 245)

		-- 4 rodas cilíndricas
		for _, sx in ipairs({ -3.2, 3.2 }) do
			for _, sz in ipairs({ -2.4, 2.4 }) do
				makePart({
					Name = "Wheel",
					Size = Vector3.new(0.7, 2.2, 2.2),
					CFrame = baseCF * CFrame.new(sx, 1.1, sz),
					Color = if isGold then Color3.fromRGB(255, 195, 0) else Color3.fromRGB(40, 42, 48),
					Material = bodyMat,
					Shape = Enum.PartType.Cylinder,
					Parent = model,
				})
			end
		end

		-- Carrinho listrado
		for i = -2, 2 do
			makePart({
				Name = "Stripe_" .. tostring(i),
				Size = Vector3.new(1.5, 3.4, 4.8),
				CFrame = baseCF * CFrame.new(i * 1.5, 3.1, 0),
				Color = if i % 2 == 0 then stripeA else stripeB,
				Material = bodyMat,
				Parent = model,
			})
		end

		-- Caixa de vidro com pipocas dentro
		local glassBox = makePart({
			Name = "GlassDisplay",
			Size = Vector3.new(7.2, 4.0, 4.4),
			CFrame = baseCF * CFrame.new(0, 6.8, 0),
			Color = if isGold then Color3.fromRGB(255, 248, 200) else Color3.fromRGB(220, 245, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.65,
			Parent = model,
		})
		-- Pipocas 3D lá dentro
		for i = 1, 14 do
			local px = ((i * 19) % 56 - 28) / 10
			local pz = ((i * 31) % 34 - 17) / 10
			local py = 5.1 + (i % 3) * 0.45
			makePart({
				Name = "Popcorn_" .. tostring(i),
				Size = Vector3.new(0.85, 0.85, 0.85),
				CFrame = baseCF * CFrame.new(px, py, pz),
				Color = if isGold then Color3.fromRGB(255, 225, 60) elseif i % 2 == 0 then Color3.fromRGB(255, 240, 150) else Color3.fromRGB(255, 250, 210),
				Material = if isGold then Enum.Material.Neon else Enum.Material.SmoothPlastic,
				Shape = Enum.PartType.Ball,
				Parent = model,
			})
		end

		-- Toldo cônico listrado + chaminé com fumacinha
		buildConeRoof(model, baseCF * CFrame.new(0, 8.9, 0), 5.6, 3.0, 12, stripeA, stripeB, bodyMat, 0)
		local chimney = makePart({
			Name = "Chimney",
			Size = Vector3.new(1.8, 1.0, 1.0),
			CFrame = baseCF * CFrame.new(1.6, 11.4, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(200, 205, 215),
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		local smoke = Instance.new("Smoke")
		smoke.Color = if isGold then Color3.fromRGB(255, 235, 130) else Color3.fromRGB(250, 250, 255)
		smoke.Opacity = 0.25
		smoke.RiseVelocity = 3
		smoke.Size = 1.6
		smoke.Parent = chimney

		if isGold then
			local sp = Instance.new("Sparkles")
			sp.SparkleColor = Color3.fromRGB(255, 235, 100)
			sp.Parent = glassBox
		end

		local sign = makePart({
			Name = "SignBoard",
			Size = Vector3.new(6.8, 1.6, 0.35),
			CFrame = baseCF * CFrame.new(0, 9.2, 3.2),
			Color = stripeA,
			Material = bodyMat,
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, if isGold then "PIPOCA VIP" else "PIPOCA", subText, stripeA, Color3.fromRGB(255, 255, 255))

		spoutWorldPos = buildDropperNozzle(model, plotOrigin, dropZ, stripeA)

	-- ------------------------------------------
	-- 3. BARRACA DE ALGODÃO-DOCE
	-- ------------------------------------------
	elseif item.BuildType == "BarracaAlgodao" then
		-- Balcão cilíndrico pastel
		makePart({
			Name = "Base",
			Size = Vector3.new(3.8, 8.2, 8.2),
			CFrame = baseCF * CFrame.new(0, 1.9, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 159, 243),
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		makePart({
			Name = "Rim",
			Size = Vector3.new(0.45, 8.8, 8.8),
			CFrame = baseCF * CFrame.new(0, 3.9, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 245, 252),
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		-- Bacia prateada da máquina
		makePart({
			Name = "Basin",
			Size = Vector3.new(1.2, 4.4, 4.4),
			CFrame = baseCF * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(220, 228, 235),
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		-- 4 hastes pastel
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
		-- Toldo listrado rosa/azul bebê
		buildConeRoof(
			model,
			baseCF * CFrame.new(0, 8.8, 0),
			5.4,
			2.6,
			12,
			Color3.fromRGB(255, 121, 198),
			Color3.fromRGB(160, 225, 255),
			Enum.Material.SmoothPlastic,
			0
		)
		-- Escultura gigante de Algodão-Doce no topo!
		makePart({
			Name = "Stick",
			Size = Vector3.new(3.2, 0.5, 0.5),
			CFrame = baseCF * CFrame.new(0, 12.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 250, 240),
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		local clouds = {
			{ Vector3.new(0, 14.0, 0), 3.4, Color3.fromRGB(255, 150, 220) },
			{ Vector3.new(-1.3, 13.6, 0.6), 2.5, Color3.fromRGB(160, 225, 255) },
			{ Vector3.new(1.3, 13.6, -0.5), 2.5, Color3.fromRGB(255, 185, 235) },
			{ Vector3.new(0, 15.2, -0.3), 2.2, Color3.fromRGB(255, 135, 205) },
		}
		for i, c in ipairs(clouds) do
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
			CFrame = baseCF * CFrame.new(0, 8.6, 3.8),
			Color = Color3.fromRGB(255, 105, 185),
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, "ALGODÃO-DOCE", subText, Color3.fromRGB(225, 78, 165), Color3.fromRGB(255, 255, 255))

		spoutWorldPos = buildDropperNozzle(model, plotOrigin, dropZ, Color3.fromRGB(255, 121, 198))

	-- ------------------------------------------
	-- 4. ESTEIRA TURBO NEON (Arcos em "U")
	-- ------------------------------------------
	elseif item.BuildType == "EsteiraTurbo" then
		for _, z in ipairs({ -16, -4, 8, 20 }) do
			local archCF = plotOrigin * CFrame.new(0, 1.2, z)
			makePart({
				Name = "ArchPillarL",
				Size = Vector3.new(0.8, 5.2, 0.8),
				CFrame = archCF * CFrame.new(-3.8, 2.6, 0),
				Color = Color3.fromRGB(38, 48, 64),
				Material = Enum.Material.Metal,
				Parent = model,
			})
			makePart({
				Name = "ArchPillarR",
				Size = Vector3.new(0.8, 5.2, 0.8),
				CFrame = archCF * CFrame.new(3.8, 2.6, 0),
				Color = Color3.fromRGB(38, 48, 64),
				Material = Enum.Material.Metal,
				Parent = model,
			})
			makePart({
				Name = "ArchBeam",
				Size = Vector3.new(8.4, 0.8, 0.9),
				CFrame = archCF * CFrame.new(0, 5.4, 0),
				Color = Color3.fromRGB(0, 240, 220),
				Material = Enum.Material.Neon,
				Parent = model,
			})
		end
		-- Fitas neon ao longo das bordas da esteira
		for _, sx in ipairs({ -3.3, 3.3 }) do
			makePart({
				Name = "TurboStrip",
				Size = Vector3.new(0.35, 0.35, 54),
				CFrame = plotOrigin * CFrame.new(sx, 3.3, 2),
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
		for _, sx in ipairs({ -4.0, 4.0 }) do
			makePart({
				Name = "Pedestal",
				Size = Vector3.new(2.0, 1.4, 2.4),
				CFrame = baseCF * CFrame.new(sx, 0.7, 0),
				Color = Color3.fromRGB(60, 42, 95),
				Material = Enum.Material.Marble,
				Parent = model,
			})
			makePart({
				Name = "Pillar",
				Size = Vector3.new(1.3, 7.6, 1.6),
				CFrame = baseCF * CFrame.new(sx, 4.8, 0),
				Color = Color3.fromRGB(130, 68, 195),
				Parent = model,
			})
			makePart({
				Name = "Orb",
				Size = Vector3.new(1.8, 1.8, 1.8),
				CFrame = baseCF * CFrame.new(sx, 9.2, 0),
				Color = Color3.fromRGB(220, 130, 255),
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				Parent = model,
			})
		end
		local crown = makePart({
			Name = "PortalCrown",
			Size = Vector3.new(9.6, 2.2, 1.8),
			CFrame = baseCF * CFrame.new(0, 8.8, 0),
			Color = Color3.fromRGB(98, 46, 158),
			Parent = model,
		})
		addFacadeSign(crown, Enum.NormalId.Front, "✨ 1.5x ✨", "MULTIPLICADOR", Color3.fromRGB(72, 28, 128), Color3.fromRGB(255, 230, 110))
		addFacadeSign(crown, Enum.NormalId.Back, "✨ 1.5x ✨", "MULTIPLICADOR", Color3.fromRGB(72, 28, 128), Color3.fromRGB(255, 230, 110))

		local beam = makePart({
			Name = "PortalBeam",
			Size = Vector3.new(6.8, 6.8, 0.5),
			CFrame = baseCF * CFrame.new(0, 4.4, 0),
			Color = Color3.fromRGB(195, 95, 255),
			Material = Enum.Material.Neon,
			Transparency = 0.5,
			CanCollide = false,
			Parent = model,
		})
		local pe = Instance.new("ParticleEmitter")
		pe.Color = ColorSequence.new(Color3.fromRGB(220, 140, 255), Color3.fromRGB(120, 230, 255))
		pe.Size = NumberSequence.new(0.45, 0)
		pe.Lifetime = NumberRange.new(0.8, 1.4)
		pe.Rate = 18
		pe.Speed = NumberRange.new(2, 5)
		pe.Parent = beam

	-- ------------------------------------------
	-- 6. CARROSSEL (Cavalinhos / Skin Capivara!)
	-- ------------------------------------------
	elseif item.BuildType == "Carrossel" then
		local isCapy = effect == "Capybara"
		local roofA = if isCapy then Color3.fromRGB(46, 175, 95) else Color3.fromRGB(231, 76, 60)
		local roofB = if isCapy then Color3.fromRGB(245, 225, 165) else Color3.fromRGB(252, 250, 245)

		-- Plataforma escalonada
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
		-- Coluna central dourada
		makePart({
			Name = "CenterColumn",
			Size = Vector3.new(11, 3.2, 3.2),
			CFrame = baseCF * CFrame.new(0, 6.8, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(241, 196, 15),
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})

		-- Pivot para animação client-side
		local pivotCF = baseCF * CFrame.new(0, 1.5, 0)
		makePivot(model, "Pivot", pivotCF)

		local spinGroup = Instance.new("Folder")
		spinGroup.Name = "SpinGroup"
		spinGroup.Parent = model

		-- Teto cônico listrado (dentro do SpinGroup para girar junto!)
		local roofModel = Instance.new("Model")
		roofModel.Name = "Roof"
		roofModel.Parent = spinGroup
		buildConeRoof(roofModel, pivotCF * CFrame.new(0, 10.6, 0), 9.8, 4.4, 12, roofA, roofB, Enum.Material.SmoothPlastic, 0)
		-- Borda circular com luzes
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
		-- Bandeirinha no topo
		makePart({
			Name = "Finial",
			Size = Vector3.new(1.8, 1.8, 1.8),
			CFrame = pivotCF * CFrame.new(0, 15.6, 0),
			Color = Color3.fromRGB(255, 215, 0),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			Parent = roofModel,
		})

		-- 6 montarias (Cavalinhos coloridos ou Capivaras fofas!)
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

			-- Haste dourada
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
				Name = "Seat",
				Size = Vector3.new(1.5, 0.4, 1.5),
				CFrame = mountCF * CFrame.new(0, 3.4, 0),
				Color = if isCapy then Color3.fromRGB(46, 204, 113) else Color3.fromRGB(241, 196, 15),
				Parent = bodyModel,
			})
		end

		-- Placa física no topo da entrada
		local sign = makePart({
			Name = "SignBoard",
			Size = Vector3.new(7.5, 1.6, 0.4),
			CFrame = baseCF * CFrame.new(0, 12.6, 9.6),
			Color = roofA,
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, if isCapy then "CAPIVARAS!" else "CARROSSEL", subText, roofA, Color3.fromRGB(255, 255, 255))

		model:SetAttribute("Radius", radius)
		CollectionService:AddTag(model, "Anim_Carousel")
		spoutWorldPos = buildDropperNozzle(model, plotOrigin, 10, roofA)

	-- ------------------------------------------
	-- 7. PISTA BATE-BATE (e Skin OVNI!)
	-- ------------------------------------------
	elseif item.BuildType == "BateBate" then
		local isUFO = effect == "UFO"
		local accent = if isUFO then Color3.fromRGB(46, 255, 130) else item.AccentColor
		local roofCol = if isUFO then Color3.fromRGB(58, 28, 120) else Color3.fromRGB(42, 48, 66)

		-- Pista escura metálica
		makePart({
			Name = "ArenaFloor",
			Size = Vector3.new(19, 0.8, 15),
			CFrame = baseCF * CFrame.new(0, 0.4, 0),
			Color = if isUFO then Color3.fromRGB(22, 20, 42) else Color3.fromRGB(46, 52, 62),
			Material = Enum.Material.DiamondPlate,
			Parent = model,
		})
		-- Muretas acolchoadas
		local walls = {
			{ Vector3.new(19.6, 1.8, 1.0), Vector3.new(0, 1.2, 7.5) },
			{ Vector3.new(19.6, 1.8, 1.0), Vector3.new(0, 1.2, -7.5) },
			{ Vector3.new(1.0, 1.8, 15.0), Vector3.new(-9.5, 1.2, 0) },
			{ Vector3.new(1.0, 1.8, 15.0), Vector3.new(9.5, 1.2, 0) },
		}
		for i, w in ipairs(walls) do
			makePart({
				Name = "Wall_" .. tostring(i),
				Size = w[1],
				CFrame = baseCF * CFrame.new(w[2]),
				Color = accent,
				Material = if isUFO then Enum.Material.Neon else Enum.Material.SmoothPlastic,
				Parent = model,
			})
		end
		-- 4 pilares e cobertura luminosa
		for _, sx in ipairs({ -9.2, 9.2 }) do
			for _, sz in ipairs({ -7.2, 7.2 }) do
				makePart({
					Name = "Pillar",
					Size = Vector3.new(1.0, 8.8, 1.0),
					CFrame = baseCF * CFrame.new(sx, 5.0, sz),
					Color = Color3.fromRGB(190, 200, 215),
					Material = Enum.Material.Metal,
					Parent = model,
				})
			end
		end
		makePart({
			Name = "Canopy",
			Size = Vector3.new(20.4, 1.2, 16.4),
			CFrame = baseCF * CFrame.new(0, 9.8, 0),
			Color = roofCol,
			Parent = model,
		})
		for _, sz in ipairs({ -8.3, 8.3 }) do
			makePart({
				Name = "NeonTrim",
				Size = Vector3.new(20.6, 0.55, 0.4),
				CFrame = baseCF * CFrame.new(0, 9.8, sz),
				Color = if isUFO then Color3.fromRGB(140, 82, 255) else Color3.fromRGB(255, 220, 80),
				Material = Enum.Material.Neon,
				Parent = model,
			})
		end
		local sign = makePart({
			Name = "SignBoard",
			Size = Vector3.new(10, 2.0, 0.4),
			CFrame = baseCF * CFrame.new(0, 11.4, 8.2),
			Color = accent,
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, if isUFO then "OVNI ARENA" else "BATE-BATE", subText, roofCol, accent)

		-- Pivot central e 4 carrinhos / OVNIs animados no cliente
		makePivot(model, "Pivot", baseCF * CFrame.new(0, 1.6, 0))
		local carsFolder = Instance.new("Folder")
		carsFolder.Name = "CarsFolder"
		carsFolder.Parent = model

		local carColors = {
			Color3.fromRGB(231, 76, 60),
			Color3.fromRGB(52, 152, 219),
			Color3.fromRGB(241, 196, 15),
			Color3.fromRGB(155, 89, 182),
		}
		for i = 1, 4 do
			local car = Instance.new("Model")
			car.Name = "Car_" .. tostring(i)
			car.Parent = carsFolder

			if isUFO then
				local disc = makePart({
					Name = "Disc",
					Size = Vector3.new(0.8, 3.6, 3.6),
					CFrame = baseCF * CFrame.new(0, 2.0, 0) * CFrame.Angles(0, 0, math.rad(90)),
					Color = Color3.fromRGB(46, 255, 130),
					Material = Enum.Material.Neon,
					Shape = Enum.PartType.Cylinder,
					Parent = car,
				})
				car.PrimaryPart = disc
				makePart({
					Name = "Dome",
					Size = Vector3.new(2.0, 1.8, 2.0),
					CFrame = baseCF * CFrame.new(0, 2.6, 0),
					Color = Color3.fromRGB(185, 130, 255),
					Material = Enum.Material.Glass,
					Transparency = 0.35,
					Shape = Enum.PartType.Ball,
					Parent = car,
				})
			else
				local bumper = makePart({
					Name = "Bumper",
					Size = Vector3.new(2.8, 0.7, 3.6),
					CFrame = baseCF * CFrame.new(0, 1.25, 0),
					Color = Color3.fromRGB(35, 38, 44),
					Material = Enum.Material.Slate,
					Parent = car,
				})
				car.PrimaryPart = bumper
				makePart({
					Name = "Body",
					Size = Vector3.new(2.3, 1.1, 2.9),
					CFrame = baseCF * CFrame.new(0, 1.9, 0),
					Color = carColors[i],
					Parent = car,
				})
				makePart({
					Name = "SparkPole",
					Size = Vector3.new(7.4, 0.16, 0.16),
					CFrame = baseCF * CFrame.new(0, 5.6, 1.2) * CFrame.Angles(0, 0, math.rad(90)),
					Color = Color3.fromRGB(220, 225, 235),
					Material = Enum.Material.Metal,
					Shape = Enum.PartType.Cylinder,
					Parent = car,
				})
			end
		end

		CollectionService:AddTag(model, "Anim_BumperCars")
		spoutWorldPos = buildDropperNozzle(model, plotOrigin, dropZ, accent)

	-- ------------------------------------------
	-- 8. RODA-GIGANTE (ARO VAZADO, RAIOS E CABINES!)
	-- ------------------------------------------
	elseif item.BuildType == "RodaGigante" then
		local isFire = effect == "Fire"
		local frameCol = if isFire then Color3.fromRGB(52, 34, 30) else Color3.fromRGB(238, 242, 248)
		local rimCol = if isFire then Color3.fromRGB(255, 85, 0) else Color3.fromRGB(46, 204, 113)
		local spokeCol = if isFire then Color3.fromRGB(255, 200, 0) else Color3.fromRGB(255, 255, 255)
		local radius = 12.8
		local axleY = 18.5

		-- Orientação para o círculo vazado ficar de frente para quem entra no parque
		local wheelOrigin = baseCF * CFrame.Angles(0, math.rad(90), 0)
		local pivotCF = wheelOrigin * CFrame.new(0, axleY, 0)
		makePivot(model, "Pivot", pivotCF)

		-- Plataforma de embarque
		makePart({
			Name = "BoardingDeck",
			Size = Vector3.new(10, 1.0, 16),
			CFrame = wheelOrigin * CFrame.new(0, 0.5, 0),
			Color = Color3.fromRGB(68, 76, 92),
			Material = Enum.Material.Concrete,
			Parent = model,
		})

		-- Suportes em "A" (frente e trás do aro)
		for _, sideX in ipairs({ -3.8, 3.8 }) do
			for _, dirZ in ipairs({ -1, 1 }) do
				local botPos = wheelOrigin * CFrame.new(sideX, 0.8, dirZ * 8.5)
				local topPos = wheelOrigin * CFrame.new(sideX, axleY, 0)
				local mid = botPos.Position:Lerp(topPos.Position, 0.5)
				local len = (topPos.Position - botPos.Position).Magnitude
				makePart({
					Name = "ALeg",
					Size = Vector3.new(1.1, 1.1, len),
					CFrame = CFrame.lookAt(mid, topPos.Position),
					Color = frameCol,
					Material = Enum.Material.Metal,
					Parent = model,
				})
			end
			-- Travessa horizontal no meio do "A"
			makePart({
				Name = "ABrace",
				Size = Vector3.new(0.8, 0.8, 9.5),
				CFrame = wheelOrigin * CFrame.new(sideX, axleY * 0.45, 0),
				Color = frameCol,
				Material = Enum.Material.Metal,
				Parent = model,
			})
		end

		-- Eixo central
		makePart({
			Name = "AxleHub",
			Size = Vector3.new(9.0, 2.8, 2.8),
			CFrame = pivotCF,
			Color = rimCol,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})

		-- Grupo da roda (aros vazados + 8 raios + 8 cabines penduradas)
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
					Size = Vector3.new(0.65, segLen, 0.65),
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

		-- 8 raios duplos e 8 cabines niveladas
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
					Size = Vector3.new(0.38, 0.38, radius),
					CFrame = pivotCF * CFrame.Angles(a, 0, 0) * CFrame.new(sideX, 0, -radius / 2),
					Color = spokeCol,
					Material = if isFire then Enum.Material.Neon else Enum.Material.Metal,
					Parent = wheelGroup,
				})
			end
			-- Barra transversal ligando os dois aros
			makePart({
				Name = "CrossBar_" .. tostring(i),
				Size = Vector3.new(4.4, 0.4, 0.4),
				CFrame = pivotCF * CFrame.Angles(a, 0, 0) * CFrame.new(0, 0, -radius),
				Color = spokeCol,
				Material = Enum.Material.Metal,
				Parent = wheelGroup,
			})

			-- Cabine (Gôndola) separada para permanecer sempre na vertical!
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
			makePart({
				Name = "StrutL",
				Size = Vector3.new(0.25, 2.2, 0.25),
				CFrame = gCF * CFrame.new(-1.2, -1.1, 0),
				Color = Color3.fromRGB(220, 225, 235),
				Parent = gondola,
			})
			makePart({
				Name = "StrutR",
				Size = Vector3.new(0.25, 2.2, 0.25),
				CFrame = gCF * CFrame.new(1.2, -1.1, 0),
				Color = Color3.fromRGB(220, 225, 235),
				Parent = gondola,
			})
			local cabin = makePart({
				Name = "Floor",
				Size = Vector3.new(2.8, 0.5, 2.4),
				CFrame = gCF * CFrame.new(0, -2.4, 0),
				Color = gCol,
				Material = if isFire then Enum.Material.Neon else Enum.Material.SmoothPlastic,
				Parent = gondola,
			})
			makePart({
				Name = "Back",
				Size = Vector3.new(2.8, 1.3, 0.3),
				CFrame = gCF * CFrame.new(0, -1.7, 1.05),
				Color = gCol,
				Parent = gondola,
			})
			makePart({
				Name = "Front",
				Size = Vector3.new(2.8, 1.0, 0.3),
				CFrame = gCF * CFrame.new(0, -1.85, -1.05),
				Color = gCol,
				Parent = gondola,
			})
			makeSeat({
				Name = "Seat",
				Size = Vector3.new(2.0, 0.35, 1.3),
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
			Size = Vector3.new(9.5, 2.0, 0.4),
			CFrame = baseCF * CFrame.new(0, 3.2, 5.8),
			Color = rimCol,
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, if isFire then "RODA DE FOGO" else "RODA-GIGANTE", subText, Color3.fromRGB(28, 30, 42), rimCol)

		model:SetAttribute("Radius", radius)
		CollectionService:AddTag(model, "Anim_FerrisWheel")
		spoutWorldPos = buildDropperNozzle(model, plotOrigin, -18, rimCol)

	-- ------------------------------------------
	-- 9. CASA DO TERROR (Gótica / Skin Cyber Neon!)
	-- ------------------------------------------
	elseif item.BuildType == "CasaDoTerror" then
		local isCyber = effect == "Cyber"
		local wallCol = if isCyber then Color3.fromRGB(22, 24, 42) else Color3.fromRGB(68, 44, 88)
		local trimCol = if isCyber then Color3.fromRGB(0, 255, 255) else Color3.fromRGB(40, 34, 48)
		local winCol = if isCyber then Color3.fromRGB(255, 65, 210) else Color3.fromRGB(255, 210, 65)

		-- Corpo principal da mansão
		makePart({
			Name = "MansionBase",
			Size = Vector3.new(15, 10, 12),
			CFrame = baseCF * CFrame.new(0, 5.0, 0),
			Color = wallCol,
			Material = if isCyber then Enum.Material.Metal else Enum.Material.Cobblestone,
			Parent = model,
		})
		-- Telhado em duas águas
		makeWedge({
			Name = "RoofF",
			Size = Vector3.new(16.2, 4.8, 6.8),
			CFrame = baseCF * CFrame.new(0, 12.4, 3.4) * CFrame.Angles(0, math.rad(180), 0),
			Color = trimCol,
			Material = if isCyber then Enum.Material.Neon else Enum.Material.Slate,
			Parent = model,
		})
		makeWedge({
			Name = "RoofB",
			Size = Vector3.new(16.2, 4.8, 6.8),
			CFrame = baseCF * CFrame.new(0, 12.4, -3.4),
			Color = trimCol,
			Material = if isCyber then Enum.Material.Neon else Enum.Material.Slate,
			Parent = model,
		})
		-- Torre lateral pontuda
		makePart({
			Name = "SpireTower",
			Size = Vector3.new(5.5, 18, 5.5),
			CFrame = baseCF * CFrame.new(5.8, 9.0, -2.5),
			Color = wallCol,
			Material = if isCyber then Enum.Material.Metal else Enum.Material.Cobblestone,
			Parent = model,
		})
		buildConeRoof(model, baseCF * CFrame.new(5.8, 18.0, -2.5), 4.2, 6.5, 8, trimCol, wallCol, if isCyber then Enum.Material.Neon else Enum.Material.Slate, 0)

		-- Portal de entrada escuro e degraus
		makePart({
			Name = "PorchSteps",
			Size = Vector3.new(6.8, 1.0, 3.2),
			CFrame = baseCF * CFrame.new(0, 0.5, 6.8),
			Color = Color3.fromRGB(85, 80, 95),
			Material = Enum.Material.Cobblestone,
			Parent = model,
		})
		local door = makePart({
			Name = "Door",
			Size = Vector3.new(4.0, 5.8, 0.6),
			CFrame = baseCF * CFrame.new(0, 3.6, 6.1),
			Color = Color3.fromRGB(16, 12, 22),
			Parent = model,
		})
		-- Janelas iluminadas
		for _, sx in ipairs({ -4.6, 4.6 }) do
			for _, sy in ipairs({ 4.0, 7.6 }) do
				makePart({
					Name = "Window",
					Size = Vector3.new(2.2, 2.4, 0.4),
					CFrame = baseCF * CFrame.new(sx, sy, 6.1),
					Color = winCol,
					Material = Enum.Material.Neon,
					Parent = model,
				})
			end
		end
		-- Cerca frontal
		for i = -6, 6, 2 do
			if math.abs(i) > 2 then
				makePart({
					Name = "FencePost",
					Size = Vector3.new(0.4, 2.8, 0.4),
					CFrame = baseCF * CFrame.new(i, 1.4, 8.2),
					Color = trimCol,
					Material = Enum.Material.Metal,
					Parent = model,
				})
			end
		end
		-- Névoa misteriosa + luz
		local mist = Instance.new("ParticleEmitter")
		mist.Color = ColorSequence.new(if isCyber then Color3.fromRGB(0, 255, 255) else Color3.fromRGB(160, 80, 220))
		mist.Size = NumberSequence.new(2.5, 4.5)
		mist.Transparency = NumberSequence.new(0.65, 1)
		mist.Lifetime = NumberRange.new(1.5, 2.5)
		mist.Rate = 6
		mist.Speed = NumberRange.new(0.5, 1.5)
		mist.Parent = door

		local sign = makePart({
			Name = "SignBoard",
			Size = Vector3.new(9.0, 1.8, 0.4),
			CFrame = baseCF * CFrame.new(0, 8.6, 6.3),
			Color = Color3.fromRGB(28, 18, 42),
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, if isCyber then "CYBER TERROR" else "CASA DO TERROR", subText, Color3.fromRGB(24, 16, 38), winCol)

		spoutWorldPos = buildDropperNozzle(model, plotOrigin, dropZ, winCol)

	-- ------------------------------------------
	-- 10. TORRE QUEDA LIVRE (Treliça + Gôndola Animada!)
	-- ------------------------------------------
	elseif item.BuildType == "TorreQuedaLivre" then
		local isSpace = effect == "Space"
		local trussCol = if isSpace then Color3.fromRGB(80, 28, 160) else Color3.fromRGB(230, 126, 34)
		local accent = if isSpace then Color3.fromRGB(255, 100, 220) else Color3.fromRGB(255, 230, 110)
		local height = 34

		-- Plataforma base
		makePart({
			Name = "Base",
			Size = Vector3.new(1.2, 12, 12),
			CFrame = baseCF * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(58, 64, 78),
			Material = Enum.Material.Concrete,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		-- 4 colunas da treliça aberta
		for _, sx in ipairs({ -1.8, 1.8 }) do
			for _, sz in ipairs({ -1.8, 1.8 }) do
				makePart({
					Name = "Column",
					Size = Vector3.new(0.75, height, 0.75),
					CFrame = baseCF * CFrame.new(sx, height / 2, sz),
					Color = trussCol,
					Material = if isSpace then Enum.Material.Neon else Enum.Material.Metal,
					Parent = model,
				})
			end
		end
		-- Anéis horizontais ao longo da torre
		for y = 4, height - 2, 5 do
			makePart({
				Name = "Ring_" .. tostring(y),
				Size = Vector3.new(4.3, 0.45, 4.3),
				CFrame = baseCF * CFrame.new(0, y, 0),
				Color = accent,
				Material = Enum.Material.Neon,
				Parent = model,
			})
		end
		-- Topo + farol brilhante
		local crown = makePart({
			Name = "Crown",
			Size = Vector3.new(1.4, 7.6, 7.6),
			CFrame = baseCF * CFrame.new(0, height + 0.7, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = accent,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		if isSpace then
			local sp = Instance.new("Sparkles")
			sp.SparkleColor = accent
			sp.Parent = crown
		end

		-- Gôndola com 6 assentos que sobe devagar e despenca no cliente!
		makePivot(model, "Pivot", baseCF * CFrame.new(0, 3.2, 0))
		local gondola = Instance.new("Model")
		gondola.Name = "Gondola"
		gondola.Parent = model

		local gRing = makePart({
			Name = "Ring",
			Size = Vector3.new(1.0, 9.2, 9.2),
			CFrame = baseCF * CFrame.new(0, 3.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = if isSpace then Color3.fromRGB(165, 75, 255) else Color3.fromRGB(231, 76, 60),
			Shape = Enum.PartType.Cylinder,
			Parent = gondola,
		})
		gondola.PrimaryPart = gRing
		for i = 1, 6 do
			local a = (i / 6) * math.pi * 2
			makeSeat({
				Name = "Seat_" .. tostring(i),
				Size = Vector3.new(1.5, 0.45, 1.5),
				CFrame = baseCF * CFrame.new(math.cos(a) * 3.8, 3.8, math.sin(a) * 3.8) * CFrame.Angles(0, -a - math.rad(90), 0),
				Color = Color3.fromRGB(255, 235, 120),
				Parent = gondola,
			})
		end

		local sign = makePart({
			Name = "SignBoard",
			Size = Vector3.new(8.2, 1.8, 0.4),
			CFrame = baseCF * CFrame.new(0, 2.2, 6.0),
			Color = trussCol,
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, if isSpace then "TORRE GALÁXIA" else "QUEDA LIVRE", subText, Color3.fromRGB(32, 32, 48), accent)

		model:SetAttribute("MinY", 3.2)
		model:SetAttribute("MaxY", height - 3.2)
		CollectionService:AddTag(model, "Anim_DropTower")
		spoutWorldPos = buildDropperNozzle(model, plotOrigin, dropZ, accent)

	-- ------------------------------------------
	-- 11. MEGA MONTANHA-RUSSA (Trilho 3D + Trenzinho ou Foguete!)
	-- ------------------------------------------
	elseif item.BuildType == "MontanhaRussa" then
		local isRocket = effect == "Rocket"
		local railCol = if isRocket then Color3.fromRGB(255, 100, 50) else Color3.fromRGB(238, 82, 83)
		local pillarCol = Color3.fromRGB(205, 212, 224)

		local rx, rz, hillH, baseH = 26, 13, 12.5, 4.5
		local trackOrigin = baseCF * CFrame.new(0, 0, -4)
		makePivot(model, "Pivot", trackOrigin)

		-- Estação de embarque
		makePart({
			Name = "Station",
			Size = Vector3.new(10, 1.2, 6),
			CFrame = trackOrigin * CFrame.new(0, 0.6, rz + 1),
			Color = Color3.fromRGB(68, 76, 92),
			Material = Enum.Material.Concrete,
			Parent = model,
		})
		buildConeRoof(model, trackOrigin * CFrame.new(0, 7.2, rz + 1), 5.6, 2.2, 8, railCol, Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic, 0)
		local sign = makePart({
			Name = "SignBoard",
			Size = Vector3.new(9.6, 2.0, 0.4),
			CFrame = trackOrigin * CFrame.new(0, 5.8, rz + 4.0),
			Color = railCol,
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, if isRocket then "COASTER FOGUETE" else "MONTANHA-RUSSA", subText, Color3.fromRGB(35, 32, 46), Color3.fromRGB(255, 230, 110))

		-- Trilho 3D fechado com 28 segmentos e pilares de sustentação
		local segs = 28
		for i = 1, segs do
			local t1 = ((i - 1) / segs) * math.pi * 2
			local t2 = (i / segs) * math.pi * 2
			local p1 = trackOrigin * sampleCoasterLocal(t1, rx, rz, hillH, baseH)
			local p2 = trackOrigin * sampleCoasterLocal(t2, rx, rz, hillH, baseH)
			local mid = p1:Lerp(p2, 0.5)
			local dist = (p2 - p1).Magnitude
			makePart({
				Name = "Rail_" .. tostring(i),
				Size = Vector3.new(2.4, 0.6, dist + 0.3),
				CFrame = CFrame.lookAt(mid, p2),
				Color = railCol,
				Material = if isRocket then Enum.Material.Neon else Enum.Material.Metal,
				Parent = model,
			})
			-- Pilar vertical a cada 2 segmentos
			if i % 2 == 1 then
				local groundY = trackOrigin.Position.Y
				local h = math.max(1, p1.Y - groundY)
				makePart({
					Name = "Support_" .. tostring(i),
					Size = Vector3.new(0.85, h, 0.85),
					CFrame = CFrame.new(p1.X, groundY + h / 2, p1.Z),
					Color = pillarCol,
					Material = Enum.Material.Metal,
					Parent = model,
				})
			end
		end

		-- Trem / Foguete animado no cliente
		local train = Instance.new("Model")
		train.Name = "CoasterTrain"
		train.Parent = model

		local startP = trackOrigin * sampleCoasterLocal(0, rx, rz, hillH, baseH)
		local nextP = trackOrigin * sampleCoasterLocal(0.1, rx, rz, hillH, baseH)
		local startCF = CFrame.lookAt(startP + Vector3.new(0, 1.6, 0), nextP + Vector3.new(0, 1.6, 0))

		if isRocket then
			local body = makePart({
				Name = "RocketBody",
				Size = Vector3.new(6.8, 2.8, 2.8),
				CFrame = startCF * CFrame.Angles(0, math.rad(90), 0),
				Color = Color3.fromRGB(248, 250, 255),
				Shape = Enum.PartType.Cylinder,
				Parent = train,
			})
			train.PrimaryPart = body
			makePart({
				Name = "NoseCone",
				Size = Vector3.new(2.7, 2.7, 2.7),
				CFrame = startCF * CFrame.new(0, 0, -3.6),
				Color = Color3.fromRGB(231, 76, 60),
				Shape = Enum.PartType.Ball,
				Parent = train,
			})
			makePart({
				Name = "Window",
				Size = Vector3.new(1.3, 1.3, 1.3),
				CFrame = startCF * CFrame.new(0, 1.0, -1.0),
				Color = Color3.fromRGB(100, 220, 255),
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				Parent = train,
			})
			for _, sx in ipairs({ -1.5, 1.5 }) do
				makeWedge({
					Name = "Fin",
					Size = Vector3.new(0.35, 2.0, 1.8),
					CFrame = startCF * CFrame.new(sx, 0, 2.4) * CFrame.Angles(0, math.rad(90), 0),
					Color = Color3.fromRGB(231, 76, 60),
					Parent = train,
				})
			end
			local thruster = makePart({
				Name = "Thruster",
				Size = Vector3.new(1.8, 1.8, 1.4),
				CFrame = startCF * CFrame.new(0, 0, 3.8),
				Color = Color3.fromRGB(255, 150, 0),
				Material = Enum.Material.Neon,
				Parent = train,
			})
			local f = Instance.new("Fire")
			f.Size = 7
			f.Heat = 12
			f.Parent = thruster
		else
			local lead = makePart({
				Name = "LeadCar",
				Size = Vector3.new(2.6, 1.8, 3.6),
				CFrame = startCF,
				Color = Color3.fromRGB(241, 196, 15),
				Parent = train,
			})
			train.PrimaryPart = lead
			makeSeat({
				Name = "Seat",
				Size = Vector3.new(1.8, 0.35, 1.8),
				CFrame = startCF * CFrame.new(0, 0.9, 0),
				Color = Color3.fromRGB(231, 76, 60),
				Parent = train,
			})
			for cIdx, zOff in ipairs({ 4.0, 8.0 }) do
				makePart({
					Name = "Car_" .. tostring(cIdx),
					Size = Vector3.new(2.6, 1.6, 3.2),
					CFrame = startCF * CFrame.new(0, 0, zOff),
					Color = if cIdx == 1 then Color3.fromRGB(52, 152, 219) else Color3.fromRGB(231, 76, 60),
					Parent = train,
				})
			end
		end

		model:SetAttribute("TrackRx", rx)
		model:SetAttribute("TrackRz", rz)
		model:SetAttribute("TrackHillH", hillH)
		model:SetAttribute("TrackBaseH", baseH)
		CollectionService:AddTag(model, "Anim_RollerCoaster")
		spoutWorldPos = buildDropperNozzle(model, plotOrigin, -20, railCol)

	-- ------------------------------------------
	-- 12. CASTELO MÁGICO DO PARQUE (e Skin Cristal Gelado!)
	-- ------------------------------------------
	elseif item.BuildType == "CasteloDoParque" then
		local isIce = effect == "Ice"
		local wallCol = if isIce then Color3.fromRGB(165, 232, 255) else Color3.fromRGB(242, 244, 250)
		local roofA = if isIce then Color3.fromRGB(70, 190, 245) else Color3.fromRGB(41, 128, 185)
		local roofB = if isIce then Color3.fromRGB(220, 248, 255) else Color3.fromRGB(52, 172, 224)
		local wallMat = if isIce then Enum.Material.Ice else Enum.Material.Marble
		local roofMat = if isIce then Enum.Material.Glass else Enum.Material.SmoothPlastic
		local roofTrans = if isIce then 0.2 else 0

		-- Corpo principal em camadas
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
		-- Ameias na muralha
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
		-- Portão central arqueado
		makePart({
			Name = "Gate",
			Size = Vector3.new(6.0, 8.2, 0.8),
			CFrame = baseCF * CFrame.new(0, 4.1, 7.0),
			Color = if isIce then Color3.fromRGB(40, 110, 170) else Color3.fromRGB(52, 42, 68),
			Parent = model,
		})
		-- Janelas brilhantes
		for _, sx in ipairs({ -7, 7 }) do
			makePart({
				Name = "StainedWindow",
				Size = Vector3.new(2.6, 4.4, 0.5),
				CFrame = baseCF * CFrame.new(sx, 7.2, 7.0),
				Color = if isIce then Color3.fromRGB(130, 240, 255) else Color3.fromRGB(255, 225, 110),
				Material = Enum.Material.Neon,
				Parent = model,
			})
		end
		-- 5 torres cilíndricas com telhados cônicos pontudos
		local towers = {
			{ -12, 5, 19, 3.6, 7.0 },
			{ 12, 5, 19, 3.6, 7.0 },
			{ -12, -5, 21, 3.6, 7.5 },
			{ 12, -5, 21, 3.6, 7.5 },
			{ 0, -1, 30, 4.4, 10.5 },
		}
		for i, tw in ipairs(towers) do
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
			local finial = makePart({
				Name = "Finial_" .. tostring(i),
				Size = Vector3.new(1.5, 1.5, 1.5),
				CFrame = baseCF * CFrame.new(x, h + rh + 0.6, z),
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
			Size = Vector3.new(12, 2.2, 0.4),
			CFrame = baseCF * CFrame.new(0, 9.6, 7.2),
			Color = roofA,
			Parent = model,
		})
		addFacadeSign(sign, Enum.NormalId.Front, if isIce then "CASTELO DE CRISTAL" else "CASTELO MÁGICO", subText, roofA, Color3.fromRGB(255, 240, 150))

		spoutWorldPos = buildDropperNozzle(model, plotOrigin, -22, roofA)
	end

	return model, spoutWorldPos
end

return AttractionBuilder
