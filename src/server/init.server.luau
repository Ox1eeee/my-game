-- Server entry point: loads shared modules, then starts each server service in order.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

-- Services are ModuleScripts in this folder that return a table with a Start() function.
-- Later steps add them to this list in start order.
local SERVICE_ORDER = {
	"ArenaService",
	"DisguiseService",
	"StrikeService",
	"RoundService",
}

for _, serviceName in SERVICE_ORDER do
	local service = require(script:WaitForChild(serviceName))
	service.Start()
end

local remoteCount = 0
for _ in Remotes do
	remoteCount += 1
end
print(string.format("[Silent Hunt] Server started (%d remotes, MIN_PLAYERS = %d)", remoteCount, Config.MIN_PLAYERS))
