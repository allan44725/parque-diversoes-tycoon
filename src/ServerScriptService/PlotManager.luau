--!strict
-- PlotManager.luau
-- Constrói os 4 terrenos (plots), esteiras, pads circulares, cofres físicos e delega atrações 3D ao AttractionBuilder

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TycoonConfig = require(Shared:WaitForChild("TycoonConfig"))
local NumberFormat = require(Shared:WaitForChild("NumberFormat"))
local AttractionBuilder = require(script.Parent:WaitForChild("AttractionBuilder"))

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
	VaultScreenLabel: TextLabel,
	Owner: Player?,
	VaultCash: number,
	ConveyorSpeed: number,
	HasMultiplierPortal: boolean,
	MultiplierActiveUntil: number,
	PortalNotifiedExpired: boolean,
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

-- BillboardGui compacto em STUDS (nunca AlwaysOnTop) para manter a tela limpa
local function addBillboard(
	parent: BasePart,
	title: string,
	subtitle: string,
	titleColor: Color3,
	offsetY: number,
	maxDist: number?,
	studsW: number?,
	studsH: number?
): (TextLabel, TextLabel)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(studsW or 5.5, studsH or 1.7)
	bb.StudsOffset = Vector3.new(0, offsetY, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = maxDist or 38
	bb.LightInfluence = 0.15
	bb.Parent = parent

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(20, 24, 36)
	bg.BackgroundTransparency = 0.15
	bg.BorderSizePixel = 0
	bg.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.28, 0)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = titleColor
	stroke.Thickness = 2
	stroke.Transparency = 0.25
	stroke.Parent = bg

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.08, 0)
	pad.PaddingRight = UDim.new(0.08, 0)
	pad.PaddingTop = UDim.new(0.08, 0)
	pad.PaddingBottom = UDim.new(0.08, 0)
	pad.Parent = bg

	local t1 = Instance.new("TextLabel")
	t1.Size = UDim2.fromScale(1, 0.54)
	t1.BackgroundTransparency = 1
	t1.Text = title
	t1.TextColor3 = titleColor
	t1.TextScaled = true
	t1.Font = Enum.Font.FredokaOne
	t1.Parent = bg

	local t2 = Instance.new("TextLabel")
	t2.Size = UDim2.fromScale(1, 0.44)
	t2.Position = UDim2.fromScale(0, 0.56)
	t2.BackgroundTransparency = 1
	t2.Text = subtitle
	t2.TextColor3 = Color3.fromRGB(245, 248, 255)
	t2.TextScaled = true
	t2.Font = Enum.Font.GothamBold
	t2.Parent = bg

	return t1, t2
end

local function createCircularPad(
	parent: Instance,
	name: string,
	cf: CFrame,
	diameter: number,
	ringColor: Color3,
	centerColor: Color3
): Part
	-- Anel externo decorativo
	makePart({
		Name = name .. "_Ring",
		Size = Vector3.new(0.45, diameter + 0.9, diameter + 0.9),
		CFrame = cf * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(36, 42, 56),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = parent,
	})
	-- Disco interno luminoso (parte clicável/tocável)
	local pad = makePart({
		Name = name,
		Size = Vector3.new(0.65, diameter, diameter),
		CFrame = cf * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = centerColor,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		Parent = parent,
	})
	-- Borda fina neon superior
	local halo = makePart({
		Name = name .. "_Halo",
		Size = Vector3.new(0.2, diameter + 0.35, diameter + 0.35),
		CFrame = cf * CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = ringColor,
		Material = Enum.Material.Neon,
		Transparency = 0.45,
		CanCollide = false,
		Shape = Enum.PartType.Cylinder,
		Parent = pad,
	})
	halo.Anchored = true
	return pad
end

