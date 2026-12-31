--!strict
-- HUDController.client.luau
-- Interface unificada, limpa e responsiva do Parque de Diversões Tycoon
-- Inclui: HUD compacto, barra de progresso, dock 2x3, modais com animação/ESC, guias de botão e timer ao vivo

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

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
local HatchEgg = Remotes:WaitForChild("HatchEgg") :: RemoteFunction
local EquipPet = Remotes:WaitForChild("EquipPet") :: RemoteFunction
local ClaimQuest = Remotes:WaitForChild("ClaimQuest") :: RemoteFunction
local ClaimPlaytime = Remotes:WaitForChild("ClaimPlaytime") :: RemoteFunction
local SpinWheel = Remotes:WaitForChild("SpinWheel") :: RemoteFunction
local TeleportRequest = Remotes:WaitForChild("TeleportRequest") :: RemoteEvent
local BuySkinCash = Remotes:WaitForChild("BuySkinCash") :: RemoteFunction
local BuySkinRobux = Remotes:WaitForChild("BuySkinRobux") :: RemoteFunction
local EquipSkin = Remotes:WaitForChild("EquipSkin") :: RemoteFunction

-- Estado sincronizado com o servidor
local state = {
	Cash = 0,
	Rebirths = 0,
	Multiplier = 1,
	Upgrades = {} :: { [string]: boolean },
	UnlockedItems = {} :: { [string]: boolean },
	UnlockedCount = 0,
	TotalItems = #TycoonConfig.Items,
	Pets = {} :: { [string]: boolean },
	EquippedPet = nil :: string?,
	ClaimedQuests = {} :: { [string]: boolean },
	UnlockedSkins = {} :: { [string]: boolean },
	EquippedSkins = {} :: { [string]: string },
	PlaytimeElapsed = 0,
	ClaimedPlaytime = {} :: { [string]: boolean },
	WheelCooldownRemaining = 0,
	CanRebirth = false,
	RebirthCost = TycoonConfig.BaseRebirthCost,
	OwnedPlotName = nil :: string?,
	NextItemName = "Barraca de Pipoca",
	WheelMaxPrize = 7,
}
local lastSyncClock = os.clock()
local displayedCash = 0

-- Helpers de estilo
local function addCorner(inst: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
end

local function addStroke(inst: GuiObject, color: Color3, thickness: number, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.Parent = inst
end

local function addHoverScale(btn: TextButton, baseScale: number?)
	local sc = Instance.new("UIScale")
	sc.Scale = baseScale or 1
	sc.Parent = btn
	btn.MouseEnter:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.12), { Scale = (baseScale or 1) * 1.06 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.12), { Scale = baseScale or 1 }):Play()
	end)
	btn.MouseButton1Down:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.08), { Scale = (baseScale or 1) * 0.94 }):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.1), { Scale = (baseScale or 1) * 1.04 }):Play()
	end)
end

-- ScreenGui único
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ParqueTycoonUI"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- Registro de UIScales responsivos nos grupos ancorados
local responsiveScales: { UIScale } = {}
local function attachResponsiveScale(obj: GuiObject): UIScale
	local s = Instance.new("UIScale")
	s.Parent = obj
	table.insert(responsiveScales, s)
	return s
end

local function updateResponsiveScale()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	local ratio = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.62, 1.15)
	for _, s in ipairs(responsiveScales) do
		s.Scale = ratio
	end
end
task.defer(function()
	local cam = Workspace.CurrentCamera
	if cam then
		updateResponsiveScale()
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
	end
end)

-- ==========================================
-- 1. TOPO COMPACTO (Pílula + Barra de Progresso)
-- ==========================================
local topContainer = Instance.new("Frame")
topContainer.Name = "TopStatus"
topContainer.AnchorPoint = Vector2.new(0.5, 0)
topContainer.Position = UDim2.new(0.5, 0, 0, 8)
topContainer.Size = UDim2.fromOffset(360, 64)
topContainer.BackgroundTransparency = 1
topContainer.Parent = screenGui
attachResponsiveScale(topContainer)

local topPill = Instance.new("Frame")
topPill.Size = UDim2.fromOffset(360, 42)
topPill.BackgroundColor3 = Color3.fromRGB(22, 27, 40)
topPill.BackgroundTransparency = 0.14
topPill.Parent = topContainer
addCorner(topPill, 21)
addStroke(topPill, Color3.fromRGB(95, 125, 175), 1.5, 0.25)

local topLayout = Instance.new("UIListLayout")
topLayout.FillDirection = Enum.FillDirection.Horizontal
topLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
topLayout.Padding = UDim.new(0, 12)
topLayout.Parent = topPill

local function makeStatLabel(text: string, width: number, color: Color3): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromOffset(width, 30)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = color
	lbl.TextScaled = true
	lbl.Font = Enum.Font.FredokaOne
	lbl.Parent = topPill
	return lbl
end

local cashLabel = makeStatLabel("💰 $0", 136, Color3.fromRGB(95, 245, 195))
local multLabel = makeStatLabel("⚡ 1.0x", 92, Color3.fromRGB(115, 195, 255))
local rebLabel = makeStatLabel("🔄 0", 82, Color3.fromRGB(255, 185, 78))

-- Barra fina de progresso do parque
local progBg = Instance.new("Frame")
progBg.AnchorPoint = Vector2.new(0.5, 0)
progBg.Position = UDim2.new(0.5, 0, 0, 46)
progBg.Size = UDim2.fromOffset(230, 16)
progBg.BackgroundColor3 = Color3.fromRGB(20, 24, 36)
progBg.BackgroundTransparency = 0.2
progBg.Parent = topContainer
addCorner(progBg, 8)
addStroke(progBg, Color3.fromRGB(70, 90, 128), 1, 0.4)

local progFill = Instance.new("Frame")
progFill.Size = UDim2.fromScale(0, 1)
progFill.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
progFill.BorderSizePixel = 0
progFill.Parent = progBg
addCorner(progFill, 8)

