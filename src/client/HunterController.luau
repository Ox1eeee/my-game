-- HunterController: Hunter strikes during Hunting. Left click, the on-screen Strike button on phones,
-- or R2 on a gamepad sends a StrikeRequest with only the camera's look direction; the server decides
-- what was hit.
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local HunterController = {}

local STRIKE_ACTION = "SilentHuntStrike"

local role = nil
local phase = nil
local bound = false

local function canStrike()
	return role == "Hunter" and phase == "Hunting"
end

local function strike()
	Remotes.StrikeRequest:FireServer(workspace.CurrentCamera.CFrame.LookVector)
end

local function onAction(_, inputState)
	if inputState == Enum.UserInputState.Begin then
		strike()
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end

local function update()
	local shouldBind = canStrike()
	if shouldBind == bound then
		return
	end
	bound = shouldBind
	if shouldBind then
		ContextActionService:BindAction(STRIKE_ACTION, onAction, true, Enum.KeyCode.ButtonR2)
		ContextActionService:SetTitle(STRIKE_ACTION, "Strike")
	else
		ContextActionService:UnbindAction(STRIKE_ACTION)
	end
end

function HunterController.Start()
	Remotes.RoleAssigned.OnClientEvent:Connect(function(newRole)
		role = newRole
		update()
	end)
	Remotes.PhaseChanged.OnClientEvent:Connect(function(newPhase)
		phase = newPhase
		if newPhase == "Waiting" or newPhase == "Intermission" then
			role = nil
		end
		update()
	end)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		if canStrike() then
			strike()
		end
	end)
end

return HunterController
