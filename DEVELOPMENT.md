# Development

## Where things are

| Path | What it holds |
|---|---|
| `src/shared/Physics` | The bike simulation and collision. No Roblox instances, so it can be tested anywhere |
| `src/shared/Levels` | Track data, the pen that draws tracks, and a check for mistakes |
| `src/shared/Config` | Colours (`Theme`), ride feel (`PhysicsConfig`), camera and controls (`GameConfig`) |
| `src/client/Controllers` | Riding, camera, input, effects |
| `src/client/Builders` | Bike, level and scenery, built from parts |
| `src/client/UI` | HUD, panels, touch buttons |
| `src/server` | Player setup now; coins, saves and records later |
| `tests` | Checks that run without Roblox |

## Decisions

**The bike is a custom 2D simulation, not Roblox physics.** One rigid body with
two sprung wheels, stepped 240 times a second whatever the frame rate. It cannot
leave its plane, never depends on the device's speed, and the same inputs always
give the same ride.

**The ride runs on the player's device.** That is what makes it respond at once.
Each device builds its own copy of the level, so players cannot touch each
other's bikes, obstacles or checkpoints. It also means the server must not
believe a time it is told: from Phase 2 the server will check runs, and Phase 7
can replay recorded inputs through the same simulation.

**Builders live with the client**, not in ServerStorage,
because the server never builds a level.

**A track is data.** Physics and scenery are both made from it, so they agree.

## Making a track

A track is drawn like a line with a pen. See `src/shared/Levels/TestTrack.luau`.

```lua
TrackBuilder.new("id", "Name", startX, startY)
	:straight(30)          -- carry on at the current angle
	:start()               -- where the bike begins
	:hill(40, 12)          -- 40 long, 12 up, level at both ends
	:bend(35, 40)          -- curve to 35 degrees; bigger radius is gentler
	:gap(30, -8)           -- jump 30 across, landing 8 lower
	:gap(8, 0, "wood")     -- the next piece is a boardwalk
	:checkpoint()          -- leave room to speed up after it
	:loop(11)              -- on level ground, with a run-up of about 70 studs/s
	:finish()
	:straight(40)
	:build()
```

Then add it to the tests: `LevelValidator.check` finds mistakes, and
`tests/bot.luau` proves the track can be finished.

A full-speed bike covers about 80 studs a second, so 30 seconds of riding is
roughly 1,800 to 2,400 studs.

## Phases

| Phase | State |
|---|---|
| 1. Playable physics prototype | Built. Waiting for a feel test on a real device |
| 2. Core game: obstacles, timers, stars, coins, levels 1 to 5 | Not started |
| 3. Visual polish: menus, results, sound | Partly early: bike, rider, HUD and beach scenery exist. No menus or sound |
| 4. Progression: saving, garage, settings | Not started |
| 5. The other 45 levels and four worlds | Not started |
| 6. Shop | Not started. Needs product IDs |
| 7. Leaderboards | Not started |
| 8. Final checks | Not started |

Still to supply: every sound asset ID, and every gamepass and product ID. The
game has no sound at all yet.
