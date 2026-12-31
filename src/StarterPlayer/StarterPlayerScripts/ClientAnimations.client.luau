--!strict
-- ClientAnimations.client.luau
-- Animações 100% client-side (60 FPS) via CollectionService + efeitos visuais de feedback

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NumberFormat = require(Shared:WaitForChild("NumberFormat"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local BuildEffect = Remotes:WaitForChild("BuildEffect") :: RemoteEvent
local CashFeedback = Remotes:WaitForChild("CashFeedback") :: RemoteEvent
local RideState = Remotes:WaitForChild("RideState") :: RemoteEvent
local ExitRide = Remotes:WaitForChild("ExitRide") :: RemoteEvent

local localPlayer = Players.LocalPlayer
local activeRide: { Seat: Seat, ExitCF: CFrame, Title: string }? = nil

-- Pílula discreta na base para sair do brinquedo
local rideGui = Instance.new("ScreenGui")
rideGui.Name = "RideExitHUD"
rideGui.ResetOnSpawn = false
rideGui.Parent = localPlayer:WaitForChild("PlayerGui")

local ridePill = Instance.new("Frame")
ridePill.AnchorPoint = Vector2.new(0.5, 1)
ridePill.Position = UDim2.new(0.5, 0, 1, -54)
ridePill.Size = UDim2.fromOffset(330, 38)
ridePill.BackgroundColor3 = Color3.fromRGB(22, 27, 40)
ridePill.BackgroundTransparency = 0.12
ridePill.Visible = false
ridePill.Parent = rideGui
local rpCorner = Instance.new("UICorner")
rpCorner.CornerRadius = UDim.new(0, 19)
rpCorner.Parent = ridePill
local rpStroke = Instance.new("UIStroke")
rpStroke.Color = Color3.fromRGB(255, 220, 95)
rpStroke.Thickness = 1.6
rpStroke.Parent = ridePill

local rideLabel = Instance.new("TextLabel")
rideLabel.Size = UDim2.new(1, -86, 1, 0)
rideLabel.Position = UDim2.fromOffset(14, 0)
rideLabel.BackgroundTransparency = 1
rideLabel.Text = "🎢 No brinquedo"
rideLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
rideLabel.TextSize = 13
rideLabel.TextXAlignment = Enum.TextXAlignment.Left
rideLabel.Font = Enum.Font.FredokaOne
rideLabel.Parent = ridePill

local exitBtn = Instance.new("TextButton")
exitBtn.Size = UDim2.fromOffset(64, 26)
exitBtn.AnchorPoint = Vector2.new(1, 0.5)
exitBtn.Position = UDim2.new(1, -8, 0.5, 0)
exitBtn.BackgroundColor3 = Color3.fromRGB(220, 62, 58)
exitBtn.Text = "Sair"
exitBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
exitBtn.TextSize = 12
exitBtn.Font = Enum.Font.FredokaOne
exitBtn.Parent = ridePill
local ebCorner = Instance.new("UICorner")
ebCorner.CornerRadius = UDim.new(0, 13)
ebCorner.Parent = exitBtn

local function dismountRide()
	if not activeRide then
		return
	end
	local exitCF = activeRide.ExitCF
	activeRide = nil
	ridePill.Visible = false

	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if hum then
		hum.Sit = false
	end
	if hrp then
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
		hrp.CFrame = exitCF
	end
	ExitRide:FireServer()
end

exitBtn.MouseButton1Click:Connect(dismountRide)
UserInputService.JumpRequest:Connect(function()
	if activeRide then
		dismountRide()
	end
end)
RideState.OnClientEvent:Connect(function(isRiding: boolean, seatPart: Seat?, exitCF: CFrame?, rideTitle: string?)
	if isRiding and seatPart and seatPart:IsA("Seat") and typeof(exitCF) == "CFrame" then
		activeRide = { Seat = seatPart, ExitCF = exitCF, Title = tostring(rideTitle or "Atração") }
		rideLabel.Text = "🎢 " .. activeRide.Title .. " · [ESPAÇO] Sair"
		ridePill.Visible = true
	else
		dismountRide()
	end
end)

-- Função paramétrica idêntica à de AttractionBuilder para alinhamento exato do trilho
local function sampleCoasterLocal(t: number, rx: number, rz: number, hillH: number, baseH: number): Vector3
	local x = math.cos(t) * rx
	local z = math.sin(t) * rz
	local y = baseH + math.max(0, math.sin(t * 2)) * hillH + (math.cos(t) * 0.5 + 0.5) * 3.0
	return Vector3.new(x, y, z)
end

-- ==========================================
-- CACHES DE ANIMAÇÃO POR INSTÂNCIA
-- ==========================================
type CarouselCache = {
	PivotCF: CFrame,
	RoofParts: { { Part: BasePart, Offset: CFrame } },
	Mounts: { { Pole: BasePart?, PoleOffset: CFrame?, Figure: Model?, FigOffset: CFrame?, Phase: number } },
}
type FerrisCache = {
	PivotCF: CFrame,
	RotOnlyY: CFrame,
	Radius: number,
	WheelParts: { { Part: BasePart, Offset: CFrame } },
	Gondolas: { { Model: Model, AngleOffset: number } },
}
type DropTowerCache = {
	Gondola: Model,
	StartCF: CFrame,
	Travel: number,
	Seed: number,
}
type CoasterCache = {
	Origin: CFrame,
	Train: Model,
	Rx: number,
	Rz: number,
	HillH: number,
	BaseH: number,
	IsRocket: boolean,
}
type BumperCache = {
	Origin: CFrame,
	Cars: { { Model: Model, Phase: number, IsUFO: boolean } },
}

local carousels: { [Instance]: CarouselCache } = {}
local ferrisWheels: { [Instance]: FerrisCache } = {}
local dropTowers: { [Instance]: DropTowerCache } = {}
local coasters: { [Instance]: CoasterCache } = {}
local bumpers: { [Instance]: BumperCache } = {}
local pets: { [Instance]: { Model: Model, OwnerUserId: number, Snapped: boolean } } = {}

local function registerCarousel(inst: Instance)
	if not inst:IsA("Model") or carousels[inst] then
		return
	end
	local pivot = inst:WaitForChild("Pivot", 5) :: BasePart?
	local spinGroup = inst:WaitForChild("SpinGroup", 5)
	if not pivot or not spinGroup then
		return
	end
	local pivotCF = pivot.CFrame
	local roofParts = {}
	local roof = spinGroup:FindFirstChild("Roof")
	if roof then
		for _, child in ipairs(roof:GetDescendants()) do
			if child:IsA("BasePart") then
				table.insert(roofParts, { Part = child, Offset = pivotCF:ToObjectSpace(child.CFrame) })
			end
		end
	end
	local mounts = {}
	for i = 1, 6 do
		local mount = spinGroup:FindFirstChild("Mount_" .. tostring(i))
		if mount then
			local pole = mount:FindFirstChild("Pole") :: BasePart?
			local fig = mount:FindFirstChild("Figure") :: Model?
			table.insert(mounts, {
				Pole = pole,
				PoleOffset = if pole then pivotCF:ToObjectSpace(pole.CFrame) else nil,
				Figure = fig,
				FigOffset = if fig and fig.PrimaryPart then pivotCF:ToObjectSpace(fig:GetPivot()) else nil,
				Phase = i * math.pi,
			})
		end
	end
	carousels[inst] = { PivotCF = pivotCF, RoofParts = roofParts, Mounts = mounts }
end

local function registerFerrisWheel(inst: Instance)
	if not inst:IsA("Model") or ferrisWheels[inst] then
		return
	end
	local pivot = inst:WaitForChild("Pivot", 5) :: BasePart?
	local wheelGroup = inst:WaitForChild("WheelGroup", 5)
	if not pivot or not wheelGroup then
		return
	end
	local pivotCF = pivot.CFrame
	local wheelParts = {}
	local gondolas = {}
	for _, child in ipairs(wheelGroup:GetChildren()) do
		if child:IsA("BasePart") then
			table.insert(wheelParts, { Part = child, Offset = pivotCF:ToObjectSpace(child.CFrame) })
		elseif child:IsA("Model") and string.sub(child.Name, 1, 8) == "Gondola_" then
			local aOff = child:GetAttribute("AngleOffset")
			if type(aOff) == "number" then
				table.insert(gondolas, { Model = child, AngleOffset = aOff })
			end
		end
	end
	ferrisWheels[inst] = {
		PivotCF = pivotCF,
		RotOnlyY = pivotCF - pivotCF.Position,
		Radius = (inst:GetAttribute("Radius") :: number?) or 12.8,
		WheelParts = wheelParts,
		Gondolas = gondolas,
	}
end

local function registerDropTower(inst: Instance)
	if not inst:IsA("Model") or dropTowers[inst] then
		return
	end
	local gondola = inst:WaitForChild("Gondola", 5) :: Model?
	if not gondola or not gondola.PrimaryPart then
		return
	end
	local minY = (inst:GetAttribute("MinY") :: number?) or 3.2
	local maxY = (inst:GetAttribute("MaxY") :: number?) or 30.8
	dropTowers[inst] = {
		Gondola = gondola,
		StartCF = gondola:GetPivot(),
		Travel = math.max(4, maxY - minY),
		Seed = (math.random() * 6),
	}
end

local function registerCoaster(inst: Instance)
	if not inst:IsA("Model") or coasters[inst] then
		return
	end
	local pivot = inst:WaitForChild("Pivot", 5) :: BasePart?
	local train = inst:WaitForChild("CoasterTrain", 5) :: Model?
	if not pivot or not train or not train.PrimaryPart then
		return
	end
	coasters[inst] = {
		Origin = pivot.CFrame,
		Train = train,
		Rx = (inst:GetAttribute("TrackRx") :: number?) or 26,
		Rz = (inst:GetAttribute("TrackRz") :: number?) or 13,
		HillH = (inst:GetAttribute("TrackHillH") :: number?) or 12.5,
		BaseH = (inst:GetAttribute("TrackBaseH") :: number?) or 4.5,
		IsRocket = train:FindFirstChild("RocketBody") ~= nil,
	}
end

local function registerBumper(inst: Instance)
	if not inst:IsA("Model") or bumpers[inst] then
		return
	end
	local pivot = inst:WaitForChild("Pivot", 5) :: BasePart?
	local carsFolder = inst:WaitForChild("CarsFolder", 5)
	if not pivot or not carsFolder then
		return
	end
	local cars = {}
	for i, car in ipairs(carsFolder:GetChildren()) do
		if car:IsA("Model") and car.PrimaryPart then
			table.insert(cars, {
				Model = car,
				Phase = (i - 1) * (math.pi / 2),
				IsUFO = car:FindFirstChild("Disc") ~= nil,
			})
		end
	end
	bumpers[inst] = { Origin = pivot.CFrame, Cars = cars }
end

local function registerPet(inst: Instance)
	if not inst:IsA("Model") or pets[inst] then
		return
	end
	local ownerId = inst:GetAttribute("OwnerUserId")
	if type(ownerId) == "number" then
		pets[inst] = { Model = inst, OwnerUserId = ownerId, Snapped = false }
	end
end

local function hookTag(tag: string, onAdd: (Instance) -> (), cache: { [Instance]: any })
	for _, inst in ipairs(CollectionService:GetTagged(tag)) do
		task.spawn(onAdd, inst)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst)
		task.spawn(onAdd, inst)
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst)
		cache[inst] = nil
	end)
