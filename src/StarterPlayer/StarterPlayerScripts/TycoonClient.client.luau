--!strict
-- TycoonClient.client.luau
-- Interface do Jogador: HUD de Dinheiro/Rebirth/Multiplicador, Loja de Upgrades, Painel de Rebirth e Notificações

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TycoonConfig = require(Shared:WaitForChild("TycoonConfig"))
local NumberFormat = require(Shared:WaitForChild("NumberFormat"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent
local SyncState = Remotes:WaitForChild("SyncState") :: RemoteEvent
local BuyUpgrade = Remotes:WaitForChild("BuyUpgrade") :: RemoteFunction
local RequestRebirth = Remotes:WaitForChild("RequestRebirth") :: RemoteFunction
local GetPlayerState = Remotes:WaitForChild("GetPlayerState") :: RemoteFunction
local BuySkinCash = Remotes:WaitForChild("BuySkinCash") :: RemoteFunction
local BuySkinRobux = Remotes:WaitForChild("BuySkinRobux") :: RemoteFunction
local EquipSkin = Remotes:WaitForChild("EquipSkin") :: RemoteFunction

local currentState = {
	Cash = 0,
	Rebirths = 0,
	Multiplier = 1,
	Upgrades = {} :: { [string]: boolean },
	CanRebirth = false,
	RebirthCost = TycoonConfig.BaseRebirthCost,
}

-- Cria o ScreenGui principal
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ParqueTycoonHUD"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui

local function addCorner(inst: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
end

local function addStroke(inst: GuiObject, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Parent = inst
end

-- ==========================================
-- BARRA SUPERIOR DE STATUS (HUD)
-- ==========================================
local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.fromOffset(460, 56)
topBar.Position = UDim2.new(0.5, -230, 0, 14)
topBar.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
topBar.BackgroundTransparency = 0.1
topBar.Parent = screenGui
addCorner(topBar, 14)
addStroke(topBar, Color3.fromRGB(70, 90, 130), 2)

local topLayout = Instance.new("UIListLayout")
topLayout.FillDirection = Enum.FillDirection.Horizontal
topLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
topLayout.Padding = UDim.new(0, 16)
topLayout.Parent = topBar

local function makeStatLabel(name: string, text: string, color: Color3): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Name = name
	lbl.Size = UDim2.fromOffset(135, 40)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = color
	lbl.TextScaled = true
	lbl.Font = Enum.Font.FredokaOne
	lbl.Parent = topBar
	return lbl
end

local cashLabel = makeStatLabel("CashLabel", "💰 $0", Color3.fromRGB(85, 239, 196))
local rebirthLabel = makeStatLabel("RebirthLabel", "🔄 0", Color3.fromRGB(255, 177, 66))
local multLabel = makeStatLabel("MultLabel", "⚡ 1.0x", Color3.fromRGB(116, 185, 255))

-- ==========================================
-- BOTÕES LATERAIS (LOJA E REBIRTH)
-- ==========================================
local sideMenu = Instance.new("Frame")
sideMenu.Size = UDim2.fromOffset(140, 120)
sideMenu.Position = UDim2.new(0, 16, 0.5, -60)
sideMenu.BackgroundTransparency = 1
sideMenu.Parent = screenGui

local sideLayout = Instance.new("UIListLayout")
sideLayout.Padding = UDim.new(0, 12)
sideLayout.Parent = sideMenu

local function makeSideButton(text: string, bgColor: Color3): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromOffset(136, 48)
	btn.BackgroundColor3 = bgColor
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.TextScaled = true
	btn.Font = Enum.Font.FredokaOne
	btn.Parent = sideMenu
	addCorner(btn, 12)
	addStroke(btn, Color3.fromRGB(255, 255, 255), 2)
	return btn
end

local shopToggleBtn = makeSideButton("🛒 LOJA", Color3.fromRGB(41, 128, 185))
local rebirthToggleBtn = makeSideButton("🔄 REBIRTH", Color3.fromRGB(211, 84, 0))

-- ==========================================
-- NOTIFICAÇÕES (TOAST)
-- ==========================================
local toastLabel = Instance.new("TextLabel")
toastLabel.Name = "Toast"
toastLabel.Size = UDim2.fromOffset(420, 42)
toastLabel.Position = UDim2.new(0.5, -210, 0, 80)
toastLabel.BackgroundColor3 = Color3.fromRGB(30, 35, 50)
toastLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
toastLabel.TextScaled = true
toastLabel.Font = Enum.Font.GothamBold
toastLabel.Visible = false
toastLabel.Parent = screenGui
addCorner(toastLabel, 10)
addStroke(toastLabel, Color3.fromRGB(255, 255, 255), 1.5)

local toastId = 0
local function showToast(message: string, kind: string?)
	toastId += 1
	local myId = toastId

	if kind == "error" then
		toastLabel.BackgroundColor3 = Color3.fromRGB(192, 57, 43)
	elseif kind == "success" then
		toastLabel.BackgroundColor3 = Color3.fromRGB(39, 174, 96)
	elseif kind == "cash" then
		toastLabel.BackgroundColor3 = Color3.fromRGB(212, 160, 23)
	else
		toastLabel.BackgroundColor3 = Color3.fromRGB(41, 128, 185)
	end

	toastLabel.Text = "  " .. message .. "  "
	toastLabel.Visible = true
	toastLabel.TextTransparency = 0
	toastLabel.BackgroundTransparency = 0.1

	task.delay(3, function()
		if toastId == myId then
			local tween = TweenService:Create(toastLabel, TweenInfo.new(0.35), {
				BackgroundTransparency = 1,
				TextTransparency = 1,
			})
			tween:Play()
			tween.Completed:Wait()
			if toastId == myId then
				toastLabel.Visible = false
			end
		end
	end)
end

-- ==========================================
-- PAINEL DA LOJA DE UPGRADES
-- ==========================================
local shopFrame = Instance.new("Frame")
shopFrame.Name = "ShopModal"
shopFrame.Size = UDim2.fromOffset(500, 420)
shopFrame.Position = UDim2.new(0.5, -250, 0.5, -210)
shopFrame.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
shopFrame.Visible = false
shopFrame.Parent = screenGui
addCorner(shopFrame, 16)
addStroke(shopFrame, Color3.fromRGB(52, 152, 219), 3)

local shopTitle = Instance.new("TextLabel")
shopTitle.Size = UDim2.new(1, -55, 0, 40)
shopTitle.Position = UDim2.fromOffset(16, 8)
shopTitle.BackgroundTransparency = 1
shopTitle.Text = "🛒 LOJA DO PARQUE"
shopTitle.TextColor3 = Color3.fromRGB(255, 235, 120)
shopTitle.TextScaled = true
shopTitle.TextXAlignment = Enum.TextXAlignment.Left
shopTitle.Font = Enum.Font.FredokaOne
shopTitle.Parent = shopFrame

local shopClose = Instance.new("TextButton")
shopClose.Size = UDim2.fromOffset(36, 36)
shopClose.Position = UDim2.new(1, -44, 0, 10)
shopClose.BackgroundColor3 = Color3.fromRGB(231, 76, 60)
shopClose.Text = "X"
shopClose.TextColor3 = Color3.fromRGB(255, 255, 255)
shopClose.Font = Enum.Font.FredokaOne
shopClose.TextScaled = true
shopClose.Parent = shopFrame
addCorner(shopClose, 8)

-- Abas da Loja (Upgrades vs Customizáveis)
local tabUpgrades = Instance.new("TextButton")
tabUpgrades.Size = UDim2.new(0.46, 0, 0, 34)
tabUpgrades.Position = UDim2.new(0.03, 0, 0, 52)
tabUpgrades.BackgroundColor3 = Color3.fromRGB(41, 128, 185)
tabUpgrades.Text = "⚡ UPGRADES"
tabUpgrades.TextColor3 = Color3.fromRGB(255, 255, 255)
tabUpgrades.TextScaled = true
tabUpgrades.Font = Enum.Font.FredokaOne
tabUpgrades.Parent = shopFrame
addCorner(tabUpgrades, 8)

local tabSkins = Instance.new("TextButton")
tabSkins.Size = UDim2.new(0.46, 0, 0, 34)
tabSkins.Position = UDim2.new(0.51, 0, 0, 52)
tabSkins.BackgroundColor3 = Color3.fromRGB(52, 60, 82)
tabSkins.Text = "🎨 CUSTOMIZÁVEIS"
tabSkins.TextColor3 = Color3.fromRGB(255, 255, 255)
tabSkins.TextScaled = true
tabSkins.Font = Enum.Font.FredokaOne
tabSkins.Parent = shopFrame
addCorner(tabSkins, 8)

local shopList = Instance.new("ScrollingFrame")
shopList.Size = UDim2.new(1, -24, 1, -102)
shopList.Position = UDim2.fromOffset(12, 94)
shopList.BackgroundTransparency = 1
shopList.ScrollBarThickness = 6
shopList.CanvasSize = UDim2.fromOffset(0, #TycoonConfig.ShopUpgrades * 82)
shopList.Parent = shopFrame

local shopListLayout = Instance.new("UIListLayout")
shopListLayout.Padding = UDim.new(0, 10)
shopListLayout.Parent = shopList

local skinsList = Instance.new("ScrollingFrame")
skinsList.Size = UDim2.new(1, -24, 1, -102)
skinsList.Position = UDim2.fromOffset(12, 94)
skinsList.BackgroundTransparency = 1
skinsList.ScrollBarThickness = 6
skinsList.CanvasSize = UDim2.fromOffset(0, #TycoonConfig.CustomSkins * 92)
skinsList.Visible = false
skinsList.Parent = shopFrame

local skinsListLayout = Instance.new("UIListLayout")
skinsListLayout.Padding = UDim.new(0, 10)
skinsListLayout.Parent = skinsList

tabUpgrades.MouseButton1Click:Connect(function()
	shopList.Visible = true
	skinsList.Visible = false
	tabUpgrades.BackgroundColor3 = Color3.fromRGB(41, 128, 185)
	tabSkins.BackgroundColor3 = Color3.fromRGB(52, 60, 82)
end)

tabSkins.MouseButton1Click:Connect(function()
	shopList.Visible = false
	skinsList.Visible = true
	tabSkins.BackgroundColor3 = Color3.fromRGB(155, 89, 182)
	tabUpgrades.BackgroundColor3 = Color3.fromRGB(52, 60, 82)
end)

local upgradeButtons: { [string]: TextButton } = {}

for _, upg in ipairs(TycoonConfig.ShopUpgrades) do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -8, 0, 72)
	row.BackgroundColor3 = Color3.fromRGB(36, 42, 60)
	row.Parent = shopList
	addCorner(row, 10)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(0.65, 0, 0, 28)
	nameLbl.Position = UDim2.fromOffset(12, 6)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = upg.Icon .. " " .. upg.Name
	nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextScaled = true
	nameLbl.Font = Enum.Font.FredokaOne
	nameLbl.Parent = row

	local descLbl = Instance.new("TextLabel")
	descLbl.Size = UDim2.new(0.65, 0, 0, 32)
	descLbl.Position = UDim2.fromOffset(12, 34)
	descLbl.BackgroundTransparency = 1
	descLbl.Text = upg.Description
	descLbl.TextColor3 = Color3.fromRGB(190, 200, 220)
	descLbl.TextXAlignment = Enum.TextXAlignment.Left
	descLbl.TextWrapped = true
	descLbl.TextSize = 13
	descLbl.Font = Enum.Font.Gotham
	descLbl.Parent = row

	local buyBtn = Instance.new("TextButton")
	buyBtn.Size = UDim2.fromOffset(115, 42)
	buyBtn.Position = UDim2.new(1, -126, 0.5, -21)
	buyBtn.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
	buyBtn.Text = NumberFormat.formatCash(upg.Cost)
	buyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	buyBtn.TextScaled = true
	buyBtn.Font = Enum.Font.FredokaOne
	buyBtn.Parent = row
	addCorner(buyBtn, 8)

	upgradeButtons[upg.Id] = buyBtn

	buyBtn.MouseButton1Click:Connect(function()
		local ok, msg = BuyUpgrade:InvokeServer(upg.Id)
		if not ok then
			showToast(tostring(msg), "error")
		end
	end)
end

-- Popula a aba de Itens Customizáveis (Skins)
for _, skin in ipairs(TycoonConfig.CustomSkins) do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -8, 0, 82)
	row.BackgroundColor3 = Color3.fromRGB(36, 42, 60)
	row.Parent = skinsList
	addCorner(row, 10)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(0.56, 0, 0, 28)
	nameLbl.Position = UDim2.fromOffset(10, 6)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = skin.Icon .. " " .. skin.Name
	nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextScaled = true
	nameLbl.Font = Enum.Font.FredokaOne
	nameLbl.Parent = row

	local descLbl = Instance.new("TextLabel")
	descLbl.Size = UDim2.new(0.56, 0, 0, 40)
	descLbl.Position = UDim2.fromOffset(10, 36)
	descLbl.BackgroundTransparency = 1
	descLbl.Text = skin.Description
	descLbl.TextColor3 = Color3.fromRGB(190, 200, 220)
	descLbl.TextXAlignment = Enum.TextXAlignment.Left
	descLbl.TextWrapped = true
	descLbl.TextSize = 12
	descLbl.Font = Enum.Font.Gotham
	descLbl.Parent = row

	local cashBtn = Instance.new("TextButton")
	cashBtn.Size = UDim2.fromOffset(90, 32)
	cashBtn.Position = UDim2.new(1, -192, 0, 8)
	cashBtn.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
	cashBtn.Text = "💰 " .. NumberFormat.formatCash(skin.CashCost)
	cashBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	cashBtn.TextScaled = true
	cashBtn.Font = Enum.Font.FredokaOne
	cashBtn.Parent = row
	addCorner(cashBtn, 8)

	local robuxBtn = Instance.new("TextButton")
	robuxBtn.Size = UDim2.fromOffset(90, 32)
	robuxBtn.Position = UDim2.new(1, -96, 0, 8)
	robuxBtn.BackgroundColor3 = Color3.fromRGB(241, 196, 15)
	robuxBtn.Text = "💎 " .. tostring(skin.RobuxPrice) .. " R$"
	robuxBtn.TextColor3 = Color3.fromRGB(30, 30, 30)
	robuxBtn.TextScaled = true
	robuxBtn.Font = Enum.Font.FredokaOne
	robuxBtn.Parent = row
	addCorner(robuxBtn, 8)

	local equipBtn = Instance.new("TextButton")
	equipBtn.Size = UDim2.fromOffset(186, 30)
	equipBtn.Position = UDim2.new(1, -192, 0, 44)
	equipBtn.BackgroundColor3 = Color3.fromRGB(155, 89, 182)
	equipBtn.Text = "🎨 EQUIPAR SKIN"
	equipBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	equipBtn.TextScaled = true
	equipBtn.Font = Enum.Font.FredokaOne
	equipBtn.Parent = row
	addCorner(equipBtn, 8)

	cashBtn.MouseButton1Click:Connect(function()
		local ok, msg = BuySkinCash:InvokeServer(skin.Id)
		if not ok then
			showToast(tostring(msg), "error")
		end
	end)

	robuxBtn.MouseButton1Click:Connect(function()
		local ok, msg = BuySkinRobux:InvokeServer(skin.Id)
		if not ok then
			showToast(tostring(msg), "info")
		end
	end)

	equipBtn.MouseButton1Click:Connect(function()
		local ok, msg = EquipSkin:InvokeServer(skin.Id)
		if not ok then
			showToast(tostring(msg), "error")
		end
	end)
end

-- ==========================================
-- PAINEL DE REBIRTH
-- ==========================================
local rebirthFrame = Instance.new("Frame")
rebirthFrame.Name = "RebirthModal"
rebirthFrame.Size = UDim2.fromOffset(400, 260)
rebirthFrame.Position = UDim2.new(0.5, -200, 0.5, -130)
rebirthFrame.BackgroundColor3 = Color3.fromRGB(28, 24, 40)
rebirthFrame.Visible = false
rebirthFrame.Parent = screenGui
addCorner(rebirthFrame, 16)
addStroke(rebirthFrame, Color3.fromRGB(230, 126, 34), 3)

local rebTitle = Instance.new("TextLabel")
rebTitle.Size = UDim2.new(1, -50, 0, 44)
rebTitle.Position = UDim2.fromOffset(16, 8)
rebTitle.BackgroundTransparency = 1
rebTitle.Text = "🔄 SISTEMA DE REBIRTH"
rebTitle.TextColor3 = Color3.fromRGB(255, 190, 90)
rebTitle.TextScaled = true
rebTitle.TextXAlignment = Enum.TextXAlignment.Left
rebTitle.Font = Enum.Font.FredokaOne
rebTitle.Parent = rebirthFrame

local rebClose = Instance.new("TextButton")
rebClose.Size = UDim2.fromOffset(36, 36)
rebClose.Position = UDim2.new(1, -44, 0, 10)
rebClose.BackgroundColor3 = Color3.fromRGB(231, 76, 60)
rebClose.Text = "X"
rebClose.TextColor3 = Color3.fromRGB(255, 255, 255)
rebClose.Font = Enum.Font.FredokaOne
rebClose.TextScaled = true
rebClose.Parent = rebirthFrame
addCorner(rebClose, 8)

local rebInfo = Instance.new("TextLabel")
rebInfo.Size = UDim2.new(1, -32, 0, 110)
rebInfo.Position = UDim2.fromOffset(16, 60)
rebInfo.BackgroundTransparency = 1
rebInfo.Text = "Reinicie seu parque para ganhar +50% de multiplicador PERMANENTE em todos os ganhos!\n\nSeus Upgrades da Loja são mantidos."
rebInfo.TextColor3 = Color3.fromRGB(235, 235, 245)
rebInfo.TextWrapped = true
rebInfo.TextSize = 16
rebInfo.Font = Enum.Font.GothamMedium
rebInfo.Parent = rebirthFrame

local confirmRebirthBtn = Instance.new("TextButton")
confirmRebirthBtn.Size = UDim2.fromOffset(240, 48)
confirmRebirthBtn.Position = UDim2.new(0.5, -120, 1, -64)
confirmRebirthBtn.BackgroundColor3 = Color3.fromRGB(230, 126, 34)
confirmRebirthBtn.Text = "FAZER REBIRTH"
confirmRebirthBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
confirmRebirthBtn.TextScaled = true
confirmRebirthBtn.Font = Enum.Font.FredokaOne
confirmRebirthBtn.Parent = rebirthFrame
addCorner(confirmRebirthBtn, 10)

confirmRebirthBtn.MouseButton1Click:Connect(function()
	local ok, msg = RequestRebirth:InvokeServer()
	if ok then
		rebirthFrame.Visible = false
	else
		showToast(tostring(msg), "error")
	end
end)

-- ==========================================
-- CONTROLE DE MODAIS E SINCRONIZAÇÃO
-- ==========================================
shopToggleBtn.MouseButton1Click:Connect(function()
	rebirthFrame.Visible = false
	shopFrame.Visible = not shopFrame.Visible
end)
shopClose.MouseButton1Click:Connect(function()
	shopFrame.Visible = false
end)

rebirthToggleBtn.MouseButton1Click:Connect(function()
	shopFrame.Visible = false
	rebirthFrame.Visible = not rebirthFrame.Visible
end)
rebClose.MouseButton1Click:Connect(function()
	rebirthFrame.Visible = false
end)

local function refreshUI()
	cashLabel.Text = "💰 " .. NumberFormat.formatCash(currentState.Cash)
	rebirthLabel.Text = "🔄 " .. tostring(currentState.Rebirths)
	multLabel.Text = string.format("⚡ %.1fx", currentState.Multiplier)

	for _, upg in ipairs(TycoonConfig.ShopUpgrades) do
		local btn = upgradeButtons[upg.Id]
		if btn then
			if currentState.Upgrades[upg.Id] then
				btn.Text = "COMPRADO"
				btn.BackgroundColor3 = Color3.fromRGB(95, 105, 125)
			else
				btn.Text = NumberFormat.formatCash(upg.Cost)
				btn.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
			end
		end
	end

	if currentState.CanRebirth then
		confirmRebirthBtn.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
		confirmRebirthBtn.Text = "🔥 FAZER REBIRTH AGORA!"
	else
		confirmRebirthBtn.BackgroundColor3 = Color3.fromRGB(120, 120, 130)
		confirmRebirthBtn.Text = "Castelo ou " .. NumberFormat.formatCash(currentState.RebirthCost)
	end
end

SyncState.OnClientEvent:Connect(function(state)
	if type(state) == "table" then
		currentState = state
		refreshUI()
	end
end)

NotifyPlayer.OnClientEvent:Connect(function(message, kind)
	showToast(tostring(message), kind)
end)

-- Busca estado inicial ao entrar
local initial = GetPlayerState:InvokeServer()
if type(initial) == "table" then
	currentState = initial
	refreshUI()
end
