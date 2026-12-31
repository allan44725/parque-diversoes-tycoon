--!strict
-- TycoonServer.server.luau
-- Controlador principal do Parque de Diversões Tycoon (Plots, Droppers, Coletor, Loja e Rebirth)

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TycoonConfig = require(Shared:WaitForChild("TycoonConfig"))
local NumberFormat = require(Shared:WaitForChild("NumberFormat"))

local DataManager = require(script.Parent:WaitForChild("DataManager"))
local PlotManager = require(script.Parent:WaitForChild("PlotManager"))
local StateSync = require(script.Parent:WaitForChild("StateSync"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent
local CashFeedback = Remotes:WaitForChild("CashFeedback") :: RemoteEvent
local BuildEffect = Remotes:WaitForChild("BuildEffect") :: RemoteEvent
local BuyUpgrade = Remotes:WaitForChild("BuyUpgrade") :: RemoteFunction
local RequestRebirth = Remotes:WaitForChild("RequestRebirth") :: RemoteFunction
local GetPlayerState = Remotes:WaitForChild("GetPlayerState") :: RemoteFunction

local MAX_DROPS_PER_PLOT = 35

local plots = PlotManager.createAllPlots()
local playerPlots: { [Player]: PlotManager.PlotInstance } = {}
local touchDebounce: { [string]: number } = {}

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

local function getEquippedSkinForItem(data: DataManager.PlayerData, itemId: string): TycoonConfig.CustomSkin?
	local skinId = data.EquippedSkins[itemId]
	if skinId then
		return TycoonConfig.CustomSkinsById[skinId]
	end
	return nil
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
			local built = plot.BuildsFolder:FindFirstChild(item.Id)
			local inMaint = built ~= nil and built:GetAttribute("InMaintenance") == true
			if not inMaint and #plot.DropsFolder:GetChildren() < MAX_DROPS_PER_PLOT then
				local drop = Instance.new("Part")
				drop.Name = "TicketDrop"
				drop.Size = Vector3.new(1.8, 0.35, 1.1)
				drop.Position = spoutPos
				drop.Color = item.DropColor or Color3.fromRGB(255, 221, 87)
				drop.Material = Enum.Material.Neon
				drop.TopSurface = Enum.SurfaceType.Smooth
				drop.BottomSurface = Enum.SurfaceType.Smooth
				drop:SetAttribute("Value", item.DropValue)
				drop.Parent = plot.DropsFolder
				Debris:AddItem(drop, 10)
			end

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
					NotifyPlayer:FireClient(owner, "Faltam " .. NumberFormat.formatCash(item.Cost - pData.Cash) .. " para " .. item.Name .. "!", "error")
					return
				end

				pData.Cash -= item.Cost
				pData.UnlockedItems[item.Id] = true
				btn:Destroy()

				local skin = getEquippedSkinForItem(pData, item.Id)
				local spout = PlotManager.buildItem(plot, item, skin, item.BuildType == "PortalMultiplicador")
				if spout then
					startDropperLoop(plot, item, spout)
				end

				local worldBuildPos = (plot.Origin * CFrame.new(item.BuildOffset)).Position
				BuildEffect:FireClient(owner, worldBuildPos + Vector3.new(0, 4, 0), item.AccentColor)
				if item.BuildType == "PortalMultiplicador" then
					NotifyPlayer:FireClient(owner, "✨ Portal 1.5x ativo por 1 min! Depois, reative por $10K.", "success")
				else
					NotifyPlayer:FireClient(owner, "Construído: " .. item.Name .. "!", "success")
				end
				refreshButtons(plot, pData)
				StateSync.sync(owner)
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
	StateSync.setOwnedPlot(player, plot.Model.Name)
	PlotManager.setOwnerVisuals(plot, player)
	PlotManager.clearPlot(plot)

	-- Reconstrói itens salvos aplicando as skins equipadas imediatamente
	for _, item in ipairs(TycoonConfig.Items) do
		if data.UnlockedItems[item.Id] then
			local skin = getEquippedSkinForItem(data, item.Id)
			local spout = PlotManager.buildItem(plot, item, skin, false)
			if spout then
				startDropperLoop(plot, item, spout)
			end
		end
	end

	refreshButtons(plot, data)
	NotifyPlayer:FireClient(player, "Parque reivindicado! Siga o guia luminoso para construir.", "info")
	StateSync.sync(player)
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

		local portalMult = if PlotManager.isMultiplierActive(plot) then 1.5 else 1
		local earned = math.floor(value * portalMult * StateSync.getCashMultiplier(data))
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
		CashFeedback:FireClient(owner, collected, plot.CollectPad.Position)
		StateSync.sync(owner)
	end)
end

-- Reativação do Portal 1.5x por $10K (+1 minuto)
ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
	if prompt.Name ~= "PortalReactivatePrompt" then
		return
	end
	local plot = playerPlots[player]
	if not plot or not prompt:IsDescendantOf(plot.Model) then
		NotifyPlayer:FireClient(player, "Apenas o dono deste parque pode ativar o Portal 1.5x!", "error")
		return
	end
	if PlotManager.isMultiplierActive(plot) then
		local rem = math.max(1, math.ceil(plot.MultiplierActiveUntil - os.clock()))
		NotifyPlayer:FireClient(player, "O Portal 1.5x já está ativo (" .. tostring(rem) .. "s restantes)!", "info")
		return
	end
	local data = DataManager.getData(player)
	if not data then
		return
	end
	local cost = TycoonConfig.PortalReactivateCost
	if data.Cash < cost then
		NotifyPlayer:FireClient(
			player,
			"Faltam " .. NumberFormat.formatCash(cost - data.Cash) .. " para ativar o Portal 1.5x por 1 min!",
			"error"
		)
		return
	end

	data.Cash -= cost
	PlotManager.activateMultiplierPortal(plot, TycoonConfig.PortalMultiplierDuration)
	local parentPart = prompt.Parent
	if parentPart and parentPart:IsA("BasePart") then
		BuildEffect:FireClient(player, parentPart.Position + Vector3.new(0, 2, 0), Color3.fromRGB(195, 95, 255))
	end
	StateSync.sync(player)
	NotifyPlayer:FireClient(player, "✨ Portal 1.5x reativado por 1 minuto!", "success")
end)

