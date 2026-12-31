--!strict
-- SkinShopManager.server.luau
-- Gerencia compra (Dinheiro ou Robux) e aplicação limpa de Skins 3D nas atrações do parque

local MarketplaceService = game:GetService("MarketplaceService")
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
local BuildEffect = Remotes:WaitForChild("BuildEffect") :: RemoteEvent
local BuySkinCash = Remotes:WaitForChild("BuySkinCash") :: RemoteFunction
local BuySkinRobux = Remotes:WaitForChild("BuySkinRobux") :: RemoteFunction
local EquipSkin = Remotes:WaitForChild("EquipSkin") :: RemoteFunction

local function findPlayerPlotModel(player: Player): Model?
	local plotsFolder = Workspace:FindFirstChild("TycoonPlots")
	if not plotsFolder then
		return nil
	end
	for _, plotModel in ipairs(plotsFolder:GetChildren()) do
		if plotModel:IsA("Model") and plotModel:GetAttribute("OwnerUserId") == player.UserId then
			return plotModel
		end
	end
	return nil
end

local function applySingleSkin(player: Player, skin: TycoonConfig.CustomSkin)
	local plotModel = findPlayerPlotModel(player)
	if not plotModel then
		return
	end
	PlotManager.applySkin(plotModel, skin)

	local item = TycoonConfig.ItemsById[skin.TargetItemId]
	local posAttr = plotModel:GetAttribute("OriginPosition")
	local rotAttr = plotModel:GetAttribute("OriginRotationY")
	if item and typeof(posAttr) == "Vector3" and type(rotAttr) == "number" then
		local origin = CFrame.new(posAttr) * CFrame.Angles(0, math.rad(rotAttr), 0)
		local fxPos = (origin * CFrame.new(item.BuildOffset)).Position + Vector3.new(0, 6, 0)
		BuildEffect:FireClient(player, fxPos, skin.PrimaryColor)
	end
end

-- Comprar Skin com Dinheiro do Jogo
BuySkinCash.OnServerInvoke = function(player: Player, skinId: string)
	local skin = TycoonConfig.CustomSkinsById[skinId]
	if not skin then
		return false, "Item customizável não encontrado."
	end
	local data = DataManager.getData(player)
	if not data then
		return false, "Dados não carregados."
	end
	if data.UnlockedSkins[skinId] then
		return false, "Você já possui este item!"
	end
	if skin.CashCost <= 0 then
		return false, "Este item exclusivo só pode ser comprado com Robux!"
	end
	if data.Cash < skin.CashCost then
		return false, "Você precisa de " .. NumberFormat.formatCash(skin.CashCost) .. "!"
	end

	data.Cash -= skin.CashCost
	data.UnlockedSkins[skinId] = true
	data.EquippedSkins[skin.TargetItemId] = skinId

	applySingleSkin(player, skin)
	StateSync.sync(player)
	NotifyPlayer:FireClient(player, skin.Icon .. " Comprado e equipado: " .. skin.Name .. "!", "success")
	return true, "Comprado com sucesso!"
end

-- Comprar Skin com Robux (Developer Product)
BuySkinRobux.OnServerInvoke = function(player: Player, skinId: string)
	local skin = TycoonConfig.CustomSkinsById[skinId]
	if not skin then
		return false, "Item customizável não encontrado."
	end
	if skin.RobuxPrice <= 0 then
		return false, "Este item só pode ser comprado com dinheiro do jogo!"
	end
	local data = DataManager.getData(player)
	if not data then
		return false, "Dados não carregados."
	end
	if data.UnlockedSkins[skinId] then
		return false, "Você já possui este item!"
	end

	if skin.DevProductId <= 0 then
		NotifyPlayer:FireClient(player, "Configure o DevProductId de '" .. skin.Name .. "' em TycoonConfig.luau.", "info")
		return false, "ID de Robux não configurado ainda."
	end

	MarketplaceService:PromptProductPurchase(player, skin.DevProductId)
	return true, "Abrindo loja do Roblox..."
end

-- Equipar Skin já desbloqueada
EquipSkin.OnServerInvoke = function(player: Player, skinId: string)
	local skin = TycoonConfig.CustomSkinsById[skinId]
	if not skin then
		return false, "Item não encontrado."
	end
	local data = DataManager.getData(player)
	if not data or not data.UnlockedSkins[skinId] then
		return false, "Compre este item antes de equipar!"
	end

	data.EquippedSkins[skin.TargetItemId] = skinId
	applySingleSkin(player, skin)
	StateSync.sync(player)
	NotifyPlayer:FireClient(player, skin.Icon .. " Equipado: " .. skin.Name .. "!", "success")
	return true, "Equipado!"
end
