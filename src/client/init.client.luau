local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "RoundGui"
screenGui.ResetOnSpawn = false

local timerLabel = Instance.new("TextLabel")
timerLabel.Name = "Timer"
timerLabel.AnchorPoint = Vector2.new(0.5, 0)
timerLabel.Position = UDim2.new(0.5, 0, 0, 10)
timerLabel.Size = UDim2.fromOffset(220, 50)
timerLabel.BackgroundColor3 = Color3.new(0, 0, 0)
timerLabel.BackgroundTransparency = 0.4
timerLabel.TextColor3 = Color3.new(1, 1, 1)
timerLabel.Font = Enum.Font.GothamBold
timerLabel.TextScaled = true
timerLabel.Parent = screenGui

local messageLabel = Instance.new("TextLabel")
messageLabel.Name = "Message"
messageLabel.AnchorPoint = Vector2.new(0.5, 0.5)
messageLabel.Position = UDim2.fromScale(0.5, 0.3)
messageLabel.Size = UDim2.new(0.7, 0, 0, 70)
messageLabel.BackgroundColor3 = Color3.new(0, 0, 0)
messageLabel.BackgroundTransparency = 0.4
messageLabel.TextColor3 = Color3.fromRGB(255, 200, 0)
messageLabel.Font = Enum.Font.GothamBold
messageLabel.TextScaled = true
messageLabel.Visible = false
messageLabel.Parent = screenGui

local function updateTimer()
	local timeLeft = ReplicatedStorage:GetAttribute("TimeLeft") or 0
	timerLabel.Text = "Time left: " .. timeLeft
end

local function updateMessage()
	local message = ReplicatedStorage:GetAttribute("Message") or ""
	messageLabel.Text = message
	messageLabel.Visible = message ~= ""
end

ReplicatedStorage:GetAttributeChangedSignal("TimeLeft"):Connect(updateTimer)
ReplicatedStorage:GetAttributeChangedSignal("Message"):Connect(updateMessage)
updateTimer()
updateMessage()

screenGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
