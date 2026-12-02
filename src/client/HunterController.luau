-- HunterController: sends a StrikeRequest when the Hunter clicks during Hunting. Only the camera's
-- look direction is sent; the server decides what was hit.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local HunterController = {}

local role = nil
local phase = nil

function HunterController.Start()
	Remotes.RoleAssigned.OnClientEvent:Connect(function(newRole)
		role = newRole
	end)
	Remotes.PhaseChanged.OnClientEvent:Connect(function(newPhase)
		phase = newPhase
		if newPhase == "Waiting" or newPhase == "Intermission" then
			role = nil
		end
	end)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		if role == "Hunter" and phase == "Hunting" then
			Remotes.StrikeRequest:FireServer(workspace.CurrentCamera.CFrame.LookVector)
		end
	end)
end

return HunterController