local progText = Instance.new("TextLabel")
progText.Size = UDim2.fromScale(1, 1)
progText.BackgroundTransparency = 1
progText.Text = "🎢 Parque: 0/" .. tostring(#TycoonConfig.Items)
progText.TextColor3 = Color3.fromRGB(255, 255, 255)
progText.TextSize = 11
progText.Font = Enum.Font.GothamBold
progText.ZIndex = 2
progText.Parent = progBg

-- ==========================================
-- 2. TOAST DISCRETO ABAIXO DA BARRA
-- ==========================================
local toastLabel = Instance.new("TextLabel")
toastLabel.Name = "Toast"
toastLabel.AnchorPoint = Vector2.new(0.5, 0)
toastLabel.Position = UDim2.new(0.5, 0, 0, 76)
toastLabel.Size = UDim2.fromOffset(320, 32)
toastLabel.BackgroundColor3 = Color3.fromRGB(26, 32, 48)
toastLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
toastLabel.TextScaled = true
toastLabel.Font = Enum.Font.GothamBold
toastLabel.Visible = false
toastLabel.ZIndex = 10
toastLabel.Parent = screenGui
addCorner(toastLabel, 16)
addStroke(toastLabel, Color3.fromRGB(255, 255, 255), 1.2, 0.35)
attachResponsiveScale(toastLabel)

local toastPad = Instance.new("UIPadding")
toastPad.PaddingLeft = UDim.new(0, 14)
toastPad.PaddingRight = UDim.new(0, 14)
toastPad.PaddingTop = UDim.new(0, 4)
toastPad.PaddingBottom = UDim.new(0, 4)
toastPad.Parent = toastLabel

local toastId = 0
local function showToast(msg: string, kind: string?)
	toastId += 1
	local myId = toastId
	if kind == "error" then
		toastLabel.BackgroundColor3 = Color3.fromRGB(190, 56, 48)
	elseif kind == "success" then
		toastLabel.BackgroundColor3 = Color3.fromRGB(36, 165, 92)
	elseif kind == "cash" then
		toastLabel.BackgroundColor3 = Color3.fromRGB(205, 152, 22)
	else
		toastLabel.BackgroundColor3 = Color3.fromRGB(38, 118, 185)
	end
	toastLabel.Text = msg
	toastLabel.Visible = true
	toastLabel.TextTransparency = 0
	toastLabel.BackgroundTransparency = 0.08
	task.delay(2.8, function()
		if toastId == myId then
			local tw = TweenService:Create(toastLabel, TweenInfo.new(0.3), {
				BackgroundTransparency = 1,
				TextTransparency = 1,
			})
			tw:Play()
			tw.Completed:Wait()
			if toastId == myId then
				toastLabel.Visible = false
			end
		end
	end)
end

-- ==========================================
-- 3. DOCK COMPACTO À ESQUERDA (Grade 2x3)
-- ==========================================
local dock = Instance.new("Frame")
dock.Name = "LeftDock"
dock.AnchorPoint = Vector2.new(0, 0.5)
dock.Position = UDim2.new(0, 12, 0.5, 0)
dock.Size = UDim2.fromOffset(138, 212)
dock.BackgroundTransparency = 1
dock.Parent = screenGui
attachResponsiveScale(dock)

local dockGrid = Instance.new("UIGridLayout")
dockGrid.CellSize = UDim2.fromOffset(64, 64)
dockGrid.CellPadding = UDim2.fromOffset(8, 8)
dockGrid.SortOrder = Enum.SortOrder.LayoutOrder
dockGrid.Parent = dock

local function makeDockTile(order: number, icon: string, label: string, bg: Color3): (TextButton, Frame)
	local b = Instance.new("TextButton")
	b.LayoutOrder = order
	b.BackgroundColor3 = bg
	b.Text = ""
	b.AutoButtonColor = false
	b.Parent = dock
	addCorner(b, 14)
	addStroke(b, Color3.fromRGB(255, 255, 255), 1.8, 0.3)
	addHoverScale(b, 1)

	local ic = Instance.new("TextLabel")
	ic.Size = UDim2.fromScale(1, 0.56)
	ic.Position = UDim2.fromScale(0, 0.06)
	ic.BackgroundTransparency = 1
	ic.Text = icon
	ic.TextScaled = true
	ic.Font = Enum.Font.FredokaOne
	ic.Parent = b

	local tx = Instance.new("TextLabel")
	tx.Size = UDim2.fromScale(0.92, 0.3)
	tx.Position = UDim2.fromScale(0.04, 0.64)
	tx.BackgroundTransparency = 1
	tx.Text = label
	tx.TextColor3 = Color3.fromRGB(255, 255, 255)
	tx.TextScaled = true
	tx.Font = Enum.Font.FredokaOne
	tx.Parent = b

	local badge = Instance.new("Frame")
	badge.Size = UDim2.fromOffset(14, 14)
	badge.Position = UDim2.new(1, -10, 0, -4)
	badge.BackgroundColor3 = Color3.fromRGB(255, 65, 65)
	badge.Visible = false
	badge.ZIndex = 4
	badge.Parent = b
	addCorner(badge, 7)
	addStroke(badge, Color3.fromRGB(255, 255, 255), 1.5, 0)

	return b, badge
end

local shopBtn = makeDockTile(1, "🛒", "LOJA", Color3.fromRGB(41, 128, 185))
local petsBtn = makeDockTile(2, "🐾", "PETS", Color3.fromRGB(142, 68, 173))
local questsBtn, questsBadge = makeDockTile(3, "🏆", "MISSÕES", Color3.fromRGB(39, 174, 96))
local rewardsBtn, rewardsBadge = makeDockTile(4, "🎁", "PRÊMIOS", Color3.fromRGB(230, 126, 34))
local rebirthBtn, rebirthBadge = makeDockTile(5, "🔄", "REBIRTH", Color3.fromRGB(185, 82, 24))

-- ==========================================
-- 4. MINI NAVEGAÇÃO INFERIOR (Base central)
-- ==========================================
local bottomNav = Instance.new("Frame")
bottomNav.Name = "BottomNav"
bottomNav.AnchorPoint = Vector2.new(0.5, 1)
bottomNav.Position = UDim2.new(0.5, 0, 1, -12)
bottomNav.Size = UDim2.fromOffset(230, 34)
bottomNav.BackgroundColor3 = Color3.fromRGB(22, 27, 40)
bottomNav.BackgroundTransparency = 0.16
bottomNav.Parent = screenGui
addCorner(bottomNav, 17)
addStroke(bottomNav, Color3.fromRGB(95, 125, 175), 1.5, 0.35)
attachResponsiveScale(bottomNav)

local navLayout = Instance.new("UIListLayout")
navLayout.FillDirection = Enum.FillDirection.Horizontal
navLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
navLayout.VerticalAlignment = Enum.VerticalAlignment.Center
navLayout.Padding = UDim.new(0, 6)
navLayout.Parent = bottomNav

local function makeNavBtn(text: string, col: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(106, 26)
	b.BackgroundColor3 = col
	b.Text = text
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.TextSize = 12
	b.Font = Enum.Font.FredokaOne
	b.Parent = bottomNav
	addCorner(b, 13)
	return b
end

local myParkBtn = makeNavBtn("📍 Meu Parque", Color3.fromRGB(41, 128, 185))
local plazaBtn = makeNavBtn("🏛️ Praça", Color3.fromRGB(58, 76, 102))

myParkBtn.MouseButton1Click:Connect(function()
	TeleportRequest:FireServer("MyPlot")
end)
plazaBtn.MouseButton1Click:Connect(function()
	TeleportRequest:FireServer("Plaza")
end)

-- ==========================================
-- 5. GERENCIADOR UNIFICADO DE MODAIS
-- ==========================================
local backdrop = Instance.new("TextButton")
backdrop.Name = "ModalBackdrop"
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.BackgroundColor3 = Color3.fromRGB(8, 10, 18)
backdrop.BackgroundTransparency = 0.48
backdrop.Text = ""
backdrop.AutoButtonColor = false
backdrop.Visible = false
backdrop.ZIndex = 5
backdrop.Parent = screenGui

local activeModal: Frame? = nil
local modalScales: { [Frame]: UIScale } = {}

local function closeModals()
	if activeModal then
		activeModal.Visible = false
		activeModal = nil
	end
	backdrop.Visible = false
end

local function toggleModal(target: Frame)
	if activeModal == target then
		closeModals()
		return
	end
	closeModals()
	activeModal = target
	backdrop.Visible = true
	target.Visible = true
	local sc = modalScales[target]
	if sc then
		local cam = Workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		local targetRatio = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.62, 1.12)
		sc.Scale = targetRatio * 0.88
		TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = targetRatio }):Play()
	end
