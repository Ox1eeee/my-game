-- UIController: builds the whole HUD from code and keeps it in sync with the server's remotes.
-- It only displays what the server sends; it never decides anything about the round.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local UIController = {}

local PANEL_COLOR = Color3.fromRGB(15, 15, 20)
local PANEL_TRANSPARENCY = 0.35
local TEXT_COLOR = Color3.new(1, 1, 1)
local HUNTER_COLOR = Color3.fromRGB(230, 70, 60)
local PROP_COLOR = Color3.fromRGB(90, 190, 110)
local HEALTH_FULL_COLOR = Color3.fromRGB(80, 200, 90)
local HEALTH_EMPTY_COLOR = Color3.fromRGB(220, 50, 40)
local FROZEN_COLOR = Color3.fromRGB(120, 200, 255)
local RESULT_COLOR = Color3.fromRGB(255, 210, 60)
local TIMER_WARNING_COLOR = Color3.fromRGB(255, 70, 60)

local IS_TOUCH = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local PROP_HINT = if IS_TOUCH then "Tap Freeze to stay still, Change to switch disguise" else "F: freeze in place    E: change disguise"
local PROP_FROZEN_HINT = if IS_TOUCH then "FROZEN - tap Freeze to move" else "FROZEN - press F to move    E: change disguise"
local HUNTER_HINT = if IS_TOUCH then "Walk up to an object and tap Strike" else "Walk up to an object and click to strike it"

-- Phase text for each role; "default" is used for spectators or before a role is known.
local PHASE_TEXT = {
	Intermission = { default = "Next round starting" },
	Hiding = { Hunter = "Props are hiding...", Prop = "Hide! The Hunter is coming", default = "Props are hiding..." },
	Hunting = { Hunter = "Find the Props!", Prop = "Stay hidden!", default = "The Hunter is searching" },
}

local WINNER_TEXT = {
	Hunter = "The Hunter wins!",
	Props = "The Props win!",
}

local gui
local phaseLabel, timerLabel, propsPanel, propsLabel, roleBanner, bannerLabel, healthPanel, healthFill, healthLabel
local freezePanel, freezeLabel, spectatorPanel, blindfold, strikePanel, strikeLabel
local anchoredConnection

local state = {
	phase = "Waiting",
	phaseInfo = nil,
	role = nil,
	bannerToken = 0,
	frozen = false,
}

local function addCorner(instance)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = instance
end

local function makePanel(name, size, position, anchor)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = size
	frame.Position = position
	frame.AnchorPoint = anchor
	frame.BackgroundColor3 = PANEL_COLOR
	frame.BackgroundTransparency = PANEL_TRANSPARENCY
	frame.BorderSizePixel = 0
	frame.Parent = gui
	addCorner(frame)
	return frame
end

local function makeLabel(name, size, position, textSize, parent)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = size
	label.Position = position
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = TEXT_COLOR
	label.TextSize = textSize
	label.Text = ""
	label.Parent = parent
	return label
end