function PlotManager.createAllPlots(): { PlotInstance }
	local plots: { PlotInstance } = {}

	for idx, transform in ipairs(TycoonConfig.PlotTransforms) do
		local origin = CFrame.new(transform.Position) * CFrame.Angles(0, math.rad(transform.RotationY), 0)

		local model = Instance.new("Model")
		model.Name = "Plot_" .. tostring(idx)
		model:SetAttribute("OriginPosition", transform.Position)
		model:SetAttribute("OriginRotationY", transform.RotationY)
		model:SetAttribute("OwnerUserId", 0)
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

		-- Base gramada do terreno
		makePart({
			Name = "PlotBase",
			Size = TycoonConfig.PlotSize,
			CFrame = origin * CFrame.new(0, 0, 0),
			Color = Color3.fromRGB(108, 192, 98),
			Material = Enum.Material.Grass,
			Parent = model,
		})

		-- Piso interno amplo em paralelepípedo (140 x 160)
		makePart({
			Name = "ParkFloor",
			Size = Vector3.new(140, 0.45, 160),
			CFrame = origin * CFrame.new(0, 1.1, 0),
			Color = Color3.fromRGB(232, 226, 212),
			Material = Enum.Material.Cobblestone,
			Parent = model,
		})

		-- Cerquinha baixa nas bordas do terreno (X = ±73, Z = -83 / +82)
		local fenceCol = Color3.fromRGB(245, 240, 232)
		makePart({
			Name = "FenceBack",
			Size = Vector3.new(146, 2.2, 1.0),
			CFrame = origin * CFrame.new(0, 2.1, -83),
			Color = fenceCol,
			Parent = model,
		})
		for _, sx in ipairs({ -73, 73 }) do
			makePart({
				Name = "FenceSide",
				Size = Vector3.new(1.0, 2.2, 166),
				CFrame = origin * CFrame.new(sx, 2.1, 0),
				Color = fenceCol,
				Parent = model,
			})
		end
		-- Cercas frontais deixando abertura central em X ∈ [-14, +14]
		for _, fx in ipairs({ -43.5, 43.5 }) do
			makePart({
				Name = "FenceFront",
				Size = Vector3.new(59, 2.2, 1.0),
				CFrame = origin * CFrame.new(fx, 2.1, 82),
				Color = fenceCol,
				Parent = model,
			})
		end

		-- Arco de Entrada Temático do Parque (Z = +76)
		for _, sx in ipairs({ -10.5, 10.5 }) do
			makePart({
				Name = "ArchPedestal",
				Size = Vector3.new(3.4, 2.0, 3.4),
				CFrame = origin * CFrame.new(sx, 2.0, 76),
				Color = Color3.fromRGB(241, 196, 15),
				Parent = model,
			})
			makePart({
				Name = "ArchPillar",
				Size = Vector3.new(2.4, 12.5, 2.4),
				CFrame = origin * CFrame.new(sx, 9.2, 76),
				Color = Color3.fromRGB(231, 76, 60),
				Parent = model,
			})
			makePart({
				Name = "ArchCap",
				Size = Vector3.new(3.2, 3.2, 3.2),
				CFrame = origin * CFrame.new(sx, 16.4, 76),
				Color = Color3.fromRGB(255, 225, 100),
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				Parent = model,
			})
		end
		local archTop = makePart({
			Name = "ArchSign",
			Size = Vector3.new(24, 4.4, 2.4),
			CFrame = origin * CFrame.new(0, 15.8, 76),
			Color = Color3.fromRGB(41, 128, 185),
			Parent = model,
		})

		local signGui = Instance.new("SurfaceGui")
		signGui.Face = Enum.NormalId.Front
		signGui.LightInfluence = 0.2
		signGui.Parent = archTop

		local signLabel = Instance.new("TextLabel")
		signLabel.Size = UDim2.fromScale(1, 1)
		signLabel.BackgroundTransparency = 1
		signLabel.Text = "TERRENO LIVRE - PISE PARA REIVINDICAR"
		signLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
		signLabel.TextScaled = true
		signLabel.Font = Enum.Font.FredokaOne
		signLabel.Parent = signGui

		-- Pad circular para Reivindicar o Terreno (Z = +67)
		local claimPad = createCircularPad(
			model,
			"ClaimPad",
			origin * CFrame.new(0, 1.35, 67),
			9.5,
			Color3.fromRGB(120, 255, 175),
			Color3.fromRGB(46, 204, 113)
		)
		addBillboard(claimPad, "🎟️ PARQUE LIVRE", "Pise para começar!", Color3.fromRGB(85, 239, 150), 3.4, 45, 7.0, 2.1)

		-- Esteira Principal (Z = -15..+47, comprimento 62)
		local conveyor = makePart({
			Name = "Conveyor",
			Size = Vector3.new(6, 1.1, 62),
			CFrame = origin * CFrame.new(0, 1.8, 16),
			Color = Color3.fromRGB(50, 58, 70),
			Material = Enum.Material.DiamondPlate,
			Parent = model,
		})
		conveyor.AssemblyLinearVelocity = conveyor.CFrame.LookVector * -14

		-- Bordas laterais da esteira
		for _, sx in ipairs({ -3.3, 3.3 }) do
			makePart({
				Name = "ConveyorRail",
				Size = Vector3.new(0.6, 1.9, 62),
				CFrame = origin * CFrame.new(sx, 2.15, 16),
				Color = Color3.fromRGB(241, 196, 15),
				Material = Enum.Material.Metal,
				Parent = model,
			})
		end

		-- Sensor no final da esteira (Z = +48)
		local collectorSensor = makePart({
			Name = "CollectorSensor",
			Size = Vector3.new(7, 4, 4),
			CFrame = origin * CFrame.new(0, 3.2, 48),
			Color = Color3.fromRGB(46, 204, 113),
			Material = Enum.Material.Neon,
			Transparency = 0.35,
			CanCollide = false,
			Parent = model,
		})

		-- Estrutura moderna do Cofre com tela digital física (Z = +52)
		local vaultBox = makePart({
			Name = "VaultBox",
			Size = Vector3.new(8.2, 6.2, 6.2),
			CFrame = origin * CFrame.new(0, 4.2, 52),
			Color = Color3.fromRGB(34, 44, 62),
			Material = Enum.Material.Metal,
			Parent = model,
		})
		makePart({
			Name = "VaultTrim",
			Size = Vector3.new(8.8, 0.8, 6.8),
			CFrame = origin * CFrame.new(0, 7.5, 52),
			Color = Color3.fromRGB(241, 196, 15),
			Material = Enum.Material.Neon,
			Parent = model,
		})
		local vaultScreen = Instance.new("SurfaceGui")
		vaultScreen.Face = Enum.NormalId.Front
		vaultScreen.LightInfluence = 0.1
		vaultScreen.Parent = vaultBox

		local screenFrame = Instance.new("Frame")
		screenFrame.Size = UDim2.fromScale(0.86, 0.65)
		screenFrame.Position = UDim2.fromScale(0.07, 0.18)
		screenFrame.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
		screenFrame.Parent = vaultScreen

		local screenCorner = Instance.new("UICorner")
		screenCorner.CornerRadius = UDim.new(0.18, 0)
		screenCorner.Parent = screenFrame

		local vaultScreenLabel = Instance.new("TextLabel")
		vaultScreenLabel.Size = UDim2.fromScale(0.92, 0.84)
		vaultScreenLabel.Position = UDim2.fromScale(0.04, 0.08)
		vaultScreenLabel.BackgroundTransparency = 1
		vaultScreenLabel.Text = "$0"
		vaultScreenLabel.TextColor3 = Color3.fromRGB(255, 221, 87)
		vaultScreenLabel.TextScaled = true
		vaultScreenLabel.Font = Enum.Font.FredokaOne
		vaultScreenLabel.Parent = screenFrame

		-- Pad circular de Coleta de Dinheiro (14, 1.35, 50)
		local collectPad = createCircularPad(
			model,
			"CollectPad",
			origin * CFrame.new(14, 1.35, 50),
			7.8,
			Color3.fromRGB(255, 238, 120),
			Color3.fromRGB(241, 196, 15)
		)
		local _, vaultLabel = addBillboard(collectPad, "💰 COFRE", "$0", Color3.fromRGB(255, 221, 87), 3.2, 42, 5.2, 1.7)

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
			VaultScreenLabel = vaultScreenLabel,
			Owner = nil,
			VaultCash = 0,
			ConveyorSpeed = 14,
			HasMultiplierPortal = false,
			MultiplierActiveUntil = 0,
			PortalNotifiedExpired = true,
			ActiveDroppers = {},
		}

		table.insert(plots, plot)
	end

	return plots
