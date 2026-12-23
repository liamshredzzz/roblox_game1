--!strict
-- The publish workflow replaces "dev" with the commit being published, so the
-- sign in the game shows which version is running.

return table.freeze({
	version = "dev",
})
