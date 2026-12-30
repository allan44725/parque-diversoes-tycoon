--!strict
-- PlotManager.luau
-- Constrói os 4 terrenos (plots), esteiras, coletores, botões e atrações 3D do Parque de Diversões

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TycoonConfig = require(Shared:WaitForChild("TycoonConfig"))
local NumberFormat = require(Shared:WaitForChild("NumberFormat"))

export type PlotInstance = {
	Index: number,
	Origin: CFrame,
	Model: Model,
	BuildsFolder: Folder,
	ButtonsFolder: Folder,
	DropsFolder: Folder,
	ClaimPad: Part,
	CollectPad: Part,
	CollectorSensor: Part,
	Conveyor: Part,
	SignLabel: TextLabel,
	VaultLabel: TextLabel,
	Owner: Player?,
	VaultCash: number,
	ConveyorSpeed: number,
	HasMultiplierPortal: boolean,
	ActiveDroppers: { [string]: boolean },
}

local PlotManager = {}

local plotsFolder = Workspace:FindFirstChild("TycoonPlots") or Instance.new("Folder")
plotsFolder.Name = "TycoonPlots"
plotsFolder.Parent = Workspace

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

local function addBillboard(parent: BasePart, title: string, subtitle: string, titleColor: Color3, offsetY: number): (TextLabel, TextLabel)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(220, 75)
	bb.StudsOffset = Vector3.new(0, offsetY, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 90
	bb.Parent = parent

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(22, 26, 36)
	bg.BackgroundTransparency = 0.2
	bg.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = bg

	local t1 = Instance.new("TextLabel")
	t1.Size = UDim2.new(1, -10, 0.55, 0)
	t1.Position = UDim2.fromOffset(5, 2)
	t1.BackgroundTransparency = 1
	t1.Text = title
	t1.TextColor3 = titleColor
	t1.TextScaled = true
	t1.Font = Enum.Font.FredokaOne
	t1.Parent = bg

	local t2 = Instance.new("TextLabel")
	t2.Size = UDim2.new(1, -10, 0.42, 0)
	t2.Position = UDim2.new(0, 5, 0.55, 0)
	t2.BackgroundTransparency = 1
	t2.Text = subtitle
	t2.TextColor3 = Color3.fromRGB(245, 245, 245)
	t2.TextScaled = true
	t2.Font = Enum.Font.GothamBold
	t2.Parent = bg

	return t1, t2
end

function PlotManager.createAllPlots(): { PlotInstance }
	local plots: { PlotInstance } = {}

	for idx, transform in ipairs(TycoonConfig.PlotTransforms) do
		local origin = CFrame.new(transform.Position) * CFrame.Angles(0, math.rad(transform.RotationY), 0)

		local model = Instance.new("Model")
		model.Name = "Plot_" .. tostring(idx)
		model.Parent = plotsFolder

		local buildsFolder = Instance.new("Folder")
		buildsFolder.Name = "Builds"
		buildsFolder.Parent = model

		local buttonsFolder = Instance.new("Folder")
		buttonsFolder.Name = "Buttons"
		buttonsFolder.Parent = model

		local dropsFolder = Instance.new("Folder")
		dropsFolder.Name = "Drops"
		dropsFolder.Parent = model

		-- Base do terreno
		makePart({
			Name = "PlotBase",
			Size = TycoonConfig.PlotSize,
			CFrame = origin * CFrame.new(0, 0, 0),
			Color = Color3.fromRGB(115, 198, 106),
			Material = Enum.Material.Grass,
			Parent = model,
		})

		-- Piso interno do parque
		makePart({
			Name = "ParkFloor",
			Size = Vector3.new(82, 0.4, 102),
			CFrame = origin * CFrame.new(0, 1.1, 0),
			Color = Color3.fromRGB(236, 230, 215),
			Material = Enum.Material.Cobblestone,
			Parent = model,
		})

		-- Arco de Entrada do Parque
		makePart({
			Name = "ArchLeft",
			Size = Vector3.new(2.5, 14, 2.5),
			CFrame = origin * CFrame.new(-10, 8, 50),
			Color = Color3.fromRGB(231, 76, 60),
			Parent = model,
		})
		makePart({
			Name = "ArchRight",
			Size = Vector3.new(2.5, 14, 2.5),
			CFrame = origin * CFrame.new(10, 8, 50),
			Color = Color3.fromRGB(231, 76, 60),
			Parent = model,
		})
		local archTop = makePart({
			Name = "ArchSign",
			Size = Vector3.new(23, 4.5, 2.5),
			CFrame = origin * CFrame.new(0, 15.5, 50),
			Color = Color3.fromRGB(52, 152, 219),
			Parent = model,
		})

		local signGui = Instance.new("SurfaceGui")
		signGui.Face = Enum.NormalId.Front
		signGui.Parent = archTop

		local signLabel = Instance.new("TextLabel")
		signLabel.Size = UDim2.fromScale(1, 1)
		signLabel.BackgroundTransparency = 1
		signLabel.Text = "TERRENO LIVRE - PISE PARA REIVINDICAR"
		signLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
		signLabel.TextScaled = true
		signLabel.Font = Enum.Font.FredokaOne
		signLabel.Parent = signGui

		-- Pad para Reivindicar o Terreno
		local claimPad = makePart({
			Name = "ClaimPad",
			Size = Vector3.new(10, 0.8, 10),
			CFrame = origin * CFrame.new(0, 1.5, 43),
			Color = Color3.fromRGB(46, 204, 113),
			Material = Enum.Material.Neon,
			Parent = model,
		})
		addBillboard(claimPad, "🎟️ PARQUE LIVRE", "Pise aqui para começar!", Color3.fromRGB(46, 204, 113), 4)

		-- Esteira Principal (leva fichas de Z = -20 até Z = +28)
		local conveyor = makePart({
			Name = "Conveyor",
			Size = Vector3.new(6, 1.2, 54),
			CFrame = origin * CFrame.new(0, 1.8, 2),
			Color = Color3.fromRGB(55, 62, 74),
			Material = Enum.Material.DiamondPlate,
			Parent = model,
		})
		conveyor.AssemblyLinearVelocity = conveyor.CFrame.LookVector * -14

		-- Bordas laterais da esteira
		makePart({
			Name = "ConveyorRailL",
			Size = Vector3.new(0.6, 2, 54),
			CFrame = origin * CFrame.new(-3.3, 2.2, 2),
			Color = Color3.fromRGB(241, 196, 15),
			Parent = model,
		})
		makePart({
			Name = "ConveyorRailR",
			Size = Vector3.new(0.6, 2, 54),
			CFrame = origin * CFrame.new(3.3, 2.2, 2),
			Color = Color3.fromRGB(241, 196, 15),
			Parent = model,
		})

		-- Sensor no final da esteira (onde as fichas entram no cofre)
		local collectorSensor = makePart({
			Name = "CollectorSensor",
			Size = Vector3.new(7, 4, 4),
			CFrame = origin * CFrame.new(0, 3.2, 30),
			Color = Color3.fromRGB(46, 204, 113),
			Material = Enum.Material.Neon,
			Transparency = 0.25,
			CanCollide = false,
			Parent = model,
		})

		-- Estrutura da Cabine do Cofre
		makePart({
			Name = "VaultBox",
			Size = Vector3.new(8, 6, 6),
			CFrame = origin * CFrame.new(0, 4.2, 33),
			Color = Color3.fromRGB(44, 62, 80),
			Parent = model,
		})

		-- Pad de Coleta de Dinheiro
		local collectPad = makePart({
			Name = "CollectPad",
			Size = Vector3.new(8, 0.8, 8),
			CFrame = origin * CFrame.new(10, 1.5, 32),
			Color = Color3.fromRGB(241, 196, 15),
			Material = Enum.Material.Neon,
			Parent = model,
		})
		local _, vaultLabel = addBillboard(collectPad, "💰 COFRE DO PARQUE", "$0", Color3.fromRGB(255, 221, 87), 4.5)

		local plot: PlotInstance = {
			Index = idx,
			Origin = origin,
			Model = model,
			BuildsFolder = buildsFolder,
			ButtonsFolder = buttonsFolder,
			DropsFolder = dropsFolder,
			ClaimPad = claimPad,
			CollectPad = collectPad,
			CollectorSensor = collectorSensor,
			Conveyor = conveyor,
			SignLabel = signLabel,
			VaultLabel = vaultLabel,
			Owner = nil,
			VaultCash = 0,
			ConveyorSpeed = 14,
			HasMultiplierPortal = false,
			ActiveDroppers = {},
		}

		table.insert(plots, plot)
	end

	return plots
end

function PlotManager.updateVaultDisplay(plot: PlotInstance)
	plot.VaultLabel.Text = NumberFormat.formatCash(plot.VaultCash)
end

function PlotManager.setOwnerVisuals(plot: PlotInstance, owner: Player?)
	plot.Owner = owner
	if owner then
		plot.SignLabel.Text = "🎢 PARQUE DE " .. string.upper(owner.DisplayName) .. " 🎡"
		plot.ClaimPad.Transparency = 1
		plot.ClaimPad.CanCollide = false
		local bb = plot.ClaimPad:FindFirstChildOfClass("BillboardGui")
		if bb then
			bb.Enabled = false
		end
	else
		plot.SignLabel.Text = "TERRENO LIVRE - PISE PARA REIVINDICAR"
		plot.ClaimPad.Transparency = 0
		plot.ClaimPad.CanCollide = true
		local bb = plot.ClaimPad:FindFirstChildOfClass("BillboardGui")
		if bb then
			bb.Enabled = true
		end
	end
end

function PlotManager.clearPlot(plot: PlotInstance)
	plot.BuildsFolder:ClearAllChildren()
	plot.ButtonsFolder:ClearAllChildren()
	plot.DropsFolder:ClearAllChildren()
	plot.ActiveDroppers = {}
	plot.VaultCash = 0
	plot.ConveyorSpeed = 14
	plot.HasMultiplierPortal = false
	plot.Conveyor.Color = Color3.fromRGB(55, 62, 74)
	plot.Conveyor.AssemblyLinearVelocity = plot.Conveyor.CFrame.LookVector * -plot.ConveyorSpeed
	PlotManager.updateVaultDisplay(plot)
end

function PlotManager.createButton(plot: PlotInstance, item: TycoonConfig.TycoonItem): Part
	local existing = plot.ButtonsFolder:FindFirstChild(item.Id)
	if existing and existing:IsA("Part") then
		return existing
	end

	local btn = makePart({
		Name = item.Id,
		Size = Vector3.new(6, 0.8, 6),
		CFrame = plot.Origin * CFrame.new(item.ButtonOffset),
		Color = if item.Cost == 0 then Color3.fromRGB(46, 204, 113) else Color3.fromRGB(52, 152, 219),
		Material = Enum.Material.Neon,
		Parent = plot.ButtonsFolder,
	})

	local priceText = if item.Cost == 0 then "GRÁTIS!" else NumberFormat.formatCash(item.Cost)
	addBillboard(btn, item.Name, priceText, Color3.fromRGB(255, 235, 120), 4)
	return btn
end

-- Constrói a versão 3D procedural de cada atração do Parque de Diversões
function PlotManager.buildItem(plot: PlotInstance, item: TycoonConfig.TycoonItem): Vector3?
	if plot.BuildsFolder:FindFirstChild(item.Id) then
		return nil
	end

	local model = Instance.new("Model")
	model.Name = item.Id
	model.Parent = plot.BuildsFolder

	local baseCF = plot.Origin * CFrame.new(item.BuildOffset)
	local spoutWorldPos: Vector3? = nil

	if item.BuildType == "EsteiraTurbo" then
		plot.ConveyorSpeed = 26
		plot.Conveyor.Color = Color3.fromRGB(0, 180, 216)
		plot.Conveyor.AssemblyLinearVelocity = plot.Conveyor.CFrame.LookVector * -plot.ConveyorSpeed
		-- Arcos neon ao longo da esteira
		for z = -15, 20, 12 do
			makePart({
				Name = "TurboArch",
				Size = Vector3.new(7.5, 0.8, 0.8),
				CFrame = plot.Origin * CFrame.new(0, 6, z),
				Color = Color3.fromRGB(0, 245, 212),
				Material = Enum.Material.Neon,
				Parent = model,
			})
		end
		return nil
	elseif item.BuildType == "PortalMultiplicador" then
		plot.HasMultiplierPortal = true
		makePart({
			Name = "PortalLeft",
			Size = Vector3.new(1, 7, 1.5),
			CFrame = baseCF * CFrame.new(-3.5, 3.5, 0),
			Color = Color3.fromRGB(155, 89, 182),
			Parent = model,
		})
		makePart({
			Name = "PortalRight",
			Size = Vector3.new(1, 7, 1.5),
			CFrame = baseCF * CFrame.new(3.5, 3.5, 0),
			Color = Color3.fromRGB(155, 89, 182),
			Parent = model,
		})
		local beam = makePart({
			Name = "PortalBeam",
			Size = Vector3.new(6, 5.5, 0.5),
			CFrame = baseCF * CFrame.new(0, 3.8, 0),
			Color = Color3.fromRGB(190, 90, 255),
			Material = Enum.Material.Neon,
			Transparency = 0.45,
			CanCollide = false,
			Parent = model,
		})
		addBillboard(beam, "✨ PORTAL 1.5x ✨", "Multiplica fichas!", Color3.fromRGB(220, 160, 255), 4)
		return nil
	elseif item.BuildType == "Carrossel" then
		makePart({
			Name = "Base",
			Size = Vector3.new(1.5, 16, 16),
			CFrame = baseCF * CFrame.new(0, 0.8, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(236, 240, 241),
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		makePart({
			Name = "Poste",
			Size = Vector3.new(12, 2.5, 2.5),
			CFrame = baseCF * CFrame.new(0, 6.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(241, 196, 15),
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		makePart({
			Name = "Teto",
			Size = Vector3.new(3, 18, 18),
			CFrame = baseCF * CFrame.new(0, 12.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = item.AccentColor,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		spoutWorldPos = (plot.Origin * CFrame.new(0, 5.5, 10)).Position
	elseif item.BuildType == "RodaGigante" then
		makePart({
			Name = "SuporteL",
			Size = Vector3.new(2, 24, 2),
			CFrame = baseCF * CFrame.new(-4, 12, 0),
			Color = Color3.fromRGB(236, 240, 241),
			Parent = model,
		})
		makePart({
			Name = "SuporteR",
			Size = Vector3.new(2, 24, 2),
			CFrame = baseCF * CFrame.new(4, 12, 0),
			Color = Color3.fromRGB(236, 240, 241),
			Parent = model,
		})
		makePart({
			Name = "Roda",
			Size = Vector3.new(2, 24, 24),
			CFrame = baseCF * CFrame.new(0, 18, 0),
			Color = item.AccentColor,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		spoutWorldPos = (plot.Origin * CFrame.new(0, 5.5, -18)).Position
	elseif item.BuildType == "CasteloDoParque" then
		makePart({
			Name = "CorpoCastelo",
			Size = Vector3.new(24, 16, 14),
			CFrame = baseCF * CFrame.new(0, 8, 0),
			Color = Color3.fromRGB(240, 244, 250),
			Parent = model,
		})
		for _, xOff in ipairs({ -11, 0, 11 }) do
			local h = if xOff == 0 then 26 else 20
			makePart({
				Name = "Torre",
				Size = Vector3.new(h, 6, 6),
				CFrame = baseCF * CFrame.new(xOff, h / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(52, 172, 224),
				Shape = Enum.PartType.Cylinder,
				Parent = model,
			})
			makePart({
				Name = "TopoOuro",
				Size = Vector3.new(3, 3, 3),
				CFrame = baseCF * CFrame.new(xOff, h + 1.5, 0),
				Color = Color3.fromRGB(255, 215, 0),
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				Parent = model,
			})
		end
		spoutWorldPos = (plot.Origin * CFrame.new(0, 5.5, -22)).Position
	else
		-- Barracas, Bilheteria, Bate-Bate, Casa do Terror, Torre, Montanha-Russa
		local h = if item.BuildType == "TorreQuedaLivre" then 26 elseif item.BuildType == "MontanhaRussa" then 14 else 9
		local w = if item.BuildType == "MontanhaRussa" or item.BuildType == "BateBate" then 16 else 9
		makePart({
			Name = "Estrutura",
			Size = Vector3.new(w, h, 9),
			CFrame = baseCF * CFrame.new(0, h / 2, 0),
			Color = item.AccentColor,
			Parent = model,
		})
		makePart({
			Name = "TetoDestaque",
			Size = Vector3.new(w + 1.5, 1.8, 10.5),
			CFrame = baseCF * CFrame.new(0, h + 0.9, 0),
			Color = Color3.fromRGB(255, 255, 255),
			Material = Enum.Material.Neon,
			Parent = model,
		})

		-- Posição do dropper sobre a esteira
		local dropZ = math.clamp(item.BuildOffset.Z, -22, 18)
		spoutWorldPos = (plot.Origin * CFrame.new(0, 5.5, dropZ)).Position
	end

	-- Placa identificando a atração construída
	local labelPart = model:FindFirstChildOfClass("Part")
	if labelPart then
		addBillboard(labelPart, item.Name, if item.DropValue then ("+" .. NumberFormat.formatCash(item.DropValue) .. "/ficha") else "Upgrade Ativo!", Color3.fromRGB(255, 255, 255), 7)
	end

	return spoutWorldPos
end

-- Aplica visualmente uma Skin Customizável em uma atração já construída no terreno
function PlotManager.applySkin(plotModel: Model, skin: TycoonConfig.CustomSkin)
	local builds = plotModel:FindFirstChild("Builds")
	if not builds then
		return
	end
	local targetModel = builds:FindFirstChild(skin.TargetItemId)
	if not targetModel or not targetModel:IsA("Model") then
		return
	end

	-- Remove decorações de skins anteriores
	local oldDecor = targetModel:FindFirstChild("SkinDecor")
	if oldDecor then
		oldDecor:Destroy()
	end
	local decor = Instance.new("Folder")
	decor.Name = "SkinDecor"
	decor.Parent = targetModel

	local parts: { BasePart } = {}
	for _, child in ipairs(targetModel:GetChildren()) do
		if child:IsA("BasePart") then
			table.insert(parts, child)
		end
	end

	local anchorPart = parts[1]
	if not anchorPart then
		return
	end

	-- Recolore as peças base da atração
	for i, part in ipairs(parts) do
		part.Color = if i % 2 == 1 then skin.PrimaryColor else skin.SecondaryColor
		if skin.EffectType == "Ice" then
			part.Material = Enum.Material.Ice
		elseif skin.EffectType == "Gold" then
			part.Material = Enum.Material.Metal
		elseif skin.EffectType == "Fire" or skin.EffectType == "Cyber" or skin.EffectType == "Space" then
			part.Material = Enum.Material.Neon
		end
	end

	-- Efeitos e detalhes 3D exclusivos de cada skin
	if skin.EffectType == "Fire" then
		for _, part in ipairs(parts) do
			local f = Instance.new("Fire")
			f.Size = 10
			f.Heat = 12
			f.Color = Color3.fromRGB(255, 95, 0)
			f.SecondaryColor = Color3.fromRGB(255, 220, 40)
			f.Parent = part
		end
	elseif skin.EffectType == "Rocket" then
		local basePos = anchorPart.Position
		makePart({
			Name = "RocketBody",
			Size = Vector3.new(18, 6, 6),
			CFrame = CFrame.new(basePos + Vector3.new(0, 12, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(245, 248, 255),
			Shape = Enum.PartType.Cylinder,
			Parent = decor,
		})
		local nose = makePart({
			Name = "RocketNose",
			Size = Vector3.new(5, 5, 5),
			CFrame = CFrame.new(basePos + Vector3.new(0, 22, 0)),
			Color = Color3.fromRGB(231, 76, 60),
			Shape = Enum.PartType.Ball,
			Parent = decor,
		})
		addBillboard(nose, "🚀 FOGUETE MEGA", "Skin Equipada!", Color3.fromRGB(255, 220, 100), 4)
		local thruster = makePart({
			Name = "RocketThruster",
			Size = Vector3.new(5, 2, 5),
			CFrame = CFrame.new(basePos + Vector3.new(0, 2.5, 0)),
			Color = Color3.fromRGB(255, 120, 0),
			Material = Enum.Material.Neon,
			Parent = decor,
		})
		local fire = Instance.new("Fire")
		fire.Size = 12
		fire.Heat = 15
		fire.Parent = thruster
	elseif skin.EffectType == "Capybara" then
		local basePos = anchorPart.Position
		local offsets = {
			Vector3.new(5, 3, 0),
			Vector3.new(-5, 3, 0),
			Vector3.new(0, 3, 5),
			Vector3.new(0, 3, -5),
		}
		for idx, off in ipairs(offsets) do
			local capy = makePart({
				Name = "Capivara_" .. tostring(idx),
				Size = Vector3.new(3.2, 2.2, 2),
				CFrame = CFrame.new(basePos + off),
				Color = Color3.fromRGB(165, 113, 78),
				Parent = decor,
			})
			addBillboard(capy, "🦫", "Capivara VIP", Color3.fromRGB(255, 240, 180), 2.5)
		end
	elseif skin.EffectType == "UFO" then
		local basePos = anchorPart.Position
		for idx, xOff in ipairs({ -4, 4 }) do
			makePart({
				Name = "UFO_" .. tostring(idx),
				Size = Vector3.new(1.2, 5, 5),
				CFrame = CFrame.new(basePos + Vector3.new(xOff, 6, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(46, 255, 130),
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Cylinder,
				Parent = decor,
			})
		end
	else
		-- Ice, Cyber, Gold, Space recebem Sparkles brilhantes
		local sp = Instance.new("Sparkles")
		sp.SparkleColor = skin.SecondaryColor
		sp.Parent = anchorPart
	end
end

return PlotManager
