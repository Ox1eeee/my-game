-- Remotes: the single place that defines every RemoteEvent, so server and client share the same names.
-- The server creates them in ReplicatedStorage.Remotes; clients wait for the server's copies.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local REMOTE_NAMES = {
	"PhaseChanged",
	"RoleAssigned",
	"TimerUpdate",
	"PropsRemaining",
	"HunterHealth",
	"StrikeRequest",
	"FreezeRequest",
	"ChangeDisguiseRequest",
	"RoundResult",
}

local Remotes = {}

if RunService:IsServer() then
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in REMOTE_NAMES do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		Remotes[name] = remote
	end
	folder.Parent = ReplicatedStorage
else
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	for _, name in REMOTE_NAMES do
		Remotes[name] = folder:WaitForChild(name)
	end
end

return table.freeze(Remotes)
