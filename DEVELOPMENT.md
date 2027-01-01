# Development

## Where things are

| Path | What it holds |
|---|---|
| `src/shared/Physics` | The bike simulation and collision. No Roblox instances, so it can be tested anywhere |
| `src/shared/Levels` | Every level, the pen that draws tracks, and a check for mistakes |
| `src/shared/Rules` | Star ratings, what is unlocked, settings, what a purchase gives (`Shop`) |
| `src/shared/Net.luau` | Everything the server and devices say to each other |
| `src/shared/Config` | Colours (`Theme`), ride feel (`PhysicsConfig`), camera and controls (`GameConfig`), what things are worth (`EconomyConfig`), sounds (`SoundConfig`), bikes (`BikeConfig`), the shop (`ShopConfig`, `SkinConfig`) and its Roblox IDs (`MonetizationConfig`) |
| `src/client/Controllers` | Riding, camera, input, effects, sound, talking to the server |
| `src/client/Builders` | Bike, level, obstacles, scenery, trails and crash effects, built from parts |
| `src/client/UI` | Main menu, world map, garage, shop, settings, HUD, results, touch buttons |
| `src/server` | Judges runs, pays out coins and stars, sells bikes, checks purchases with Roblox, saves progress |
| `tests` | Checks that run without Roblox |

## Decisions

**The bike is a custom 2D simulation, not Roblox physics.** One rigid body with
two sprung wheels, stepped 240 times a second whatever the frame rate. It cannot
leave its plane, never depends on the device's speed, and the same inputs always
give the same ride.

**The ride runs on the player's device.** That is what makes it respond at once.
Each device builds its own copy of the level, so players cannot touch each
other's bikes, obstacles or checkpoints. It also means the server must not
believe what it is told.

**The server judges every run** (`RunJudge`). It times the run with its own
clock, checks that every checkpoint was passed no sooner than a bike could get
there, counts each coin once, and caps stunts. A device's own time is used only
if it is within a second or so of the server's. A cheat could still shave a
little off a believable time, or claim coins and stunts it did not earn, up to
those limits. That is good enough for personal bests. Public leaderboards
(Phase 7) need more, such as replaying recorded inputs on the server.

**Bikes differ only in looks.** `BikeConfig` gives each one its paint, a painted
graphic and the rider's matching gear. `BikeParts` and `RiderParts` hold the
shapes, and `BikeBuilder` moves them. Every part moves every frame, so a test
keeps a bike under 490 parts. The shapes are drawn at size 1, and `BikeBuilder`
makes them `PhysicsConfig.size` times as big, which is also how big the bike is to
the physics. The shape is that of a real motocross bike seen from the side: small
open wheels far apart, a slim body high above them, and a small rider with a big
helmet sitting toward the back.

**Time runs at `PhysicsConfig.pace` in the simulation.** At 0.8, jumps hang and there
is time to flip, yet every jump goes exactly as far, so the levels fit whatever the
pace. `state.time` and the numbers in `PhysicsConfig` are in simulation seconds; the
ride clock, star times and `tests/rider.luau` count real ones.

**GO lifts the nose in the air** (`throttleLift`). A rider has to lean against it on
any long jump, which is what makes holding GO alone end in a crash.

**The shocks are the real suspension.** The simulation already squeezes a spring at
each wheel; `BikeBuilder` draws the coils at whatever length that leaves. The springs
are soft at first, so that they can be seen moving, and stiffen toward the end.

**Obstacles are a function of time.** Where a moving obstacle is depends only on
how long it is since the bike last set off, so it is in the same place on every
try.

**The menus have a real ride behind them.** The current level is loaded with
`demo` set, and `DemoRider` steers. A demo earns nothing and tells the server
nothing.

**Levels open one by one.** Finishing a level opens the next. `Rules/Progress` holds
the rule; the server enforces it and the menus show it.

**Saves cannot be lost to a race or a bad read** (`SaveStore`, `SaveData`):

- One visit owns a save at a time, by a lock written into it. Another server waits
  for it, and a lock left by a server that died goes stale after 150 seconds.
- Saves are written every minute, when a player leaves and when a server closes.
- If a save cannot be read, the player can still ride, is told that nothing will be
  saved, and nothing is written over the real save.
- Parts of a save that this version does not know are kept. To change the layout,
  raise `SaveData.version` and add a step to `MIGRATIONS`.
- In Studio nothing is loaded or saved, so testing there cannot touch real players.

**Levels must not be boring.** Every level keeps a good rider in the air for about a
third of the ride, crashes anyone who only holds GO, and can be flipped all the
way through. A landed flip gives a burst of speed, so flipping is the fast way. The
tests check all of this.

**Flips win time.** Each landed flip takes 0.5 seconds off the clock
(`Rules/FlipBonus`), and a double takes a whole second. The device shows it at once;
the server works it out again from the stunts it accepts.

**Wheelies pay by the second.** A timer under the clock counts up while the front
wheel is in the air and the back one is on the ground. When it comes down, each whole
second is worth `EconomyConfig.wheeliePerSecond` coins. A crash loses them. Like
all coins they are banked at the finish, and the server never pays for more seconds
than the ride lasted.

**The bike rides on the left of the screen**, about a fifth of the way in, so that
most of the view is what is coming. `GameConfig.Camera` sets it as a share of the
view, so it is the same on a phone and a tablet.

**Every bike rides the same.** `BikeConfig` holds only colours and how to get each
one: with coins, by finishing a world, or from the shop.

