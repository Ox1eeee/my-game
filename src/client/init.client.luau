-- Client entry point: loads shared modules, then starts each client controller in order.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

-- Controllers are ModuleScripts in this folder that return a table with a Start() function.
-- Later steps add them to this list in start order.
local CONTROLLER_ORDER = {}

for _, controllerName in CONTROLLER_ORDER do
	local controller = require(script:WaitForChild(controllerName))
	controller.Start()
end

local remoteCount = 0
for _ in Remotes do
	remoteCount += 1
end
-- Temporary Output logging until the on-screen UI is added.
Remotes.PhaseChanged.OnClientEvent:Connect(function(phase, info)
	if phase == "Waiting" and info then
		print(string.format("[Silent Hunt] Phase: Waiting for players (%d/%d)", info.playerCount, info.minPlayers))
	else
		print(string.format("[Silent Hunt] Phase: %s", phase))
	end
end)
Remotes.RoleAssigned.OnClientEvent:Connect(function(role)
	print(string.format("[Silent Hunt] Your role: %s", role))
end)
Remotes.RoundResult.OnClientEvent:Connect(function(winner, reason)
	print(string.format("[Silent Hunt] Result: %s (%s)", winner and (winner .. " win") or "no winner", reason))
end)

print(string.format("[Silent Hunt] Client started (%d remotes, HUNT_SECONDS = %d)", remoteCount, Config.HUNT_SECONDS))
