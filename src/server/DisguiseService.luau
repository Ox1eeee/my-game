-- DisguiseService: turns a Prop's character into a decoy look-alike and removes the disguise again.
-- Disguises come from ArenaService.CreateDecoy (the same factory as the real decoys) and are parented
-- into the arena's Decoys folder, so in Explorer they look exactly like any other decoy. Which model
-- belongs to which player is kept only in this module's memory.

local ArenaService = require(script.Parent:WaitForChild("ArenaService"))

local DisguiseService = {}

local R6_LEG_HEIGHT = 2 -- default R6 leg length, used if the leg part is missing

local random = Random.new()
local disguises = {} -- [Player] = Model

-- Height of the HumanoidRootPart's center above the ground when standing.
local function getRootHeight(character, humanoid, root)
	if humanoid.RigType == Enum.HumanoidRigType.R15 then
		return humanoid.HipHeight + root.Size.Y / 2
	end
	local leg = character:FindFirstChild("Left Leg")
	return root.Size.Y / 2 + (if leg then leg.Size.Y else R6_LEG_HEIGHT)
end

local function hideCharacter(character, humanoid)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") or descendant:IsA("Decal") then
			descendant.Transparency = 1 -- body parts, accessory handles, and the face decal
		end
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- no name tag or health bar
end

-- Hides the character and welds a random decoy-type model to its HumanoidRootPart.
-- decoyType is optional; a random type is used when it is nil.
function DisguiseService.Apply(player, character, humanoid, root, decoyType)
	DisguiseService.Remove(player)
	hideCharacter(character, humanoid)

	local disguise = ArenaService.CreateDecoy(decoyType)
	for _, part in disguise:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.Massless = true
		end
	end

	-- Stand the disguise on the ground under the root, at a random facing like the real decoys.
	local height = ArenaService.GetUprightSize(disguise).Y
	local offset = CFrame.new(0, height / 2 - getRootHeight(character, humanoid, root), 0)
		* CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0)
	disguise:PivotTo(root.CFrame * offset)

	-- The weld lives in the character, so the disguise model keeps the same structure as a decoy.
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = disguise.PrimaryPart
	weld.Parent = root

	disguise.Parent = ArenaService.GetDecoyFolder()
	disguises[player] = disguise
end

function DisguiseService.Remove(player)
	local disguise = disguises[player]
	if disguise then
		disguise:Destroy()
		disguises[player] = nil
	end
end

function DisguiseService.RemoveAll()
	for player in disguises do
		DisguiseService.Remove(player)
	end
end

-- Server-only lookup for later steps: the disguise model of a player, or nil.
function DisguiseService.GetDisguise(player)
	return disguises[player]
end

-- Server-only reverse lookup: the player wearing this model, or nil if it is a real decoy.
function DisguiseService.GetPlayerFromModel(model)
	for player, disguise in disguises do
		if disguise == model then
			return player
		end
	end
	return nil
end

function DisguiseService.Start() end

return DisguiseService
