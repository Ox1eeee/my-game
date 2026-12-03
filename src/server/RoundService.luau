-- RoundService: the server-side round state machine (Waiting -> Intermission -> Hiding -> Hunting -> Ended).
-- It picks the Hunter, tracks who is still a Prop, and decides when a round ends. Role data lives only
-- in this module's memory; each client is told only its own role.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local ArenaService = require(script.Parent:WaitForChild("ArenaService"))
local DisguiseService = require(script.Parent:WaitForChild("DisguiseService"))
local StrikeService = require(script.Parent:WaitForChild("StrikeService"))

local RoundService = {}

local STOP_CHECK_INTERVAL = 0.1 -- how often countdowns check whether the round ended early
local CHARACTER_HEIGHT_OFFSET = 3 -- root part height above the ground when teleporting
local REVEAL_COLOR = Color3.fromRGB(255, 210, 60)

local random = Random.new()
local phase = "Waiting"

-- The active round, or nil between rounds. Never replicated.
-- hunter: Player, props: { [Player]: true } (still alive), participants: { [Player]: true } (in the round
-- at the start), startingPropCount: number, hunterHealth: number, connections: { RBXScriptConnection },
-- lastFreezeToggle: { [Player]: number } (os.clock of each Prop's last freeze toggle),
-- lastStrike: number? (os.clock of the Hunter's last accepted strike),
-- ended: boolean, winner: "Hunter" | "Props" | nil, reason: string
local round = nil

local function getMinPlayers()
	return if Config.TESTING_MODE then 1 else Config.MIN_PLAYERS
end

local function setPhase(newPhase, info)
	phase = newPhase
	print(string.format("[RoundService] Phase -> %s", newPhase))
	Remotes.PhaseChanged:FireAllClients(newPhase, info)
end

local function getWaitingInfo(playerCount)
	return { playerCount = playerCount, minPlayers = getMinPlayers() }
end

local function getAliveCharacter(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return character, humanoid, root
	end
	return nil
end

local function countProps()
	local count = 0
	for _ in round.props do
		count += 1
	end
	return count
end

local function endRound(winner, reason)
	if not round or round.ended then
		return
	end
	round.ended = true
	round.winner = winner
	round.reason = reason
	print(string.format("[RoundService] Round over: %s (%s)", winner and (winner .. " win") or "no winner", reason))
end

local function eliminateProp(player)
	if not round or round.ended or not round.props[player] then
		return
	end
	round.props[player] = nil
	DisguiseService.Remove(player)
	print(string.format("[RoundService] Prop eliminated: %s", player.Name))
	if player.Parent == Players then
		Remotes.RoleAssigned:FireClient(player, "Spectator")
	end
	Remotes.PropsRemaining:FireAllClients(countProps())
	-- A round that started with no Props (solo TESTING_MODE) only ends by time.
	if round.startingPropCount > 0 and countProps() == 0 then
		endRound("Hunter", "every Prop is gone")
	end
end

-- Waits `seconds`, sending the remaining time each second. Returns early if the round ends
-- (when shouldStop returns true). Returns true if the full time elapsed.
local function countdown(seconds, shouldStop)
	for remaining = seconds, 1, -1 do
		Remotes.TimerUpdate:FireAllClients(remaining)
		local waited = 0
		while waited < 1 do
			if shouldStop() then
				return false
			end
			waited += task.wait(STOP_CHECK_INTERVAL)
		end
	end
	Remotes.TimerUpdate:FireAllClients(0)
	return true
end

local function roundEnded()
	return round ~= nil and round.ended
end

local function waitForPlayers()
	local lastCount = -1
	while #Players:GetPlayers() < getMinPlayers() do
		local count = #Players:GetPlayers()
		if count ~= lastCount or phase ~= "Waiting" then
			lastCount = count
			setPhase("Waiting", getWaitingInfo(count))
		end
		task.wait(STOP_CHECK_INTERVAL)
	end
end

-- Picks roles from players with a living character and teleports them in. Returns false if
-- there are not enough such players.
local function startRound()
	local eligible = {}
	for _, player in Players:GetPlayers() do
		if getAliveCharacter(player) then
			table.insert(eligible, player)
		end
	end
	if #eligible < getMinPlayers() then
		return false
	end

	local hunter = eligible[random:NextInteger(1, #eligible)]
	round = {
		hunter = hunter,
		props = {},
		participants = {},
		startingPropCount = 0,
		hunterHealth = Config.HUNTER_START_HEALTH,
		connections = {},
		lastFreezeToggle = {},
		lastDisguiseChange = {},
		lastStrike = nil,
		ended = false,
		winner = nil,
		reason = "",
	}

	for _, player in eligible do
		round.participants[player] = true
		local character, humanoid, root = getAliveCharacter(player)
		if player == hunter then
			character:PivotTo(CFrame.new(ArenaService.GetCenterPosition() + Vector3.new(0, CHARACTER_HEIGHT_OFFSET, 0)))
			root.Anchored = true -- frozen for the whole Hiding phase
			humanoid.WalkSpeed = 0
			Remotes.RoleAssigned:FireClient(player, "Hunter")
			Remotes.HunterHealth:FireClient(player, round.hunterHealth)
		else
			round.props[player] = true
			round.startingPropCount += 1
			local spot = ArenaService.GetRandomOpenPosition(Config.PROP_SPAWN_CLEARANCE)
			character:PivotTo(CFrame.new(spot + Vector3.new(0, CHARACTER_HEIGHT_OFFSET, 0)))
			humanoid.WalkSpeed = Config.PROP_WALKSPEED
			DisguiseService.Apply(player, character, humanoid, root)
			Remotes.RoleAssigned:FireClient(player, "Prop")
		end

		-- Dying ends a player's part in the round: a Prop is out, a Hunter forfeits.
		table.insert(round.connections, humanoid.Died:Connect(function()
			if player == hunter then
				endRound("Props", "the Hunter died")
			else
				eliminateProp(player)
			end
		end))
	end

	for _, player in Players:GetPlayers() do
		if not round.participants[player] then
			Remotes.RoleAssigned:FireClient(player, "Spectator")
		end
	end

	print(string.format("[RoundService] Round started: Hunter = %s, %d Prop(s)", hunter.Name, round.startingPropCount))
	Remotes.PropsRemaining:FireAllClients(round.startingPropCount)
	return true
end

local function releaseHunter()
	local _, humanoid, root = getAliveCharacter(round.hunter)
	if humanoid then
		root.Anchored = false
		humanoid.WalkSpeed = Config.HUNTER_WALKSPEED
	end
end

-- Disconnects round connections, removes disguises, respawns participants into the lobby (which
-- restores their normal look, speed and anchoring), and rebuilds the arena.
local function cleanupRound()
	for _, connection in round.connections do
		connection:Disconnect()
	end
	DisguiseService.RemoveAll()
	for player in round.participants do
		if player.Parent == Players then
			player:LoadCharacter()
		end
	end
	round = nil
	ArenaService.Rebuild()
end

-- During Ended only: outline every surviving Prop's disguise so everyone sees where they hid.
-- The highlights are destroyed with the disguises in cleanupRound.
local function revealSurvivors()
	for player in round.props do
		local disguise = DisguiseService.GetDisguise(player)
		if disguise then
			local highlight = Instance.new("Highlight")
			highlight.FillColor = REVEAL_COLOR
			highlight.FillTransparency = 0.4
			highlight.OutlineColor = REVEAL_COLOR
			highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			highlight.Parent = disguise
		end
	end
end

local function runRound()
	setPhase("Hiding")
	if countdown(Config.HIDE_SECONDS, roundEnded) then
		releaseHunter()
		setPhase("Hunting")
		if countdown(Config.HUNT_SECONDS, roundEnded) then
			endRound("Props", "time ran out")
		end
	end

	revealSurvivors()
	Remotes.RoundResult:FireAllClients(round.winner, round.reason)
	setPhase("Ended", { winner = round.winner, reason = round.reason })
	countdown(Config.END_SCREEN_SECONDS, function()
		return false
	end)
	cleanupRound()
end

local function gameLoop()
	while true do
		waitForPlayers()

		setPhase("Intermission")
		local enoughPlayers = countdown(Config.INTERMISSION_SECONDS, function()
			return #Players:GetPlayers() < getMinPlayers()
		end)

		if enoughPlayers and startRound() then
			runRound()
		end
	end
end

local function onPlayerAdded(player)
	-- Bring the newcomer's client up to date. Anyone joining during a round watches until the next one.
	local info = if phase == "Waiting" then getWaitingInfo(#Players:GetPlayers()) else nil
	Remotes.PhaseChanged:FireClient(player, phase, info)
	if round then
		Remotes.RoleAssigned:FireClient(player, "Spectator")
	end
end

local function onPlayerRemoving(player)
	if not round or round.ended then
		return
	end
	if player == round.hunter then
		endRound("Props", "the Hunter left")
	elseif round.props[player] then
		eliminateProp(player)
	end
	if not round.ended and #Players:GetPlayers() - 1 < getMinPlayers() then
		endRound(nil, "not enough players")
	end
end

-- E key / Change button from a Prop: swap to a new disguise of a different decoy type.
local function onChangeDisguiseRequest(player)
	if not round or round.ended or not round.props[player] then
		return
	end
	if phase ~= "Hiding" and phase ~= "Hunting" then
		return
	end
	local now = os.clock()
	local last = round.lastDisguiseChange[player]
	if last and now - last < Config.PROP_CHANGE_COOLDOWN then
		return
	end
	local character, humanoid, root = getAliveCharacter(player)
	if not root then
		return
	end
	round.lastDisguiseChange[player] = now

	local current = DisguiseService.GetDisguise(player)
	local choices = {}
	for _, decoyType in ArenaService.DECOY_TYPES do
		if not current or decoyType ~= current.Name then
			table.insert(choices, decoyType)
		end
	end
	DisguiseService.Apply(player, character, humanoid, root, choices[math.random(1, #choices)])
end

-- F key from a Prop: toggle anchoring of their HumanoidRootPart. Anything invalid is ignored.
local function onFreezeRequest(player)
	if not round or round.ended or not round.props[player] then
		return
	end
	if phase ~= "Hiding" and phase ~= "Hunting" then
		return
	end
	local now = os.clock()
	local last = round.lastFreezeToggle[player]
	if last and now - last < Config.PROP_FREEZE_COOLDOWN then
		return
	end
	local _, _, root = getAliveCharacter(player)
	if not root then
		return
	end
	round.lastFreezeToggle[player] = now
	root.Anchored = not root.Anchored
end

-- Uses the client's look direction only if it is a sane vector; otherwise the way the Hunter faces.
local function getStrikeDirection(root, direction)
	if typeof(direction) == "Vector3" then
		local magnitude = direction.Magnitude
		if magnitude == magnitude and magnitude > 0.01 and magnitude < math.huge then
			return direction
		end
	end
	return root.CFrame.LookVector
end

local function setHunterHealth(health)
	round.hunterHealth = math.clamp(health, 0, Config.HUNTER_START_HEALTH)
	Remotes.HunterHealth:FireClient(round.hunter, round.hunterHealth)
	if round.hunterHealth <= 0 then
		endRound("Props", "the Hunter ran out of health")
	end
end

-- Click from the Hunter. The server alone decides what (if anything) was hit.
local function onStrikeRequest(player, direction)
	if not round or round.ended or player ~= round.hunter or phase ~= "Hunting" then
		return
	end
	local now = os.clock()
	if round.lastStrike and now - round.lastStrike < Config.STRIKE_COOLDOWN then
		return
	end
	local _, _, root = getAliveCharacter(player)
	if not root then
		return
	end
	round.lastStrike = now

	local target = StrikeService.FindTarget(root.Position, getStrikeDirection(root, direction))
	if not target then
		return
	end
	local victim = DisguiseService.GetPlayerFromModel(target)
	if victim and round.props[victim] then
		StrikeService.PlayFoundEffect(target:GetPivot().Position)
		print(string.format("[RoundService] %s found %s", player.Name, victim.Name))
		eliminateProp(victim)
		setHunterHealth(round.hunterHealth + Config.HUNTER_HEAL_ON_FIND)
		if victim.Parent == Players then
			task.spawn(victim.LoadCharacter, victim) -- back to the lobby as a spectator
		end
	elseif not victim then
		StrikeService.PlayMissEffect(target)
		setHunterHealth(round.hunterHealth - Config.WRONG_STRIKE_DAMAGE)
	end
end

function RoundService.GetPhase()
	return phase
end

function RoundService.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	Remotes.FreezeRequest.OnServerEvent:Connect(onFreezeRequest)
	Remotes.ChangeDisguiseRequest.OnServerEvent:Connect(onChangeDisguiseRequest)
	Remotes.StrikeRequest.OnServerEvent:Connect(onStrikeRequest)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	task.spawn(gameLoop)
end

return RoundService
