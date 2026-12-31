--!strict
-- ProgressionAndSocial.server.luau
-- Pets 3D (animados no cliente), Missões, Playtime Rewards, Roleta da Sorte, Eventos, Ranking 3D e Teleporte

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TycoonConfig = require(Shared:WaitForChild("TycoonConfig"))
local NumberFormat = require(Shared:WaitForChild("NumberFormat"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local StateSync = require(script.Parent:WaitForChild("StateSync"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent
local CashFeedback = Remotes:WaitForChild("CashFeedback") :: RemoteEvent
local HatchEgg = Remotes:WaitForChild("HatchEgg") :: RemoteFunction
local EquipPet = Remotes:WaitForChild("EquipPet") :: RemoteFunction
local ClaimQuest = Remotes:WaitForChild("ClaimQuest") :: RemoteFunction
local ClaimPlaytime = Remotes:WaitForChild("ClaimPlaytime") :: RemoteFunction
local SpinWheel = Remotes:WaitForChild("SpinWheel") :: RemoteFunction
local TeleportRequest = Remotes:WaitForChild("TeleportRequest") :: RemoteEvent

local activePetModels: { [number]: Model } = {}

-- ==========================================
-- 1. MASCOTES 3D (animados no cliente via Anim_Pet)
-- ==========================================
local petsFolder = Workspace:FindFirstChild("ActivePets") or Instance.new("Folder")
petsFolder.Name = "ActivePets"
petsFolder.Parent = Workspace
petsFolder:ClearAllChildren()

local function makePetPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	shape: Enum.PartType?,
	material: Enum.Material?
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
	p.Anchored = true
	p.CanCollide = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function spawnEquippedPet(player: Player)
	if activePetModels[player.UserId] then
		activePetModels[player.UserId]:Destroy()
		activePetModels[player.UserId] = nil
	end
	local data = DataManager.getData(player)
	if not data or not data.EquippedPet then
		return
	end
	local petDef = TycoonConfig.PetsById[data.EquippedPet]
	if not petDef then
		return
	end

	local model = Instance.new("Model")
	model.Name = "Pet_" .. player.Name
	model:SetAttribute("OwnerUserId", player.UserId)

	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local originCF = if hrp then hrp.CFrame * CFrame.new(3, 1.5, 2) else CFrame.new(0, 5, 0)

	local root: Part
	if petDef.Id == "PipocaMagica" then
		-- Caixinha listrada com pipoquinhas no topo
		root = makePetPart(model, "Box", Vector3.new(1.5, 1.4, 1.3), originCF, Color3.fromRGB(231, 76, 60))
		makePetPart(model, "Stripe", Vector3.new(0.45, 1.42, 1.34), originCF, Color3.fromRGB(255, 250, 245))
		for _, off in ipairs({ Vector3.new(-0.35, 0.85, 0), Vector3.new(0.35, 0.9, 0.2), Vector3.new(0, 1.0, -0.25) }) do
			makePetPart(model, "Kernel", Vector3.new(0.7, 0.7, 0.7), originCF * CFrame.new(off), Color3.fromRGB(255, 240, 155), Enum.PartType.Ball)
		end
	elseif petDef.Id == "UrsinhoPelucia" then
		-- Ursinho marrom com orelhinhas e focinho
		root = makePetPart(model, "Head", Vector3.new(1.7, 1.55, 1.55), originCF, Color3.fromRGB(178, 118, 68), Enum.PartType.Ball)
		for _, sx in ipairs({ -0.65, 0.65 }) do
			makePetPart(model, "Ear", Vector3.new(0.65, 0.65, 0.65), originCF * CFrame.new(sx, 0.72, 0), Color3.fromRGB(145, 92, 52), Enum.PartType.Ball)
			makePetPart(model, "Eye", Vector3.new(0.22, 0.22, 0.22), originCF * CFrame.new(sx * 0.45, 0.2, -0.72), Color3.fromRGB(20, 20, 25), Enum.PartType.Ball)
		end
		makePetPart(model, "Snout", Vector3.new(0.65, 0.5, 0.4), originCF * CFrame.new(0, -0.18, -0.72), Color3.fromRGB(232, 196, 156), Enum.PartType.Ball)
	elseif petDef.Id == "Palhacinho" then
		-- Palhacinho alegre com chapéu pontudo e nariz vermelho
		root = makePetPart(model, "Head", Vector3.new(1.65, 1.65, 1.65), originCF, Color3.fromRGB(255, 232, 205), Enum.PartType.Ball)
		makePetPart(model, "Nose", Vector3.new(0.45, 0.45, 0.45), originCF * CFrame.new(0, 0, -0.82), Color3.fromRGB(231, 76, 60), Enum.PartType.Ball)
		makePetPart(model, "HatBase", Vector3.new(0.3, 1.6, 1.6), originCF * CFrame.new(0, 0.85, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(52, 152, 219), Enum.PartType.Cylinder)
		makePetPart(model, "HatPom", Vector3.new(0.55, 0.55, 0.55), originCF * CFrame.new(0, 1.35, 0), Color3.fromRGB(255, 221, 87), Enum.PartType.Ball, Enum.Material.Neon)
		for _, sx in ipairs({ -0.8, 0.8 }) do
			makePetPart(model, "Hair", Vector3.new(0.7, 0.7, 0.7), originCF * CFrame.new(sx, 0.25, 0.1), Color3.fromRGB(255, 107, 107), Enum.PartType.Ball)
		end
	else
		-- Dragão Dourado do Castelo com asinhas neon
		root = makePetPart(model, "Body", Vector3.new(1.6, 1.5, 1.8), originCF, Color3.fromRGB(255, 205, 0), Enum.PartType.Ball, Enum.Material.Neon)
		for _, sx in ipairs({ -1.15, 1.15 }) do
			makePetPart(model, "Wing", Vector3.new(1.1, 0.22, 1.3), originCF * CFrame.new(sx, 0.35, 0.2) * CFrame.Angles(0, 0, math.rad(sx * 20)), Color3.fromRGB(255, 120, 40), nil, Enum.Material.Neon)
		end
		for _, sx in ipairs({ -0.45, 0.45 }) do
			makePetPart(model, "Horn", Vector3.new(0.32, 0.75, 0.32), originCF * CFrame.new(sx, 0.9, 0.2), Color3.fromRGB(255, 245, 180))
		end
		local sp = Instance.new("Sparkles")
		sp.SparkleColor = Color3.fromRGB(255, 235, 100)
		sp.Parent = root
	end

	model.PrimaryPart = root

	-- Billboard discreto em studs (NÃO AlwaysOnTop)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(3.2, 0.9)
	bb.StudsOffset = Vector3.new(0, 1.9, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 26
	bb.Parent = root

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = petDef.Icon .. " " .. petDef.Name
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextStrokeTransparency = 0.25
	lbl.TextScaled = true
	lbl.Font = Enum.Font.FredokaOne
	lbl.Parent = bb

	model.Parent = petsFolder
	CollectionService:AddTag(model, "Anim_Pet")
	activePetModels[player.UserId] = model
end

HatchEgg.OnServerInvoke = function(player: Player)
	local data = DataManager.getData(player)
	if not data then
		return false, "Dados não carregados."
	end
	if data.Cash < TycoonConfig.EggCost then
		return false, "Você precisa de " .. NumberFormat.formatCash(TycoonConfig.EggCost) .. " para chocar um Ovo!"
	end

	data.Cash -= TycoonConfig.EggCost

	local totalWeight = 0
	for _, p in ipairs(TycoonConfig.Pets) do
		totalWeight += p.Weight
	end
	local roll = math.random(1, totalWeight)
	local chosen = TycoonConfig.Pets[1]
	local acc = 0
	for _, p in ipairs(TycoonConfig.Pets) do
		acc += p.Weight
		if roll <= acc then
			chosen = p
			break
		end
	end

	data.Pets[chosen.Id] = true
	data.EquippedPet = chosen.Id
	spawnEquippedPet(player)
	StateSync.sync(player)

	local msg = chosen.Icon .. " Você chocou: " .. chosen.Name .. " (" .. chosen.Rarity .. ", +" .. tostring(math.floor(chosen.BonusMultiplier * 100)) .. "%)!"
	NotifyPlayer:FireClient(player, msg, "success")
	return true, msg
end

EquipPet.OnServerInvoke = function(player: Player, petId: string)
	local data = DataManager.getData(player)
	if not data or not data.Pets[petId] then
		return false, "Você ainda não possui este mascote."
	end
	data.EquippedPet = petId
	spawnEquippedPet(player)
	StateSync.sync(player)
	return true, "Mascote equipado!"
end

-- ==========================================
-- 2. MISSÕES (QUESTS)
-- ==========================================
local function countMap(tbl: { [string]: boolean }): number
	local c = 0
	for _ in pairs(tbl) do
		c += 1
	end
	return c
end

ClaimQuest.OnServerInvoke = function(player: Player, questId: string)
	local data = DataManager.getData(player)
	if not data then
		return false, "Dados não carregados."
	end
	if data.ClaimedQuests[questId] then
		return false, "Missão já resgatada!"
	end

	local quest = nil
	for _, q in ipairs(TycoonConfig.Quests) do
		if q.Id == questId then
			quest = q
			break
		end
	end
	if not quest then
		return false, "Missão inválida."
	end

	local progress = 0
	if quest.Type == "Builds" then
		progress = countMap(data.UnlockedItems)
	elseif quest.Type == "Upgrades" then
		progress = countMap(data.Upgrades)
	elseif quest.Type == "Pets" then
		progress = countMap(data.Pets)
	elseif quest.Type == "Rebirths" then
		progress = data.Rebirths
	end

	if progress < quest.Target then
		return false, "Progresso insuficiente (" .. tostring(progress) .. "/" .. tostring(quest.Target) .. ")."
	end

	data.ClaimedQuests[questId] = true
	data.Cash += quest.RewardCash
	StateSync.sync(player)

	local hrp = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if hrp then
		CashFeedback:FireClient(player, quest.RewardCash, hrp.Position)
	end
	NotifyPlayer:FireClient(player, "🏆 Missão concluída! +" .. NumberFormat.formatCash(quest.RewardCash), "success")
	return true, "Recompensa resgatada!"
end

-- ==========================================
-- 3. PLAYTIME REWARDS & ROLETA DA SORTE
-- ==========================================
ClaimPlaytime.OnServerInvoke = function(player: Player, rewardId: string)
	local data = DataManager.getData(player)
	if not data then
		return false, "Dados não carregados."
	end
	local claimed = StateSync.getClaimedPlaytime(player)
	if claimed[rewardId] then
		return false, "Recompensa já resgatada nesta sessão!"
	end

	local elapsed = os.clock() - StateSync.getJoinTime(player)
	for _, r in ipairs(TycoonConfig.PlaytimeRewards) do
		if r.Id == rewardId then
			if elapsed < r.Seconds then
				return false, "Faltam " .. tostring(math.ceil(r.Seconds - elapsed)) .. "s!"
			end
			claimed[rewardId] = true
			data.Cash += r.RewardCash
			StateSync.sync(player)
			NotifyPlayer:FireClient(player, "🎁 Bônus (" .. r.Label .. "): +" .. NumberFormat.formatCash(r.RewardCash), "cash")
			return true, "Resgatado!"
		end
	end
	return false, "Recompensa inválida."
end

SpinWheel.OnServerInvoke = function(player: Player)
	local data = DataManager.getData(player)
	if not data then
		return false, "Dados não carregados."
	end
	local now = os.clock()
	local last = StateSync.getLastWheelSpin(player)
	if last > 0 and (now - last) < 180 then
		local waitSec = math.ceil(180 - (now - last))
		return false, "Aguarde " .. tostring(waitSec) .. "s para girar novamente!"
	end
	StateSync.setLastWheelSpin(player, now)

	local nextItem = TycoonConfig.getNextBuildItem(data.UnlockedItems)
	local maxPrize = TycoonConfig.getWheelMaxPrize(data.UnlockedItems)
	local weights = {
		{ Pct = 0.02, Weight = 35 },
		{ Pct = 0.04, Weight = 30 },
		{ Pct = 0.06, Weight = 20 },
		{ Pct = 0.08, Weight = 10 },
		{ Pct = 0.10, Weight = 5 },
	}
	local totalW = 100
	local roll = math.random(1, totalW)
	local acc = 0
	local pct = 0.02
	for _, entry in ipairs(weights) do
		acc += entry.Weight
		if roll <= acc then
			pct = entry.Pct
			break
		end
	end
	local prize = math.clamp(math.floor(nextItem.Cost * pct), 2, maxPrize)
	data.Cash += prize
	StateSync.sync(player)
	local msg = string.format(
		"🎡 Roleta: +%s (%d%% de %s)!",
		NumberFormat.formatCash(prize),
		math.floor(pct * 100 + 0.5),
		nextItem.Name
	)
	NotifyPlayer:FireClient(player, msg, "cash")
	return true, msg
end

-- ==========================================
-- 4. TELEPORTE POR OwnerUserId (Confiável)
-- ==========================================
TeleportRequest.OnServerEvent:Connect(function(player: Player, dest: string)
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then
		return
	end
	if dest == "Plaza" then
		hrp.CFrame = CFrame.new(0, 6, 20)
	elseif dest == "MyPlot" then
		local plotsFolder = Workspace:FindFirstChild("TycoonPlots")
		if plotsFolder then
			for _, plotModel in ipairs(plotsFolder:GetChildren()) do
				if plotModel:GetAttribute("OwnerUserId") == player.UserId then
					local posAttr = plotModel:GetAttribute("OriginPosition")
					local rotAttr = plotModel:GetAttribute("OriginRotationY")
					if typeof(posAttr) == "Vector3" and type(rotAttr) == "number" then
						local origin = CFrame.new(posAttr) * CFrame.Angles(0, math.rad(rotAttr), 0)
						hrp.CFrame = origin * CFrame.new(0, 5, 65)
						return
					end
				end
			end
		end
		NotifyPlayer:FireClient(player, "Você ainda não reivindicou um terreno!", "info")
	end
end)

-- ==========================================
-- 5. RANKING 3D EMOLDURADO NA PRAÇA CENTRAL
-- ==========================================
local boardStand = Instance.new("Model")
boardStand.Name = "Leaderboard3DStand"
boardStand.Parent = Workspace

local function makeStandPart(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.Metal
	p.Anchored = true
	p.Parent = boardStand
	return p
end

makeStandPart("PillarL", Vector3.new(1.4, 12, 1.4), CFrame.new(-8.4, 6, -24), Color3.fromRGB(45, 55, 74))
makeStandPart("PillarR", Vector3.new(1.4, 12, 1.4), CFrame.new(8.4, 6, -24), Color3.fromRGB(45, 55, 74))
makeStandPart("FrameTop", Vector3.new(18.6, 1.0, 1.6), CFrame.new(0, 12.2, -24), Color3.fromRGB(241, 196, 15), Enum.Material.Neon)
makeStandPart("FrameBot", Vector3.new(18.6, 1.0, 1.6), CFrame.new(0, 1.6, -24), Color3.fromRGB(45, 55, 74))

local boardPart = makeStandPart("Leaderboard3D", Vector3.new(16.2, 9.8, 0.9), CFrame.new(0, 6.9, -24), Color3.fromRGB(22, 26, 38), Enum.Material.SmoothPlastic)

local boardGui = Instance.new("SurfaceGui")
boardGui.Face = Enum.NormalId.Front
boardGui.LightInfluence = 0.15
boardGui.Parent = boardPart

local boardPad = Instance.new("Frame")
boardPad.Size = UDim2.fromScale(0.94, 0.9)
boardPad.Position = UDim2.fromScale(0.03, 0.05)
boardPad.BackgroundTransparency = 1
boardPad.Parent = boardGui

local boardText = Instance.new("TextLabel")
boardText.Size = UDim2.fromScale(1, 1)
boardText.BackgroundTransparency = 1
boardText.TextColor3 = Color3.fromRGB(255, 235, 130)
boardText.Font = Enum.Font.FredokaOne
boardText.TextSize = 28
boardText.TextYAlignment = Enum.TextYAlignment.Top
boardText.Text = "🏆 TOP PARQUES 🏆"
boardText.Parent = boardPad

task.spawn(function()
	while true do
		task.wait(6)
		local list = {}
		for _, p in ipairs(Players:GetPlayers()) do
			local d = DataManager.getData(p)
			if d then
				table.insert(list, { Name = p.DisplayName, Cash = d.Cash, Rebirths = d.Rebirths })
			end
		end
		table.sort(list, function(a, b)
			if a.Rebirths ~= b.Rebirths then
				return a.Rebirths > b.Rebirths
			end
			return a.Cash > b.Cash
		end)
		local lines = { "🏆 TOP PARQUES 🏆\n" }
		for i = 1, math.min(5, #list) do
			local entry = list[i]
			table.insert(lines, string.format("#%d %s — %s (🔄 %d)", i, entry.Name, NumberFormat.formatCash(entry.Cash), entry.Rebirths))
		end
		boardText.Text = table.concat(lines, "\n")
	end
end)

-- ==========================================
-- 6. EVENTOS ALEATÓRIOS DO SERVIDOR (a cada 4 min)
-- ==========================================
task.spawn(function()
	while true do
		task.wait(240)
		if math.random(1, 2) == 1 then
			Workspace:SetAttribute("RushHourActive", true)
			for _, p in ipairs(Players:GetPlayers()) do
				StateSync.sync(p)
			end
			NotifyPlayer:FireAllClients("🔥 HORA DO RUSH! 2x Dinheiro por 60s!", "success")
			task.delay(60, function()
				Workspace:SetAttribute("RushHourActive", false)
				for _, p in ipairs(Players:GetPlayers()) do
					StateSync.sync(p)
				end
				NotifyPlayer:FireAllClients("⏰ A Hora do Rush terminou!", "info")
			end)
		else
			NotifyPlayer:FireAllClients("✨ CHUVA DE FICHAS DOURADAS na Praça!", "cash")
			for i = 1, 15 do
				local coin = Instance.new("Part")
				coin.Name = "GoldenEventTicket"
				coin.Size = Vector3.new(2.2, 2.2, 0.6)
				coin.Position = Vector3.new(math.random(-24, 24), 18 + i, math.random(-24, 24))
				coin.Color = Color3.fromRGB(255, 215, 0)
				coin.Material = Enum.Material.Neon
				coin.Parent = Workspace
				Debris:AddItem(coin, 25)

				local touched = false
				coin.Touched:Connect(function(hit)
					if touched then
						return
					end
					local p = Players:GetPlayerFromCharacter(hit.Parent)
					if not p then
						return
					end
					touched = true
					local pos = coin.Position
					coin:Destroy()
					local d = DataManager.getData(p)
					if d then
						local nextItem = TycoonConfig.getNextBuildItem(d.UnlockedItems)
						local reward = math.clamp(math.floor(nextItem.Cost * 0.03), 15, 2500)
						d.Cash += reward
						CashFeedback:FireClient(p, reward, pos)
						StateSync.sync(p)
					end
				end)
			end
		end
	end
end)

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function()
		task.wait(1)
		spawnEquippedPet(player)
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	if activePetModels[player.UserId] then
		activePetModels[player.UserId]:Destroy()
		activePetModels[player.UserId] = nil
	end
end)
