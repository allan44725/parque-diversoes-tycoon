--!strict
-- InitRemotes.server.luau
-- Inicializa os RemoteEvents e RemoteFunctions em ReplicatedStorage.Remotes

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "Remotes"
	remotesFolder.Parent = ReplicatedStorage
end

local function ensureRemote(className: string, name: string)
	if not remotesFolder:FindFirstChild(name) then
		local r = Instance.new(className)
		r.Name = name
		r.Parent = remotesFolder
	end
end

-- Eventos Servidor -> Cliente
ensureRemote("RemoteEvent", "NotifyPlayer")
ensureRemote("RemoteEvent", "SyncState")
ensureRemote("RemoteEvent", "CashFeedback")
ensureRemote("RemoteEvent", "BuildEffect")

-- Ações Cliente -> Servidor
ensureRemote("RemoteFunction", "BuyUpgrade")
ensureRemote("RemoteFunction", "RequestRebirth")
ensureRemote("RemoteFunction", "GetPlayerState")
ensureRemote("RemoteFunction", "HatchEgg")
ensureRemote("RemoteFunction", "EquipPet")
ensureRemote("RemoteFunction", "ClaimQuest")
ensureRemote("RemoteFunction", "ClaimPlaytime")
ensureRemote("RemoteFunction", "SpinWheel")
ensureRemote("RemoteEvent", "TeleportRequest")
ensureRemote("RemoteFunction", "BuySkinCash")
ensureRemote("RemoteFunction", "BuySkinRobux")
ensureRemote("RemoteFunction", "EquipSkin")
ensureRemote("RemoteEvent", "RideState")
ensureRemote("RemoteEvent", "ExitRide")
ensureRemote("RemoteEvent", "HauntedFX")