end

function PlotManager.updateVaultDisplay(plot: PlotInstance)
	local formatted = NumberFormat.formatCash(plot.VaultCash)
	plot.VaultLabel.Text = formatted
	plot.VaultScreenLabel.Text = formatted
end

function PlotManager.setOwnerVisuals(plot: PlotInstance, owner: Player?)
	plot.Owner = owner
	plot.Model:SetAttribute("OwnerUserId", if owner then owner.UserId else 0)
	local claimRing = plot.Model:FindFirstChild("ClaimPad_Ring") :: BasePart?
	local halo = plot.ClaimPad:FindFirstChild("ClaimPad_Halo") :: BasePart?

	if owner then
		plot.SignLabel.Text = "🎢 PARQUE DE " .. string.upper(owner.DisplayName) .. " 🎡"
		plot.ClaimPad.Transparency = 1
		plot.ClaimPad.CanCollide = false
		if claimRing then
			claimRing.Transparency = 1
			claimRing.CanCollide = false
		end
		if halo then
			halo.Transparency = 1
		end
		local bb = plot.ClaimPad:FindFirstChildOfClass("BillboardGui")
		if bb then
			bb.Enabled = false
		end
	else
		plot.SignLabel.Text = "TERRENO LIVRE - PISE PARA REIVINDICAR"
		plot.ClaimPad.Transparency = 0
		plot.ClaimPad.CanCollide = true
		if claimRing then
			claimRing.Transparency = 0
			claimRing.CanCollide = true
		end
		if halo then
			halo.Transparency = 0.45
		end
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
	plot.MultiplierActiveUntil = 0
	plot.PortalNotifiedExpired = true
	plot.Conveyor.Color = Color3.fromRGB(50, 58, 70)
	plot.Conveyor.AssemblyLinearVelocity = plot.Conveyor.CFrame.LookVector * -plot.ConveyorSpeed
	PlotManager.updateVaultDisplay(plot)
