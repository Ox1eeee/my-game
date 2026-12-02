-- SpectatorController: while this player is a spectator during a round (eliminated or joined late),
-- the camera slowly circles high above the arena. It never needs to know who the other players are,
-- so it cannot leak any roles. The normal camera comes back at Intermission/Waiting.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local SpectatorController = {}

local ROUND_PHASES = { Hiding = true, Hunting = true, Ended = true }

local role = nil
local phase = nil
local orbitConnection = nil
local orbitAngle = 0

local function startOrbit()
	if orbitConnection then
		return
	end
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	orbitConnection = RunService.RenderStepped:Connect(function(deltaTime)
		orbitAngle += deltaTime * 2 * math.pi / Config.SPECTATOR_ORBIT_SECONDS
		local position = Vector3.new(
			math.cos(orbitAngle) * Config.SPECTATOR_ORBIT_RADIUS,
			Config.SPECTATOR_ORBIT_HEIGHT,
			math.sin(orbitAngle) * Config.SPECTATOR_ORBIT_RADIUS
		)
		camera.CFrame = CFrame.lookAt(position, Vector3.zero)
	end)
end

local function stopOrbit()
	if not orbitConnection then
		return
	end
	orbitConnection:Disconnect()
	orbitConnection = nil
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
end

local function update()
	if role == "Spectator" and ROUND_PHASES[phase] then
		startOrbit()
	else
		stopOrbit()
	end
end

function SpectatorController.Start()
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

return SpectatorController
