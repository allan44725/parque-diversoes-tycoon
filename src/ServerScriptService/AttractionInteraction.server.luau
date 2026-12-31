--!strict
-- AttractionInteraction.server.luau
-- Gerencia todas as interações via ProximityPrompt nas atrações:
-- Ride (andar nos brinquedos), Tool (Pipoca / Algodão-Doce), BonusTicket, HauntedScare e CastleFireworks.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TycoonConfig = require(Shared:WaitForChild("TycoonConfig"))
local NumberFormat = require(Shared:WaitForChild("NumberFormat"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local StateSync = require(script.Parent:WaitForChild("StateSync"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent
local CashFeedback = Remotes:WaitForChild("CashFeedback") :: RemoteEvent
local BuildEffect = Remotes:WaitForChild("BuildEffect") :: RemoteEvent
local RideState = Remotes:WaitForChild("RideState") :: RemoteEvent
local ExitRide = Remotes:WaitForChild("ExitRide") :: RemoteEvent

local cooldowns: { [string]: number } = {}
local seatRoundRobin: { [Instance]: number } = {}
local activeRiders: { [number]: boolean } = {}

local function checkCooldown(player: Player, key: string, seconds: number): (boolean, number)
	local fullKey = tostring(player.UserId) .. "_" .. key
	local now = os.clock()
	local last = cooldowns[fullKey] or 0
	if last > 0 and (now - last) < seconds then
		return false, math.ceil(seconds - (now - last))
	end
	cooldowns[fullKey] = now
	return true, 0
end

local function makeToolPart(name: string, size: Vector3, color: Color3, shape: Enum.PartType?, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.CanCollide = false
	p.Massless = true
	return p
end

local function weldTo(handle: BasePart, part: BasePart, offset: CFrame)
	part.CFrame = handle.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = handle
	w.Part1 = part
	w.Parent = handle
end

local function giveSnackTool(player: Player, toolKind: string)
	local backpack = player:FindFirstChildOfClass("Backpack")
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not backpack or not char or not hum then
		return
	end

	local toolName = if toolKind == "Popcorn" then "Balde de Pipoca" else "Algodão-Doce"
	local existing = backpack:FindFirstChild(toolName) or char:FindFirstChild(toolName)
	if existing and existing:IsA("Tool") then
		hum:EquipTool(existing)
		NotifyPlayer:FireClient(player, "Você já está com seu " .. toolName .. "!", "info")
		return
	end

	local tool = Instance.new("Tool")
	tool.Name = toolName
	tool.CanBeDropped = false
	tool.RequiresHandle = true

	local handle: Part
	if toolKind == "Popcorn" then
		handle = makeToolPart("Handle", Vector3.new(0.95, 1.1, 0.95), Color3.fromRGB(220, 48, 48), Enum.PartType.Cylinder)
		handle.Parent = tool
		local rim = makeToolPart("Rim", Vector3.new(0.2, 1.05, 1.05), Color3.fromRGB(255, 250, 245), Enum.PartType.Cylinder)
		rim.Parent = tool
		weldTo(handle, rim, CFrame.new(0.45, 0, 0))
		for _, off in ipairs({ Vector3.new(0.65, 0.15, 0), Vector3.new(0.65, -0.18, 0.2), Vector3.new(0.65, -0.1, -0.22), Vector3.new(0.8, 0, 0) }) do
			local k = makeToolPart("PopcornBall", Vector3.new(0.48, 0.48, 0.48), Color3.fromRGB(255, 240, 150), Enum.PartType.Ball)
			k.Parent = tool
			weldTo(handle, k, CFrame.new(off))
		end
		tool.Grip = CFrame.Angles(0, 0, math.rad(90))
	else
		handle = makeToolPart("Handle", Vector3.new(1.5, 0.22, 0.22), Color3.fromRGB(252, 248, 240), Enum.PartType.Cylinder)
		handle.Parent = tool
		for _, cf in ipairs({
			{ Vector3.new(0.85, 0, 0), 1.05, Color3.fromRGB(255, 150, 220) },
			{ Vector3.new(0.75, 0.25, 0.2), 0.78, Color3.fromRGB(160, 225, 255) },
			{ Vector3.new(0.95, -0.2, -0.15), 0.75, Color3.fromRGB(255, 195, 235) },
		}) do
			local fluff = makeToolPart("Fluff", Vector3.new(cf[2], cf[2], cf[2]), cf[3], Enum.PartType.Ball)
			fluff.Parent = tool
			weldTo(handle, fluff, CFrame.new(cf[1]))
		end
		tool.Grip = CFrame.Angles(0, 0, math.rad(90))
	end

	tool.Parent = backpack
	hum:EquipTool(tool)

	-- Pequeno bônus divertido por 10s
	if toolKind == "Popcorn" then
		local baseSpeed = hum.WalkSpeed
		hum.WalkSpeed = math.max(baseSpeed, baseSpeed + 5)
		NotifyPlayer:FireClient(player, "🍿 Pipoca quentinha! +5 Velocidade por 10s!", "success")
		task.delay(10, function()
			if hum.Parent then
				local data = DataManager.getData(player)
				hum.WalkSpeed = if data and data.Upgrades["SpeedBoost"] then 28 else 16
			end
		end)
	else
		local oldJump = hum.JumpHeight
		hum.UseJumpPower = false
		hum.JumpHeight = 11
		NotifyPlayer:FireClient(player, "🍭 Algodão-doce mágico! Super pulo por 10s!", "success")
		task.delay(10, function()
			if hum.Parent then
				hum.JumpHeight = oldJump
			end
		end)
	end
end

local function launchCastleFireworks(originPos: Vector3)
	local colors = {
		Color3.fromRGB(255, 85, 85),
		Color3.fromRGB(85, 225, 255),
		Color3.fromRGB(255, 220, 75),
		Color3.fromRGB(190, 105, 255),
		Color3.fromRGB(95, 255, 155),
	}
	for i = 1, 5 do
		task.delay((i - 1) * 0.32, function()
			local col = colors[i]
			local startPos = originPos + Vector3.new(math.random(-12, 12), 18, math.random(-6, 6))
			local endPos = startPos + Vector3.new(math.random(-4, 4), math.random(24, 34), math.random(-4, 4))

			local rocket = Instance.new("Part")
			rocket.Name = "FireworkRocket"
			rocket.Size = Vector3.new(0.8, 0.8, 0.8)
			rocket.Shape = Enum.PartType.Ball
			rocket.Material = Enum.Material.Neon
			rocket.Color = col
			rocket.Position = startPos
			rocket.Anchored = true
			rocket.CanCollide = false
			rocket.Parent = Workspace

			local tw = TweenService:Create(rocket, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = endPos,
			})
			tw:Play()
			tw.Completed:Wait()

			local pe = Instance.new("ParticleEmitter")
			pe.Color = ColorSequence.new(col, Color3.fromRGB(255, 255, 255))
			pe.Size = NumberSequence.new(1.3, 0)
			pe.Transparency = NumberSequence.new(0, 1)
			pe.Lifetime = NumberRange.new(0.8, 1.4)
			pe.Speed = NumberRange.new(14, 28)
			pe.SpreadAngle = Vector2.new(180, 180)
			pe.Acceleration = Vector3.new(0, -14, 0)
			pe.Rate = 0
			pe.Parent = rocket
			rocket.Transparency = 1
			pe:Emit(45)

			Debris:AddItem(rocket, 1.8)
		end)
	end
end

ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
	local actionType = prompt:GetAttribute("ActionType")
	if type(actionType) ~= "string" then
		return
	end
	local promptPart = prompt.Parent
	if not promptPart or not promptPart:IsA("BasePart") then
		return
	end
	local attraction = prompt:FindFirstAncestorOfClass("Model")
	if not attraction then
		return
	end

	if actionType == "Ride" then
		local seats: { Seat } = {}
		for _, desc in ipairs(attraction:GetDescendants()) do
			if desc:IsA("Seat") and desc.Name == "RideSeat" then
				table.insert(seats, desc)
			end
		end
		if #seats == 0 then
			NotifyPlayer:FireClient(player, "Nenhum assento disponível neste brinquedo.", "error")
			return
		end
		local idx = ((seatRoundRobin[attraction] or 0) % #seats) + 1
		seatRoundRobin[attraction] = idx
		local seat = seats[idx]

		-- Calcula ponto de saída seguro para fora da atração
		local centerPos = attraction:GetBoundingBox().Position
		local outDir = Vector3.new(promptPart.Position.X - centerPos.X, 0, promptPart.Position.Z - centerPos.Z)
		if outDir.Magnitude < 0.1 then
			outDir = Vector3.new(0, 0, 1)
		else
			outDir = outDir.Unit
		end
		local exitPos = promptPart.Position + outDir * 3.5 + Vector3.new(0, 0.8, 0)
		local exitCF = CFrame.lookAt(exitPos, exitPos + outDir)

		local rideTitle = tostring(prompt:GetAttribute("RideTitle") or attraction.Name)
		activeRiders[player.UserId] = true
		RideState:FireClient(player, true, seat, exitCF, rideTitle)

	elseif actionType == "Tool" then
		local toolKind = tostring(prompt:GetAttribute("ToolKind") or "Popcorn")
		giveSnackTool(player, toolKind)

	elseif actionType == "BonusTicket" then
		local ok, rem = checkCooldown(player, "BonusTicket", 30)
		if not ok then
			NotifyPlayer:FireClient(player, "Aguarde " .. tostring(rem) .. "s para emitir outro ingresso bônus!", "info")
			return
		end
		local data = DataManager.getData(player)
		if not data then
			return
		end
		local bonus = math.max(10, math.floor(TycoonConfig.getWheelMaxPrize(data.UnlockedItems) * 0.25))
		data.Cash += bonus
		CashFeedback:FireClient(player, bonus, promptPart.Position)
		BuildEffect:FireClient(player, promptPart.Position + Vector3.new(0, 2, 0), Color3.fromRGB(255, 221, 87))
		StateSync.sync(player)
		NotifyPlayer:FireClient(player, "🎟️ Ingresso bônus emitido! +" .. NumberFormat.formatCash(bonus), "cash")

	elseif actionType == "HauntedScare" then
		local ok, rem = checkCooldown(player, "HauntedScare", 45)
		if not ok then
			NotifyPlayer:FireClient(player, "Aguarde " .. tostring(rem) .. "s para explorar novamente!", "info")
			return
		end
		local data = DataManager.getData(player)
		if not data then
			return
		end
		local bonus = math.max(15, math.floor(TycoonConfig.getWheelMaxPrize(data.UnlockedItems) * 0.35))
		data.Cash += bonus
		CashFeedback:FireClient(player, bonus, promptPart.Position)
		BuildEffect:FireClient(player, promptPart.Position + Vector3.new(0, 3, 0), Color3.fromRGB(165, 85, 255))
		StateSync.sync(player)
		NotifyPlayer:FireClient(player, "👻 Você sobreviveu à Casa do Terror! +" .. NumberFormat.formatCash(bonus), "success")

	elseif actionType == "CastleFireworks" then
		local ok, rem = checkCooldown(player, "CastleFireworks", 15)
		if not ok then
			NotifyPlayer:FireClient(player, "Fogos recarregando! Aguarde " .. tostring(rem) .. "s.", "info")
			return
		end
		local cPos = attraction:GetBoundingBox().Position
		launchCastleFireworks(Vector3.new(cPos.X, 1, cPos.Z))
		NotifyPlayer:FireClient(player, "🎆 Show de fogos no Castelo Mágico!", "success")
	end
end)

ExitRide.OnServerEvent:Connect(function(player: Player)
	activeRiders[player.UserId] = nil
end)

Players.PlayerRemoving:Connect(function(player: Player)
	activeRiders[player.UserId] = nil
	local prefix = tostring(player.UserId) .. "_"
	for k in pairs(cooldowns) do
		if string.sub(k, 1, #prefix) == prefix then
			cooldowns[k] = nil
		end
	end
end)
