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
-- 3. NPCS VISITANTES COMO AVATARES DO ROBLOX (R15, máx 3 por parque)
-- ==========================================
local Players = game:GetService("Players")

local EMOJIS = { "😄", "🎡", "🍿", "🎢", "⭐" }
local R15_WALK_ANIM_ID = "rbxassetid://507777826"

-- Contas clássicas do Roblox para variar avatares reais quando online
local CLASSIC_ROBLOX_USER_IDS = { 1, 156, 261, 16 }

-- Presets locais de HumanoidDescription (funcionam 100% mesmo offline no Studio)
local FALLBACK_PRESETS = {
	-- Clássico Noob Roblox
	{
		Head = Color3.fromRGB(245, 205, 48),
		Torso = Color3.fromRGB(13, 105, 172),
		Arms = Color3.fromRGB(245, 205, 48),
		Legs = Color3.fromRGB(164, 189, 71),
	},
	-- Turista Vermelho
	{
		Head = Color3.fromRGB(255, 224, 189),
		Torso = Color3.fromRGB(231, 76, 60),
		Arms = Color3.fromRGB(255, 224, 189),
		Legs = Color3.fromRGB(48, 56, 74),
	},
	-- Visitante Parque Verde
	{
		Head = Color3.fromRGB(235, 190, 145),
		Torso = Color3.fromRGB(46, 204, 113),
		Arms = Color3.fromRGB(235, 190, 145),
		Legs = Color3.fromRGB(52, 73, 94),
	},
	-- Visitante Pop Roxo
	{
		Head = Color3.fromRGB(198, 134, 66),
		Torso = Color3.fromRGB(155, 89, 182),
		Arms = Color3.fromRGB(198, 134, 66),
		Legs = Color3.fromRGB(44, 48, 62),
	},
	-- Visitante Rosa
	{
		Head = Color3.fromRGB(255, 214, 178),
		Torso = Color3.fromRGB(255, 121, 198),
		Arms = Color3.fromRGB(255, 214, 178),
		Legs = Color3.fromRGB(60, 75, 110),
	},
	-- Visitante VIP Dourado
	{
		Head = Color3.fromRGB(141, 85, 36),
		Torso = Color3.fromRGB(241, 196, 15),
		Arms = Color3.fromRGB(141, 85, 36),
		Legs = Color3.fromRGB(36, 40, 52),
	},
}

local cachedDescriptions: { HumanoidDescription } = {}
local loadedUserIds: { [number]: boolean } = {}

local function cacheUserDescription(userId: number)
	if userId <= 0 or loadedUserIds[userId] then
		return
	end
	loadedUserIds[userId] = true
	task.spawn(function()
		local ok, desc = pcall(function()
			return Players:GetHumanoidDescriptionFromUserId(userId)
		end)
		if ok and desc and desc:IsA("HumanoidDescription") then
			table.insert(cachedDescriptions, desc)
		end
	end)
end

-- Carrega avatares de jogadores conectados e contas clássicas em segundo plano
Players.PlayerAdded:Connect(function(player)
	cacheUserDescription(player.UserId)
end)
for _, player in ipairs(Players:GetPlayers()) do
	cacheUserDescription(player.UserId)
end
for _, uid in ipairs(CLASSIC_ROBLOX_USER_IDS) do
	cacheUserDescription(uid)
end