local function buildGui()
	gui = Instance.new("ScreenGui")
	gui.Name = "SilentHuntHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- Full-screen blackout for the Hunter during Hiding, drawn behind the HUD panels.
	blindfold = Instance.new("Frame")
	blindfold.Name = "Blindfold"
	blindfold.Size = UDim2.fromScale(1, 1)
	blindfold.BackgroundColor3 = Color3.new(0, 0, 0)
	blindfold.BorderSizePixel = 0
	blindfold.ZIndex = 0
	blindfold.Visible = false
	blindfold.Parent = gui

	-- Top center: phase and countdown.
	local topPanel = makePanel("PhasePanel", UDim2.fromOffset(340, 70), UDim2.new(0.5, 0, 0, 8), Vector2.new(0.5, 0))
	phaseLabel = makeLabel("Phase", UDim2.new(1, -16, 0, 30), UDim2.fromOffset(8, 6), 20, topPanel)
	timerLabel = makeLabel("Timer", UDim2.new(1, -16, 0, 28), UDim2.fromOffset(8, 36), 24, topPanel)

	-- Role banner just under the top panel, away from the screen center.
	roleBanner = makePanel("RoleBanner", UDim2.fromOffset(340, 48), UDim2.new(0.5, 0, 0, 86), Vector2.new(0.5, 0))
	roleBanner.Visible = false
	bannerLabel = makeLabel("Text", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 26, roleBanner)

	-- Top left: Props remaining.
	propsPanel = makePanel("PropsPanel", UDim2.fromOffset(200, 40), UDim2.fromOffset(8, 8), Vector2.zero)
	propsLabel = makeLabel("Text", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 18, propsPanel)
	propsPanel.Visible = false

	-- Bottom center: Hunter health bar (Hunter only).
	healthPanel = makePanel("HealthPanel", UDim2.fromOffset(320, 34), UDim2.new(0.5, 0, 1, -16), Vector2.new(0.5, 1))
	healthPanel.Visible = false
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Size = UDim2.new(1, -12, 1, -12)
	track.Position = UDim2.fromOffset(6, 6)
	track.BackgroundColor3 = Color3.fromRGB(45, 45, 50)
	track.BorderSizePixel = 0
	track.Parent = healthPanel
	addCorner(track)
	healthFill = Instance.new("Frame")
	healthFill.Name = "Fill"
	healthFill.Size = UDim2.fromScale(1, 1)
	healthFill.BackgroundColor3 = HEALTH_FULL_COLOR
	healthFill.BorderSizePixel = 0
	healthFill.Parent = track
	addCorner(healthFill)
	healthLabel = makeLabel("Text", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 16, track)
	healthLabel.ZIndex = 2

	-- Bottom center: freeze hint (Props only; never shown together with the Hunter health bar).
	freezePanel = makePanel("FreezePanel", UDim2.fromOffset(440, 34), UDim2.new(0.5, 0, 1, -16), Vector2.new(0.5, 1))
	freezeLabel = makeLabel("Text", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 16, freezePanel)
	freezePanel.Visible = false

	-- Above the health bar: how to strike (Hunter only, during Hunting).
	strikePanel = makePanel("StrikePanel", UDim2.fromOffset(400, 30), UDim2.new(0.5, 0, 1, -58), Vector2.new(0.5, 1))
	strikeLabel = makeLabel("Text", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 16, strikePanel)
	strikeLabel.Text = HUNTER_HINT
	strikePanel.Visible = false

	-- Under the banner: spectator notice.
	spectatorPanel = makePanel("SpectatorPanel", UDim2.fromOffset(240, 36), UDim2.new(0, 8, 0, 56), Vector2.zero)
	makeLabel("Text", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 18, spectatorPanel).Text = "You are spectating"
	spectatorPanel.Visible = false

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function formatTime(seconds)
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function inRound()
	return state.phase == "Hiding" or state.phase == "Hunting"
end

local function refresh()
	local phase = state.phase
	local info = state.phaseInfo

	if phase == "Waiting" then
		local count = info and info.playerCount or 0
		local needed = info and info.minPlayers or Config.MIN_PLAYERS
		phaseLabel.Text = string.format("Waiting for players (%d/%d)", count, needed)
	elseif phase == "Ended" then
		phaseLabel.Text = if info and info.reason then "Round over: " .. info.reason else "Round over"
	else
		local texts = PHASE_TEXT[phase]
		phaseLabel.Text = texts and (texts[state.role] or texts.default) or phase
	end

	timerLabel.Visible = phase ~= "Waiting"
	propsPanel.Visible = inRound() or phase == "Ended"
	healthPanel.Visible = state.role == "Hunter" and inRound()
	freezePanel.Visible = state.role == "Prop" and inRound()
	strikePanel.Visible = state.role == "Hunter" and phase == "Hunting"
	blindfold.Visible = state.role == "Hunter" and phase == "Hiding"
	spectatorPanel.Visible = state.role == "Spectator" and (inRound() or phase == "Ended")
	if state.frozen then
		freezeLabel.Text = PROP_FROZEN_HINT
		freezeLabel.TextColor3 = FROZEN_COLOR
	else
		freezeLabel.Text = PROP_HINT
		freezeLabel.TextColor3 = TEXT_COLOR
	end
