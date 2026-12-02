local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ROUND_LENGTH = 60 -- seconds
local ANNOUNCE_TIME = 5 -- seconds the winner message stays up before the next round

-- The client reads these attributes to show the timer and announcements.
ReplicatedStorage:SetAttribute("TimeLeft", ROUND_LENGTH)
ReplicatedStorage:SetAttribute("Message", "")

local function getCoins(player)
	local leaderstats = player:FindFirstChild("leaderstats")
	return leaderstats and leaderstats:FindFirstChild("Coins")
end

local function getWinnerMessage()
	local best = 0
	local winners = {}
	for _, player in Players:GetPlayers() do
		local coins = getCoins(player)
		if coins and coins.Value > 0 then
			if coins.Value > best then
				best = coins.Value
				winners = { player.Name }
			elseif coins.Value == best then
				table.insert(winners, player.Name)
			end
		end
	end

	if #winners == 0 then
		return "Round over! Nobody collected any coins."
	end
	local coinWord = if best == 1 then "coin" else "coins"
	if #winners == 1 then
		return string.format("Round over! %s wins with %d %s!", winners[1], best, coinWord)
	end
	return string.format("Round over! Tie between %s with %d %s!", table.concat(winners, ", "), best, coinWord)
end

while true do
	for timeLeft = ROUND_LENGTH, 1, -1 do
		ReplicatedStorage:SetAttribute("TimeLeft", timeLeft)
		task.wait(1)
	end
	ReplicatedStorage:SetAttribute("TimeLeft", 0)

	local message = getWinnerMessage()
	print(message)
	ReplicatedStorage:SetAttribute("Message", message)
	task.wait(ANNOUNCE_TIME)

	for _, player in Players:GetPlayers() do
		local coins = getCoins(player)
		if coins then
			coins.Value = 0
		end
	end
	ReplicatedStorage:SetAttribute("Message", "")
end
