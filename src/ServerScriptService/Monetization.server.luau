--!strict
-- Monetization.server.luau
-- Integração pronta com MarketplaceService (Gamepasses e Developer Products) com StateSync imediato

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TycoonConfig = require(Shared:WaitForChild("TycoonConfig"))
local NumberFormat = require(Shared:WaitForChild("NumberFormat"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local PlotManager = require(script.Parent:WaitForChild("PlotManager"))
local StateSync = require(script.Parent:WaitForChild("StateSync"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent

local function applySkinToOwnedPlot(player: Player, skin: TycoonConfig.CustomSkin)
	local plotsFolder = Workspace:FindFirstChild("TycoonPlots")
	if not plotsFolder then
		return
	end
	for _, plotModel in ipairs(plotsFolder:GetChildren()) do
		if plotModel:IsA("Model") and plotModel:GetAttribute("OwnerUserId") == player.UserId then
			PlotManager.applySkin(plotModel, skin)
			break
		end
	end
end

-- Verifica Gamepasses ao entrar no jogo
Players.PlayerAdded:Connect(function(player: Player)
	task.defer(function()
		local data = DataManager.getData(player)
		if not data then
			return
		end
		local changed = false
		for upgradeId, passId in pairs(TycoonConfig.Gamepasses) do
			if passId > 0 then
				local ok, owns = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
				end)
				if ok and owns then
					data.Upgrades[upgradeId] = true
					changed = true
				end
			end
		end
		if changed then
			StateSync.sync(player)
		end
	end)
end)

-- Concede Gamepass imediatamente após compra
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, wasPurchased: boolean)
	if not wasPurchased then
		return
	end
	local data = DataManager.getData(player)
	if not data then
		return
	end
	for upgradeId, configuredId in pairs(TycoonConfig.Gamepasses) do
		if configuredId == passId and passId > 0 then
			data.Upgrades[upgradeId] = true
			StateSync.sync(player)
			NotifyPlayer:FireClient(player, "💎 Gamepass ativado: " .. upgradeId .. "!", "success")
		end
	end
end)

-- Processa Developer Products (pacotes de dinheiro e skins por Robux)
MarketplaceService.ProcessReceipt = function(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = DataManager.getData(player)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local cashGrant = TycoonConfig.DevProducts[receiptInfo.ProductId]
	if cashGrant then
		data.Cash += cashGrant
		StateSync.sync(player)
		NotifyPlayer:FireClient(player, "💎 Compra concluída: +" .. NumberFormat.formatCash(cashGrant) .. "!", "cash")
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	for _, skin in ipairs(TycoonConfig.CustomSkins) do
		if skin.DevProductId > 0 and skin.DevProductId == receiptInfo.ProductId then
			data.UnlockedSkins[skin.Id] = true
			data.EquippedSkins[skin.TargetItemId] = skin.Id
			applySkinToOwnedPlot(player, skin)
			StateSync.sync(player)
			NotifyPlayer:FireClient(player, "💎 " .. skin.Icon .. " " .. skin.Name .. " desbloqueado via Robux!", "success")
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
	end

	return Enum.ProductPurchaseDecision.NotProcessedYet
end