end

backdrop.MouseButton1Click:Connect(closeModals)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.Escape then
		closeModals()
	end
end)

local function createModalFrame(title: string, width: number, height: number, accent: Color3): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromOffset(width, height)
	f.BackgroundColor3 = Color3.fromRGB(22, 27, 40)
	f.Visible = false
	f.ZIndex = 6
	f.Parent = screenGui
	addCorner(f, 16)
	addStroke(f, accent, 2.5, 0.1)

	local sc = attachResponsiveScale(f)
	modalScales[f] = sc

	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, -56, 0, 38)
	t.Position = UDim2.fromOffset(16, 8)
	t.BackgroundTransparency = 1
	t.Text = title
	t.TextColor3 = Color3.fromRGB(255, 236, 128)
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextScaled = true
	t.Font = Enum.Font.FredokaOne
	t.ZIndex = 7
	t.Parent = f

	local xBtn = Instance.new("TextButton")
	xBtn.Size = UDim2.fromOffset(32, 32)
	xBtn.Position = UDim2.new(1, -42, 0, 11)
	xBtn.BackgroundColor3 = Color3.fromRGB(215, 65, 58)
	xBtn.Text = "X"
	xBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	xBtn.TextScaled = true
	xBtn.Font = Enum.Font.FredokaOne
	xBtn.ZIndex = 7
	xBtn.Parent = f
	addCorner(xBtn, 8)
	xBtn.MouseButton1Click:Connect(closeModals)

	return f
end

local function makeScroll(parent: Frame, topOffset: number, canvasH: number): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Size = UDim2.new(1, -24, 1, -(topOffset + 12))
	s.Position = UDim2.fromOffset(12, topOffset)
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.ScrollBarThickness = 5
	s.CanvasSize = UDim2.fromOffset(0, canvasH)
	s.ZIndex = 7
	s.Parent = parent

	local ll = Instance.new("UIListLayout")
	ll.Padding = UDim.new(0, 8)
	ll.SortOrder = Enum.SortOrder.LayoutOrder
	ll.Parent = s
	return s
end

-- ------------------------------------------
-- MODAL: LOJA (Upgrades + Customizáveis)
-- ------------------------------------------
local shopModal = createModalFrame("🛒 LOJA DO PARQUE", 500, 410, Color3.fromRGB(52, 152, 219))

local tabUpg = Instance.new("TextButton")
tabUpg.Size = UDim2.new(0.46, 0, 0, 32)
tabUpg.Position = UDim2.new(0.03, 0, 0, 50)
tabUpg.BackgroundColor3 = Color3.fromRGB(41, 128, 185)
tabUpg.Text = "⚡ UPGRADES"
tabUpg.TextColor3 = Color3.fromRGB(255, 255, 255)
tabUpg.TextScaled = true
tabUpg.Font = Enum.Font.FredokaOne
tabUpg.ZIndex = 7
tabUpg.Parent = shopModal
addCorner(tabUpg, 8)

local tabSkin = Instance.new("TextButton")
tabSkin.Size = UDim2.new(0.46, 0, 0, 32)
tabSkin.Position = UDim2.new(0.51, 0, 0, 50)
tabSkin.BackgroundColor3 = Color3.fromRGB(48, 56, 76)
tabSkin.Text = "🎨 CUSTOMIZÁVEIS"
tabSkin.TextColor3 = Color3.fromRGB(255, 255, 255)
tabSkin.TextScaled = true
tabSkin.Font = Enum.Font.FredokaOne
tabSkin.ZIndex = 7
tabSkin.Parent = shopModal
addCorner(tabSkin, 8)

