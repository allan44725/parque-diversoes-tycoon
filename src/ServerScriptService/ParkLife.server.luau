--!strict
-- ParkLife.server.luau
-- Ciclo Dia/Noite suave (noite azul-estrelada vibrante), postes automáticos e NPCs Visitantes estilizados
-- Nota: animações de brinquedos rodam 100% no cliente em ClientAnimations.client.luau (60 FPS).

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")

-- ==========================================
-- 1. POSTES DE LUZ NA PRAÇA CENTRAL
-- ==========================================
local lampLights: { PointLight } = {}
local lampBulbs: { BasePart } = {}
local lampFolder = Workspace:FindFirstChild("ParkLamps") or Instance.new("Folder")
lampFolder.Name = "ParkLamps"
lampFolder.Parent = Workspace
lampFolder:ClearAllChildren()

for i = 1, 8 do
	local rad = math.rad((i - 1) * 45 + 22.5)
	local x = math.cos(rad) * 29
	local z = math.sin(rad) * 29

	local base = Instance.new("Part")
	base.Name = "LampBase_" .. tostring(i)
	base.Size = Vector3.new(1.4, 1.8, 1.8)
	base.Shape = Enum.PartType.Cylinder
	base.CFrame = CFrame.new(x, 0.9, z) * CFrame.Angles(0, 0, math.rad(90))
	base.Color = Color3.fromRGB(40, 46, 58)
	base.Material = Enum.Material.Metal
	base.Anchored = true
	base.Parent = lampFolder

	local pole = Instance.new("Part")
	pole.Name = "LampPole_" .. tostring(i)
	pole.Size = Vector3.new(10.5, 0.75, 0.75)
	pole.Shape = Enum.PartType.Cylinder
	pole.CFrame = CFrame.new(x, 6.2, z) * CFrame.Angles(0, 0, math.rad(90))
	pole.Color = Color3.fromRGB(48, 56, 70)
	pole.Material = Enum.Material.Metal
	pole.Anchored = true
	pole.Parent = lampFolder

	local bulb = Instance.new("Part")
	bulb.Name = "LampBulb_" .. tostring(i)
	bulb.Size = Vector3.new(2.0, 2.0, 2.0)
	bulb.Shape = Enum.PartType.Ball
	bulb.CFrame = CFrame.new(x, 12.1, z)
	bulb.Color = Color3.fromRGB(255, 240, 175)
	bulb.Material = Enum.Material.SmoothPlastic
	bulb.Anchored = true
	bulb.Parent = lampFolder

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 224, 145)
	light.Range = 32
	light.Brightness = 2.2
	light.Enabled = false
	light.Parent = bulb

	table.insert(lampLights, light)
	table.insert(lampBulbs, bulb)
end

-- ==========================================
-- 2. CICLO DIA/NOITE COM ILUMINAÇÃO SUAVE
-- (1 dia completo ≈ 6 minutos; noite azul-estrelada vibrante)
-- ==========================================
local DAY_AMBIENT = Color3.fromRGB(130, 145, 165)
local DAY_OUTDOOR = Color3.fromRGB(155, 175, 195)
local DAY_ATMO = Color3.fromRGB(190, 224, 255)
local DAY_DECAY = Color3.fromRGB(125, 175, 235)

local SUNSET_AMBIENT = Color3.fromRGB(150, 118, 128)
local SUNSET_OUTDOOR = Color3.fromRGB(195, 140, 120)
local SUNSET_ATMO = Color3.fromRGB(255, 185, 145)
local SUNSET_DECAY = Color3.fromRGB(185, 110, 145)

local NIGHT_AMBIENT = Color3.fromRGB(68, 86, 132)
local NIGHT_OUTDOOR = Color3.fromRGB(78, 102, 155)
local NIGHT_ATMO = Color3.fromRGB(58, 82, 138)
local NIGHT_DECAY = Color3.fromRGB(36, 52, 98)

