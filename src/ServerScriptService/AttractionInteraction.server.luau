--!strict
-- AttractionInteraction.server.luau
-- Gerencia todas as interações via ProximityPrompt nas atrações:
-- Ride (andar nos brinquedos), Tool (Pipoca / Algodão-Doce), BonusTicket,
-- HauntedScare (susto + fantasmas e zumbis saindo da casa), CastleFireworks (fogos altos)
-- e Sabotage (coloca atração de outro jogador em manutenção por 30s).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TycoonConfig = require(Shared:WaitForChild("TycoonConfig"))
local NumberFormat = require(Shared:WaitForChild("NumberFormat"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local StateSync = require(script.Parent:WaitForChild("StateSync"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent
local CashFeedback = Remotes:WaitForChild("CashFeedback") :: RemoteEvent
local BuildEffect = Remotes:WaitForChild("BuildEffect") :: RemoteEvent
local RideState = Remotes:WaitForChild("RideState") :: RemoteEvent
local ExitRide = Remotes:WaitForChild("ExitRide") :: RemoteEvent
local HauntedFX = Remotes:WaitForChild("HauntedFX") :: RemoteEvent

local cooldowns: { [string]: number } = {}
local seatRoundRobin: { [Instance]: number } = {}
local activeRiders: { [number]: boolean } = {}

local function checkCooldown(player: Player, key: string, seconds: number): (boolean, number)
	local fullKey = tostring(player.UserId) .. "_" .. key
	local now = os.clock()
	local last = cooldowns[fullKey] or 0
	if last > 0 and (now - last) < seconds then
		return false, math.ceil(seconds - (now - last))
	end
	cooldowns[fullKey] = now
	return true, 0
end

local function getPlotModel(inst: Instance): Model?
	local cur: Instance? = inst.Parent
	while cur do
		if cur:IsA("Model") and cur.Parent and cur.Parent.Name == "TycoonPlots" then
			return cur
		end
		cur = cur.Parent
	end
	return nil
end

local function makeFXPart(
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	parent: Instance,
	shape: Enum.PartType?,
	material: Enum.Material?,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function makeToolPart(name: string, size: Vector3, color: Color3, shape: Enum.PartType?, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.CanCollide = false
	p.Massless = true
	return p
end

local function weldTo(handle: BasePart, part: BasePart, offset: CFrame)
	part.CFrame = handle.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = handle
	w.Part1 = part
	w.Parent = handle
end

local function giveSnackTool(player: Player, toolKind: string)
	local backpack = player:FindFirstChildOfClass("Backpack")
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not backpack or not char or not hum then
		return
	end

	local toolName = if toolKind == "Popcorn" then "Balde de Pipoca" else "Algodão-Doce"
	local existing = backpack:FindFirstChild(toolName) or char:FindFirstChild(toolName)
	if existing and existing:IsA("Tool") then
		hum:EquipTool(existing)
		NotifyPlayer:FireClient(player, "Você já está com seu " .. toolName .. "!", "info")
		return
	end

	local tool = Instance.new("Tool")
	tool.Name = toolName
	tool.CanBeDropped = false
	tool.RequiresHandle = true

	local handle: Part
	if toolKind == "Popcorn" then
		handle = makeToolPart("Handle", Vector3.new(0.95, 1.1, 0.95), Color3.fromRGB(220, 48, 48), Enum.PartType.Cylinder)
		handle.Parent = tool
		local rim = makeToolPart("Rim", Vector3.new(0.2, 1.05, 1.05), Color3.fromRGB(255, 250, 245), Enum.PartType.Cylinder)
		rim.Parent = tool
		weldTo(handle, rim, CFrame.new(0.45, 0, 0))
		for _, off in ipairs({ Vector3.new(0.65, 0.15, 0), Vector3.new(0.65, -0.18, 0.2), Vector3.new(0.65, -0.1, -0.22), Vector3.new(0.8, 0, 0) }) do
			local k = makeToolPart("PopcornBall", Vector3.new(0.48, 0.48, 0.48), Color3.fromRGB(255, 240, 150), Enum.PartType.Ball)
			k.Parent = tool
			weldTo(handle, k, CFrame.new(off))
		end
		tool.Grip = CFrame.new(-0.1, 0, 0) * CFrame.Angles(0, 0, math.rad(-90))
	else
		handle = makeToolPart("Handle", Vector3.new(1.5, 0.22, 0.22), Color3.fromRGB(252, 248, 240), Enum.PartType.Cylinder)
		handle.Parent = tool
		for _, cf in ipairs({
			{ Vector3.new(0.85, 0, 0), 1.05, Color3.fromRGB(255, 150, 220) },
			{ Vector3.new(0.75, 0.25, 0.2), 0.78, Color3.fromRGB(160, 225, 255) },
			{ Vector3.new(0.95, -0.2, -0.15), 0.75, Color3.fromRGB(255, 195, 235) },
		}) do
			local fluff = makeToolPart("Fluff", Vector3.new(cf[2], cf[2], cf[2]), cf[3], Enum.PartType.Ball)
			fluff.Parent = tool
			weldTo(handle, fluff, CFrame.new(cf[1]))
		end
		tool.Grip = CFrame.new(-0.35, 0, 0) * CFrame.Angles(0, 0, math.rad(-90))
	end

	tool.Parent = backpack
	hum:EquipTool(tool)

	-- Pequeno bônus divertido por 10s
	if toolKind == "Popcorn" then
		local baseSpeed = hum.WalkSpeed
		hum.WalkSpeed = math.max(baseSpeed, baseSpeed + 5)
		NotifyPlayer:FireClient(player, "🍿 Pipoca quentinha! +5 Velocidade por 10s!", "success")
		task.delay(10, function()
			if hum.Parent then
				local data = DataManager.getData(player)
				hum.WalkSpeed = if data and data.Upgrades["SpeedBoost"] then 28 else 16
			end
		end)
	else
		local oldJump = hum.JumpHeight
		hum.UseJumpPower = false
		hum.JumpHeight = 11
		NotifyPlayer:FireClient(player, "🍭 Algodão-doce mágico! Super pulo por 10s!", "success")
		task.delay(10, function()
			if hum.Parent then
				hum.JumpHeight = oldJump
			end
		end)
	end
end

-- Show de fogos de artifício de grande altitude sobre o Castelo Mágico (Y = 95..125)
local function launchCastleFireworks(originPos: Vector3)
	local colors = {
		Color3.fromRGB(255, 85, 85),
		Color3.fromRGB(85, 225, 255),
		Color3.fromRGB(255, 220, 75),
		Color3.fromRGB(190, 105, 255),
		Color3.fromRGB(95, 255, 155),
		Color3.fromRGB(255, 130, 210),
		Color3.fromRGB(255, 160, 50),
		Color3.fromRGB(120, 195, 255),
	}
	for i = 1, 8 do
		task.delay((i - 1) * 0.28, function()
			local col = colors[i]
			local startPos = originPos + Vector3.new(math.random(-14, 14), 37, math.random(-8, 8))
			local targetY = math.random(95, 125)
			local endPos = Vector3.new(
				startPos.X + math.random(-10, 10),
				originPos.Y + targetY - 1,
				startPos.Z + math.random(-10, 10)
			)

			local rocket = Instance.new("Part")
			rocket.Name = "FireworkRocket"
			rocket.Size = Vector3.new(1.0, 1.0, 1.0)
			rocket.Shape = Enum.PartType.Ball
			rocket.Material = Enum.Material.Neon
			rocket.Color = col
			rocket.Position = startPos
			rocket.Anchored = true
			rocket.CanCollide = false
			rocket.Parent = Workspace

			-- Trilha de faíscas na subida
			local trail = Instance.new("ParticleEmitter")
			trail.Color = ColorSequence.new(Color3.fromRGB(255, 240, 165), col)
			trail.Size = NumberSequence.new(0.7, 0)
			trail.Transparency = NumberSequence.new(0.1, 1)
			trail.Lifetime = NumberRange.new(0.25, 0.5)
			trail.Speed = NumberRange.new(2, 6)
			trail.Rate = 45
			trail.Parent = rocket

			local tw = TweenService:Create(rocket, TweenInfo.new(1.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = endPos,
			})
			tw:Play()
			tw.Completed:Wait()

			trail.Enabled = false

			-- Estouro sonoro 3D
			local boom = Instance.new("Sound")
			boom.SoundId = "rbxassetid://12222084"
			boom.Volume = 0.75
			boom.PlaybackSpeed = 0.85 + math.random() * 0.3
			boom.RollOffMaxDistance = 160
			boom.Parent = rocket
			boom:Play()

			-- Clarão luminoso no céu
			local flash = Instance.new("PointLight")
			flash.Color = col
			flash.Range = 50
			flash.Brightness = 4.5
			flash.Parent = rocket
			TweenService:Create(flash, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Brightness = 0,
			}):Play()

			-- Explosão gigante de partículas
			local pe = Instance.new("ParticleEmitter")
			pe.Color = ColorSequence.new(col, Color3.fromRGB(255, 255, 255))
			pe.Size = NumberSequence.new(2.0, 0)
			pe.Transparency = NumberSequence.new(0, 1)
			pe.Lifetime = NumberRange.new(1.1, 1.8)
			pe.Speed = NumberRange.new(24, 48)
			pe.SpreadAngle = Vector2.new(180, 180)
			pe.Acceleration = Vector3.new(0, -16, 0)
			pe.Rate = 0
			pe.Parent = rocket
			rocket.Transparency = 1
			pe:Emit(85)

			Debris:AddItem(rocket, 2.5)
		end)
	end
end

-- Spawna um fantasma 3D translúcido saindo da porta da Casa do Terror
local function spawnHauntedGhost(doorCF: CFrame, index: number, fxParent: Instance)
	local ghost = Instance.new("Model")
	ghost.Name = "Ghost_" .. tostring(index)
	ghost.Parent = fxParent

	local xStart = (index - 2) * 1.4
	local startCF = doorCF * CFrame.new(xStart, 0.2, 0.4) * CFrame.Angles(0, math.pi, 0)
	local ghostCol = if index == 2 then Color3.fromRGB(165, 255, 240) else Color3.fromRGB(220, 200, 255)

	local body = makeFXPart(
		"Body",
		Vector3.new(2.4, 2.1, 2.1),
		startCF * CFrame.Angles(0, 0, math.rad(90)),
		ghostCol,
		ghost,
		Enum.PartType.Cylinder,
		Enum.Material.ForceField,
		0.22
	)
	ghost.PrimaryPart = body

	makeFXPart(
		"Head",
		Vector3.new(2.15, 2.15, 2.15),
		startCF * CFrame.new(0, 1.2, 0),
		ghostCol,
		ghost,
		Enum.PartType.Ball,
		Enum.Material.Neon,
		0.32
	)
	makeFXPart(
		"Skirt",
		Vector3.new(0.75, 2.55, 2.55),
		startCF * CFrame.new(0, -1.0, 0) * CFrame.Angles(0, 0, math.rad(90)),
		ghostCol,
		ghost,
		Enum.PartType.Cylinder,
		Enum.Material.Neon,
		0.45
	)
	for _, ex in ipairs({ -0.45, 0.45 }) do
		makeFXPart(
			"Eye",
			Vector3.new(0.36, 0.42, 0.28),
			startCF * CFrame.new(ex, 1.28, -0.95),
			Color3.fromRGB(20, 10, 35),
			ghost,
			Enum.PartType.Ball,
			Enum.Material.Neon,
			0.05
		)
	end
	makeFXPart(
		"Mouth",
		Vector3.new(0.55, 0.72, 0.26),
		startCF * CFrame.new(0, 0.78, -0.96),
		Color3.fromRGB(30, 12, 50),
		ghost,
		Enum.PartType.Ball,
		Enum.Material.SmoothPlastic,
		0.1
	)
	local gl = Instance.new("PointLight")
	gl.Color = ghostCol
	gl.Range = 14
	gl.Brightness = 1.6
	gl.Parent = body

	Debris:AddItem(ghost, 8.8)

	task.spawn(function()
		local spreadX = (index - 2) * 5.2
		local dur = 8.0
		local elapsed = 0
		while elapsed < dur and ghost.Parent do
			local dt = RunService.Heartbeat:Wait()
			elapsed += dt
			local p = math.clamp(elapsed / dur, 0, 1)
			local distZ = 0.4 + p * 18.0
			local swayX = xStart + (spreadX - xStart) * math.min(p * 1.4, 1) + math.sin(elapsed * 2.8 + index * 2.0) * 2.4
			local hoverY = 0.2 + math.sin(elapsed * 3.6 + index) * 0.85 + p * 4.5
			local targetPos = (doorCF * CFrame.new(swayX, hoverY, distZ)).Position
			local nextPos = (doorCF * CFrame.new(
				xStart + (spreadX - xStart) * math.min((p + 0.03) * 1.4, 1) + math.sin((elapsed + 0.2) * 2.8 + index * 2.0) * 2.4,
				hoverY,
				distZ + 0.8
			)).Position
			ghost:PivotTo(CFrame.lookAt(targetPos, nextPos) * CFrame.Angles(0, 0, math.rad(90)))
			-- Suaviza sumiço no final
			if p > 0.75 then
				local fade = (p - 0.75) / 0.25
				for _, child in ipairs(ghost:GetChildren()) do
					if child:IsA("BasePart") then
						child.Transparency = math.clamp(0.35 + fade * 0.65, 0, 1)
					end
				end
			end
		end
		if ghost.Parent then
			ghost:Destroy()
		end
	end)
end

-- Spawna um zumbi 3D articulado caminhando para fora da Casa do Terror
local function spawnHauntedZombie(doorCF: CFrame, index: number, fxParent: Instance)
	local zombie = Instance.new("Model")
	zombie.Name = "Zombie_" .. tostring(index)
	zombie.Parent = fxParent

	local xStart = if index == 1 then -1.5 else 1.5
	local startCF = doorCF * CFrame.new(xStart, -0.4, 0.3) * CFrame.Angles(0, math.pi, 0)
	local skinCol = Color3.fromRGB(108, 158, 92)
	local shirtCol = if index == 1 then Color3.fromRGB(68, 78, 96) else Color3.fromRGB(92, 68, 74)
	local pantsCol = Color3.fromRGB(48, 52, 62)

	local torso = makeFXPart("Torso", Vector3.new(1.5, 1.9, 0.85), startCF, shirtCol, zombie)
	zombie.PrimaryPart = torso

	makeFXPart("Head", Vector3.new(1.25, 1.25, 1.25), startCF * CFrame.new(0, 1.55, 0), skinCol, zombie, Enum.PartType.Ball)
	for _, ex in ipairs({ -0.28, 0.28 }) do
		makeFXPart(
			"Eye",
			Vector3.new(0.24, 0.24, 0.2),
			startCF * CFrame.new(ex, 1.62, -0.56),
			Color3.fromRGB(255, 45, 45),
			zombie,
			Enum.PartType.Ball,
			Enum.Material.Neon
		)
	end
	-- Braços estendidos para frente (-Z do zumbi)
	for _, sx in ipairs({ -1.0, 1.0 }) do
		makeFXPart(
			"Arm",
			Vector3.new(1.8, 0.48, 0.48),
			startCF * CFrame.new(sx, 0.55, -0.95) * CFrame.Angles(0, math.rad(90), 0),
			skinCol,
			zombie,
			Enum.PartType.Cylinder
		)
	end
	-- Pernas cilíndricas
	for _, lx in ipairs({ -0.4, 0.4 }) do
		makeFXPart(
			"Leg",
			Vector3.new(1.6, 0.56, 0.56),
			startCF * CFrame.new(lx, -1.7, 0) * CFrame.Angles(0, 0, math.rad(90)),
			pantsCol,
			zombie,
			Enum.PartType.Cylinder
		)
	end

	Debris:AddItem(zombie, 8.8)

	task.spawn(function()
		local spreadX = if index == 1 then -3.6 else 3.6
		local dur = 8.0
		local elapsed = 0
		while elapsed < dur and zombie.Parent do
			local dt = RunService.Heartbeat:Wait()
			elapsed += dt
			local p = math.clamp(elapsed / dur, 0, 1)
			local distZ = 0.5 + p * 14.5
			local curX = xStart + (spreadX - xStart) * math.min(p * 1.2, 1)
			local lurch = math.sin(elapsed * 7.5 + index) * 0.14
			local waddle = math.sin(elapsed * 6.0 + index) * 0.08
			local curPos = (doorCF * CFrame.new(curX, -0.4 + math.abs(lurch), distZ)).Position
			local lookPos = (doorCF * CFrame.new(curX, -0.4 + math.abs(lurch), distZ + 2.0)).Position
			zombie:PivotTo(CFrame.lookAt(curPos, lookPos) * CFrame.Angles(0, 0, waddle))
		end
		if zombie.Parent then
			-- Puff roxo quando o zumbi desaparece
			local puff = makeFXPart("ZombiePuff", Vector3.new(1, 1, 1), zombie:GetPivot(), Color3.fromRGB(160, 80, 220), Workspace, nil, nil, 1)
			local pe = Instance.new("ParticleEmitter")
			pe.Color = ColorSequence.new(Color3.fromRGB(160, 80, 220), Color3.fromRGB(60, 30, 80))
			pe.Size = NumberSequence.new(2.2, 0)
			pe.Transparency = NumberSequence.new(0.2, 1)
			pe.Lifetime = NumberRange.new(0.6, 1.1)
			pe.Speed = NumberRange.new(4, 10)
			pe.SpreadAngle = Vector2.new(180, 180)
			pe.Rate = 0
			pe.Parent = puff
			pe:Emit(22)
			Debris:AddItem(puff, 1.5)
			zombie:Destroy()
		end
	end)
end

local function triggerHauntedEntities(attraction: Model, doorPart: BasePart, player: Player)
	-- Som 3D assustador saindo da porta
	local scareSound = Instance.new("Sound")
	scareSound.Name = "HauntedScareSound"
	scareSound.SoundId = "rbxassetid://9118828562"
	scareSound.Volume = 1.5
	scareSound.RollOffMaxDistance = 75
	scareSound.Parent = doorPart
	scareSound:Play()
	Debris:AddItem(scareSound, 6)

	-- Dispara susto visual + sonoro na tela de quem clicou
	HauntedFX:FireClient(player)

	local fxFolder = Instance.new("Folder")
	fxFolder.Name = "HauntedEntitiesFX"
	fxFolder.Parent = Workspace
	Debris:AddItem(fxFolder, 9.5)

	local doorCF = doorPart.CFrame
	for i = 1, 3 do
		task.delay((i - 1) * 0.35, function()
			if attraction.Parent and fxFolder.Parent then
				spawnHauntedGhost(doorCF, i, fxFolder)
			end
		end)
	end
	for i = 1, 2 do
		task.delay(0.25 + (i - 1) * 0.55, function()
			if attraction.Parent and fxFolder.Parent then
				spawnHauntedZombie(doorCF, i, fxFolder)
			end
		end)
	end
end

-- Cria efeito visual e contagem regressiva de manutenção por 30s após sabotagem
local function applyMaintenance(attraction: Model, promptPart: BasePart, ownerId: number, attrName: string, saboteurName: string)
	attraction:SetAttribute("InMaintenance", true)

	local oldFx = attraction:FindFirstChild("MaintenanceFX")
	if oldFx then
		oldFx:Destroy()
	end
	local fxFolder = Instance.new("Folder")
	fxFolder.Name = "MaintenanceFX"
	fxFolder.Parent = attraction

	local bbCF, bbSize = attraction:GetBoundingBox()
	local fxPos = if attraction.Name == "MontanhaRussa"
		then (promptPart.Position + Vector3.new(0, 5.5, 0))
		else Vector3.new(bbCF.Position.X, math.clamp(bbCF.Position.Y + bbSize.Y * 0.5 + 2.5, 9, 28), bbCF.Position.Z)

	-- Farol giratório/piscante de alerta
	local beacon = makeFXPart(
		"WarningBeacon",
		Vector3.new(2.2, 2.2, 2.2),
		CFrame.new(fxPos),
		Color3.fromRGB(255, 130, 0),
		fxFolder,
		Enum.PartType.Ball,
		Enum.Material.Neon,
		0.1
	)
	local bLight = Instance.new("PointLight")
	bLight.Color = Color3.fromRGB(255, 140, 0)
	bLight.Range = 28
	bLight.Brightness = 3
	bLight.Parent = beacon

	-- Fumaça escura + faíscas elétricas no painel sabotado
	local sparkAnchor = makeFXPart(
		"SabotageSparks",
		Vector3.new(0.8, 0.8, 0.8),
		CFrame.new(promptPart.Position + Vector3.new(0, 0.6, 0)),
		Color3.fromRGB(255, 160, 0),
		fxFolder,
		nil,
		nil,
		1
	)
	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(48, 48, 56)
	smoke.Opacity = 0.55
	smoke.RiseVelocity = 5
	smoke.Size = 3.5
	smoke.Parent = sparkAnchor

	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 240, 120), Color3.fromRGB(255, 110, 0))
	sparks.Size = NumberSequence.new(0.45, 0)
	sparks.Lifetime = NumberRange.new(0.25, 0.55)
	sparks.Speed = NumberRange.new(6, 14)
	sparks.SpreadAngle = Vector2.new(120, 120)
	sparks.Rate = 18
	sparks.Parent = sparkAnchor

	-- Placa 3D discreta (AlwaysOnTop = false) com contagem regressiva
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(7.5, 2.2)
	bb.StudsOffset = Vector3.new(0, 2.8, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 65
	bb.Parent = beacon

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(36, 20, 18)
	bg.BackgroundTransparency = 0.1
	bg.BorderSizePixel = 0
	bg.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 155, 25)
	stroke.Thickness = 2.2
	stroke.Parent = bg

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.fromScale(0.92, 0.54)
	titleLbl.Position = UDim2.fromScale(0.04, 0.06)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = "⚠️ EM MANUTENÇÃO"
	titleLbl.TextColor3 = Color3.fromRGB(255, 210, 65)
	titleLbl.TextScaled = true
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.Parent = bg

	local subLbl = Instance.new("TextLabel")
	subLbl.Size = UDim2.fromScale(0.92, 0.36)
	subLbl.Position = UDim2.fromScale(0.04, 0.58)
	subLbl.BackgroundTransparency = 1
	subLbl.Text = "Retorna em 30s..."
	subLbl.TextColor3 = Color3.fromRGB(255, 245, 235)
	subLbl.TextScaled = true
	subLbl.Font = Enum.Font.GothamBold
	subLbl.Parent = bg

	local ownerPlayer = Players:GetPlayerByUserId(ownerId)
	if ownerPlayer then
		NotifyPlayer:FireClient(ownerPlayer, "🚨 " .. saboteurName .. " sabotou " .. attrName .. "! Manutenção por 30s.", "error")
	end

	task.spawn(function()
		for sec = 30, 1, -1 do
			if not attraction.Parent then
				break
			end
			subLbl.Text = "Retorna em " .. tostring(sec) .. "s..."
			if sec % 2 == 0 then
				beacon.Color = Color3.fromRGB(255, 130, 0)
				bLight.Color = Color3.fromRGB(255, 130, 0)
			else
				beacon.Color = Color3.fromRGB(255, 235, 60)
				bLight.Color = Color3.fromRGB(255, 235, 60)
			end
			task.wait(1)
		end

		if fxFolder.Parent then
			fxFolder:Destroy()
		end
		if attraction.Parent then
			attraction:SetAttribute("InMaintenance", false)
			attraction:SetAttribute("ProtectedUntil", os.clock() + 45)
			local ownerNow = Players:GetPlayerByUserId(ownerId)
			if ownerNow then
				NotifyPlayer:FireClient(ownerNow, "✅ " .. attrName .. " saiu da manutenção!", "success")
			end
		end
	end)
end

ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
	local actionType = prompt:GetAttribute("ActionType")
	if type(actionType) ~= "string" then
		return
	end
	local promptPart = prompt.Parent
	if not promptPart or not promptPart:IsA("BasePart") then
		return
	end
	local attraction = prompt:FindFirstAncestorOfClass("Model")
	if not attraction then
		return
	end

	-- Ação especial: Sabotar atração de OUTRO jogador (manutenção por 30s)
	if actionType == "Sabotage" then
		local plotModel = getPlotModel(attraction)
		local ownerId = if plotModel then plotModel:GetAttribute("OwnerUserId") else nil
		if type(ownerId) ~= "number" or ownerId <= 0 then
			NotifyPlayer:FireClient(player, "Este parque está livre — não há nada para sabotar!", "info")
			return
		end
		if ownerId == player.UserId then
			NotifyPlayer:FireClient(player, "Você não pode sabotar o seu próprio parque!", "error")
			return
		end
		if attraction:GetAttribute("InMaintenance") == true then
			NotifyPlayer:FireClient(player, "Esta atração já está em manutenção!", "info")
			return
		end
		local protUntil = attraction:GetAttribute("ProtectedUntil")
		if type(protUntil) == "number" and protUntil > os.clock() then
			local remProt = math.ceil(protUntil - os.clock())
			NotifyPlayer:FireClient(player, "Atração protegida contra sabotagem por " .. tostring(remProt) .. "s!", "info")
			return
		end
		local ok, rem = checkCooldown(player, "Sabotage", 20)
		if not ok then
			NotifyPlayer:FireClient(player, "Aguarde " .. tostring(rem) .. "s para sabotar novamente!", "info")
			return
		end

		local attrName = tostring(prompt:GetAttribute("AttractionName") or attraction.Name)
		applyMaintenance(attraction, promptPart, ownerId, attrName, player.DisplayName)
		NotifyPlayer:FireClient(player, "💥 Você sabotou " .. attrName .. "! Em manutenção por 30s!", "success")
		return
	end

	-- Bloqueia interações normais enquanto a atração estiver em manutenção
	if attraction:GetAttribute("InMaintenance") == true then
		NotifyPlayer:FireClient(player, "🔧 Esta atração está em manutenção! Aguarde liberar.", "error")
		return
	end

	if actionType == "Ride" then
		local seats: { Seat } = {}
		for _, desc in ipairs(attraction:GetDescendants()) do
			if desc:IsA("Seat") and desc.Name == "RideSeat" then
				table.insert(seats, desc)
			end
		end
		if #seats == 0 then
			NotifyPlayer:FireClient(player, "Nenhum assento disponível neste brinquedo.", "error")
			return
		end
		local idx = ((seatRoundRobin[attraction] or 0) % #seats) + 1
		seatRoundRobin[attraction] = idx
		local seat = seats[idx]

		-- Calcula ponto de saída seguro para fora da atração
		local centerPos = attraction:GetBoundingBox().Position
		local outDir = Vector3.new(promptPart.Position.X - centerPos.X, 0, promptPart.Position.Z - centerPos.Z)
		if outDir.Magnitude < 0.1 then
			outDir = Vector3.new(0, 0, 1)
		else
			outDir = outDir.Unit
		end
		local exitPos = promptPart.Position + outDir * 3.5 + Vector3.new(0, 0.8, 0)
		local exitCF = CFrame.lookAt(exitPos, exitPos + outDir)

		local rideTitle = tostring(prompt:GetAttribute("RideTitle") or attraction.Name)
		activeRiders[player.UserId] = true
		RideState:FireClient(player, true, seat, exitCF, rideTitle)

	elseif actionType == "Tool" then
		local toolKind = tostring(prompt:GetAttribute("ToolKind") or "Popcorn")
		giveSnackTool(player, toolKind)

	elseif actionType == "BonusTicket" then
		local ok, rem = checkCooldown(player, "BonusTicket", 30)
		if not ok then
			NotifyPlayer:FireClient(player, "Aguarde " .. tostring(rem) .. "s para emitir outro ingresso bônus!", "info")
			return
		end
		local data = DataManager.getData(player)
		if not data then
			return
		end
		local bonus = math.max(10, math.floor(TycoonConfig.getWheelMaxPrize(data.UnlockedItems) * 0.25))
		data.Cash += bonus
		CashFeedback:FireClient(player, bonus, promptPart.Position)
		BuildEffect:FireClient(player, promptPart.Position + Vector3.new(0, 2, 0), Color3.fromRGB(255, 221, 87))
		StateSync.sync(player)
		NotifyPlayer:FireClient(player, "🎟️ Ingresso bônus emitido! +" .. NumberFormat.formatCash(bonus), "cash")

	elseif actionType == "HauntedScare" then
		local ok, rem = checkCooldown(player, "HauntedScare", 20)
		if not ok then
			NotifyPlayer:FireClient(player, "Aguarde " .. tostring(rem) .. "s para explorar novamente!", "info")
			return
		end
		local data = DataManager.getData(player)
		if not data then
			return
		end
		local doorPart = attraction:FindFirstChild("Door")
		if doorPart and doorPart:IsA("BasePart") then
			triggerHauntedEntities(attraction, doorPart, player)
		else
			HauntedFX:FireClient(player)
		end

		local bonus = math.max(15, math.floor(TycoonConfig.getWheelMaxPrize(data.UnlockedItems) * 0.35))
		data.Cash += bonus
		CashFeedback:FireClient(player, bonus, promptPart.Position)
		BuildEffect:FireClient(player, promptPart.Position + Vector3.new(0, 3, 0), Color3.fromRGB(165, 85, 255))
		StateSync.sync(player)
		NotifyPlayer:FireClient(player, "👻 BUUU! Fantasmas e zumbis saíram da Casa do Terror! +" .. NumberFormat.formatCash(bonus), "success")

	elseif actionType == "CastleFireworks" then
		local ok, rem = checkCooldown(player, "CastleFireworks", 15)
		if not ok then
			NotifyPlayer:FireClient(player, "Fogos recarregando! Aguarde " .. tostring(rem) .. "s.", "info")
			return
		end
		local cPos = attraction:GetBoundingBox().Position
		launchCastleFireworks(Vector3.new(cPos.X, 1, cPos.Z))
		NotifyPlayer:FireClient(player, "🎆 Grande show de fogos altos no Castelo Mágico!", "success")
	end
end)

ExitRide.OnServerEvent:Connect(function(player: Player)
	activeRiders[player.UserId] = nil
end)

Players.PlayerRemoving:Connect(function(player: Player)
	activeRiders[player.UserId] = nil
	local prefix = tostring(player.UserId) .. "_"
	for k in pairs(cooldowns) do
		if string.sub(k, 1, #prefix) == prefix then
			cooldowns[k] = nil
		end
	end
end)
