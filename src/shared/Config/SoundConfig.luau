--!strict
-- Every sound in the game. Roblox plays a sound by the ID it is given when the
-- file is uploaded. The files, all original, are in assets/sounds. Until an ID is
-- filled in here, the sound's stand-in plays; without one, it stays silent.
--
-- Stand-ins are only sounds that need no upload: files that ship inside the
-- Roblox app (its own character scripts use them), and music that Roblox's
-- creator documentation plays in its examples.

export type Group = "Music" | "Effects" | "Engine" | "Interface"

export type StandIn = {
	sound: string, -- complete address
	pitch: number, -- 1 is as recorded
}

export type Entry = {
	id: string, -- digits only, or "" when not uploaded yet
	file: string,
	group: Group,
	volume: number, -- before the group's volume
	looped: boolean?,
	variety: number?, -- how much the pitch wanders, so that repeats do not grate
	standIn: StandIn?,
}

export type Sounds = { [string]: Entry }

local volumes: { [Group]: number } = {
	Music = 0.35,
	Effects = 0.65,
	Engine = 0.45,
	Interface = 0.5,
}

local function app(file: string, pitch: number): StandIn
	return { sound = `rbxasset://sounds/{file}`, pitch = pitch }
end

local function documented(id: string): StandIn
	return { sound = `rbxassetid://{id}`, pitch = 1 }
end

local sounds: Sounds = {
	menuMusic = { id = "", file = "menu-music.ogg", group = "Music", volume = 0.8, looped = true, standIn = documented("1835405646") },
	rideMusic = { id = "", file = "ride-music.ogg", group = "Music", volume = 0.7, looped = true, standIn = documented("1838673350") },
	engine = { id = "", file = "engine.ogg", group = "Engine", volume = 0.7, looped = true, standIn = app("action_falling.ogg", 1) },
	tires = { id = "", file = "tires.ogg", group = "Engine", volume = 0.5, looped = true },
	land = { id = "", file = "land.ogg", group = "Effects", volume = 0.8, variety = 0.1, standIn = app("action_jump_land.mp3", 1) },
	spring = { id = "", file = "spring.ogg", group = "Effects", volume = 0.8, standIn = app("action_jump.mp3", 1.2) },
	coin = { id = "", file = "coin.ogg", group = "Effects", volume = 0.6, variety = 0.05, standIn = app("volume_slider.ogg", 1.8) },
	stunt = { id = "", file = "stunt.ogg", group = "Effects", volume = 0.7, standIn = app("action_get_up.mp3", 1.5) },
	checkpoint = { id = "", file = "checkpoint.ogg", group = "Effects", volume = 0.7, standIn = app("volume_slider.ogg", 1.3) },
	crash = { id = "", file = "crash.ogg", group = "Effects", volume = 0.9, variety = 0.08, standIn = app("impact_explosion_03.mp3", 1) },
	fall = { id = "", file = "fall.ogg", group = "Effects", volume = 0.7, standIn = app("ouch.ogg", 1) },
	finish = { id = "", file = "finish.ogg", group = "Effects", volume = 0.8, standIn = app("volume_slider.ogg", 0.8) },
	star = { id = "", file = "star.ogg", group = "Interface", volume = 0.9, standIn = app("volume_slider.ogg", 1.5) },
	record = { id = "", file = "record.ogg", group = "Interface", volume = 0.8, standIn = app("volume_slider.ogg", 2.2) },
	click = { id = "", file = "click.ogg", group = "Interface", volume = 0.7, standIn = app("volume_slider.ogg", 1) },
}

return table.freeze({ volumes = volumes, sounds = sounds })
