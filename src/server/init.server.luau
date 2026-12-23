--!strict
-- Server entry point: score first, so it is ready before a coin can be touched.

local Scores = require(script.Scores)
local TestLevel = require(script.TestLevel)

Scores.start()
TestLevel.build()
