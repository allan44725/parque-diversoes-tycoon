--!strict
-- SkinShopManager.server.luau
-- Gerencia compra (Dinheiro ou Robux) e aplicação de Itens Customizáveis (Skins) nas atrações do parque

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TycoonConfig = require(Shared:WaitForChild("TycoonConfig"))
local NumberFormat = require(Shared:WaitForChild("NumberFormat"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local PlotManager = require(script.Parent:WaitForChild("PlotManager"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent
local BuySkinCash = Remotes:WaitForChild("BuySkinCash") :: RemoteFunction
local BuySkinRobux = Remotes:WaitForChild("BuySkinRobux") :: RemoteFunction
local EquipSkin = Remotes:WaitForChild("EquipSkin") :: RemoteFunction

local function findPlayerPlotModel(player: Player): Model?
	local plotsFolder = Workspace:FindFirstChild("TycoonPlots")
	if not plotsFolder then
		return nil
	end
	local upperName = string.upper(player.DisplayName)
	for _, plotModel in ipairs(plotsFolder:GetChildren()) do
		if plotModel:IsA("Model") then
			local sign = plotModel:FindFirstChild("ArchSign") :: BasePart?
			local sg = if sign then sign:FindFirstChildOfClass("SurfaceGui") else nil
			local lbl = if sg then sg:FindFirstChildOfClass("TextLabel") else nil
			if lbl and string.find(lbl.Text, upperName, 1, true) then
				return plotModel
			end
		end
	end
	return nil
end

local function updateLeaderstatsCash(player: Player, cash: number)
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		local c = ls:FindFirstChild("Dinheiro") :: IntValue?
		if c then
			c.Value = cash
		end
	end
end

local function applyPlayerEquippedSkins(player: Player)
	local data = DataManager.getData(player)
	if not data then
		return
	end
	local plotModel = findPlayerPlotModel(player)
	if not plotModel then
		return
	end
	for _, skinId in pairs(data.EquippedSkins) do
		local skin = TycoonConfig.CustomSkinsById[skinId]
		if skin then
			PlotManager.applySkin(plotModel, skin)
		end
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
	if data.Cash < skin.CashCost then
		return false, "Você precisa de " .. NumberFormat.formatCash(skin.CashCost) .. "!"
	end

	data.Cash -= skin.CashCost
	data.UnlockedSkins[skinId] = true
	data.EquippedSkins[skin.TargetItemId] = skinId
	updateLeaderstatsCash(player, data.Cash)

	applyPlayerEquippedSkins(player)
	NotifyPlayer:FireClient(player, skin.Icon .. " Customizável comprado e equipado: " .. skin.Name .. "!", "success")
	return true, "Comprado com sucesso!"
end

-- Comprar Skin com Robux (Developer Product)
BuySkinRobux.OnServerInvoke = function(player: Player, skinId: string)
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

	if skin.DevProductId <= 0 then
		NotifyPlayer:FireClient(player, "Configure o DevProductId de '" .. skin.Name .. "' em TycoonConfig.luau para vender por Robux!", "info")
		return false, "ID de Robux não configurado ainda."
	end

	MarketplaceService:PromptProductPurchase(player, skin.DevProductId)
	return true, "Abrindo janela do Roblox..."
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
	applyPlayerEquippedSkins(player)
	NotifyPlayer:FireClient(player, skin.Icon .. " Equipado: " .. skin.Name .. "!", "success")
	return true, "Equipado!"
end

-- Reaplica automaticamente skins equipadas sempre que o jogador construir uma nova atração
task.spawn(function()
	local plotsFolder = Workspace:WaitForChild("TycoonPlots", 10)
	if not plotsFolder then
		return
	end
	for _, plotModel in ipairs(plotsFolder:GetChildren()) do
		local builds = plotModel:FindFirstChild("Builds")
		if builds then
			builds.ChildAdded:Connect(function(child)
				task.wait(0.2)
				for _, player in ipairs(game:GetService("Players"):GetPlayers()) do
					local d = DataManager.getData(player)
					if d and findPlayerPlotModel(player) == plotModel then
						local equippedId = d.EquippedSkins[child.Name]
						if equippedId then
							local skin = TycoonConfig.CustomSkinsById[equippedId]
							if skin then
								PlotManager.applySkin(plotModel :: Model, skin)
							end
						end
					end
				end
			end)
		end
	end
end)