local upgList = makeScroll(shopModal, 90, #TycoonConfig.ShopUpgrades * 78)
local skinList = makeScroll(shopModal, 90, #TycoonConfig.CustomSkins * 90)
skinList.Visible = false

tabUpg.MouseButton1Click:Connect(function()
	upgList.Visible = true
	skinList.Visible = false
	tabUpg.BackgroundColor3 = Color3.fromRGB(41, 128, 185)
	tabSkin.BackgroundColor3 = Color3.fromRGB(48, 56, 76)
end)
tabSkin.MouseButton1Click:Connect(function()
	upgList.Visible = false
	skinList.Visible = true
	tabSkin.BackgroundColor3 = Color3.fromRGB(155, 89, 182)
	tabUpg.BackgroundColor3 = Color3.fromRGB(48, 56, 76)
end)

local upgradeBtns: { [string]: TextButton } = {}
for i, upg in ipairs(TycoonConfig.ShopUpgrades) do
	local row = Instance.new("Frame")
	row.LayoutOrder = i
	row.Size = UDim2.new(1, -8, 0, 68)
	row.BackgroundColor3 = Color3.fromRGB(34, 40, 58)
	row.ZIndex = 7
	row.Parent = upgList
	addCorner(row, 10)

	local n = Instance.new("TextLabel")
	n.Size = UDim2.new(0.64, 0, 0, 26)
	n.Position = UDim2.fromOffset(10, 6)
	n.BackgroundTransparency = 1
	n.Text = upg.Icon .. " " .. upg.Name
	n.TextColor3 = Color3.fromRGB(255, 255, 255)
	n.TextXAlignment = Enum.TextXAlignment.Left
	n.TextScaled = true
	n.Font = Enum.Font.FredokaOne
	n.ZIndex = 8
	n.Parent = row

	local d = Instance.new("TextLabel")
	d.Size = UDim2.new(0.64, 0, 0, 30)
	d.Position = UDim2.fromOffset(10, 32)
	d.BackgroundTransparency = 1
	d.Text = upg.Description
	d.TextColor3 = Color3.fromRGB(185, 198, 220)
	d.TextXAlignment = Enum.TextXAlignment.Left
	d.TextWrapped = true
	d.TextSize = 12
	d.Font = Enum.Font.Gotham
	d.ZIndex = 8
	d.Parent = row

	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(118, 40)
	b.Position = UDim2.new(1, -128, 0.5, -20)
	b.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
	b.Text = NumberFormat.formatCash(upg.Cost)
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.TextScaled = true
	b.Font = Enum.Font.FredokaOne
	b.ZIndex = 8
	b.Parent = row
	addCorner(b, 8)
	upgradeBtns[upg.Id] = b

	b.MouseButton1Click:Connect(function()
		local ok, msg = BuyUpgrade:InvokeServer(upg.Id)
		if not ok then
			showToast(tostring(msg), "error")
		end
	end)
end

type SkinRowRefs = { CashBtn: TextButton, RobuxBtn: TextButton, EquipBtn: TextButton, Skin: TycoonConfig.CustomSkin }
local skinRows: { SkinRowRefs } = {}
for i, skin in ipairs(TycoonConfig.CustomSkins) do
	local row = Instance.new("Frame")
	row.LayoutOrder = i
	row.Size = UDim2.new(1, -8, 0, 80)
	row.BackgroundColor3 = Color3.fromRGB(34, 40, 58)
	row.ZIndex = 7
	row.Parent = skinList
	addCorner(row, 10)

	local n = Instance.new("TextLabel")
	n.Size = UDim2.new(0.55, 0, 0, 26)
	n.Position = UDim2.fromOffset(10, 6)
	n.BackgroundTransparency = 1
	n.Text = skin.Icon .. " " .. skin.Name
	n.TextColor3 = Color3.fromRGB(255, 255, 255)
	n.TextXAlignment = Enum.TextXAlignment.Left
	n.TextScaled = true
	n.Font = Enum.Font.FredokaOne
	n.ZIndex = 8
	n.Parent = row

	local d = Instance.new("TextLabel")
	d.Size = UDim2.new(0.55, 0, 0, 38)
	d.Position = UDim2.fromOffset(10, 34)
	d.BackgroundTransparency = 1
	d.Text = skin.Description
	d.TextColor3 = Color3.fromRGB(185, 198, 220)
	d.TextXAlignment = Enum.TextXAlignment.Left
	d.TextWrapped = true
	d.TextSize = 11
	d.Font = Enum.Font.Gotham
	d.ZIndex = 8
	d.Parent = row

	local isRobuxOnly = skin.CashCost <= 0 and skin.RobuxPrice > 0

	local cashB = Instance.new("TextButton")
	if skin.RobuxPrice <= 0 then
		cashB.Size = UDim2.fromOffset(186, 36)
		cashB.Position = UDim2.new(1, -196, 0.5, -18)
	else
		cashB.Size = UDim2.fromOffset(112, 34)
		cashB.Position = UDim2.new(1, -196, 0.5, -17)
	end
	cashB.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
	cashB.Text = "💰 " .. NumberFormat.formatCash(skin.CashCost)
	cashB.TextColor3 = Color3.fromRGB(255, 255, 255)
	cashB.TextScaled = true
	cashB.Font = Enum.Font.FredokaOne
	cashB.Visible = skin.CashCost > 0
	cashB.ZIndex = 8
	cashB.Parent = row
	addCorner(cashB, 8)

	local robuxB = Instance.new("TextButton")
	if isRobuxOnly then
		robuxB.Size = UDim2.fromOffset(186, 36)
		robuxB.Position = UDim2.new(1, -196, 0.5, -18)
		robuxB.BackgroundColor3 = Color3.fromRGB(212, 162, 42)
		robuxB.Text = "💎 " .. tostring(skin.RobuxPrice) .. " Robux"
		robuxB.Font = Enum.Font.FredokaOne
	else
		robuxB.Size = UDim2.fromOffset(70, 34)
		robuxB.Position = UDim2.new(1, -80, 0.5, -17)
		robuxB.BackgroundColor3 = Color3.fromRGB(168, 138, 62)
		robuxB.Text = tostring(skin.RobuxPrice) .. " R$"
		robuxB.Font = Enum.Font.GothamBold
	end
	robuxB.TextColor3 = Color3.fromRGB(255, 252, 240)
	robuxB.TextScaled = true
	robuxB.Visible = skin.RobuxPrice > 0
	robuxB.ZIndex = 8
	robuxB.Parent = row
	addCorner(robuxB, 8)

	local equipB = Instance.new("TextButton")
	equipB.Size = UDim2.fromOffset(186, 36)
	equipB.Position = UDim2.new(1, -196, 0.5, -18)
	equipB.BackgroundColor3 = Color3.fromRGB(155, 89, 182)
	equipB.Text = "EQUIPAR"
	equipB.TextColor3 = Color3.fromRGB(255, 255, 255)
	equipB.TextScaled = true
	equipB.Font = Enum.Font.FredokaOne
	equipB.Visible = false
	equipB.ZIndex = 8
	equipB.Parent = row
	addCorner(equipB, 8)

	table.insert(skinRows, { CashBtn = cashB, RobuxBtn = robuxB, EquipBtn = equipB, Skin = skin })

	cashB.MouseButton1Click:Connect(function()
		local ok, msg = BuySkinCash:InvokeServer(skin.Id)
		if not ok then
			showToast(tostring(msg), "error")
		end
	end)
	robuxB.MouseButton1Click:Connect(function()
		local ok, msg = BuySkinRobux:InvokeServer(skin.Id)
		if not ok then
			showToast(tostring(msg), "info")
		end
	end)
	equipB.MouseButton1Click:Connect(function()
		local ok, msg = EquipSkin:InvokeServer(skin.Id)
		if not ok then
			showToast(tostring(msg), "error")
		end
	end)
end

-- ------------------------------------------
-- MODAL: MASCOTES (PETS)
-- ------------------------------------------
local petsModal = createModalFrame("🐾 MASCOTES DO PARQUE", 450, 360, Color3.fromRGB(155, 89, 182))
local petsList = makeScroll(petsModal, 54, (#TycoonConfig.Pets + 1) * 64)

local hatchBtn = Instance.new("TextButton")
hatchBtn.LayoutOrder = 0
hatchBtn.Size = UDim2.new(1, -8, 0, 50)
hatchBtn.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
hatchBtn.Text = "🥚 CHOCAR OVO (" .. NumberFormat.formatCash(TycoonConfig.EggCost) .. ")"
hatchBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
hatchBtn.TextScaled = true
hatchBtn.Font = Enum.Font.FredokaOne
hatchBtn.ZIndex = 8
hatchBtn.Parent = petsList
addCorner(hatchBtn, 10)
hatchBtn.MouseButton1Click:Connect(function()
	local ok, msg = HatchEgg:InvokeServer()
	if not ok then
		showToast(tostring(msg), "error")
	end
end)

local petBtns: { [string]: TextButton } = {}
for i, pet in ipairs(TycoonConfig.Pets) do
	local row = Instance.new("Frame")
	row.LayoutOrder = i
	row.Size = UDim2.new(1, -8, 0, 54)
	row.BackgroundColor3 = Color3.fromRGB(34, 40, 58)
	row.ZIndex = 7
	row.Parent = petsList
	addCorner(row, 10)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.66, 0, 1, 0)
	lbl.Position = UDim2.fromOffset(10, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = string.format("%s %s · %s (+%d%%)", pet.Icon, pet.Name, pet.Rarity, math.floor(pet.BonusMultiplier * 100))
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextScaled = true
	lbl.Font = Enum.Font.GothamBold
	lbl.ZIndex = 8
	lbl.Parent = row

	local eq = Instance.new("TextButton")
	eq.Size = UDim2.fromOffset(108, 34)
	eq.Position = UDim2.new(1, -118, 0.5, -17)
	eq.BackgroundColor3 = Color3.fromRGB(80, 90, 112)
	eq.Text = "BLOQUEADO"
	eq.TextColor3 = Color3.fromRGB(255, 255, 255)
	eq.TextScaled = true
	eq.Font = Enum.Font.FredokaOne
	eq.ZIndex = 8
	eq.Parent = row
	addCorner(eq, 8)
	petBtns[pet.Id] = eq

	eq.MouseButton1Click:Connect(function()
		local ok, msg = EquipPet:InvokeServer(pet.Id)
		if not ok then
			showToast(tostring(msg), "error")
		end
	end)
end

-- ------------------------------------------
-- MODAL: MISSÕES (QUESTS)
-- ------------------------------------------
local questsModal = createModalFrame("🏆 MISSÕES DO PARQUE", 460, 360, Color3.fromRGB(46, 204, 113))
local questsList = makeScroll(questsModal, 54, #TycoonConfig.Quests * 66)

local questRows: { { Quest: any, Btn: TextButton, Label: TextLabel } } = {}
for i, q in ipairs(TycoonConfig.Quests) do
	local row = Instance.new("Frame")
	row.LayoutOrder = i
	row.Size = UDim2.new(1, -8, 0, 56)
	row.BackgroundColor3 = Color3.fromRGB(34, 40, 58)
	row.ZIndex = 7
	row.Parent = questsList
	addCorner(row, 10)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.66, 0, 1, 0)
	lbl.Position = UDim2.fromOffset(10, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = q.Title .. " (+" .. NumberFormat.formatCash(q.RewardCash) .. ")"
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextScaled = true
	lbl.Font = Enum.Font.GothamBold
	lbl.ZIndex = 8
	lbl.Parent = row

	local cb = Instance.new("TextButton")
	cb.Size = UDim2.fromOffset(112, 34)
	cb.Position = UDim2.new(1, -122, 0.5, -17)
	cb.BackgroundColor3 = Color3.fromRGB(80, 90, 112)
	cb.Text = "0/" .. tostring(q.Target)
	cb.TextColor3 = Color3.fromRGB(255, 255, 255)
	cb.TextScaled = true
	cb.Font = Enum.Font.FredokaOne
	cb.ZIndex = 8
	cb.Parent = row
	addCorner(cb, 8)
	table.insert(questRows, { Quest = q, Btn = cb, Label = lbl })

	cb.MouseButton1Click:Connect(function()
		local ok, msg = ClaimQuest:InvokeServer(q.Id)
		if not ok then
			showToast(tostring(msg), "error")
		end
	end)
end

-- ------------------------------------------
-- MODAL: PRÊMIOS (Abas Tempo + Roleta)
-- ------------------------------------------
local rewardsModal = createModalFrame("🎁 PRÊMIOS & ROLETA", 460, 380, Color3.fromRGB(230, 126, 34))

local tabTime = Instance.new("TextButton")
tabTime.Size = UDim2.new(0.46, 0, 0, 32)
tabTime.Position = UDim2.new(0.03, 0, 0, 50)
tabTime.BackgroundColor3 = Color3.fromRGB(230, 126, 34)
tabTime.Text = "⏱️ TEMPO"
tabTime.TextColor3 = Color3.fromRGB(255, 255, 255)
tabTime.TextScaled = true
tabTime.Font = Enum.Font.FredokaOne
tabTime.ZIndex = 7
tabTime.Parent = rewardsModal
addCorner(tabTime, 8)

local tabWheel = Instance.new("TextButton")
tabWheel.Size = UDim2.new(0.46, 0, 0, 32)
tabWheel.Position = UDim2.new(0.51, 0, 0, 50)
tabWheel.BackgroundColor3 = Color3.fromRGB(48, 56, 76)
tabWheel.Text = "🎡 ROLETA"
tabWheel.TextColor3 = Color3.fromRGB(255, 255, 255)
tabWheel.TextScaled = true
tabWheel.Font = Enum.Font.FredokaOne
tabWheel.ZIndex = 7
tabWheel.Parent = rewardsModal
addCorner(tabWheel, 8)

local timeList = makeScroll(rewardsModal, 90, #TycoonConfig.PlaytimeRewards * 64)
local wheelPanel = Instance.new("Frame")
wheelPanel.Size = UDim2.new(1, -24, 1, -104)
wheelPanel.Position = UDim2.fromOffset(12, 92)
wheelPanel.BackgroundColor3 = Color3.fromRGB(34, 40, 58)
wheelPanel.Visible = false
wheelPanel.ZIndex = 7
wheelPanel.Parent = rewardsModal
addCorner(wheelPanel, 12)

tabTime.MouseButton1Click:Connect(function()
	timeList.Visible = true
	wheelPanel.Visible = false
	tabTime.BackgroundColor3 = Color3.fromRGB(230, 126, 34)
	tabWheel.BackgroundColor3 = Color3.fromRGB(48, 56, 76)
end)
tabWheel.MouseButton1Click:Connect(function()
	timeList.Visible = false
	wheelPanel.Visible = true
	tabWheel.BackgroundColor3 = Color3.fromRGB(231, 76, 60)
	tabTime.BackgroundColor3 = Color3.fromRGB(48, 56, 76)
end)

local playtimeBtns: { { Reward: any, Btn: TextButton } } = {}
for i, r in ipairs(TycoonConfig.PlaytimeRewards) do
	local row = Instance.new("Frame")
	row.LayoutOrder = i
	row.Size = UDim2.new(1, -8, 0, 54)
	row.BackgroundColor3 = Color3.fromRGB(34, 40, 58)
	row.ZIndex = 7
	row.Parent = timeList
	addCorner(row, 10)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.64, 0, 1, 0)
	lbl.Position = UDim2.fromOffset(10, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = "⏱️ " .. r.Label .. " → " .. NumberFormat.formatCash(r.RewardCash)
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextScaled = true
	lbl.Font = Enum.Font.GothamBold
	lbl.ZIndex = 8
	lbl.Parent = row

	local cb = Instance.new("TextButton")
	cb.Size = UDim2.fromOffset(112, 34)
	cb.Position = UDim2.new(1, -122, 0.5, -17)
	cb.BackgroundColor3 = Color3.fromRGB(80, 90, 112)
	cb.Text = r.Label
	cb.TextColor3 = Color3.fromRGB(255, 255, 255)
	cb.TextScaled = true
	cb.Font = Enum.Font.FredokaOne
	cb.ZIndex = 8
	cb.Parent = row
	addCorner(cb, 8)
	table.insert(playtimeBtns, { Reward = r, Btn = cb })

	cb.MouseButton1Click:Connect(function()
		local ok, msg = ClaimPlaytime:InvokeServer(r.Id)
		if not ok then
			showToast(tostring(msg), "error")
		end
	end)
end

-- Aba da Roleta
local wheelIcon = Instance.new("TextLabel")
wheelIcon.Size = UDim2.fromOffset(110, 110)
wheelIcon.AnchorPoint = Vector2.new(0.5, 0)
wheelIcon.Position = UDim2.new(0.5, 0, 0, 18)
wheelIcon.BackgroundTransparency = 1
wheelIcon.Text = "🎡"
wheelIcon.TextScaled = true
wheelIcon.ZIndex = 8
wheelIcon.Parent = wheelPanel

local wheelDesc = Instance.new("TextLabel")
wheelDesc.Size = UDim2.new(1, -30, 0, 62)
wheelDesc.Position = UDim2.fromOffset(15, 130)
wheelDesc.BackgroundTransparency = 1
wheelDesc.Text = "Gire grátis a cada 3 min!\nPrêmio: 2% a 10% da próxima atração."
wheelDesc.TextColor3 = Color3.fromRGB(235, 240, 255)
wheelDesc.TextWrapped = true
wheelDesc.TextSize = 14
wheelDesc.Font = Enum.Font.GothamMedium
wheelDesc.ZIndex = 8
wheelDesc.Parent = wheelPanel

local spinBtn = Instance.new("TextButton")
spinBtn.Size = UDim2.fromOffset(220, 44)
spinBtn.AnchorPoint = Vector2.new(0.5, 1)
spinBtn.Position = UDim2.new(0.5, 0, 1, -20)
spinBtn.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
spinBtn.Text = "GIRAR ROLETA!"
spinBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
spinBtn.TextScaled = true
spinBtn.Font = Enum.Font.FredokaOne
spinBtn.ZIndex = 8
spinBtn.Parent = wheelPanel
addCorner(spinBtn, 10)

spinBtn.MouseButton1Click:Connect(function()
	local spinTw = TweenService:Create(wheelIcon, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Rotation = wheelIcon.Rotation + 360,
	})
	spinTw:Play()
	local ok, msg = SpinWheel:InvokeServer()
	if not ok then
		showToast(tostring(msg), "error")
	end
end)

-- ------------------------------------------
-- MODAL: REBIRTH
-- ------------------------------------------
local rebirthModal = createModalFrame("🔄 SISTEMA DE REBIRTH", 400, 250, Color3.fromRGB(230, 126, 34))

local rebInfo = Instance.new("TextLabel")
rebInfo.Size = UDim2.new(1, -36, 0, 108)
rebInfo.Position = UDim2.fromOffset(18, 56)
rebInfo.BackgroundTransparency = 1
rebInfo.Text = "Reinicie seu parque para ganhar +50% de multiplicador PERMANENTE em todos os ganhos!\n\nUpgrades da Loja, Mascotes e Skins são mantidos."
rebInfo.TextColor3 = Color3.fromRGB(235, 238, 250)
rebInfo.TextWrapped = true
rebInfo.TextSize = 15
rebInfo.Font = Enum.Font.GothamMedium
rebInfo.ZIndex = 7
rebInfo.Parent = rebirthModal

local confirmRebirthBtn = Instance.new("TextButton")
confirmRebirthBtn.Size = UDim2.fromOffset(250, 44)
confirmRebirthBtn.AnchorPoint = Vector2.new(0.5, 1)
confirmRebirthBtn.Position = UDim2.new(0.5, 0, 1, -18)
confirmRebirthBtn.BackgroundColor3 = Color3.fromRGB(110, 115, 130)
confirmRebirthBtn.Text = "Castelo ou $500K"
confirmRebirthBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
confirmRebirthBtn.TextScaled = true
confirmRebirthBtn.Font = Enum.Font.FredokaOne
confirmRebirthBtn.ZIndex = 7
confirmRebirthBtn.Parent = rebirthModal
addCorner(confirmRebirthBtn, 10)

confirmRebirthBtn.MouseButton1Click:Connect(function()
	local ok, msg = RequestRebirth:InvokeServer()
	if ok then
		closeModals()
	else
		showToast(tostring(msg), "error")
	end
end)

-- Conecta os ícones do dock
shopBtn.MouseButton1Click:Connect(function()
	toggleModal(shopModal)
end)
petsBtn.MouseButton1Click:Connect(function()
	toggleModal(petsModal)
end)
questsBtn.MouseButton1Click:Connect(function()
	toggleModal(questsModal)
end)
rewardsBtn.MouseButton1Click:Connect(function()
	toggleModal(rewardsModal)
end)
rebirthBtn.MouseButton1Click:Connect(function()
	toggleModal(rebirthModal)
end)

-- ==========================================
-- 6. PINTURA DINÂMICA DOS BOTÕES & GUIA LUMINOSO
-- ==========================================
local guideBeam: Beam? = nil
local guideAttach0: Attachment? = nil
local guideAttach1: Attachment? = nil

local function clearGuide()
	if guideBeam then
		guideBeam.Enabled = false
	end
end

local function updatePlotButtonsAndGuide()
	local plotsFolder = Workspace:FindFirstChild("TycoonPlots")
	if not plotsFolder then
		clearGuide()
		return
	end
	local myPlot: Model? = nil
	for _, p in ipairs(plotsFolder:GetChildren()) do
		if p:IsA("Model") and p:GetAttribute("OwnerUserId") == player.UserId then
			myPlot = p
			break
		end
	end
	if not myPlot then
		clearGuide()
		return
	end
	local buttons = myPlot:FindFirstChild("Buttons")
	if not buttons then
		clearGuide()
		return
	end

	local bestBtn: BasePart? = nil
	local bestCost = math.huge
	local fallbackBtn: BasePart? = nil
	local fallbackCost = math.huge

	for _, child in ipairs(buttons:GetChildren()) do
		if child:IsA("BasePart") then
			local cost = child:GetAttribute("Cost")
			if type(cost) == "number" then
				local canAfford = state.Cash >= cost
				child.Color = if canAfford then Color3.fromRGB(46, 204, 113) else Color3.fromRGB(214, 69, 65)
				local halo = child:FindFirstChildOfClass("Part")
				if halo then
					halo.Color = child.Color
				end
				if canAfford and cost < bestCost then
					bestCost = cost
					bestBtn = child
				end
				if cost < fallbackCost then
					fallbackCost = cost
					fallbackBtn = child
				end
			end
		end
	end

	local targetBtn = bestBtn or fallbackBtn
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not targetBtn or not hrp then
		clearGuide()
		return
	end
	local dist = (targetBtn.Position - hrp.Position).Magnitude
	if dist > 95 or (not bestBtn and dist > 60) then
		clearGuide()
		return
	end

	if not guideAttach0 or guideAttach0.Parent ~= hrp then
		if guideAttach0 then
			guideAttach0:Destroy()
		end
		guideAttach0 = Instance.new("Attachment")
		guideAttach0.Name = "GuideStart"
		guideAttach0.Parent = hrp
	end
	if not guideAttach1 or guideAttach1.Parent ~= targetBtn then
		if guideAttach1 then
			guideAttach1:Destroy()
		end
		guideAttach1 = Instance.new("Attachment")
		guideAttach1.Name = "GuideEnd"
		guideAttach1.Parent = targetBtn
	end
	if not guideBeam or not guideBeam.Parent then
		local beam = Instance.new("Beam")
		beam.Name = "NextButtonGuide"
		beam.Color = ColorSequence.new(Color3.fromRGB(255, 225, 95))
		beam.Transparency = NumberSequence.new(0.45, 0.25)
		beam.Width0 = 0.22
		beam.Width1 = 0.35
		beam.FaceCamera = true
		beam.LightEmission = 0.8
		beam.Parent = Workspace
		guideBeam = beam
	end
	guideBeam.Attachment0 = guideAttach0
	guideBeam.Attachment1 = guideAttach1
	guideBeam.Enabled = true
end

-- ==========================================
-- 7. ATUALIZAÇÃO DO HUD, BADGES E TIMERS
-- ==========================================
local function countMap(tbl: { [string]: any }): number
	local c = 0
	for _ in pairs(tbl) do
		c += 1
	end
	return c
end

local function refreshUI()
	multLabel.Text = string.format("⚡ %.1fx", state.Multiplier)
	rebLabel.Text = "🔄 " .. tostring(state.Rebirths)

	local total = math.max(1, state.TotalItems)
	local ratio = math.clamp(state.UnlockedCount / total, 0, 1)
	progText.Text = string.format("🎢 Parque: %d/%d", state.UnlockedCount, state.TotalItems)
	TweenService:Create(progFill, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(ratio, 1),
	}):Play()

	-- Upgrades
	for _, upg in ipairs(TycoonConfig.ShopUpgrades) do
		local b = upgradeBtns[upg.Id]
		if b then
			if state.Upgrades[upg.Id] then
				b.Text = "COMPRADO"
				b.BackgroundColor3 = Color3.fromRGB(80, 90, 112)
			else
				b.Text = NumberFormat.formatCash(upg.Cost)
				b.BackgroundColor3 = if state.Cash >= upg.Cost then Color3.fromRGB(46, 204, 113) else Color3.fromRGB(165, 72, 68)
			end
		end
	end

	-- Skins
	for _, ref in ipairs(skinRows) do
		local s = ref.Skin
		local owned = state.UnlockedSkins[s.Id] == true
		local equipped = state.EquippedSkins[s.TargetItemId] == s.Id
		if owned then
			ref.CashBtn.Visible = false
			ref.RobuxBtn.Visible = false
			ref.EquipBtn.Visible = true
			if equipped then
				ref.EquipBtn.Text = "EQUIPADO ✓"
				ref.EquipBtn.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
			else
				ref.EquipBtn.Text = "🎨 EQUIPAR"
				ref.EquipBtn.BackgroundColor3 = Color3.fromRGB(155, 89, 182)
			end
		else
			ref.CashBtn.Visible = s.CashCost > 0
			ref.RobuxBtn.Visible = s.RobuxPrice > 0
			ref.EquipBtn.Visible = false
			if s.CashCost > 0 then
				ref.CashBtn.BackgroundColor3 = if state.Cash >= s.CashCost then Color3.fromRGB(46, 204, 113) else Color3.fromRGB(165, 72, 68)
			end
		end
	end

	-- Descrição dinâmica da Roleta (máx 10% da próxima atração)
	wheelDesc.Text = string.format(
		"Gire grátis a cada 3 min!\nPróxima atração: %s\nPrêmio: 2%% a 10%% (máx %s)",
		tostring(state.NextItemName),
		NumberFormat.formatCash(state.WheelMaxPrize)
	)

	-- Mascotes
	for _, pet in ipairs(TycoonConfig.Pets) do
		local b = petBtns[pet.Id]
		if b then
			if state.EquippedPet == pet.Id then
				b.Text = "EQUIPADO ✓"
				b.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
			elseif state.Pets[pet.Id] then
				b.Text = "EQUIPAR"
				b.BackgroundColor3 = Color3.fromRGB(155, 89, 182)
			else
				b.Text = "BLOQUEADO"
				b.BackgroundColor3 = Color3.fromRGB(80, 90, 112)
			end
		end
	end

	-- Missões
	local anyQuestReady = false
	for _, qr in ipairs(questRows) do
		local q = qr.Quest
		local progress = 0
		if q.Type == "Builds" then
			progress = countMap(state.UnlockedItems)
		elseif q.Type == "Upgrades" then
			progress = countMap(state.Upgrades)
		elseif q.Type == "Pets" then
			progress = countMap(state.Pets)
		elseif q.Type == "Rebirths" then
			progress = state.Rebirths
		end
		if state.ClaimedQuests[q.Id] then
			qr.Btn.Text = "RESGATADO ✓"
			qr.Btn.BackgroundColor3 = Color3.fromRGB(80, 90, 112)
		elseif progress >= q.Target then
			anyQuestReady = true
			qr.Btn.Text = "RESGATAR!"
			qr.Btn.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
		else
			qr.Btn.Text = tostring(progress) .. "/" .. tostring(q.Target)
			qr.Btn.BackgroundColor3 = Color3.fromRGB(70, 82, 108)
		end
	end
	questsBadge.Visible = anyQuestReady

	-- Rebirth
	rebirthBadge.Visible = state.CanRebirth
	if state.CanRebirth then
		rebirthBtn.BackgroundColor3 = Color3.fromRGB(235, 130, 24)
		confirmRebirthBtn.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
		confirmRebirthBtn.Text = "🔥 FAZER REBIRTH AGORA!"
	else
		rebirthBtn.BackgroundColor3 = Color3.fromRGB(165, 76, 30)
		confirmRebirthBtn.BackgroundColor3 = Color3.fromRGB(98, 106, 124)
		confirmRebirthBtn.Text = "Castelo ou " .. NumberFormat.formatCash(state.RebirthCost)
	end

	updatePlotButtonsAndGuide()
end

local function refreshTimers()
	local dtSinceSync = math.max(0, os.clock() - lastSyncClock)
	local elapsed = state.PlaytimeElapsed + dtSinceSync
	local anyRewardReady = false

	for _, pr in ipairs(playtimeBtns) do
		local r = pr.Reward
		if state.ClaimedPlaytime[r.Id] then
			pr.Btn.Text = "RESGATADO ✓"
			pr.Btn.BackgroundColor3 = Color3.fromRGB(80, 90, 112)
		elseif elapsed >= r.Seconds then
			anyRewardReady = true
			pr.Btn.Text = "RESGATAR!"
			pr.Btn.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
		else
			local rem = math.ceil(r.Seconds - elapsed)
			local m = math.floor(rem / 60)
			local s = rem % 60
			pr.Btn.Text = string.format("%d:%02d", m, s)
			pr.Btn.BackgroundColor3 = Color3.fromRGB(70, 82, 108)
		end
	end

	local wheelRem = math.max(0, math.ceil(state.WheelCooldownRemaining - dtSinceSync))
	if wheelRem <= 0 then
		anyRewardReady = true
		spinBtn.Text = "GIRAR ROLETA!"
		spinBtn.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
	else
		local m = math.floor(wheelRem / 60)
		local s = wheelRem % 60
		spinBtn.Text = string.format("Aguarde %d:%02d", m, s)
		spinBtn.BackgroundColor3 = Color3.fromRGB(90, 98, 118)
	end

	rewardsBadge.Visible = anyRewardReady
end

-- Contador animado de dinheiro
RunService.RenderStepped:Connect(function(dt: number)
	if math.abs(displayedCash - state.Cash) > 0.5 then
		displayedCash = displayedCash + (state.Cash - displayedCash) * math.clamp(dt * 12, 0.1, 1)
		if math.abs(displayedCash - state.Cash) < 1 then
			displayedCash = state.Cash
		end
		cashLabel.Text = "💰 " .. NumberFormat.formatCash(displayedCash)
	end
end)

-- Atualização de timers e guia a cada 1s
task.spawn(function()
	while true do
		task.wait(1)
		refreshTimers()
		updatePlotButtonsAndGuide()
	end
end)

local function applyState(newState: any)
	if type(newState) ~= "table" then
		return
	end
	local s: any = state
	for k, v in pairs(newState) do
		s[k] = v
	end
	lastSyncClock = os.clock()
	cashLabel.Text = "💰 " .. NumberFormat.formatCash(displayedCash)
	refreshUI()
	refreshTimers()
end

SyncState.OnClientEvent:Connect(applyState)
NotifyPlayer.OnClientEvent:Connect(function(msg, kind)
	showToast(tostring(msg), kind)
end)

-- Busca estado inicial ao entrar
local initial = GetPlayerState:InvokeServer()
if type(initial) == "table" then
	displayedCash = initial.Cash or 0
	applyState(initial)
	cashLabel.Text = "💰 " .. NumberFormat.formatCash(displayedCash)
end
