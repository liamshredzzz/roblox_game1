--!strict
-- Nothing yet for the server to decide: each player rides alone, on a track that
-- exists only on their own device. Coins, saves and records arrive in Phase 2
-- onward, and will be decided here.

local Players = game:GetService("Players")

Players.CharacterAutoLoads = false -- players are the bike, not an avatar
