--!strict
-- ClientAnimations.client.luau
-- Animações 100% client-side (60 FPS) via CollectionService, resistentes à replicação assíncrona:
-- Carrossel (6 montarias), Roda-Gigante (8 cabines), Queda Livre, Montanha-Russa (parque inteiro),
-- Bate-Bate (4 carrinhos), Pets, pausa automática em manutenção, filtro de sabotagem e susto HauntedFX.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NumberFormat = require(Shared:WaitForChild("NumberFormat"))
local CoasterTrack = require(Shared:WaitForChild("CoasterTrack"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local BuildEffect = Remotes:WaitForChild("BuildEffect") :: RemoteEvent
local CashFeedback = Remotes:WaitForChild("CashFeedback") :: RemoteEvent
local RideState = Remotes:WaitForChild("RideState") :: RemoteEvent
local ExitRide = Remotes:WaitForChild("ExitRide") :: RemoteEvent
local HauntedFX = Remotes:WaitForChild("HauntedFX") :: RemoteEvent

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

-- Aguarda estabilização curta para evitar mover um Model antes de todas as peças replicarem
local function waitForStableChildren(container: Instance, maxWait: number)
	local deadline = os.clock() + maxWait
	local lastCount = #container:GetDescendants()
	local stableSince = os.clock()
	while os.clock() < deadline and container.Parent do
		task.wait(0.08)
		local count = #container:GetDescendants()
		if count ~= lastCount then
			lastCount = count
			stableSince = os.clock()
		elseif (os.clock() - stableSince) >= 0.22 then
			break
		end
	end
end

local function isUnderMaintenance(inst: Instance): boolean
	local cur: Instance? = inst
	while cur and cur.Name ~= "TycoonPlots" do
		if cur:GetAttribute("InMaintenance") == true then
			return true
		end
		cur = cur.Parent
	end
	return false
end

-- ==========================================
-- CACHES DE ANIMAÇÃO POR INSTÂNCIA
-- ==========================================
type CarouselCache = {
	PivotCF: CFrame,
	RoofParts: { { Part: BasePart, Offset: CFrame } },
	Mounts: { { Pole: BasePart?, PoleOffset: CFrame?, Figure: Model?, FigOffset: CFrame?, Phase: number } },
	Conns: { RBXScriptConnection },
}
type FerrisCache = {
	PivotCF: CFrame,
	RotOnlyY: CFrame,
	Radius: number,
	WheelParts: { { Part: BasePart, Offset: CFrame } },
	Gondolas: { { Model: Model, AngleOffset: number } },
	Conns: { RBXScriptConnection },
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

local function cleanupCache(cache: { [Instance]: any }, inst: Instance)
	local entry = cache[inst]
	if entry and entry.Conns then
		for _, conn in ipairs(entry.Conns) do
			conn:Disconnect()
		end
	end
	cache[inst] = nil
end

local function registerCarousel(inst: Instance)
	if not inst:IsA("Model") or carousels[inst] then
		return
	end
	local pivot = inst:WaitForChild("Pivot", 10) :: BasePart?
	local spinGroup = inst:WaitForChild("SpinGroup", 10)
	local roof = if spinGroup then spinGroup:WaitForChild("Roof", 10) else nil
	if not pivot or not spinGroup or not roof or not inst.Parent then
		return
	end
	local pivotCF = pivot.CFrame
	local seenRoof: { [Instance]: boolean } = {}
	local cache: CarouselCache = {
		PivotCF = pivotCF,
		RoofParts = {},
		Mounts = {},
		Conns = {},
	}
	carousels[inst] = cache

	local function addRoofPart(d: Instance)
		if d:IsA("BasePart") and not seenRoof[d] then
			seenRoof[d] = true
			table.insert(cache.RoofParts, { Part = d, Offset = pivotCF:ToObjectSpace(d.CFrame) })
		end
	end
	for _, d in ipairs(roof:GetDescendants()) do
		addRoofPart(d)
	end
	table.insert(cache.Conns, roof.DescendantAdded:Connect(addRoofPart))

	local expectedMounts = (inst:GetAttribute("ExpectedMounts") :: number?) or 6
	for i = 1, expectedMounts do
		task.spawn(function()
			local mount = spinGroup:WaitForChild("Mount_" .. tostring(i), 10)
			if not mount or not inst.Parent or carousels[inst] ~= cache then
				return
			end
			local pole = mount:WaitForChild("Pole", 10) :: BasePart?
			local fig = mount:WaitForChild("Figure", 10) :: Model?
			local body = if fig then fig:WaitForChild("Body", 10) :: BasePart? else nil
			if fig then
				fig:WaitForChild("RideSeat", 10)
				waitForStableChildren(fig, 0.9)
				if body and not fig.PrimaryPart then
					fig.PrimaryPart = body
				end
			end
			if not inst.Parent or carousels[inst] ~= cache then
				return
			end
			table.insert(cache.Mounts, {
				Pole = pole,
				PoleOffset = if pole then pivotCF:ToObjectSpace(pole.CFrame) else nil,
				Figure = fig,
				FigOffset = if fig and body then pivotCF:ToObjectSpace(body.CFrame) else nil,
				Phase = (i - 1) * math.pi,
			})
		end)
	end
end

local function registerFerrisWheel(inst: Instance)
	if not inst:IsA("Model") or ferrisWheels[inst] then
		return
	end
	local pivot = inst:WaitForChild("Pivot", 10) :: BasePart?
	local wheelGroup = inst:WaitForChild("WheelGroup", 10)
	if not pivot or not wheelGroup or not inst.Parent then
		return
	end
	local pivotCF = pivot.CFrame
	local seenParts: { [Instance]: boolean } = {}
	local seenGondolas: { [Instance]: boolean } = {}
	local cache: FerrisCache = {
		PivotCF = pivotCF,
		RotOnlyY = pivotCF - pivotCF.Position,
		Radius = (inst:GetAttribute("Radius") :: number?) or 12.8,
		WheelParts = {},
		Gondolas = {},
		Conns = {},
	}
	ferrisWheels[inst] = cache

	local function addWheelPart(child: Instance)
		if child:IsA("BasePart") and not seenParts[child] then
			seenParts[child] = true
			table.insert(cache.WheelParts, { Part = child, Offset = pivotCF:ToObjectSpace(child.CFrame) })
		end
	end

	local function addGondola(child: Instance)
		if not child:IsA("Model") or string.sub(child.Name, 1, 8) ~= "Gondola_" or seenGondolas[child] then
			return
		end
		seenGondolas[child] = true
		task.spawn(function()
			local hanger = child:WaitForChild("Hanger", 10) :: BasePart?
			child:WaitForChild("RideSeat", 10)
			waitForStableChildren(child, 0.9)
			if not child.Parent or not inst.Parent or ferrisWheels[inst] ~= cache then
				return
			end
			if hanger and not child.PrimaryPart then
				child.PrimaryPart = hanger
			end
			local aOff = child:GetAttribute("AngleOffset")
			if type(aOff) ~= "number" then
				local idxNum = tonumber(string.sub(child.Name, 9)) or 1
				aOff = ((idxNum - 1) / 8) * math.pi * 2
			end
			if child.PrimaryPart then
				table.insert(cache.Gondolas, { Model = child, AngleOffset = aOff })
			end
		end)
	end

	for _, child in ipairs(wheelGroup:GetChildren()) do
		if child:IsA("BasePart") then
			addWheelPart(child)
		elseif child:IsA("Model") then
			addGondola(child)
		end
	end

	table.insert(cache.Conns, wheelGroup.ChildAdded:Connect(function(child)
		if child:IsA("BasePart") then
			addWheelPart(child)
		elseif child:IsA("Model") then
			addGondola(child)
		end
	end))

	local expectedGondolas = (inst:GetAttribute("ExpectedGondolas") :: number?) or 8
	for i = 1, expectedGondolas do
		task.spawn(function()
			local g = wheelGroup:WaitForChild("Gondola_" .. tostring(i), 10)
			if g then
				addGondola(g)
			end
		end)
	end
end

local function registerDropTower(inst: Instance)
	if not inst:IsA("Model") or dropTowers[inst] then
		return
	end
	local gondola = inst:WaitForChild("Gondola", 10) :: Model?
	if not gondola then
		return
	end
	local ring = gondola:WaitForChild("Ring", 10) :: BasePart?
	waitForStableChildren(gondola, 0.9)
	if ring and not gondola.PrimaryPart then
		gondola.PrimaryPart = ring
	end
	if not gondola.PrimaryPart or not inst.Parent then
		return
	end
	local minY = (inst:GetAttribute("MinY") :: number?) or 3.2
	local maxY = (inst:GetAttribute("MaxY") :: number?) or 30.8
	dropTowers[inst] = {
		Gondola = gondola,
		StartCF = gondola:GetPivot(),
		Travel = math.max(4, maxY - minY),
		Seed = math.random() * 6,
	}
end

local function registerCoaster(inst: Instance)
	if not inst:IsA("Model") or coasters[inst] then
		return
	end
	local pivot = inst:WaitForChild("Pivot", 10) :: BasePart?
	local train = inst:WaitForChild("CoasterTrain", 10) :: Model?
	if not pivot or not train then
		return
	end
	local core = train:WaitForChild("Core", 10) :: BasePart?
	train:WaitForChild("RideSeat", 10)
	waitForStableChildren(train, 1.0)
	if core and not train.PrimaryPart then
		train.PrimaryPart = core
	end
	if not train.PrimaryPart or not inst.Parent then
		return
	end
	coasters[inst] = {
		Origin = pivot.CFrame,
		Train = train,
	}
end

local function registerBumper(inst: Instance)
	if not inst:IsA("Model") or bumpers[inst] then
		return
	end
	local pivot = inst:WaitForChild("Pivot", 10) :: BasePart?
	local carsFolder = inst:WaitForChild("CarsFolder", 10)
	if not pivot or not carsFolder or not inst.Parent then
		return
	end
	local cache: BumperCache = { Origin = pivot.CFrame, Cars = {} }
	bumpers[inst] = cache

	for i = 1, 4 do
		task.spawn(function()
			local car = carsFolder:WaitForChild("Car_" .. tostring(i), 10) :: Model?
			if not car or not inst.Parent or bumpers[inst] ~= cache then
				return
			end
			car:WaitForChild("RideSeat", 10)
			waitForStableChildren(car, 0.8)
			local primary = (car:FindFirstChild("Disc") or car:FindFirstChild("Bumper") or car.PrimaryPart) :: BasePart?
			if primary and not car.PrimaryPart then
				car.PrimaryPart = primary
			end
			if car.PrimaryPart and bumpers[inst] == cache then
				table.insert(cache.Cars, {
					Model = car,
					Phase = (i - 1) * (math.pi / 2),
					IsUFO = car:FindFirstChild("Disc") ~= nil,
				})
			end
		end)
	end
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
		cleanupCache(cache, inst)
	end)
end

hookTag("Anim_Carousel", registerCarousel, carousels)
hookTag("Anim_FerrisWheel", registerFerrisWheel, ferrisWheels)
hookTag("Anim_DropTower", registerDropTower, dropTowers)
hookTag("Anim_RollerCoaster", registerCoaster, coasters)
hookTag("Anim_BumperCars", registerBumper, bumpers)
hookTag("Anim_Pet", registerPet, pets)

-- ==========================================
-- FILTRO CLIENT-SIDE DE SABOTAGEM (só aparece em parques de OUTROS jogadores!)
-- ==========================================
local function getPlotModelFor(inst: Instance): Model?
	local cur: Instance? = inst.Parent
	while cur do
		if cur:IsA("Model") and cur.Parent and cur.Parent.Name == "TycoonPlots" then
			return cur
		end
		cur = cur.Parent
	end
	return nil
end

local function updateSabotagePrompt(prompt: ProximityPrompt)
	local plotModel = getPlotModelFor(prompt)
	local ownerId = if plotModel then plotModel:GetAttribute("OwnerUserId") else 0
	local attraction = prompt:FindFirstAncestorOfClass("Model")
	local inMaint = attraction ~= nil and attraction:GetAttribute("InMaintenance") == true
	prompt.Enabled = (type(ownerId) == "number")
		and (ownerId > 0)
		and (ownerId ~= localPlayer.UserId)
		and (not inMaint)
end

task.spawn(function()
	local plotsFolder = Workspace:WaitForChild("TycoonPlots", 15)
	if not plotsFolder then
		return
	end
	plotsFolder.DescendantAdded:Connect(function(desc)
		if desc:IsA("ProximityPrompt") and desc.Name == "SabotagePrompt" then
			updateSabotagePrompt(desc)
		end
	end)
	while true do
		for _, desc in ipairs(plotsFolder:GetDescendants()) do
			if desc:IsA("ProximityPrompt") and desc.Name == "SabotagePrompt" then
				updateSabotagePrompt(desc)
			end
		end
		task.wait(1.0)
	end
end)

-- ==========================================
-- LOOP PRINCIPAL 60 FPS (RenderStepped)
-- ==========================================
RunService.RenderStepped:Connect(function()
	local t = os.clock()

	-- Carrosséis (teto + todas as 6 hastes + cavalos/capivaras subindo e descendo!)
	for inst, cache in pairs(carousels) do
		if not inst.Parent then
			cleanupCache(carousels, inst)
			continue
		end
		if inst:GetAttribute("InMaintenance") == true then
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
				m.Figure:PivotTo(rotCF * CFrame.new(0, bob, 0) * m.FigOffset)
			end
		end
	end

	-- Rodas-Gigantes (aro vazado girando + todas as 8 cabines sempre em pé!)
	for inst, cache in pairs(ferrisWheels) do
		if not inst.Parent then
			cleanupCache(ferrisWheels, inst)
			continue
		end
		if inst:GetAttribute("InMaintenance") == true then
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
		if inst:GetAttribute("InMaintenance") == true then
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

	-- Montanhas-Russas & Foguete percorrendo o parque inteiro via CoasterTrack compartilhado
	for inst, cache in pairs(coasters) do
		if not inst.Parent or not cache.Train.Parent then
			coasters[inst] = nil
			continue
		end
		if inst:GetAttribute("InMaintenance") == true then
			continue
		end
		local u = (t * 0.32) % (math.pi * 2)
		local p = cache.Origin * CoasterTrack.sample(u)
		local pNext = cache.Origin * CoasterTrack.sample(u + 0.02)
		local cf = CFrame.lookAt(p + Vector3.new(0, 1.5, 0), pNext + Vector3.new(0, 1.5, 0))
		cache.Train:PivotTo(cf)
	end

	-- Carrinhos Bate-Bate / OVNIs deslizando na pista
	for inst, cache in pairs(bumpers) do
		if not inst.Parent then
			bumpers[inst] = nil
			continue
		end
		if inst:GetAttribute("InMaintenance") == true then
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

	-- Mantém o jogador sentado com fluidez total (ou desembarca se o brinquedo entrar em manutenção!)
	if activeRide then
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if
			not activeRide.Seat.Parent
			or isUnderMaintenance(activeRide.Seat)
			or not char
			or not hum
			or not hrp
			or hum.Health <= 0
		then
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
-- EFEITOS DE SUSTO (Casa do Terror)
-- ==========================================
HauntedFX.OnClientEvent:Connect(function()
	local s1 = Instance.new("Sound")
	s1.Name = "HauntedJumpSound"
	s1.SoundId = "rbxassetid://9118828562"
	s1.Volume = 1.15
	s1.Parent = SoundService
	s1:Play()
	Debris:AddItem(s1, 5)

	local s2 = Instance.new("Sound")
	s2.Name = "HauntedEerieLayer"
	s2.SoundId = "rbxassetid://9120386436"
	s2.Volume = 0.8
	s2.Parent = SoundService
	s2:Play()
	Debris:AddItem(s2, 5)

	local gui = Instance.new("ScreenGui")
	gui.Name = "HauntedScareFX"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.fromRGB(36, 12, 58)
	flash.BackgroundTransparency = 0.38
	flash.BorderSizePixel = 0
	flash.Parent = gui

	local lbl = Instance.new("TextLabel")
	lbl.AnchorPoint = Vector2.new(0.5, 0.5)
	lbl.Position = UDim2.fromScale(0.5, 0.45)
	lbl.Size = UDim2.fromScale(0.65, 0.25)
	lbl.BackgroundTransparency = 1
	lbl.Text = "👻 BOO!!"
	lbl.TextColor3 = Color3.fromRGB(220, 255, 240)
	lbl.TextStrokeColor3 = Color3.fromRGB(95, 20, 145)
	lbl.TextStrokeTransparency = 0.1
	lbl.TextScaled = true
	lbl.Font = Enum.Font.FredokaOne
	lbl.Parent = flash

	local sc = Instance.new("UIScale")
	sc.Scale = 0.4
	sc.Parent = lbl
	TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.15 }):Play()

	task.delay(0.42, function()
		if flash.Parent then
			TweenService:Create(flash, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				BackgroundTransparency = 1,
			}):Play()
			TweenService:Create(lbl, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				TextTransparency = 1,
				TextStrokeTransparency = 1,
			}):Play()
		end
	end)
	Debris:AddItem(gui, 1.05)

	-- Tremor rápido de câmera
	task.spawn(function()
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if not hum then
			return
		end
		local stopAt = os.clock() + 0.45
		while os.clock() < stopAt and hum.Parent do
			hum.CameraOffset = Vector3.new(
				(math.random() - 0.5) * 1.1,
				(math.random() - 0.5) * 0.9,
				0
			)
			task.wait(0.03)
		end
		if hum.Parent then
			hum.CameraOffset = Vector3.zero
		end
	end)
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
