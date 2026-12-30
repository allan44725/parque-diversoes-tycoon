--!strict
-- ExtrasClient.client.luau
-- Barra lateral direita: Mascotes (Pets), Missões, Recompensas de Tempo, Roleta da Sorte e Teleporte

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TycoonConfig = require(Shared:WaitForChild("TycoonConfig"))
local NumberFormat = require(Shared:WaitForChild("NumberFormat"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local HatchEgg = Remotes:WaitForChild("HatchEgg") :: RemoteFunction
local EquipPet = Remotes:WaitForChild("EquipPet") :: RemoteFunction
local ClaimQuest = Remotes:WaitForChild("ClaimQuest") :: RemoteFunction
local ClaimPlaytime = Remotes:WaitForChild("ClaimPlaytime") :: RemoteFunction
local SpinWheel = Remotes:WaitForChild("SpinWheel") :: RemoteFunction
local TeleportRequest = Remotes:WaitForChild("TeleportRequest") :: RemoteEvent

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ParqueExtrasHUD"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui

local function addCorner(inst: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = inst
end

local function addStroke(inst: GuiObject, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Parent = inst
end

-- ==========================================
-- MENU LATERAL DIREITO
-- ==========================================
local rightMenu = Instance.new("Frame")
rightMenu.Size = UDim2.fromOffset(145, 340)
rightMenu.Position = UDim2.new(1, -160, 0.5, -170)
rightMenu.BackgroundTransparency = 1
rightMenu.Parent = screenGui

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 10)
layout.Parent = rightMenu

local function makeBtn(text: string, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(142, 44)
	b.BackgroundColor3 = color
	b.Text = text
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.TextScaled = true
	b.Font = Enum.Font.FredokaOne
	b.Parent = rightMenu
	addCorner(b, 12)
	addStroke(b, Color3.fromRGB(255, 255, 255), 2)
	return b
end

local petsBtn = makeBtn("🐾 MASCOTES", Color3.fromRGB(142, 68, 173))
local questsBtn = makeBtn("🏆 MISSÕES", Color3.fromRGB(39, 174, 96))
local timeBtn = makeBtn("🎁 TEMPO", Color3.fromRGB(230, 126, 34))
local wheelBtn = makeBtn("🎡 ROLETA", Color3.fromRGB(231, 76, 60))
local myParkBtn = makeBtn("📍 MEU PARQUE", Color3.fromRGB(41, 128, 185))
local plazaBtn = makeBtn("🏛️ PRAÇA", Color3.fromRGB(52, 73, 94))

-- Helper para criar modais
local modals: { Frame } = {}
local function createModal(title: string, strokeColor: Color3): (Frame, ScrollingFrame)
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromOffset(440, 370)
	frame.Position = UDim2.new(0.5, -220, 0.5, -185)
	frame.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
	frame.Visible = false
	frame.Parent = screenGui
	addCorner(frame, 16)
	addStroke(frame, strokeColor, 3)

	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, -55, 0, 44)
	t.Position = UDim2.fromOffset(16, 8)
	t.BackgroundTransparency = 1
	t.Text = title
	t.TextColor3 = Color3.fromRGB(255, 235, 120)
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextScaled = true
	t.Font = Enum.Font.FredokaOne
	t.Parent = frame

	local close = Instance.new("TextButton")
	close.Size = UDim2.fromOffset(36, 36)
	close.Position = UDim2.new(1, -44, 0, 10)
	close.BackgroundColor3 = Color3.fromRGB(231, 76, 60)
	close.Text = "X"
	close.TextColor3 = Color3.fromRGB(255, 255, 255)
	close.TextScaled = true
	close.Font = Enum.Font.FredokaOne
	close.Parent = frame
	addCorner(close, 8)
	close.MouseButton1Click:Connect(function()
		frame.Visible = false
	end)

	local list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, -24, 1, -64)
	list.Position = UDim2.fromOffset(12, 56)
	list.BackgroundTransparency = 1
	list.ScrollBarThickness = 6
	list.CanvasSize = UDim2.fromOffset(0, 460)
	list.Parent = frame

	local ll = Instance.new("UIListLayout")
	ll.Padding = UDim.new(0, 8)
	ll.Parent = list

	table.insert(modals, frame)
	return frame, list
end

local function toggleModal(target: Frame)
	local willShow = not target.Visible
	for _, m in ipairs(modals) do
		m.Visible = false
	end
	target.Visible = willShow
end

-- ==========================================
-- MODAL DE MASCOTES (PETS)
-- ==========================================
local petsModal, petsList = createModal("🐾 MASCOTES DO PARQUE", Color3.fromRGB(155, 89, 182))

local hatchRow = Instance.new("TextButton")
hatchRow.Size = UDim2.new(1, -8, 0, 54)
hatchRow.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
hatchRow.Text = "🥚 CHOCAR OVO DO PARQUE (" .. NumberFormat.formatCash(TycoonConfig.EggCost) .. ")"
hatchRow.TextColor3 = Color3.fromRGB(255, 255, 255)
hatchRow.TextScaled = true
hatchRow.Font = Enum.Font.FredokaOne
hatchRow.Parent = petsList
addCorner(hatchRow, 10)
hatchRow.MouseButton1Click:Connect(function()
	HatchEgg:InvokeServer()
end)

for _, pet in ipairs(TycoonConfig.Pets) do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -8, 0, 56)
	row.BackgroundColor3 = Color3.fromRGB(36, 42, 60)
	row.Parent = petsList
	addCorner(row, 10)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.68, 0, 1, 0)
	lbl.Position = UDim2.fromOffset(10, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = string.format("%s %s (%s | +%d%%)", pet.Icon, pet.Name, pet.Rarity, math.floor(pet.BonusMultiplier * 100))
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextScaled = true
	lbl.Font = Enum.Font.GothamBold
	lbl.Parent = row

	local eqBtn = Instance.new("TextButton")
	eqBtn.Size = UDim2.fromOffset(100, 36)
	eqBtn.Position = UDim2.new(1, -110, 0.5, -18)
	eqBtn.BackgroundColor3 = Color3.fromRGB(155, 89, 182)
	eqBtn.Text = "EQUIPAR"
	eqBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	eqBtn.TextScaled = true
	eqBtn.Font = Enum.Font.FredokaOne
	eqBtn.Parent = row
	addCorner(eqBtn, 8)
	eqBtn.MouseButton1Click:Connect(function()
		EquipPet:InvokeServer(pet.Id)
	end)
end

-- ==========================================
-- MODAL DE MISSÕES
-- ==========================================
local questsModal, questsList = createModal("🏆 MISSÕES DO PARQUE", Color3.fromRGB(46, 204, 113))
for _, q in ipairs(TycoonConfig.Quests) do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -8, 0, 56)
	row.BackgroundColor3 = Color3.fromRGB(36, 42, 60)
	row.Parent = questsList
	addCorner(row, 10)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.65, 0, 1, 0)
	lbl.Position = UDim2.fromOffset(10, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = q.Title .. " (+" .. NumberFormat.formatCash(q.RewardCash) .. ")"
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextScaled = true
	lbl.Font = Enum.Font.GothamBold
	lbl.Parent = row

	local claimBtn = Instance.new("TextButton")
	claimBtn.Size = UDim2.fromOffset(110, 36)
	claimBtn.Position = UDim2.new(1, -120, 0.5, -18)
	claimBtn.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
	claimBtn.Text = "RESGATAR"
	claimBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	claimBtn.TextScaled = true
	claimBtn.Font = Enum.Font.FredokaOne
	claimBtn.Parent = row
	addCorner(claimBtn, 8)
	claimBtn.MouseButton1Click:Connect(function()
		ClaimQuest:InvokeServer(q.Id)
	end)
end

-- ==========================================
-- MODAL DE RECOMPENSAS POR TEMPO JOGADO
-- ==========================================
local timeModal, timeList = createModal("🎁 RECOMPENSAS DE TEMPO", Color3.fromRGB(230, 126, 34))
for _, r in ipairs(TycoonConfig.PlaytimeRewards) do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -8, 0, 56)
	row.BackgroundColor3 = Color3.fromRGB(36, 42, 60)
	row.Parent = timeList
	addCorner(row, 10)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.65, 0, 1, 0)
	lbl.Position = UDim2.fromOffset(10, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = "⏱️ " .. r.Label .. " jogando → " .. NumberFormat.formatCash(r.RewardCash)
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextScaled = true
	lbl.Font = Enum.Font.GothamBold
	lbl.Parent = row

	local claimBtn = Instance.new("TextButton")
	claimBtn.Size = UDim2.fromOffset(110, 36)
	claimBtn.Position = UDim2.new(1, -120, 0.5, -18)
	claimBtn.BackgroundColor3 = Color3.fromRGB(230, 126, 34)
	claimBtn.Text = "RESGATAR"
	claimBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	claimBtn.TextScaled = true
	claimBtn.Font = Enum.Font.FredokaOne
	claimBtn.Parent = row
	addCorner(claimBtn, 8)
	claimBtn.MouseButton1Click:Connect(function()
		ClaimPlaytime:InvokeServer(r.Id)
	end)
end

-- ==========================================
-- CONEXÕES DOS BOTÕES
-- ==========================================
petsBtn.MouseButton1Click:Connect(function()
	toggleModal(petsModal)
end)
questsBtn.MouseButton1Click:Connect(function()
	toggleModal(questsModal)
end)
timeBtn.MouseButton1Click:Connect(function()
	toggleModal(timeModal)
end)
wheelBtn.MouseButton1Click:Connect(function()
	SpinWheel:InvokeServer()
end)
myParkBtn.MouseButton1Click:Connect(function()
	TeleportRequest:FireServer("MyPlot")
end)
plazaBtn.MouseButton1Click:Connect(function()
	TeleportRequest:FireServer("Plaza")
end)