end

hookTag("Anim_Carousel", registerCarousel, carousels)
hookTag("Anim_FerrisWheel", registerFerrisWheel, ferrisWheels)
hookTag("Anim_DropTower", registerDropTower, dropTowers)
hookTag("Anim_RollerCoaster", registerCoaster, coasters)
hookTag("Anim_BumperCars", registerBumper, bumpers)
hookTag("Anim_Pet", registerPet, pets)

-- ==========================================
-- LOOP PRINCIPAL 60 FPS (RenderStepped)
-- ==========================================
RunService.RenderStepped:Connect(function()
	local t = os.clock()

	-- Carrosséis
	for inst, cache in pairs(carousels) do
		if not inst.Parent then
			carousels[inst] = nil
			continue
		end
		local rotCF = cache.PivotCF * CFrame.Angles(0, t * 1.0, 0)
		for _, rp in ipairs(cache.RoofParts) do
			if rp.Part.Parent then
				rp.Part.CFrame = rotCF * rp.Offset
			end
		end
		for _, m in ipairs(cache.Mounts) do
			if m.Pole and m.PoleOffset and m.Pole.Parent then
				m.Pole.CFrame = rotCF * m.PoleOffset
			end
			if m.Figure and m.FigOffset and m.Figure.Parent and m.Figure.PrimaryPart then
				local bob = math.sin(t * 2.5 + m.Phase) * 0.85
				m.Figure:PivotTo(rotCF * m.FigOffset * CFrame.new(0, bob, 0))
			end
		end
	end

	-- Rodas-Gigantes (aro vazado girando + cabines sempre em pé!)
	for inst, cache in pairs(ferrisWheels) do
		if not inst.Parent then
			ferrisWheels[inst] = nil
			continue
		end
		local wheelCF = cache.PivotCF * CFrame.Angles(t * 0.35, 0, 0)
		for _, wp in ipairs(cache.WheelParts) do
			if wp.Part.Parent then
				wp.Part.CFrame = wheelCF * wp.Offset
			end
		end
		for _, g in ipairs(cache.Gondolas) do
			if g.Model.Parent and g.Model.PrimaryPart then
				local attachWorld = (wheelCF * CFrame.Angles(g.AngleOffset, 0, 0) * CFrame.new(0, 0, -cache.Radius)).Position
				g.Model:PivotTo(CFrame.new(attachWorld) * cache.RotOnlyY)
			end
		end
	end

	-- Torres de Queda Livre (sobe devagar, suspense no topo, queda acelerada!)
	for inst, cache in pairs(dropTowers) do
		if not inst.Parent or not cache.Gondola.Parent then
			dropTowers[inst] = nil
			continue
		end
		local phase = (t + cache.Seed) % 12
		local hRatio = 0
		if phase < 6.0 then
			local u = phase / 6.0
			hRatio = u * u * (3 - 2 * u)
		elseif phase < 7.8 then
			hRatio = 1
		elseif phase < 9.1 then
			local p = (phase - 7.8) / 1.3
			if p < 0.72 then
				local d = p / 0.72
				hRatio = 1 - d * d * 0.88
			else
				local b = (p - 0.72) / 0.28
				hRatio = 0.12 * (1 - b) * (1 - b)
			end
		else
			hRatio = 0
		end
		cache.Gondola:PivotTo(CFrame.new(0, hRatio * cache.Travel, 0) * cache.StartCF)
	end

	-- Montanhas-Russas & Foguete seguindo o trilho 3D exato
	for inst, cache in pairs(coasters) do
		if not inst.Parent or not cache.Train.Parent then
			coasters[inst] = nil
			continue
		end
		local u = (t * 0.62) % (math.pi * 2)
		local p = cache.Origin * sampleCoasterLocal(u, cache.Rx, cache.Rz, cache.HillH, cache.BaseH)
		local pNext = cache.Origin * sampleCoasterLocal(u + 0.08, cache.Rx, cache.Rz, cache.HillH, cache.BaseH)
		local cf = CFrame.lookAt(p + Vector3.new(0, 1.6, 0), pNext + Vector3.new(0, 1.6, 0))
		if cache.IsRocket then
			cache.Train:PivotTo(cf * CFrame.Angles(0, math.rad(90), 0))
		else
			cache.Train:PivotTo(cf)
		end
	end

	-- Carrinhos Bate-Bate / OVNIs deslizando na pista
	for inst, cache in pairs(bumpers) do
		if not inst.Parent then
			bumpers[inst] = nil
			continue
		end
		for _, car in ipairs(cache.Cars) do
			if car.Model.Parent and car.Model.PrimaryPart then
				local a = t * 0.95 + car.Phase
				local aNext = a + 0.08
				local yOff = if car.IsUFO then (0.55 + math.sin(t * 3 + car.Phase) * 0.25) else -0.35
				local pos = cache.Origin * Vector3.new(math.cos(a) * 6.5, yOff, math.sin(a * 2) * 3.8)
				local nxt = cache.Origin * Vector3.new(math.cos(aNext) * 6.5, yOff, math.sin(aNext * 2) * 3.8)
				local look = CFrame.lookAt(pos, nxt)
				-- Ambos os modelos (Bate-Bate e OVNI) usam Cylinder horizontal como PrimaryPart
				car.Model:PivotTo(look * CFrame.Angles(0, 0, math.rad(90)))
			end
		end
	end

	-- Mascotes (Pets) flutuando suavemente ao lado dos donos
	for inst, petInfo in pairs(pets) do
		if not inst.Parent or not petInfo.Model.PrimaryPart then
			pets[inst] = nil
			continue
		end
		local owner = Players:GetPlayerByUserId(petInfo.OwnerUserId)
		local char = if owner then owner.Character else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hrp then
			local target = hrp.CFrame * CFrame.new(3.0, 1.5 + math.sin(t * 3.2) * 0.45, 2.2)
			if not petInfo.Snapped then
				petInfo.Model:PivotTo(target)
				petInfo.Snapped = true
			else
				local cur = petInfo.Model:GetPivot()
				petInfo.Model:PivotTo(cur:Lerp(target, 0.14))
			end
		end
	end

	-- Mantém o jogador sentado com fluidez total no brinquedo animado
	if activeRide then
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not activeRide.Seat.Parent or not char or not hum or not hrp or hum.Health <= 0 then
			dismountRide()
		else
			hum.Sit = true
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			hrp.CFrame = activeRide.Seat.CFrame * CFrame.new(0, 1.5, 0)
		end
	end
end)