task.spawn(function()
	while true do
		task.wait(0.25)
		local ct = (Lighting.ClockTime + 0.0167) % 24
		Lighting.ClockTime = ct

		local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
		if ct >= 8 and ct <= 16.5 then
			Lighting.Ambient = DAY_AMBIENT
			Lighting.OutdoorAmbient = DAY_OUTDOOR
			Lighting.Brightness = 2.4
			if atmo then
				atmo.Color = DAY_ATMO
				atmo.Decay = DAY_DECAY
			end
		elseif ct > 16.5 and ct < 19.2 then
			local alpha = (ct - 16.5) / 2.7
			if alpha < 0.5 then
				local k = alpha * 2
				Lighting.Ambient = DAY_AMBIENT:Lerp(SUNSET_AMBIENT, k)
				Lighting.OutdoorAmbient = DAY_OUTDOOR:Lerp(SUNSET_OUTDOOR, k)
				Lighting.Brightness = 2.4 - k * 0.4
				if atmo then
					atmo.Color = DAY_ATMO:Lerp(SUNSET_ATMO, k)
					atmo.Decay = DAY_DECAY:Lerp(SUNSET_DECAY, k)
				end
			else
				local k = (alpha - 0.5) * 2
				Lighting.Ambient = SUNSET_AMBIENT:Lerp(NIGHT_AMBIENT, k)
				Lighting.OutdoorAmbient = SUNSET_OUTDOOR:Lerp(NIGHT_OUTDOOR, k)
				Lighting.Brightness = 2.0 - k * 0.55
				if atmo then
					atmo.Color = SUNSET_ATMO:Lerp(NIGHT_ATMO, k)
					atmo.Decay = SUNSET_DECAY:Lerp(NIGHT_DECAY, k)
				end
			end
		elseif ct >= 5.2 and ct < 8 then
			local k = (ct - 5.2) / 2.8
			Lighting.Ambient = NIGHT_AMBIENT:Lerp(DAY_AMBIENT, k)
			Lighting.OutdoorAmbient = NIGHT_OUTDOOR:Lerp(DAY_OUTDOOR, k)
			Lighting.Brightness = 1.45 + k * 0.95
			if atmo then
				atmo.Color = NIGHT_ATMO:Lerp(DAY_ATMO, k)
				atmo.Decay = NIGHT_DECAY:Lerp(DAY_DECAY, k)
			end
		else
			-- Noite azul vibrante iluminada (nunca escura/marrom)
			Lighting.Ambient = NIGHT_AMBIENT
			Lighting.OutdoorAmbient = NIGHT_OUTDOOR
			Lighting.Brightness = 1.45
			if atmo then
				atmo.Color = NIGHT_ATMO
				atmo.Decay = NIGHT_DECAY
			end
		end

		local isNight = ct >= 17.8 or ct <= 6.2
		for i, light in ipairs(lampLights) do
			light.Enabled = isNight
			lampBulbs[i].Material = if isNight then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
end)

-- ==========================================
-- 3. NPCS VISITANTES ESTILIZADOS (máx 3 por parque)
-- ==========================================
local SHIRT_COLORS = {
	Color3.fromRGB(52, 152, 219),
	Color3.fromRGB(231, 76, 60),
	Color3.fromRGB(46, 204, 113),
	Color3.fromRGB(155, 89, 182),
	Color3.fromRGB(241, 196, 15),
	Color3.fromRGB(255, 121, 198),
}
local SKIN_COLORS = {
	Color3.fromRGB(255, 224, 189),
	Color3.fromRGB(235, 190, 145),
	Color3.fromRGB(198, 134, 66),
	Color3.fromRGB(141, 85, 36),
}
local EMOJIS = { "😄", "🎡", "🍿", "🎢", "⭐" }

local visitorsFolder = Workspace:FindFirstChild("ParkVisitors") or Instance.new("Folder")
visitorsFolder.Name = "ParkVisitors"
visitorsFolder.Parent = Workspace
visitorsFolder:ClearAllChildren()

local activePerPlot: { [string]: number } = {}

