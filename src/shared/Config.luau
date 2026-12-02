-- Config: every tuning number for Silent Hunt. Other files read values from here instead of hardcoding them.
local Config = {
	-- Round flow
	TESTING_MODE = false, -- when true, MIN_PLAYERS is treated as 1 so one person can test alone
	MIN_PLAYERS = 2,
	MAX_PLAYERS = 6, -- extra players are turned away with a "server is full" message
	INTERMISSION_SECONDS = 10,
	HIDE_SECONDS = 20,
	HUNT_SECONDS = 180,
	END_SCREEN_SECONDS = 6,
	TIMER_WARNING_SECONDS = 10, -- the Hunting timer turns red for the last this-many seconds
	ROLE_BANNER_SECONDS = 4, -- how long "You are the HUNTER" / "You are a PROP" stays on screen

	-- Arena
	DECOY_COUNT = 60,
	ARENA_SIZE = 120, -- studs, square
	WALL_HEIGHT = 20,
	WALL_THICKNESS = 2,
	DECOY_MIN_GAP = 2, -- studs of empty space kept between decoys
	ARENA_CENTER_CLEAR_RADIUS = 10, -- no decoys this close to the center, where the Hunter starts
	DECOY_SCALE_MIN = 0.85,
	DECOY_SCALE_MAX = 1.2,
	LOBBY_DISTANCE = 20, -- studs outside the arena wall where players spawn between rounds
	PROP_SPAWN_CLEARANCE = 3, -- studs kept between a Prop's start spot and any decoy

	-- Spectator camera (orbits above the arena)
	SPECTATOR_ORBIT_HEIGHT = 70,
	SPECTATOR_ORBIT_RADIUS = 90,
	SPECTATOR_ORBIT_SECONDS = 40, -- time for one full circle

	-- Hunter
	HUNTER_START_HEALTH = 100,
	WRONG_STRIKE_DAMAGE = 10,
	STRIKE_RANGE = 8,
	STRIKE_COOLDOWN = 1,
	STRIKE_CONE_DEGREES = 60, -- full width of the cone in front of the Hunter that a strike can hit
	STRIKE_FLASH_SECONDS = 0.4, -- how long the hit / miss visual effect lasts
	HUNTER_HEAL_ON_FIND = 0,
	HUNTER_WALKSPEED = 18,

	-- Props
	PROP_FREEZE_COOLDOWN = 1,
	PROP_WALKSPEED = 14,
}

return table.freeze(Config)
