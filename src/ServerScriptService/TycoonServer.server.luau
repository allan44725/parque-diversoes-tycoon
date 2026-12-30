--!strict
-- TycoonServer.server.luau
-- Controlador principal do Parque de Diversões Tycoon (Plots, Droppers, Coletor, Loja e Rebirth)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TycoonConfig = require(Shared:WaitForChild("TycoonConfig"))
local NumberFormat = require(Shared:WaitForChild("NumberFormat"))

local DataManager = require(script.Parent:WaitForChild("DataManager"))
local PlotManager = require(script.Parent:WaitForChild("PlotManager"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent
local SyncState = Remotes:WaitForChild("SyncState") :: RemoteEvent
local BuyUpgrade = Remotes:WaitForChild("BuyUpgrade") :: RemoteFunction
local RequestRebirth = Remotes:WaitForChild("RequestRebirth") :: RemoteFunction
local GetPlayerState = Remotes:WaitForChild("GetPlayerState") :: RemoteFunction

local plots = PlotManager.createAllPlots()
local playerPlots: { [Player]: PlotManager.PlotInstance } = {}
local touchDebounce: { [string]: number } = {}

local function getCashMultiplier(data: DataManager.PlayerData): number
	local mult = TycoonConfig.getRebirthMultiplier(data.Rebirths)
	if data.EquippedPet then
		local pet = TycoonConfig.PetsById[data.EquippedPet]
		if pet then
			mult += pet.BonusMultiplier
		end
	end
	if data.Upgrades["DoubleCash"] then
		mult *= 2
	end
	if data.Upgrades["VIPPass"] then
		mult *= 1.5
	end
	if game:GetService("Workspace"):GetAttribute("RushHourActive") == true then
		mult *= 2
	end
	return mult
end

local function updateLeaderstats(player: Player, data: DataManager.PlayerData)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		return
	end
	local cashVal = ls:FindFirstChild("Dinheiro") :: IntValue?
	local rebVal = ls:FindFirstChild("Rebirths") :: IntValue?
	if cashVal then
		cashVal.Value = data.Cash
	end
	if rebVal then
		rebVal.Value = data.Rebirths
	end
end

local function syncClient(player: Player)
	local data = DataManager.getData(player)
	if not data then
		return
	end
	updateLeaderstats(player, data)
	SyncState:FireClient(player, {
		Cash = data.Cash,
		Rebirths = data.Rebirths,
		Multiplier = getCashMultiplier(data),
		Upgrades = data.Upgrades,
		UnlockedCount = (function()
			local c = 0
			for _ in pairs(data.UnlockedItems) do
				c += 1
			end
			return c
		end)(),
		TotalItems = #TycoonConfig.Items,
		CanRebirth = data.UnlockedItems["CasteloDoParque"] == true or data.Cash >= TycoonConfig.getRebirthCost(data.Rebirths),
		RebirthCost = TycoonConfig.getRebirthCost(data.Rebirths),
	})
end

local function applyCharacterUpgrades(player: Player, character: Model)
	local data = DataManager.getData(player)
	if not data then
		return
	end
	local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
	if humanoid then
		humanoid.WalkSpeed = if data.Upgrades["SpeedBoost"] then 28 else 16
	end
	if data.Upgrades["VIPPass"] then
		local hrp = character:FindFirstChild("HumanoidRootPart")
		if hrp and not hrp:FindFirstChild("VIPSparkles") then
			local sp = Instance.new("Sparkles")
			sp.Name = "VIPSparkles"
			sp.SparkleColor = Color3.fromRGB(255, 215, 0)
			sp.Parent = hrp
		end
	end
end

local function startDropperLoop(plot: PlotManager.PlotInstance, item: TycoonConfig.TycoonItem, spoutPos: Vector3)
	if not item.DropValue or not item.DropInterval then
		return
	end
	if plot.ActiveDroppers[item.Id] then
		return
	end
	plot.ActiveDroppers[item.Id] = true

	task.spawn(function()
		while plot.Owner ~= nil and plot.ActiveDroppers[item.Id] do
			local drop = Instance.new("Part")
			drop.Name = "TicketDrop"
			drop.Size = Vector3.new(1.5, 0.9, 1.5)
			drop.Position = spoutPos
			drop.Color = item.DropColor or Color3.fromRGB(255, 221, 87)
			drop.Material = Enum.Material.Neon
			drop.TopSurface = Enum.SurfaceType.Smooth
			drop.BottomSurface = Enum.SurfaceType.Smooth
			drop:SetAttribute("Value", item.DropValue)
			drop.Parent = plot.DropsFolder
			Debris:AddItem(drop, 12)

			task.wait(item.DropInterval)
		end
	end)
end

local function refreshButtons(plot: PlotManager.PlotInstance, data: DataManager.PlayerData)
	for _, item in ipairs(TycoonConfig.Items) do
		local alreadyOwned = data.UnlockedItems[item.Id] == true
		local depMet = (item.Dependency == nil) or (data.UnlockedItems[item.Dependency] == true)

		local existingBtn = plot.ButtonsFolder:FindFirstChild(item.Id)
		if alreadyOwned then
			if existingBtn then
				existingBtn:Destroy()
			end
		elseif depMet and not existingBtn then
			local btn = PlotManager.createButton(plot, item)
			btn.Touched:Connect(function(hit)
				local owner = plot.Owner
				if not owner or not owner.Character or not hit:IsDescendantOf(owner.Character) then
					return
				end
				local key = owner.UserId .. "_btn_" .. item.Id
				if (os.clock() - (touchDebounce[key] or 0)) < 0.7 then
					return
				end
				touchDebounce[key] = os.clock()

				local pData = DataManager.getData(owner)
				if not pData or pData.UnlockedItems[item.Id] then
					return
				end

				if pData.Cash < item.Cost then
					NotifyPlayer:FireClient(owner, "Você precisa de " .. NumberFormat.formatCash(item.Cost) .. " para " .. item.Name .. "!", "error")
					return
				end

				pData.Cash -= item.Cost
				pData.UnlockedItems[item.Id] = true
				btn:Destroy()

				local spout = PlotManager.buildItem(plot, item)
				if spout then
					startDropperLoop(plot, item, spout)
				end

				NotifyPlayer:FireClient(owner, "Construído: " .. item.Name .. "!", "success")
				refreshButtons(plot, pData)
				syncClient(owner)
			end)
		end
	end
end

local function claimPlot(player: Player, plot: PlotManager.PlotInstance)
	if plot.Owner ~= nil or playerPlots[player] ~= nil then
		return
	end
	local data = DataManager.getData(player)
	if not data then
		return
	end

	playerPlots[player] = plot
	PlotManager.setOwnerVisuals(plot, player)
	PlotManager.clearPlot(plot)

	-- Reconstrói itens já salvos no DataStore
	for _, item in ipairs(TycoonConfig.Items) do
		if data.UnlockedItems[item.Id] then
			local spout = PlotManager.buildItem(plot, item)
			if spout then
				startDropperLoop(plot, item, spout)
			end
		end
	end

	refreshButtons(plot, data)
	NotifyPlayer:FireClient(player, "Bem-vindo ao seu Parque de Diversões! Pise no botão verde para começar.", "info")
	syncClient(player)
end

-- Configura eventos de toque em cada um dos 4 plots
for _, plot in ipairs(plots) do
	-- Reivindicar terreno
	plot.ClaimPad.Touched:Connect(function(hit)
		if plot.Owner ~= nil then
			return
		end
		local character = hit.Parent
		if not character then
			return
		end
		local player = Players:GetPlayerFromCharacter(character)
		if not player or playerPlots[player] ~= nil then
			return
		end
		claimPlot(player, plot)
	end)

	-- Sensor do Coletor (fichas que chegam ao final da esteira)
	plot.CollectorSensor.Touched:Connect(function(hit)
		if hit.Parent ~= plot.DropsFolder then
			return
		end
		local value = hit:GetAttribute("Value")
		if type(value) ~= "number" then
			return
		end
		hit:Destroy()

		local owner = plot.Owner
		if not owner then
			return
		end
		local data = DataManager.getData(owner)
		if not data then
			return
		end

		local portalMult = if plot.HasMultiplierPortal then 1.5 else 1
		local earned = math.floor(value * portalMult * getCashMultiplier(data))
		plot.VaultCash += earned
		PlotManager.updateVaultDisplay(plot)
	end)

	-- Pad de Coleta do Cofre
	plot.CollectPad.Touched:Connect(function(hit)
		local owner = plot.Owner
		if not owner or not owner.Character or not hit:IsDescendantOf(owner.Character) then
			return
		end
		if plot.VaultCash <= 0 then
			return
		end
		local key = owner.UserId .. "_collect"
		if (os.clock() - (touchDebounce[key] or 0)) < 0.5 then
			return
		end
		touchDebounce[key] = os.clock()

		local data = DataManager.getData(owner)
		if not data then
			return
		end

		local collected = plot.VaultCash
		plot.VaultCash = 0
		data.Cash += collected
		PlotManager.updateVaultDisplay(plot)
		NotifyPlayer:FireClient(owner, "+" .. NumberFormat.formatCash(collected) .. " coletados!", "cash")
		syncClient(owner)
	end)
end

-- Loop do Upgrade AutoCollector (coleta a cada 3 segundos)
task.spawn(function()
	while true do
		task.wait(3)
		for player, plot in pairs(playerPlots) do
			local data = DataManager.getData(player)
			if data and data.Upgrades["AutoCollector"] and plot.VaultCash > 0 then
				local collected = plot.VaultCash
				plot.VaultCash = 0
				data.Cash += collected
				PlotManager.updateVaultDisplay(plot)
				syncClient(player)
			end
		end
	end
end)

-- RemoteFunction: Estado inicial do jogador
GetPlayerState.OnServerInvoke = function(player: Player)
	local data = DataManager.getData(player)
	if not data then
		return nil
	end
	return {
		Cash = data.Cash,
		Rebirths = data.Rebirths,
		Multiplier = getCashMultiplier(data),
		Upgrades = data.Upgrades,
		CanRebirth = data.UnlockedItems["CasteloDoParque"] == true or data.Cash >= TycoonConfig.getRebirthCost(data.Rebirths),
		RebirthCost = TycoonConfig.getRebirthCost(data.Rebirths),
	}
end

-- RemoteFunction: Comprar Upgrade na Loja
BuyUpgrade.OnServerInvoke = function(player: Player, upgradeId: string)
	if type(upgradeId) ~= "string" then
		return false, "Upgrade inválido."
	end
	local upg = TycoonConfig.UpgradesById[upgradeId]
	if not upg then
		return false, "Upgrade não encontrado."
	end
	local data = DataManager.getData(player)
	if not data then
		return false, "Dados não carregados."
	end
	if data.Upgrades[upgradeId] then
		return false, "Você já possui este upgrade!"
	end
	if data.Cash < upg.Cost then
		return false, "Dinheiro insuficiente (" .. NumberFormat.formatCash(upg.Cost) .. ")."
	end

	data.Cash -= upg.Cost
	data.Upgrades[upgradeId] = true
	if player.Character then
		applyCharacterUpgrades(player, player.Character)
	end
	syncClient(player)
	NotifyPlayer:FireClient(player, "Upgrade desbloqueado: " .. upg.Name .. "!", "success")
	return true, "Comprado com sucesso!"
end

-- RemoteFunction: Fazer Rebirth
RequestRebirth.OnServerInvoke = function(player: Player)
	local data = DataManager.getData(player)
	if not data then
		return false, "Dados não carregados."
	end

	local cost = TycoonConfig.getRebirthCost(data.Rebirths)
	local hasCastle = data.UnlockedItems["CasteloDoParque"] == true
	if not hasCastle and data.Cash < cost then
		return false, "Construa o Castelo do Parque ou junte " .. NumberFormat.formatCash(cost) .. " para dar Rebirth!"
	end

	data.Rebirths += 1
	data.Cash = 0
	data.UnlockedItems = {}

	local plot = playerPlots[player]
	if plot then
		PlotManager.clearPlot(plot)
		refreshButtons(plot, data)
	end

	syncClient(player)
	NotifyPlayer:FireClient(player, "🔥 REBIRTH #" .. tostring(data.Rebirths) .. "! Multiplicador agora: " .. string.format("%.1fx", getCashMultiplier(data)), "success")
	return true, "Rebirth realizado!"
end

-- Entrada e saída de jogadores
Players.PlayerAdded:Connect(function(player: Player)
	local data = DataManager.loadPlayer(player)

	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	ls.Parent = player

	local cashVal = Instance.new("IntValue")
	cashVal.Name = "Dinheiro"
	cashVal.Value = data.Cash
	cashVal.Parent = ls

	local rebVal = Instance.new("IntValue")
	rebVal.Name = "Rebirths"
	rebVal.Value = data.Rebirths
	rebVal.Parent = ls

	player.CharacterAdded:Connect(function(character)
		applyCharacterUpgrades(player, character)
	end)

	syncClient(player)
end)

Players.PlayerRemoving:Connect(function(player: Player)
	local plot = playerPlots[player]
	if plot then
		PlotManager.clearPlot(plot)
		PlotManager.setOwnerVisuals(plot, nil)
		playerPlots[player] = nil
	end
	DataManager.releasePlayer(player)
end)