end

function PlotManager.isMultiplierActive(plot: PlotInstance): boolean
	return plot.HasMultiplierPortal and plot.MultiplierActiveUntil > os.clock()
end

function PlotManager.updatePortalVisuals(plot: PlotInstance)
	local portalModel = plot.BuildsFolder:FindFirstChild("PortalMultiplicador")
	if not portalModel or not portalModel:IsA("Model") then
		return
	end
	local rem = math.max(0, math.ceil(plot.MultiplierActiveUntil - os.clock()))
	local active = plot.HasMultiplierPortal and rem > 0

	local beam = portalModel:FindFirstChild("PortalBeam")
	if beam and beam:IsA("BasePart") then
		beam.Transparency = if active then 0.48 else 0.92
		beam.Color = if active then Color3.fromRGB(195, 95, 255) else Color3.fromRGB(70, 62, 85)
		local pe = beam:FindFirstChildOfClass("ParticleEmitter")
		if pe then
			pe.Enabled = active
		end
	end

	for _, child in ipairs(portalModel:GetChildren()) do
		if child:IsA("BasePart") and child.Name == "Orb" then
			child.Color = if active then Color3.fromRGB(220, 130, 255) else Color3.fromRGB(85, 78, 105)
		end
	end

	local crown = portalModel:FindFirstChild("PortalCrown")
	if crown then
		for _, sg in ipairs(crown:GetChildren()) do
			if sg:IsA("SurfaceGui") then
				local bg = sg:FindFirstChildOfClass("Frame")
				if bg then
					local t1 = bg:FindFirstChild("TitleLabel")
					local t2 = bg:FindFirstChild("SubtitleLabel")
					if t1 and t1:IsA("TextLabel") then
						t1.Text = if active then "✨ 1.5x ATIVO ✨" else "💤 1.5x INATIVO"
						t1.TextColor3 = if active then Color3.fromRGB(255, 230, 110) else Color3.fromRGB(205, 195, 220)
					end
					if t2 and t2:IsA("TextLabel") then
						t2.Text = if active then ("Restam " .. tostring(rem) .. "s") else "Reative: $10K (+1m)"
					end
				end
			end
		end
	end

	local ctrlOrb = portalModel:FindFirstChild("PortalControlOrb")
	if ctrlOrb and ctrlOrb:IsA("BasePart") then
		ctrlOrb.Color = if active then Color3.fromRGB(46, 204, 113) else Color3.fromRGB(255, 195, 65)
		local prompt = ctrlOrb:FindFirstChild("PortalReactivatePrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Enabled = not active
		end
	end
end

function PlotManager.activateMultiplierPortal(plot: PlotInstance, durationSec: number)
	plot.HasMultiplierPortal = true
	plot.MultiplierActiveUntil = os.clock() + durationSec
	plot.PortalNotifiedExpired = false
	PlotManager.updatePortalVisuals(plot)
end

function PlotManager.createButton(plot: PlotInstance, item: TycoonConfig.TycoonItem): Part
	local existing = plot.ButtonsFolder:FindFirstChild(item.Id)
	if existing and existing:IsA("Part") then
		return existing
	end

	local padCF = plot.Origin * CFrame.new(item.ButtonOffset.X, 1.35, item.ButtonOffset.Z)
	local baseColor = if item.Cost == 0 then Color3.fromRGB(46, 204, 113) else Color3.fromRGB(52, 152, 219)

	-- Anel base sob o botão circular
	local ring = makePart({
		Name = item.Id .. "_Ring",
		Size = Vector3.new(0.4, 6.6, 6.6),
		CFrame = padCF * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(36, 42, 56),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = plot.ButtonsFolder,
	})
	ring.CanCollide = false

	local btn = makePart({
		Name = item.Id,
		Size = Vector3.new(0.65, 5.8, 5.8),
		CFrame = padCF * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = baseColor,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		Parent = plot.ButtonsFolder,
	})
	btn:SetAttribute("Cost", item.Cost)
	btn:SetAttribute("ItemName", item.Name)
	btn:SetAttribute("ItemId", item.Id)

	-- Mantém o anel ligado ao botão para sumirem juntos no Destroy()
	btn.Destroying:Connect(function()
		if ring.Parent then
			ring:Destroy()
		end
	end)

	local priceText = if item.Cost == 0 then "GRÁTIS!" else NumberFormat.formatCash(item.Cost)
	addBillboard(btn, item.Name, priceText, Color3.fromRGB(255, 235, 120), 2.8, 36, 5.4, 1.65)
	return btn
end

-- Constrói a versão 3D detalhada de cada atração usando AttractionBuilder
function PlotManager.buildItem(
	plot: PlotInstance,
	item: TycoonConfig.TycoonItem,
	skin: TycoonConfig.CustomSkin?,
	activatePortalNow: boolean?
): Vector3?
	if plot.BuildsFolder:FindFirstChild(item.Id) then
		return nil
	end

	if item.BuildType == "EsteiraTurbo" then
		plot.ConveyorSpeed = 26
		plot.Conveyor.Color = Color3.fromRGB(0, 180, 216)
		plot.Conveyor.AssemblyLinearVelocity = plot.Conveyor.CFrame.LookVector * -plot.ConveyorSpeed
	elseif item.BuildType == "PortalMultiplicador" then
		plot.HasMultiplierPortal = true
		if activatePortalNow == true then
			plot.MultiplierActiveUntil = os.clock() + TycoonConfig.PortalMultiplierDuration
			plot.PortalNotifiedExpired = false
		else
			plot.MultiplierActiveUntil = 0
			plot.PortalNotifiedExpired = true
		end
	end

	local model, spoutWorldPos = AttractionBuilder.build(plot.Origin, item, skin)
	model.Parent = plot.BuildsFolder
	if item.BuildType == "PortalMultiplicador" then
		PlotManager.updatePortalVisuals(plot)
	end
	return spoutWorldPos
end

-- Reconstroi a atração com a skin escolhida garantindo 100% de fidelidade 3D sem resíduos
function PlotManager.applySkin(plotModel: Model, skin: TycoonConfig.CustomSkin)
	local builds = plotModel:FindFirstChild("Builds")
	if not builds then
		return
	end
	local item = TycoonConfig.ItemsById[skin.TargetItemId]
	if not item then
		return
	end
	local existing = builds:FindFirstChild(skin.TargetItemId)
	if not existing then
		return
	end

	local posAttr = plotModel:GetAttribute("OriginPosition")
	local rotAttr = plotModel:GetAttribute("OriginRotationY")
	if typeof(posAttr) ~= "Vector3" or type(rotAttr) ~= "number" then
		return
	end
	local origin = CFrame.new(posAttr) * CFrame.Angles(0, math.rad(rotAttr), 0)

	existing:Destroy()
	local rebuilt = AttractionBuilder.build(origin, item, skin)
	rebuilt.Parent = builds
end

return PlotManager
