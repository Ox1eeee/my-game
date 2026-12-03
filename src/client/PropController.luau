-- PropController: Prop controls. F (or the on-screen Freeze button on phones) sends FreezeRequest;
-- E (or the Change button) sends ChangeDisguiseRequest. The server validates and does the work.
-- The actions are only bound while this player is a Prop in an active round, so the phone
-- buttons only appear then.
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local PropController = {}

local FREEZE_ACTION = "SilentHuntFreeze"
local CHANGE_ACTION = "SilentHuntChangeDisguise"

local role = nil
local phase = nil
local bound = false

local function onAction(actionName, inputState)
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if actionName == FREEZE_ACTION then
		Remotes.FreezeRequest:FireServer()
	else
		Remotes.ChangeDisguiseRequest:FireServer()
	end
	return Enum.ContextActionResult.Sink
end

local function update()
	local shouldBind = role == "Prop" and (phase == "Hiding" or phase == "Hunting")
	if shouldBind == bound then
		return
	end
	bound = shouldBind
	if shouldBind then
		ContextActionService:BindAction(FREEZE_ACTION, onAction, true, Enum.KeyCode.F, Enum.KeyCode.ButtonX)
		ContextActionService:SetTitle(FREEZE_ACTION, "Freeze")
		ContextActionService:BindAction(CHANGE_ACTION, onAction, true, Enum.KeyCode.E, Enum.KeyCode.ButtonY)
		ContextActionService:SetTitle(CHANGE_ACTION, "Change")
	else
		ContextActionService:UnbindAction(FREEZE_ACTION)
		ContextActionService:UnbindAction(CHANGE_ACTION)
	end
end

function PropController.Start()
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
end

return PropController