-- ==========================================
-- EFEITOS VISUAIS DE CONSTRUÇÃO E DINHEIRO
-- ==========================================
BuildEffect.OnClientEvent:Connect(function(worldPos: Vector3, color: Color3)
	if typeof(worldPos) ~= "Vector3" then
		return
	end
	local anchor = Instance.new("Part")
	anchor.Name = "BuildBurstFX"
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Position = worldPos
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.Transparency = 1
	anchor.Parent = Workspace

	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color, Color3.fromRGB(255, 235, 110))
	pe.Size = NumberSequence.new(1.1, 0)
	pe.Transparency = NumberSequence.new(0, 1)
	pe.Lifetime = NumberRange.new(0.6, 1.1)
	pe.Speed = NumberRange.new(10, 22)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Acceleration = Vector3.new(0, -18, 0)
	pe.Rate = 0
	pe.Parent = anchor
	pe:Emit(30)

	Debris:AddItem(anchor, 1.6)
end)

CashFeedback.OnClientEvent:Connect(function(amount: number, worldPos: Vector3?)
	if type(amount) ~= "number" then
		return
	end
	local spawnPos = worldPos
	if typeof(spawnPos) ~= "Vector3" then
		local char = Players.LocalPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not hrp then
			return
		end
		spawnPos = hrp.Position
	end

	local anchor = Instance.new("Part")
	anchor.Name = "CashPopupFX"
	anchor.Size = Vector3.new(0.5, 0.5, 0.5)
	anchor.Position = spawnPos + Vector3.new(0, 3.8, 0)
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.Transparency = 1
	anchor.Parent = Workspace

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(4.8, 1.4)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 80
	bb.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = "+" .. NumberFormat.formatCash(amount)
	lbl.TextColor3 = Color3.fromRGB(95, 255, 165)
	lbl.TextStrokeColor3 = Color3.fromRGB(16, 26, 22)
	lbl.TextStrokeTransparency = 0.2
	lbl.TextScaled = true
	lbl.Font = Enum.Font.FredokaOne
	lbl.Parent = bb

	TweenService:Create(anchor, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = anchor.Position + Vector3.new(0, 4.2, 0),
	}):Play()
	TweenService:Create(lbl, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()

	Debris:AddItem(anchor, 1.25)
end)
