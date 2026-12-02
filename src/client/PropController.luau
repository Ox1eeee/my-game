-- PropController: sends a FreezeRequest when a Prop presses F. The server decides whether the
-- request is valid and does the actual freezing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local PropController = {}

local FREEZE_KEY = Enum.KeyCode.F

local role = nil

function PropController.Start()
	Remotes.RoleAssigned.OnClientEvent:Connect(function(newRole)
		role = newRole
	end)
	Remotes.PhaseChanged.OnClientEvent:Connect(function(phase)
		if phase == "Waiting" or phase == "Intermission" then
			role = nil
		end
	end)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or input.KeyCode ~= FREEZE_KEY or role ~= "Prop" then
			return
		end
		Remotes.FreezeRequest:FireServer()
	end)
end

return PropController
