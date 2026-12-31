--!strict
-- StateSync.luau
-- Fonte única de verdade para estado em sessão e sincronização imediata do HUD do jogador

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TycoonConfig = require(Shared:WaitForChild("TycoonConfig"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local SyncState = Remotes:WaitForChild("SyncState") :: RemoteEvent

local WHEEL_COOLDOWN = 180

local StateSync = {}

local joinTimes: { [number]: number } = {}
local claimedPlaytime: { [number]: { [string]: boolean } } = {}
local lastWheelSpin: { [number]: number } = {}
local ownedPlotNames: { [number]: string? } = {}

local function countMap(tbl: { [string]: any }): number
	local c = 0
	for _ in pairs(tbl) do
		c += 1
	end
	return c
end

function StateSync.initPlayer(player: Player)
	joinTimes[player.UserId] = os.clock()
	claimedPlaytime[player.UserId] = {}
	lastWheelSpin[player.UserId] = 0
	ownedPlotNames[player.UserId] = nil
end

function StateSync.cleanupPlayer(player: Player)
	joinTimes[player.UserId] = nil
	claimedPlaytime[player.UserId] = nil
	lastWheelSpin[player.UserId] = nil
	ownedPlotNames[player.UserId] = nil
end

function StateSync.setOwnedPlot(player: Player, plotName: string?)
	ownedPlotNames[player.UserId] = plotName
end

function StateSync.getOwnedPlot(player: Player): string?
	return ownedPlotNames[player.UserId]
end

function StateSync.getJoinTime(player: Player): number
	return joinTimes[player.UserId] or os.clock()
end

function StateSync.getClaimedPlaytime(player: Player): { [string]: boolean }
	local map = claimedPlaytime[player.UserId]
	if not map then
		map = {}
		claimedPlaytime[player.UserId] = map
	end
	return map
end

function StateSync.getLastWheelSpin(player: Player): number
	return lastWheelSpin[player.UserId] or 0
end

function StateSync.setLastWheelSpin(player: Player, t: number)
	lastWheelSpin[player.UserId] = t
end

function StateSync.getCashMultiplier(data: DataManager.PlayerData): number
	local mult = TycoonConfig.getRebirthMultiplier(data.Rebirths)
	if data.EquippedPet then
		local pet = TycoonConfig.PetsById[data.EquippedPet]
		if pet then
			mult += pet.BonusMultiplier
		end
	end
	if data.Upgrades["DoubleCash"] then
		mult *= 2
	end
	if data.Upgrades["VIPPass"] then
		mult *= 1.5
	end
	if Workspace:GetAttribute("RushHourActive") == true then
		mult *= 2
	end
	return mult
end

function StateSync.updateLeaderstats(player: Player, data: DataManager.PlayerData)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		return
	end
	local cashVal = ls:FindFirstChild("Dinheiro") :: IntValue?
	local rebVal = ls:FindFirstChild("Rebirths") :: IntValue?
	if cashVal then
		cashVal.Value = data.Cash
	end
	if rebVal then
		rebVal.Value = data.Rebirths
	end
end

function StateSync.buildPayload(player: Player): { [string]: any }?
	local data = DataManager.getData(player)
	if not data then
		return nil
	end

	local now = os.clock()
	local elapsed = math.max(0, math.floor(now - StateSync.getJoinTime(player)))
	local lastSpin = StateSync.getLastWheelSpin(player)
	local wheelCd = if lastSpin > 0 then math.max(0, math.ceil(WHEEL_COOLDOWN - (now - lastSpin))) else 0
	local rebirthCost = TycoonConfig.getRebirthCost(data.Rebirths)
	local nextItem = TycoonConfig.getNextBuildItem(data.UnlockedItems)

	return {
		Cash = data.Cash,
		Rebirths = data.Rebirths,
		Multiplier = StateSync.getCashMultiplier(data),
		Upgrades = data.Upgrades,
		UnlockedItems = data.UnlockedItems,
		UnlockedCount = countMap(data.UnlockedItems),
		TotalItems = #TycoonConfig.Items,
		Pets = data.Pets,
		EquippedPet = data.EquippedPet,
		ClaimedQuests = data.ClaimedQuests,
		UnlockedSkins = data.UnlockedSkins,
		EquippedSkins = data.EquippedSkins,
		PlaytimeElapsed = elapsed,
		ClaimedPlaytime = StateSync.getClaimedPlaytime(player),
		WheelCooldownRemaining = wheelCd,
		CanRebirth = data.UnlockedItems["CasteloDoParque"] == true or data.Cash >= rebirthCost,
		RebirthCost = rebirthCost,
		OwnedPlotName = ownedPlotNames[player.UserId],
		NextItemName = nextItem.Name,
		WheelMaxPrize = TycoonConfig.getWheelMaxPrize(data.UnlockedItems),
	}
end

function StateSync.sync(player: Player)
	local data = DataManager.getData(player)
	if not data then
		return
	end
	StateSync.updateLeaderstats(player, data)
	local payload = StateSync.buildPayload(player)
	if payload then
		SyncState:FireClient(player, payload)
	end
end

return StateSync
