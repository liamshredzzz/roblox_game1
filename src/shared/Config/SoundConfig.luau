--!strict
-- Every sound in the game. Roblox plays a sound by the ID it is given when the
-- file is uploaded; until an ID is filled in here, that sound stays silent and
-- nothing else changes. The files, all original, are in assets/sounds.

export type Group = "Music" | "Effects" | "Engine" | "Interface"

export type Entry = {
	id: string, -- digits only, or "" when not uploaded yet
	file: string,
	group: Group,
	volume: number, -- before the group's volume
	looped: boolean?,
	variety: number?, -- how much the pitch wanders, so that repeats do not grate
}

export type Sounds = { [string]: Entry }

local volumes: { [Group]: number } = {
	Music = 0.35,
	Effects = 0.65,
	Engine = 0.45,
	Interface = 0.5,
}

local sounds: Sounds = {
	menuMusic = { id = "138156644416893", file = "menu-music.ogg", group = "Music", volume = 0.8, looped = true },
	rideMusic = { id = "87270903155249", file = "ride-music.ogg", group = "Music", volume = 0.7, looped = true },
	engine = { id = "", file = "engine.ogg", group = "Engine", volume = 0.65, looped = true }, -- pulling
	idle = { id = "", file = "idle.ogg", group = "Engine", volume = 0.9, looped = true }, -- coasting, standing
	tires = { id = "87226525667959", file = "tires.ogg", group = "Engine", volume = 0.5, looped = true },
	land = { id = "117485825741559", file = "land.ogg", group = "Effects", volume = 0.8, variety = 0.1 },
	spring = { id = "85182970425302", file = "spring.ogg", group = "Effects", volume = 0.8 },
	coin = { id = "89530361213292", file = "coin.ogg", group = "Effects", volume = 0.6, variety = 0.05 },
	stunt = { id = "70824878867350", file = "stunt.ogg", group = "Effects", volume = 0.7 },
	checkpoint = { id = "104675021114721", file = "checkpoint.ogg", group = "Effects", volume = 0.7 },
	crash = { id = "97130373122563", file = "crash.ogg", group = "Effects", volume = 0.9, variety = 0.08 },
	fall = { id = "123583779248893", file = "fall.ogg", group = "Effects", volume = 0.7 },
	finish = { id = "119733966603573", file = "finish.ogg", group = "Effects", volume = 0.8 },
	star = { id = "90226132639975", file = "star.ogg", group = "Interface", volume = 0.9 },
	record = { id = "120282037940594", file = "record.ogg", group = "Interface", volume = 0.8 },
	click = { id = "97722979806594", file = "click.ogg", group = "Interface", volume = 0.7 },
}

return table.freeze({ volumes = volumes, sounds = sounds })
