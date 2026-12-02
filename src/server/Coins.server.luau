local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local COIN_COUNT = 20
local SPAWN_RANGE = 240 -- studs from the center; the baseplate is 512x512
local COIN_HEIGHT = 3 -- the baseplate's top surface is at Y = 0
local SPIN_SPEED = math.rad(90) -- radians per second
local MAX_PICKUP_DISTANCE = 10 -- studs; rejects touches faked from far away

local random = Random.new()

local coinsFolder = Instance.new("Folder")
coinsFolder.Name = "Coins"
coinsFolder.Parent = workspace

local function spawnCoin()
	local coin = Instance.new("Part")
	coin.Name = "Coin"
	coin.Shape = Enum.PartType.Cylinder
	coin.Size = Vector3.new(0.5, 3, 3)
	coin.Color = Color3.fromRGB(255, 200, 0)
	coin.Material = Enum.Material.Neon
	coin.Anchored = true
	coin.CanCollide = false

	local x = random:NextNumber(-SPAWN_RANGE, SPAWN_RANGE)
	local z = random:NextNumber(-SPAWN_RANGE, SPAWN_RANGE)
	coin.CFrame = CFrame.new(x, COIN_HEIGHT, z) * CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0)

	local collected = false
	coin.Touched:Connect(function(hit)
		if collected then
			return
		end
		local character = hit:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		if not rootPart or (rootPart.Position - coin.Position).Magnitude > MAX_PICKUP_DISTANCE then
			return
		end
		local leaderstats = player and player:FindFirstChild("leaderstats")
		local coins = leaderstats and leaderstats:FindFirstChild("Coins")
		if not coins then
			return
		end

		collected = true
		coin:Destroy()
		coins.Value += 1
		spawnCoin()
	end)

	coin.Parent = coinsFolder
	return coin
end

for _ = 1, COIN_COUNT do
	spawnCoin()
end

RunService.Heartbeat:Connect(function(deltaTime)
	local rotation = CFrame.Angles(0, SPIN_SPEED * deltaTime, 0)
	for _, coin in coinsFolder:GetChildren() do
		coin.CFrame = coin.CFrame * rotation
	end
end)
