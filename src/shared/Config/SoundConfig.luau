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
	menuMusic = { id = "", file = "menu-music.ogg", group = "Music", volume = 0.8, looped = true },
	rideMusic = { id = "", file = "ride-music.ogg", group = "Music", volume = 0.7, looped = true },
	engine = { id = "", file = "engine.ogg", group = "Engine", volume = 0.7, looped = true },
	tires = { id = "", file = "tires.ogg", group = "Engine", volume = 0.5, looped = true },
	land = { id = "", file = "land.ogg", group = "Effects", volume = 0.8, variety = 0.1 },
	spring = { id = "", file = "spring.ogg", group = "Effects", volume = 0.8 },
	coin = { id = "", file = "coin.ogg", group = "Effects", volume = 0.6, variety = 0.05 },
	stunt = { id = "", file = "stunt.ogg", group = "Effects", volume = 0.7 },
	checkpoint = { id = "", file = "checkpoint.ogg", group = "Effects", volume = 0.7 },
	crash = { id = "", file = "crash.ogg", group = "Effects", volume = 0.9, variety = 0.08 },
	fall = { id = "", file = "fall.ogg", group = "Effects", volume = 0.7 },
	finish = { id = "", file = "finish.ogg", group = "Effects", volume = 0.8 },
	star = { id = "", file = "star.ogg", group = "Interface", volume = 0.9 },
	record = { id = "", file = "record.ogg", group = "Interface", volume = 0.8 },
	click = { id = "", file = "click.ogg", group = "Interface", volume = 0.7 },
}

return table.freeze({ volumes = volumes, sounds = sounds })
