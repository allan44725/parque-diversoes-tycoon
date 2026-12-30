--!strict
-- ParkLife.server.luau
-- Imersão e Vida no Parque: Ciclo Dia/Noite com luzes automáticas, Brinquedos Animados e NPCs Visitantes

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")

-- ==========================================
-- 1. POSTES DE LUZ NA PRAÇA CENTRAL + CICLO DIA/NOITE
-- ==========================================
local lampLights: { PointLight } = {}
local lampFolder = Instance.new("Folder")
lampFolder.Name = "ParkLamps"
lampFolder.Parent = Workspace

local lampAngles = { 0, 45, 90, 135, 180, 225, 270, 315 }
for i, deg in ipairs(lampAngles) do
	local rad = math.rad(deg)
	local x = math.cos(rad) * 28
	local z = math.sin(rad) * 28

	local pole = Instance.new("Part")
	pole.Name = "LampPole_" .. tostring(i)
	pole.Size = Vector3.new(1, 12, 1)
	pole.CFrame = CFrame.new(x, 6, z)
	pole.Color = Color3.fromRGB(45, 52, 65)
	pole.Material = Enum.Material.Metal
	pole.Anchored = true
	pole.Parent = lampFolder

	local bulb = Instance.new("Part")
	bulb.Name = "LampBulb_" .. tostring(i)
	bulb.Size = Vector3.new(2.2, 2.2, 2.2)
	bulb.Shape = Enum.PartType.Ball
	bulb.CFrame = CFrame.new(x, 12.6, z)
	bulb.Color = Color3.fromRGB(255, 235, 150)
	bulb.Material = Enum.Material.Neon
	bulb.Anchored = true
	bulb.Parent = lampFolder

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 225, 140)
	light.Range = 28
	light.Brightness = 2
	light.Enabled = false
	light.Parent = bulb
	table.insert(lampLights, light)
end

-- Ciclo suave de Dia/Noite (1 dia completo ≈ 4 minutos)
task.spawn(function()
	while true do
		task.wait(0.2)
		Lighting.ClockTime = (Lighting.ClockTime + 0.02) % 24
		local isNight = Lighting.ClockTime >= 18.2 or Lighting.ClockTime <= 5.8
		for _, light in ipairs(lampLights) do
			light.Enabled = isNight
		end
	end
end)

-- ==========================================
-- 2. BRINQUEDOS ANIMADOS (Carrossel & Roda-Gigante)
-- ==========================================
RunService.Heartbeat:Connect(function(dt: number)
	local plotsFolder = Workspace:FindFirstChild("TycoonPlots")
	if not plotsFolder then
		return
	end

	for _, plotModel in ipairs(plotsFolder:GetChildren()) do
		local builds = plotModel:FindFirstChild("Builds")
		if not builds then
			continue
		end

		local carrossel = builds:FindFirstChild("Carrossel")
		if carrossel then
			local teto = carrossel:FindFirstChild("Teto") :: BasePart?
			if teto then
				teto.CFrame = teto.CFrame * CFrame.Angles(dt * 1.4, 0, 0)
			end
		end

		local roda = builds:FindFirstChild("RodaGigante")
		if roda then
			local wheel = roda:FindFirstChild("Roda") :: BasePart?
			if wheel then
				wheel.CFrame = wheel.CFrame * CFrame.Angles(dt * 0.6, 0, 0)
			end
		end
	end
end)

-- ==========================================
-- 3. NPCS VISITANTES DO PARQUE
-- ==========================================
local VISITOR_COLORS = {
	Color3.fromRGB(52, 152, 219),
	Color3.fromRGB(231, 76, 60),
	Color3.fromRGB(46, 204, 113),
	Color3.fromRGB(155, 89, 182),
	Color3.fromRGB(241, 196, 15),
	Color3.fromRGB(255, 121, 198),
}
local EMOJIS = { "😄", "🎡", "🍿", "🎢", "🎉", "⭐" }

local visitorsFolder = Instance.new("Folder")
visitorsFolder.Name = "ParkVisitors"
visitorsFolder.Parent = Workspace

local function spawnVisitor(startPos: Vector3, targetPos: Vector3)
	local visitor = Instance.new("Part")
	visitor.Name = "VisitorNPC"
	visitor.Size = Vector3.new(2, 4.2, 1.5)
	visitor.Position = startPos + Vector3.new(math.random(-4, 4), 2.5, 0)
	visitor.Color = VISITOR_COLORS[math.random(1, #VISITOR_COLORS)]
	visitor.Material = Enum.Material.SmoothPlastic
	visitor.Anchored = true
	visitor.CanCollide = false
	visitor.Parent = visitorsFolder

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(48, 48)
	bb.StudsOffset = Vector3.new(0, 3.2, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 70
	bb.Parent = visitor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = EMOJIS[math.random(1, #EMOJIS)]
	lbl.TextScaled = true
	lbl.Parent = bb

	local dist = (targetPos - visitor.Position).Magnitude
	local duration = math.clamp(dist / 10, 2, 10)
	local dest = Vector3.new(targetPos.X + math.random(-5, 5), visitor.Position.Y, targetPos.Z + math.random(-5, 5))

	local tween = TweenService:Create(visitor, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
		Position = dest,
	})
	tween:Play()
	Debris:AddItem(visitor, duration + 2.5)
end

task.spawn(function()
	while true do
		task.wait(5)
		local plotsFolder = Workspace:FindFirstChild("TycoonPlots")
		if not plotsFolder then
			continue
		end

		for _, plotModel in ipairs(plotsFolder:GetChildren()) do
			local builds = plotModel:FindFirstChild("Builds")
			local arch = plotModel:FindFirstChild("ArchSign") :: BasePart?
			if builds and arch then
				local builtList = builds:GetChildren()
				if #builtList > 0 then
					local chosen = builtList[math.random(1, #builtList)]
					local part = chosen:FindFirstChildOfClass("Part")
					if part then
						spawnVisitor(arch.Position - Vector3.new(0, 12, 0), part.Position)
					end
				end
			end
		end
	end
end)
