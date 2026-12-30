--!strict
-- DataManager.luau
-- Gerencia carregamento, cache em memória e salvamento automático via DataStoreService

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

export type PlayerData = {
	Cash: number,
	Rebirths: number,
	UnlockedItems: { [string]: boolean },
	Upgrades: { [string]: boolean },
	Pets: { [string]: boolean },
	EquippedPet: string?,
	ClaimedQuests: { [string]: boolean },
	UnlockedSkins: { [string]: boolean },
	EquippedSkins: { [string]: string }, -- [TargetItemId] = SkinId
}

local DataManager = {}

local DATASTORE_NAME = "ParqueDiversoesTycoon_v2"
local AUTO_SAVE_INTERVAL = 60

local dataStore: DataStore? = nil
do
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok then
		dataStore = ds
	else
		warn("[DataManager] DataStore indisponível (modo Studio offline?): " .. tostring(ds))
	end
end

local sessionData: { [number]: PlayerData } = {}

local function createDefaultData(): PlayerData
	return {
		Cash = 0,
		Rebirths = 0,
		UnlockedItems = {},
		Upgrades = {},
		Pets = {},
		EquippedPet = nil,
		ClaimedQuests = {},
		UnlockedSkins = {},
		EquippedSkins = {},
	}
end

local function reconcileData(raw: any): PlayerData
	local data = createDefaultData()
	if type(raw) ~= "table" then
		return data
	end

	if type(raw.Cash) == "number" then
		data.Cash = math.max(0, math.floor(raw.Cash))
	end
	if type(raw.Rebirths) == "number" then
		data.Rebirths = math.max(0, math.floor(raw.Rebirths))
	end
	if type(raw.UnlockedItems) == "table" then
		for k, v in pairs(raw.UnlockedItems) do
			if type(k) == "string" and v == true then
				data.UnlockedItems[k] = true
			end
		end
	end
	if type(raw.Upgrades) == "table" then
		for k, v in pairs(raw.Upgrades) do
			if type(k) == "string" and v == true then
				data.Upgrades[k] = true
			end
		end
	end
	if type(raw.Pets) == "table" then
		for k, v in pairs(raw.Pets) do
			if type(k) == "string" and v == true then
				data.Pets[k] = true
			end
		end
	end
	if type(raw.EquippedPet) == "string" then
		data.EquippedPet = raw.EquippedPet
	end
	if type(raw.ClaimedQuests) == "table" then
		for k, v in pairs(raw.ClaimedQuests) do
			if type(k) == "string" and v == true then
				data.ClaimedQuests[k] = true
			end
		end
	end
	if type(raw.UnlockedSkins) == "table" then
		for k, v in pairs(raw.UnlockedSkins) do
			if type(k) == "string" and v == true then
				data.UnlockedSkins[k] = true
			end
		end
	end
	if type(raw.EquippedSkins) == "table" then
		for k, v in pairs(raw.EquippedSkins) do
			if type(k) == "string" and type(v) == "string" then
				data.EquippedSkins[k] = v
			end
		end
	end

	return data
end

function DataManager.loadPlayer(player: Player): PlayerData
	local key = "Player_" .. tostring(player.UserId)
	local loaded: any = nil

	if dataStore then
		local ok, result = pcall(function()
			return dataStore:GetAsync(key)
		end)
		if ok then
			loaded = result
		else
			warn("[DataManager] Falha ao carregar dados de " .. player.Name .. ": " .. tostring(result))
		end
	end

	local data = reconcileData(loaded)
	sessionData[player.UserId] = data
	return data
end

function DataManager.getData(player: Player): PlayerData?
	return sessionData[player.UserId]
end

function DataManager.savePlayer(player: Player): boolean
	local data = sessionData[player.UserId]
	if not data or not dataStore then
		return false
	end

	local key = "Player_" .. tostring(player.UserId)
	local ok, err = pcall(function()
		dataStore:SetAsync(key, data)
	end)
	if not ok then
		warn("[DataManager] Falha ao salvar dados de " .. player.Name .. ": " .. tostring(err))
		return false
	end
	return true
end

function DataManager.releasePlayer(player: Player)
	DataManager.savePlayer(player)
	sessionData[player.UserId] = nil
end

-- Loop de Auto-Save a cada 60 segundos
task.spawn(function()
	while true do
		task.wait(AUTO_SAVE_INTERVAL)
		for _, player in ipairs(Players:GetPlayers()) do
			DataManager.savePlayer(player)
		end
	end
end)

-- Garante salvamento quando o servidor fechar
game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		DataManager.savePlayer(player)
	end
end)

return DataManager