end

local function showRoleBanner(role)
	state.bannerToken += 1
	local token = state.bannerToken
	if role == "Hunter" then
		bannerLabel.Text = "You are the HUNTER"
		bannerLabel.TextColor3 = HUNTER_COLOR
	else
		bannerLabel.Text = "You are a PROP"
		bannerLabel.TextColor3 = PROP_COLOR
	end
	roleBanner.Visible = true
	task.delay(Config.ROLE_BANNER_SECONDS, function()
		if state.bannerToken == token then
			roleBanner.Visible = false
		end
	end)
end

local function hideRoleBanner()
	state.bannerToken += 1
	roleBanner.Visible = false
end

local function onPhaseChanged(phase, info)
	state.phase = phase
	state.phaseInfo = info
	if phase == "Waiting" or phase == "Intermission" then
		state.role = nil
		hideRoleBanner()
	end
	refresh()
end

local function onRoleAssigned(role)
	state.role = role
	if role == "Hunter" or role == "Prop" then
		showRoleBanner(role)
	else
		hideRoleBanner()
	end
	refresh()
end

-- Big result banner, shown until the next Intermission clears it.
local function onRoundResult(winner)
	state.bannerToken += 1
	bannerLabel.Text = WINNER_TEXT[winner] or "Round over"
	bannerLabel.TextColor3 = RESULT_COLOR
	roleBanner.Visible = true
end

local function onTimerUpdate(seconds)
	timerLabel.Text = formatTime(seconds)
	local warning = state.phase == "Hunting" and seconds <= Config.TIMER_WARNING_SECONDS
	timerLabel.TextColor3 = if warning then TIMER_WARNING_COLOR else TEXT_COLOR
end

local function onPropsRemaining(count)
	propsLabel.Text = string.format("Props remaining: %d", count)
end

local function onHunterHealth(health)
	local fraction = math.clamp(health / Config.HUNTER_START_HEALTH, 0, 1)
	healthFill.Size = UDim2.fromScale(fraction, 1)
	healthFill.BackgroundColor3 = HEALTH_EMPTY_COLOR:Lerp(HEALTH_FULL_COLOR, fraction)
	healthLabel.Text = string.format("Health %d / %d", health, Config.HUNTER_START_HEALTH)
end

-- The server anchors a Prop's root while frozen; mirror that in the freeze hint.
local function watchCharacter(character)
	if anchoredConnection then
		anchoredConnection:Disconnect()
		anchoredConnection = nil
	end
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root or root.Parent ~= character then
		return
	end
	state.frozen = root.Anchored
	anchoredConnection = root:GetPropertyChangedSignal("Anchored"):Connect(function()
		state.frozen = root.Anchored
		refresh()
	end)
	refresh()
end

function UIController.Start()
	buildGui()
	onHunterHealth(Config.HUNTER_START_HEALTH)
	onPropsRemaining(0)
	refresh()

	Remotes.PhaseChanged.OnClientEvent:Connect(onPhaseChanged)
	Remotes.RoleAssigned.OnClientEvent:Connect(onRoleAssigned)
	Remotes.TimerUpdate.OnClientEvent:Connect(onTimerUpdate)
	Remotes.PropsRemaining.OnClientEvent:Connect(onPropsRemaining)
	Remotes.HunterHealth.OnClientEvent:Connect(onHunterHealth)
	Remotes.RoundResult.OnClientEvent:Connect(onRoundResult)

	local player = Players.LocalPlayer
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
end

return UIController