local function makeFallbackDescription(): HumanoidDescription
	local preset = FALLBACK_PRESETS[math.random(1, #FALLBACK_PRESETS)]
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = preset.Head
	desc.TorsoColor = preset.Torso
	desc.LeftArmColor = preset.Arms
	desc.RightArmColor = preset.Arms
	desc.LeftLegColor = preset.Legs
	desc.RightLegColor = preset.Legs
	return desc
end

local function pickAvatarDescription(): HumanoidDescription
	-- 75% de chance de usar avatar real em cache (jogadores/contas Roblox) quando disponível
	if #cachedDescriptions > 0 and math.random(1, 4) ~= 1 then
		return cachedDescriptions[math.random(1, #cachedDescriptions)]:Clone()
	end
	return makeFallbackDescription()
end

local visitorsFolder = Workspace:FindFirstChild("ParkVisitors") or Instance.new("Folder")
visitorsFolder.Name = "ParkVisitors"
visitorsFolder.Parent = Workspace
visitorsFolder:ClearAllChildren()

local activePerPlot: { [string]: number } = {}

local function spawnVisitor(plotName: string, startPos: Vector3, targetPos: Vector3)
	if (activePerPlot[plotName] or 0) >= 3 then
		return
	end
	activePerPlot[plotName] = (activePerPlot[plotName] or 0) + 1

	local desc = pickAvatarDescription()
	local ok, npc = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	desc:Destroy()

	if not ok or not npc or not npc:IsA("Model") then
		activePerPlot[plotName] = math.max(0, (activePerPlot[plotName] or 1) - 1)
		return
	end

	npc.Name = "VisitorNPC"
	local hrp = npc:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = npc:FindFirstChild("Head") :: BasePart?
	local hum = npc:FindFirstChildOfClass("Humanoid")
	if not hrp or not head or not hum then
		npc:Destroy()
		activePerPlot[plotName] = math.max(0, (activePerPlot[plotName] or 1) - 1)
		return
	end

	-- Evita empurrar jogadores ou exibir barra de vida/nome poluindo a tela
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.WalkSpeed = 10 + math.random(0, 3)
	hum.AutoRotate = true
	hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)

	for _, d in ipairs(npc:GetDescendants()) do
		if d:IsA("BasePart") then
			if d ~= hrp then
				d.CanCollide = false
				d.Massless = true
			end
		end
	end

	local spawnPos = Vector3.new(startPos.X + math.random(-4, 4), 4.2, startPos.Z)
	local destPos = Vector3.new(targetPos.X + math.random(-6, 6), 2.5, targetPos.Z + math.random(-6, 6))
	local lookCF = CFrame.lookAt(spawnPos, Vector3.new(destPos.X, spawnPos.Y, destPos.Z))

	npc:PivotTo(lookCF)
	npc.Parent = visitorsFolder

	-- Emoji discreto (NÃO AlwaysOnTop, alcance curto!)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(1.3, 1.3)
	bb.StudsOffset = Vector3.new(0, 2.0, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 22
	bb.Parent = head

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = EMOJIS[math.random(1, #EMOJIS)]
	lbl.TextScaled = true
	lbl.Parent = bb

	-- Animação oficial de caminhada R15 do Roblox
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = hum
	local walkAnim = Instance.new("Animation")
	walkAnim.AnimationId = R15_WALK_ANIM_ID
	local walkTrack: AnimationTrack? = nil
	local trackOk, loadedTrack = pcall(function()
		return animator:LoadAnimation(walkAnim)
	end)
	if trackOk and loadedTrack then
		walkTrack = loadedTrack
		loadedTrack.Looped = true
		loadedTrack:Play()
	end
	walkAnim:Destroy()

	local dist = (Vector3.new(destPos.X, spawnPos.Y, destPos.Z) - spawnPos).Magnitude
	local maxDuration = math.clamp(dist / hum.WalkSpeed + 1.5, 4, 12)

	hum:MoveTo(destPos)

	local moveConn: RBXScriptConnection? = nil
	moveConn = hum.MoveToFinished:Connect(function()
		if walkTrack and walkTrack.IsPlaying then
			walkTrack:Stop(0.2)
		end
		if moveConn then
			moveConn:Disconnect()
			moveConn = nil
		end
	end)

	task.delay(maxDuration + 2.0, function()
		if moveConn then
			moveConn:Disconnect()
			moveConn = nil
		end
		if walkTrack and walkTrack.IsPlaying then
			walkTrack:Stop(0.1)
		end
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
