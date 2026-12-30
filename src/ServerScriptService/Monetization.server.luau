--!strict
-- Monetization.server.luau
-- Integração pronta com MarketplaceService (Gamepasses e Developer Products)

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TycoonConfig = require(Shared:WaitForChild("TycoonConfig"))
local NumberFormat = require(Shared:WaitForChild("NumberFormat"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent

-- Verifica Gamepasses ao entrar no jogo
Players.PlayerAdded:Connect(function(player: Player)
	task.defer(function()
		local data = DataManager.getData(player)
		if not data then
			return
		end
		for upgradeId, passId in pairs(TycoonConfig.Gamepasses) do
			if passId > 0 then
				local ok, owns = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
				end)
				if ok and owns then
					data.Upgrades[upgradeId] = true
				end
			end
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
			NotifyPlayer:FireClient(player, "💎 Gamepass ativado: " .. upgradeId .. "!", "success")
		end
	end
end)

-- Processa Developer Products (pacotes de dinheiro por Robux)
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
		local ls = player:FindFirstChild("leaderstats")
		if ls then
			local c = ls:FindFirstChild("Dinheiro") :: IntValue?
			if c then
				c.Value = data.Cash
			end
		end
		NotifyPlayer:FireClient(player, "💎 Compra concluída: +" .. NumberFormat.formatCash(cashGrant) .. "!", "cash")
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	-- Verifica se o Developer Product é um Item Customizável (Skin)
	for _, skin in ipairs(TycoonConfig.CustomSkins) do
		if skin.DevProductId > 0 and skin.DevProductId == receiptInfo.ProductId then
			data.UnlockedSkins[skin.Id] = true
			data.EquippedSkins[skin.TargetItemId] = skin.Id
			NotifyPlayer:FireClient(player, "💎 " .. skin.Icon .. " " .. skin.Name .. " desbloqueado via Robux!", "success")
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
	end

	return Enum.ProductPurchaseDecision.NotProcessedYet
end
