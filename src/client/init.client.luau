-- Client entry point: loads shared modules, then starts each client controller in order.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

-- Controllers are ModuleScripts in this folder that return a table with a Start() function.
-- Later steps add them to this list in start order.
local CONTROLLER_ORDER = {
	"UIController",
	"PropController",
	"HunterController",
	"SpectatorController",
}

for _, controllerName in CONTROLLER_ORDER do
	local controller = require(script:WaitForChild(controllerName))
	controller.Start()
end

local remoteCount = 0
for _ in Remotes do
	remoteCount += 1
end
print(string.format("[Silent Hunt] Client started (%d remotes, HUNT_SECONDS = %d)", remoteCount, Config.HUNT_SECONDS))
