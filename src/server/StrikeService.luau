-- StrikeService: finds what a Hunter's strike hits and plays the hit / miss effects.
-- It only does geometry and visuals; RoundService validates the request and applies the result.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ArenaService = require(script.Parent:WaitForChild("ArenaService"))

local StrikeService = {}

local FOUND_COLOR = Color3.fromRGB(90, 255, 120)
local MISS_COLOR = Color3.fromRGB(255, 60, 50)
local FOUND_START_SIZE = 2
local FOUND_END_SIZE = 8

local effectsFolder = nil

local function getEffectsFolder()
	if not effectsFolder or not effectsFolder.Parent then
		effectsFolder = Instance.new("Folder")
		effectsFolder.Name = "Effects"
		effectsFolder.Parent = workspace
	end
	return effectsFolder
end

local function closestPointOnModel(model, point)
	local boxCFrame, size = model:GetBoundingBox()
	local half = size / 2
	local localPoint = boxCFrame:PointToObjectSpace(point)
	local clamped = Vector3.new(
		math.clamp(localPoint.X, -half.X, half.X),
		math.clamp(localPoint.Y, -half.Y, half.Y),
		math.clamp(localPoint.Z, -half.Z, half.Z)
	)
	return boxCFrame:PointToWorldSpace(clamped)
end

-- Nearest decoy-folder model (real decoy or disguise) within STRIKE_RANGE of `origin` whose closest
-- point lies inside the STRIKE_CONE_DEGREES cone around `direction` (horizontal only). Nil if none.
function StrikeService.FindTarget(origin, direction)
	local folder = ArenaService.GetDecoyFolder()
	local flatDirection = Vector3.new(direction.X, 0, direction.Z)
	if not folder or flatDirection.Magnitude < 1e-3 then
		return nil
	end
	flatDirection = flatDirection.Unit
	local minDot = math.cos(math.rad(Config.STRIKE_CONE_DEGREES / 2))

	local best, bestDistance = nil, math.huge
	for _, model in folder:GetChildren() do
		if model:IsA("Model") then
			local offset = closestPointOnModel(model, origin) - origin
			local distance = offset.Magnitude
			if distance <= Config.STRIKE_RANGE and distance < bestDistance then
				local flatOffset = Vector3.new(offset.X, 0, offset.Z)
				if flatOffset.Magnitude < 1e-3 or flatOffset.Unit:Dot(flatDirection) >= minDot then
					best, bestDistance = model, distance
				end
			end
		end
	end
	return best
end

-- Expanding green flash where a Prop was found.
function StrikeService.PlayFoundEffect(position)
	local ball = Instance.new("Part")
	ball.Name = "Effect"
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = FOUND_COLOR
	ball.Size = Vector3.one * FOUND_START_SIZE
	ball.Transparency = 0.2
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.Position = position
	ball.Parent = getEffectsFolder()
	TweenService:Create(ball, TweenInfo.new(Config.STRIKE_FLASH_SECONDS), {
		Size = Vector3.one * FOUND_END_SIZE,
		Transparency = 1,
	}):Play()
	Debris:AddItem(ball, Config.STRIKE_FLASH_SECONDS)
end

-- Brief red flash on a real decoy that was struck by mistake. The decoy stays in place.
function StrikeService.PlayMissEffect(model)
	local highlight = Instance.new("Highlight")
	highlight.FillColor = MISS_COLOR
	highlight.FillTransparency = 0.3
	highlight.OutlineColor = MISS_COLOR
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = model
	Debris:AddItem(highlight, Config.STRIKE_FLASH_SECONDS)
end

function StrikeService.Start() end

return StrikeService