**The server asks Roblox what a player owns** (`ShopService`). A device can only ask to
put something on, take it off, choose colours or use a skip, and each is checked
against what the server knows. Passes are never written to the save, so a refund takes
them away again and a damaged save cannot grant one. What is worn is saved, and simply
does not show while it is not owned.

**A receipt counts once.** Skip Level is paid out in `ProcessReceipt`. The purchase is
remembered in the save together with the skip, and Roblox is told that it is done only
once that save is written. Until then Roblox sends it again.

**Skips give nothing but the next level**: no stars, coins, best time or finished world.
Nothing in the shop is offered after a crash, and nothing in it is random.

**One list says what is in the shop** (`ShopConfig`). An entry's `slot` is what it is worn
as, and `sold` names the pass it comes with. `scripts/shop_items.json` holds what is
created at Roblox. A test keeps the two and `MonetizationConfig` in step.

**Every button comes from `UIComponents.button`.** The button itself is an
invisible touch area; what shows is its `Face`, sitting on a darker `Lip` that it
sinks onto. Draw on `UI.face(button)`, change words with `UI.setText` and colours
with `UI.paint` and a style from `Theme.Button`. Icons are drawn from frames, as
there are no image assets. The display while riding is the exception: it is chalk
writing on black brush strokes (`UI.brush`, `Theme.Ride`), and the thumb buttons are
painted arrows on dark discs, drawn in `TouchControls`.

**Builders live with the client**, not in ServerStorage,
because the server never builds a level.

**A track is data.** Physics and scenery are both made from it, so they agree.

## Making a track

A track is drawn like a line with a pen. See `src/shared/Levels/World1`.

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
	:coins(5, 7)           -- 5 coins, 7 apart, above whatever comes next
	:kicker(45)            -- curves up into a big jump; follow it with a gap or
	:landing(28, 80)       -- a downhill to come down on, then level again
	:coinJump(4, 68, 0.6)  -- 4 coins along a jump that leaves here at 68 studs/s
	:ramp(16, 4)           -- a wooden kicker standing on the ground
	:bridge(10, 5, 0.4)    -- 10 planks, 5 long, that drop 0.4s after being touched
	:gap(0.2, 0)           -- a bridge ends in thin air; this steps off it
	:finish()
	:straight(40)
	:build()
```

The levels from 6 on are drawn with larger strokes. See `World2` for examples.

```lua
	:begin("SIGN")                -- the start of a level
	:hop(38, 28, 60)              -- over a mound: ramp, slope down, its length
	:leap(42, 50, 12, 30, 80)     -- over a gap 50 wide on to a slope 12 lower
	:skip(34, 44, 6, 60, "wood")  -- over a gap on to something level
	:waves(3, 50, 9)              -- rollers
	:become("ice")                -- or "belt", 24 (its speed), or "ground"
	:ferry({ ... })               -- on to something that moves, and off again
	:shoot(36, 98, 22, 36, 130)   -- a booster on a ramp; it works out its own gap
	:rest("SIGN", 40)             -- a checkpoint and a run-up
	:chase("boulder", 560, 44, 40) -- what follows the rider for the next 560
	:over()                       -- the finish
```

Set pieces, for any level:

```lua
	:hanging(96, 8, 2, 4)         -- a sagging bridge 96 long, ending 2 higher, with 4
	                              -- crates of dynamite under it; leave 80 after it
	:seesaw(44, 14, 6)            -- a slab at 14 degrees that tips over when ridden on
	:boat(34, 4, 56, 12, 4)       -- put after a kicker: a rocking deck to land on
	:cave(38) ... :daylight()     -- rock closes over everything in between
	:sawLoop(16)                  -- a loop with a blade in the middle; 15 or bigger
```

Things in the way: `pad`, `wreckingBall`, `crusher`, `saw`, `falling`, `tnt`,
`snowballs`, `geyser`, `gear` and `train`. A `leap`, `skip` or `shoot` takes a
function that puts some of them in its gap. Each is described in
`TrackBuilder.luau`. Use `spring` in at most one level out of two.

Everything that moves runs on a clock that starts again at every checkpoint, so a
section is the same on every try. After changing a level with moving things, run its
tests: a small change can make a good rider arrive at just the wrong moment.
`WorldTheme` holds the colours of each world, and `EnvironmentBuilder` and
`DecorationBuilder` its scenery. In the first two worlds the horizon is a strip of
flat shapes that repeats and moves up and down with the camera (`buildStrip`), so it
is always in view and costs the same on a long level. A level of the first world with
a cave in it is carved stone instead of sand.

Then list it in `src/shared/Levels/LevelRegistry.luau` with its star times. The
tests ride every listed level: a good rider must earn three stars and nearly every
coin, and a clumsy one must be able to finish. `lune run tests/levels.luau 21 23`
tests only those levels. `lune run tests/ride.luau 3` prints how
level 3 rides, which helps when choosing star times.

A full-speed bike covers about 70 studs a second, and less over jumps, so 30
seconds of riding is roughly 1,400 to 1,700 studs.

## Phases

| Phase | State |
|---|---|
| 1. Playable physics prototype | Done |
| 2. Core game: obstacles, timers, stars, coins, levels 1 to 5 | Done |
| 3. Visual polish: menus, results, sound | Built |
| 4. Progression: saving, garage, settings | Built. Waiting for a test on a real device |
| 5. The other 45 levels and four worlds | Built. Waiting for a test on a real device |
| 6. Shop | Built. Needs its items created and their IDs (docs/SHOP_SETUP.md), then a test on a real device |
| 7. Leaderboards | Not started |
| 8. Final checks | Not started |

Still to supply: every
pass and product ID. Until then the shop says that each item is coming soon. The
leaderboards button says that they open later.
