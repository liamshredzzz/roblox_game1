--!strict
-- Server entry point. Riding happens on each player's own device; what a ride is
-- worth is decided here.

local Players = game:GetService("Players")

local LevelSessionService = require(script.Services.LevelSessionService)

Players.CharacterAutoLoads = false -- players are the bike, not an avatar
LevelSessionService.start()
