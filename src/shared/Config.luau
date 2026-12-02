-- Config: every tuning number for Silent Hunt. Other files read values from here instead of hardcoding them.
local Config = {
	-- Round flow
	MIN_PLAYERS = 2,
	INTERMISSION_SECONDS = 10,
	HIDE_SECONDS = 20,
	HUNT_SECONDS = 180,
	END_SCREEN_SECONDS = 6,

	-- Arena
	DECOY_COUNT = 60,
	ARENA_SIZE = 120, -- studs, square
	WALL_HEIGHT = 20,

	-- Hunter
	HUNTER_START_HEALTH = 100,
	WRONG_STRIKE_DAMAGE = 10,
	STRIKE_RANGE = 8,
	STRIKE_COOLDOWN = 1,
	HUNTER_HEAL_ON_FIND = 0,
	HUNTER_WALKSPEED = 18,

	-- Props
	PROP_FREEZE_COOLDOWN = 1,
	PROP_WALKSPEED = 14,
}

return table.freeze(Config)