local function makeVisitorPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function spawnVisitor(plotName: string, startPos: Vector3, targetPos: Vector3)
	if (activePerPlot[plotName] or 0) >= 3 then
		return
	end
	activePerPlot[plotName] = (activePerPlot[plotName] or 0) + 1

	local npc = Instance.new("Model")
	npc.Name = "VisitorNPC"
	npc.Parent = visitorsFolder

	local spawnPos = Vector3.new(startPos.X + math.random(-3, 3), 2.8, startPos.Z)
	local destPos = Vector3.new(targetPos.X + math.random(-5, 5), 2.8, targetPos.Z + math.random(-5, 5))
	local lookCF = CFrame.lookAt(spawnPos, Vector3.new(destPos.X, spawnPos.Y, destPos.Z))

	local shirt = SHIRT_COLORS[math.random(1, #SHIRT_COLORS)]
	local skin = SKIN_COLORS[math.random(1, #SKIN_COLORS)]

	local torso = makeVisitorPart(npc, "Torso", Vector3.new(1.35, 1.55, 0.85), lookCF, shirt)
	npc.PrimaryPart = torso

	local head = makeVisitorPart(npc, "Head", Vector3.new(1.2, 1.2, 1.2), lookCF * CFrame.new(0, 1.45, 0), skin, Enum.PartType.Ball)
	local capCol = SHIRT_COLORS[math.random(1, #SHIRT_COLORS)]
	makeVisitorPart(npc, "CapTop", Vector3.new(0.45, 1.28, 1.28), lookCF * CFrame.new(0, 1.88, 0) * CFrame.Angles(0, 0, math.rad(90)), capCol, Enum.PartType.Cylinder)
	makeVisitorPart(npc, "CapBrim", Vector3.new(0.95, 0.16, 0.55), lookCF * CFrame.new(0, 1.72, -0.68), capCol)
	for _, sx in ipairs({ -0.35, 0.35 }) do
		makeVisitorPart(npc, "Leg", Vector3.new(1.35, 0.5, 0.5), lookCF * CFrame.new(sx, -1.42, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(48, 56, 74), Enum.PartType.Cylinder)
	end
	for _, sx in ipairs({ -0.92, 0.92 }) do
		makeVisitorPart(npc, "Arm", Vector3.new(1.2, 0.42, 0.42), lookCF * CFrame.new(sx, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)), shirt, Enum.PartType.Cylinder)
	end

	-- Balão colorido opcional para dar charme de parque!
	if math.random(1, 2) == 1 then
		local bCol = SHIRT_COLORS[math.random(1, #SHIRT_COLORS)]
		makeVisitorPart(npc, "String", Vector3.new(0.08, 2.2, 0.08), lookCF * CFrame.new(1.0, 1.4, 0), Color3.fromRGB(240, 240, 240))
		makeVisitorPart(npc, "Balloon", Vector3.new(1.1, 1.3, 1.1), lookCF * CFrame.new(1.0, 3.0, 0), bCol, Enum.PartType.Ball)
	end

	-- Emoji discreto (NÃO AlwaysOnTop, alcance curto!)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(1.3, 1.3)
	bb.StudsOffset = Vector3.new(0, 1.6, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 22
	bb.Parent = head

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = EMOJIS[math.random(1, #EMOJIS)]
	lbl.TextScaled = true
	lbl.Parent = bb

	local dist = (destPos - spawnPos).Magnitude
	local duration = math.clamp(dist / 9, 2.5, 9)
	local targetCF = CFrame.lookAt(destPos, destPos + (destPos - spawnPos).Unit)

	-- Anima o PrimaryPart via CFrameValue para mover todas as partes juntas
	local cfVal = Instance.new("CFrameValue")
	cfVal.Value = lookCF
	cfVal.Parent = npc
	local conn = cfVal.Changed:Connect(function(newCF)
		if npc.Parent then
			npc:PivotTo(newCF)
		end
	end)

	local tween = TweenService:Create(cfVal, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
		Value = targetCF,
	})
	tween:Play()

	task.delay(duration + 2.2, function()
		conn:Disconnect()
		if npc.Parent then
			npc:Destroy()
		end
		activePerPlot[plotName] = math.max(0, (activePerPlot[plotName] or 1) - 1)
	end)
end

task.spawn(function()
	while true do
		task.wait(4.5)
		local plotsFolder = Workspace:FindFirstChild("TycoonPlots")
		if not plotsFolder then
			continue
		end

		for _, plotModel in ipairs(plotsFolder:GetChildren()) do
			local ownerId = plotModel:GetAttribute("OwnerUserId")
			if type(ownerId) == "number" and ownerId > 0 then
				local builds = plotModel:FindFirstChild("Builds")
				local arch = plotModel:FindFirstChild("ArchSign") :: BasePart?
				if builds and arch then
					local builtList = builds:GetChildren()
					if #builtList > 0 then
						local chosen = builtList[math.random(1, #builtList)]
						local part = chosen:FindFirstChildOfClass("Part") or chosen:FindFirstChildOfClass("WedgePart")
						if part then
							spawnVisitor(plotModel.Name, arch.Position, part.Position)
						end
					end
				end
			end
		end
	end
end)
