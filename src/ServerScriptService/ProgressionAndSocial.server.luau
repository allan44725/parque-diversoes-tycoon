--!strict
-- ProgressionAndSocial.server.luau
-- Pets/Mascotes, Missões, Playtime Rewards, Roleta da Sorte, Eventos de Servidor, Ranking 3D e Teleporte

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TycoonConfig = require(Shared:WaitForChild("TycoonConfig"))
local NumberFormat = require(Shared:WaitForChild("NumberFormat"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent
local HatchEgg = Remotes:WaitForChild("HatchEgg") :: RemoteFunction
local EquipPet = Remotes:WaitForChild("EquipPet") :: RemoteFunction
local ClaimQuest = Remotes:WaitForChild("ClaimQuest") :: RemoteFunction
local ClaimPlaytime = Remotes:WaitForChild("ClaimPlaytime") :: RemoteFunction
local SpinWheel = Remotes:WaitForChild("SpinWheel") :: RemoteFunction
local TeleportRequest = Remotes:WaitForChild("TeleportRequest") :: RemoteEvent

local joinTimes: { [number]: number } = {}
local claimedPlaytime: { [number]: { [string]: boolean } } = {}
local lastWheelSpin: { [number]: number } = {}
local activePetParts: { [number]: Part } = {}

local function updateLeaderstatsCash(player: Player, cash: number)
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		local c = ls:FindFirstChild("Dinheiro") :: IntValue?
		if c then
			c.Value = cash
		end
	end
end

-- ==========================================
-- 1. MASCOTE VISUAL SEGUINDO O JOGADOR
-- ==========================================
local petsFolder = Instance.new("Folder")
petsFolder.Name = "ActivePets"
petsFolder.Parent = Workspace

local function spawnEquippedPet(player: Player)
	if activePetParts[player.UserId] then
		activePetParts[player.UserId]:Destroy()
		activePetParts[player.UserId] = nil
	end
	local data = DataManager.getData(player)
	if not data or not data.EquippedPet then
		return
	end
	local petDef = TycoonConfig.PetsById[data.EquippedPet]
	if not petDef then
		return
	end

	local orb = Instance.new("Part")
	orb.Name = "Pet_" .. player.Name
	orb.Size = Vector3.new(2, 2, 2)
	orb.Shape = Enum.PartType.Ball
	orb.Color = petDef.Color
	orb.Material = Enum.Material.Neon
	orb.Anchored = true
	orb.CanCollide = false
	orb.Parent = petsFolder

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(120, 42)
	bb.StudsOffset = Vector3.new(0, 2.2, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 60
	bb.Parent = orb

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = petDef.Icon .. " " .. petDef.Name
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextStrokeTransparency = 0.2
	lbl.TextScaled = true
	lbl.Font = Enum.Font.FredokaOne
	lbl.Parent = bb

	activePetParts[player.UserId] = orb
end

RunService.Heartbeat:Connect(function()
	local t = os.clock()
	for userId, orb in pairs(activePetParts) do
		local player = Players:GetPlayerByUserId(userId)
		local char = if player then player.Character else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hrp and orb.Parent then
			local target = hrp.CFrame * CFrame.new(3.2, 1.5 + math.sin(t * 3) * 0.5, 2.5)
			orb.CFrame = orb.CFrame:Lerp(target, 0.12)
		end
	end
end)

HatchEgg.OnServerInvoke = function(player: Player)
	local data = DataManager.getData(player)
	if not data then
		return false, "Dados não carregados."
	end
	if data.Cash < TycoonConfig.EggCost then
		return false, "Você precisa de " .. NumberFormat.formatCash(TycoonConfig.EggCost) .. " para chocar um Ovo!"
	end

	data.Cash -= TycoonConfig.EggCost
	updateLeaderstatsCash(player, data.Cash)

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
	updateLeaderstatsCash(player, data.Cash)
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
	local claimed = claimedPlaytime[player.UserId]
	if not claimed or claimed[rewardId] then
		return false, "Recompensa já resgatada nesta sessão!"
	end

	local elapsed = os.clock() - (joinTimes[player.UserId] or os.clock())
	for _, r in ipairs(TycoonConfig.PlaytimeRewards) do
		if r.Id == rewardId then
			if elapsed < r.Seconds then
				return false, "Faltam " .. tostring(math.ceil(r.Seconds - elapsed)) .. "s!"
			end
			claimed[rewardId] = true
			data.Cash += r.RewardCash
			updateLeaderstatsCash(player, data.Cash)
			NotifyPlayer:FireClient(player, "🎁 Bônus de Tempo (" .. r.Label .. "): +" .. NumberFormat.formatCash(r.RewardCash), "cash")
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
	local last = lastWheelSpin[player.UserId] or 0
	if (now - last) < 180 then
		local waitSec = math.ceil(180 - (now - last))
		return false, "Aguarde " .. tostring(waitSec) .. "s para girar novamente!"
	end
	lastWheelSpin[player.UserId] = now

	local prizes = { 500, 1500, 5000, 12000, 25000 }
	local prize = prizes[math.random(1, #prizes)]
	data.Cash += prize
	updateLeaderstatsCash(player, data.Cash)
	local msg = "🎡 Roleta da Sorte: você ganhou " .. NumberFormat.formatCash(prize) .. "!"
	NotifyPlayer:FireClient(player, msg, "cash")
	return true, msg
end

-- ==========================================
-- 4. TELEPORTE (PRAÇA / MEU PARQUE)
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
				local sign = plotModel:FindFirstChild("ArchSign") :: BasePart?
				local sg = if sign then sign:FindFirstChildOfClass("SurfaceGui") else nil
				local lbl = if sg then sg:FindFirstChildOfClass("TextLabel") else nil
				if lbl and string.find(lbl.Text, string.upper(player.DisplayName), 1, true) then
					hrp.CFrame = sign.CFrame * CFrame.new(0, -10, -8)
					return
				end
			end
		end
		NotifyPlayer:FireClient(player, "Você ainda não reivindicou um terreno!", "info")
	end
end)

-- ==========================================
-- 5. RANKING 3D NA PRAÇA CENTRAL
-- ==========================================
local boardPart = Instance.new("Part")
boardPart.Name = "Leaderboard3D"
boardPart.Size = Vector3.new(16, 10, 1.2)
boardPart.CFrame = CFrame.new(0, 6.5, -24)
boardPart.Color = Color3.fromRGB(28, 34, 48)
boardPart.Anchored = true
boardPart.Parent = Workspace

local boardGui = Instance.new("SurfaceGui")
boardGui.Face = Enum.NormalId.Front
boardGui.Parent = boardPart

local boardText = Instance.new("TextLabel")
boardText.Size = UDim2.fromScale(1, 1)
boardText.BackgroundTransparency = 1
boardText.TextColor3 = Color3.fromRGB(255, 235, 130)
boardText.Font = Enum.Font.FredokaOne
boardText.TextSize = 26
boardText.TextYAlignment = Enum.TextYAlignment.Top
boardText.Text = "🏆 TOP PARQUES DO SERVIDOR 🏆"
boardText.Parent = boardGui

task.spawn(function()
	while true do
		task.wait(8)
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
		local lines = { "🏆 TOP PARQUES DO SERVIDOR 🏆\n" }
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
			NotifyPlayer:FireAllClients("🔥 EVENTO: HORA DO RUSH! 2x Dinheiro em todos os parques por 60s!", "success")
			task.delay(60, function()
				Workspace:SetAttribute("RushHourActive", false)
				NotifyPlayer:FireAllClients("⏰ A Hora do Rush terminou!", "info")
			end)
		else
			NotifyPlayer:FireAllClients("✨ EVENTO: CHUVA DE FICHAS DOURADAS na Praça Central!", "cash")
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
					coin:Destroy()
					local d = DataManager.getData(p)
					if d then
						d.Cash += 1000
						updateLeaderstatsCash(p, d.Cash)
						NotifyPlayer:FireClient(p, "✨ Ficha Dourada coletada! +$1,000", "cash")
					end
				end)
			end
		end
	end
end)

Players.PlayerAdded:Connect(function(player)
	joinTimes[player.UserId] = os.clock()
	claimedPlaytime[player.UserId] = {}
	player.CharacterAdded:Connect(function()
		task.wait(1)
		spawnEquippedPet(player)
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	joinTimes[player.UserId] = nil
	claimedPlaytime[player.UserId] = nil
	lastWheelSpin[player.UserId] = nil
	if activePetParts[player.UserId] then
		activePetParts[player.UserId]:Destroy()
		activePetParts[player.UserId] = nil
	end
end)
