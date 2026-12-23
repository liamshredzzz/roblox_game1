--!strict
-- A player's preferences: what they are, what they start as, and making sure
-- that what arrives from a device or a save is sensible.

export type Settings = {
	music: number, -- volumes, 0 to 1
	effects: number,
	engine: number,
	controls: number, -- touch button size: 1 small, 2 medium, 3 large
	reduced: boolean, -- fewer particles, no shake or confetti
	shake: boolean,
	autoRestart: boolean, -- ride again by itself after a crash
	hints: boolean,
}

local Settings = {}

function Settings.defaults(): Settings
	return {
		music = 0.35,
		effects = 0.65,
		engine = 0.45,
		controls = 2,
		reduced = false,
		shake = true,
		autoRestart = true,
		hints = true,
	}
end

-- Keeps what is valid and fills in the rest.
function Settings.clean(value: unknown): Settings
	local settings = Settings.defaults()
	if type(value) ~= "table" then
		return settings
	end
	local given = value :: { [string]: unknown }
	local function volume(name: string, usual: number): number
		local amount = given[name]
		return if type(amount) == "number" and amount >= 0 and amount <= 1 then amount else usual
	end
	local function switch(name: string, usual: boolean): boolean
		local on = given[name]
		return if type(on) == "boolean" then on else usual
	end
	settings.music = volume("music", settings.music)
	settings.effects = volume("effects", settings.effects)
	settings.engine = volume("engine", settings.engine)
	local controls = given.controls
	if controls == 1 or controls == 2 or controls == 3 then
		settings.controls = controls :: number
	end
	settings.reduced = switch("reduced", settings.reduced)
	settings.shake = switch("shake", settings.shake)
	settings.autoRestart = switch("autoRestart", settings.autoRestart)
	settings.hints = switch("hints", settings.hints)
	return settings
end

return Settings