-- Atualiza contagem regressiva e desativação automática do Portal 1.5x a cada 1s
task.spawn(function()
	while true do
		task.wait(1)
		for _, plot in ipairs(plots) do
			if plot.HasMultiplierPortal then
				PlotManager.updatePortalVisuals(plot)
				if not PlotManager.isMultiplierActive(plot) and not plot.PortalNotifiedExpired then
					plot.PortalNotifiedExpired = true
					if plot.Owner then
						NotifyPlayer:FireClient(
							plot.Owner,
							"⏱️ O Portal 1.5x desativou! Reative no totem ao lado por $10K (+1 min).",
							"info"
						)
					end
				end
			end
		end
	end
end)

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
				CashFeedback:FireClient(player, collected, plot.CollectPad.Position)
				StateSync.sync(player)
			end
		end
	end
end)

-- RemoteFunction: Estado inicial do jogador
GetPlayerState.OnServerInvoke = function(player: Player)
	return StateSync.buildPayload(player)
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
	StateSync.sync(player)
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
		return false, "Construa o Castelo ou junte " .. NumberFormat.formatCash(cost) .. " para dar Rebirth!"
	end

	data.Rebirths += 1
	data.Cash = 0
	data.UnlockedItems = {}

	local plot = playerPlots[player]
	if plot then
		PlotManager.clearPlot(plot)
		refreshButtons(plot, data)
		BuildEffect:FireClient(player, (plot.Origin * CFrame.new(0, 5, 32)).Position, Color3.fromRGB(255, 190, 60))
	end

	StateSync.sync(player)
	NotifyPlayer:FireClient(
		player,
		"🔥 REBIRTH #" .. tostring(data.Rebirths) .. "! Multiplicador: " .. string.format("%.1fx", StateSync.getCashMultiplier(data)),
		"success"
	)
	return true, "Rebirth realizado!"
end

-- Entrada e saída de jogadores
Players.PlayerAdded:Connect(function(player: Player)
	local data = DataManager.loadPlayer(player)
	StateSync.initPlayer(player)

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

	StateSync.sync(player)
end)

Players.PlayerRemoving:Connect(function(player: Player)
	local plot = playerPlots[player]
	if plot then
		PlotManager.clearPlot(plot)
		PlotManager.setOwnerVisuals(plot, nil)
		playerPlots[player] = nil
	end
	StateSync.cleanupPlayer(player)
	DataManager.releasePlayer(player)
end)
