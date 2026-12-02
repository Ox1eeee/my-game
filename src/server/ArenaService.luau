-- ArenaService: builds the play area (floor, four walls) and scatters decoy objects inside it.
-- CreateDecoy is the single factory for decoy models; Prop disguises must also be built with it
-- so they are indistinguishable from real decoys.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local ArenaService = {}

local FLOOR_THICKNESS = 1
local MAX_PLACEMENT_ATTEMPTS = 50

local random = Random.new()
local arenaFolder = nil
local decoySpots = {} -- { position = Vector3 (XZ), radius = number } for every placed decoy

local function makePart(name, size, color, material, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = false
	part.Massless = true -- no effect on anchored decoys; matches disguises so Massless is not a tell
	part.Parent = parent
	return part
end

local function weld(part0, part1)
	local constraint = Instance.new("WeldConstraint")
	constraint.Part0 = part0
	constraint.Part1 = part1
	constraint.Parent = part0
end

local function varyColor(color)
	return color:Lerp(Color3.new(0, 0, 0), random:NextNumber(0, 0.25))
end

-- Each builder makes a model centered on the origin, with "Body" as its main part.
-- Every part is unanchored and welded to Body; callers anchor or weld Body as needed.
local DECOY_BUILDERS = {
	Crate = function(model, scale)
		local size = 4 * scale
		local color = varyColor(Color3.fromRGB(160, 110, 60))
		local body = makePart("Body", Vector3.new(size, size, size), color, Enum.Material.Wood, model)
		local band = makePart(
			"Band",
			Vector3.new(size + 0.1, size * 0.18, size + 0.1),
			color:Lerp(Color3.new(0, 0, 0), 0.4),
			Enum.Material.Wood,
			model
		)
		weld(body, band)
		return body
	end,

	Barrel = function(model, scale)
		local height = 5 * scale
		local diameter = 3.5 * scale
		local color = varyColor(Color3.fromRGB(120, 70, 40))
		local upright = CFrame.Angles(0, 0, math.rad(90)) -- cylinders point along X by default
		local body = makePart("Body", Vector3.new(height, diameter, diameter), color, Enum.Material.Wood, model)
		body.Shape = Enum.PartType.Cylinder
		body.CFrame = upright
		local band = makePart(
			"Band",
			Vector3.new(height * 0.12, diameter + 0.1, diameter + 0.1),
			Color3.fromRGB(70, 70, 75),
			Enum.Material.Metal,
			model
		)
		band.Shape = Enum.PartType.Cylinder
		band.CFrame = upright
		weld(body, band)
		return body
	end,

	Rock = function(model, scale)
		local size = Vector3.new(5, 3, 4) * scale
		local color = varyColor(Color3.fromRGB(125, 125, 120))
		local body = makePart("Body", size, color, Enum.Material.Slate, model)
		local mesh = Instance.new("SpecialMesh") -- squashes the block into an ellipsoid
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = body
		return body
	end,

	Pillar = function(model, scale)
		local width = 2 * scale
		local height = 8 * scale
		local color = varyColor(Color3.fromRGB(200, 195, 185))
		local body = makePart("Body", Vector3.new(width, height, width), color, Enum.Material.Concrete, model)
		local cap = makePart(
			"Cap",
			Vector3.new(width * 1.3, 0.6 * scale, width * 1.3),
			color:Lerp(Color3.new(0, 0, 0), 0.2),
			Enum.Material.Concrete,
			model
		)
		cap.CFrame = CFrame.new(0, (height - cap.Size.Y) / 2, 0)
		weld(body, cap)
		return body
	end,
}

ArenaService.DECOY_TYPES = { "Crate", "Barrel", "Rock", "Pillar" }

-- Builds one decoy model (random type if decoyType is nil). The model's pivot is its upright center.
function ArenaService.CreateDecoy(decoyType)
	decoyType = decoyType or ArenaService.DECOY_TYPES[random:NextInteger(1, #ArenaService.DECOY_TYPES)]
	local model = Instance.new("Model")
	model.Name = decoyType
	local body = DECOY_BUILDERS[decoyType](model, random:NextNumber(Config.DECOY_SCALE_MIN, Config.DECOY_SCALE_MAX))
	model.PrimaryPart = body
	body.PivotOffset = body.CFrame:Inverse()
	return model
end

function ArenaService.GetFloorTopY()
	return FLOOR_THICKNESS
end

function ArenaService.Clear()
	if arenaFolder then
		arenaFolder:Destroy()
		arenaFolder = nil
	end
end

local function buildFloorAndWalls(folder)
	local size = Config.ARENA_SIZE
	local half = size / 2
	local thickness = Config.WALL_THICKNESS
	local floorTop = ArenaService.GetFloorTopY()

	local floor = makePart(
		"Floor",
		Vector3.new(size, FLOOR_THICKNESS, size),
		Color3.fromRGB(90, 120, 80),
		Enum.Material.Grass,
		folder
	)
	floor.Anchored = true
	floor.CFrame = CFrame.new(0, FLOOR_THICKNESS / 2, 0)

	local wallY = floorTop + Config.WALL_HEIGHT / 2
	local wallLength = size + thickness * 2
	local walls = {
		{ Vector3.new(wallLength, Config.WALL_HEIGHT, thickness), Vector3.new(0, wallY, half + thickness / 2) },
		{ Vector3.new(wallLength, Config.WALL_HEIGHT, thickness), Vector3.new(0, wallY, -half - thickness / 2) },
		{ Vector3.new(thickness, Config.WALL_HEIGHT, wallLength), Vector3.new(half + thickness / 2, wallY, 0) },
		{ Vector3.new(thickness, Config.WALL_HEIGHT, wallLength), Vector3.new(-half - thickness / 2, wallY, 0) },
	}
	for _, wallInfo in walls do
		local wall = makePart("Wall", wallInfo[1], Color3.fromRGB(110, 105, 100), Enum.Material.Brick, folder)
		wall.Anchored = true
		wall.Position = wallInfo[2]
	end
end

-- Upright bounding size of an unplaced decoy (pivot at the origin). Done by hand because
-- Model:GetExtentsSize aligns to the PrimaryPart, which is rotated for barrels.
function ArenaService.GetUprightSize(model)
	local minCorner = Vector3.new(math.huge, math.huge, math.huge)
	local maxCorner = -minCorner
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local half = part.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local corner = part.CFrame:PointToWorldSpace(Vector3.new(half.X * sx, half.Y * sy, half.Z * sz))
						minCorner = minCorner:Min(corner)
						maxCorner = maxCorner:Max(corner)
					end
				end
			end
		end
	end
	return maxCorner - minCorner
end

local function spawnDecoys(folder)
	local half = Config.ARENA_SIZE / 2
	local floorTop = ArenaService.GetFloorTopY()
	local placed = {}

	for _ = 1, Config.DECOY_COUNT do
		local decoy = ArenaService.CreateDecoy()
		local extents = ArenaService.GetUprightSize(decoy)
		local radius = math.sqrt(extents.X ^ 2 + extents.Z ^ 2) / 2
		local limit = half - radius - Config.DECOY_MIN_GAP

		local spot = nil
		for _ = 1, MAX_PLACEMENT_ATTEMPTS do
			local candidate = Vector3.new(random:NextNumber(-limit, limit), 0, random:NextNumber(-limit, limit))
			local fits = candidate.Magnitude >= Config.ARENA_CENTER_CLEAR_RADIUS + radius
			if fits then
				for _, other in placed do
					if (candidate - other.position).Magnitude < radius + other.radius + Config.DECOY_MIN_GAP then
						fits = false
						break
					end
				end
			end
			if fits then
				spot = candidate
				break
			end
		end

		if spot then
			table.insert(placed, { position = spot, radius = radius })
			decoy.PrimaryPart.Anchored = true
			decoy:PivotTo(
				CFrame.new(spot.X, floorTop + extents.Y / 2, spot.Z)
					* CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0)
			)
			decoy.Parent = folder
		else
			decoy:Destroy()
		end
	end

	decoySpots = placed
	return #placed
end

-- Clears any existing arena and builds a fresh one with newly randomized decoys.
function ArenaService.Rebuild()
	ArenaService.Clear()

	local folder = Instance.new("Folder")
	folder.Name = "Arena"
	buildFloorAndWalls(folder)

	local decoyFolder = Instance.new("Folder")
	decoyFolder.Name = "Decoys"
	decoyFolder.Parent = folder
	local placedCount = spawnDecoys(decoyFolder)

	folder.Parent = workspace
	arenaFolder = folder

	-- Players spawn in a lobby outside the walls; RoundService teleports them in at round start.
	local spawnLocation = workspace:FindFirstChildOfClass("SpawnLocation")
	if spawnLocation then
		spawnLocation.Position = ArenaService.GetLobbyPosition() + Vector3.new(0, spawnLocation.Size.Y / 2, 0)
	end

	if placedCount < Config.DECOY_COUNT then
		warn(string.format("[ArenaService] Only placed %d of %d decoys (arena too crowded)", placedCount, Config.DECOY_COUNT))
	end
	print(string.format("[ArenaService] Arena built with %d decoys", placedCount))
end

-- Ground-level point outside the arena wall (on the Baseplate) used as the lobby.
function ArenaService.GetLobbyPosition()
	return Vector3.new(0, 0, Config.ARENA_SIZE / 2 + Config.WALL_THICKNESS + Config.LOBBY_DISTANCE)
end

-- Ground-level point at the arena center.
function ArenaService.GetCenterPosition()
	return Vector3.new(0, ArenaService.GetFloorTopY(), 0)
end

-- Random ground-level point inside the arena that is clear of decoys and outside the center area.
-- Falls back to the last candidate if the arena is too crowded to find a clear one.
function ArenaService.GetRandomOpenPosition(clearance)
	local limit = Config.ARENA_SIZE / 2 - clearance
	local candidate = Vector3.zero
	for _ = 1, MAX_PLACEMENT_ATTEMPTS do
		candidate = Vector3.new(random:NextNumber(-limit, limit), 0, random:NextNumber(-limit, limit))
		local fits = candidate.Magnitude >= Config.ARENA_CENTER_CLEAR_RADIUS + clearance
		if fits then
			for _, spot in decoySpots do
				if (candidate - spot.position).Magnitude < spot.radius + clearance then
					fits = false
					break
				end
			end
		end
		if fits then
			break
		end
	end
	return candidate + Vector3.new(0, ArenaService.GetFloorTopY(), 0)
end

function ArenaService.GetDecoyFolder()
	return arenaFolder and arenaFolder:FindFirstChild("Decoys")
end

function ArenaService.Start()
	ArenaService.Rebuild()
end

return ArenaService
