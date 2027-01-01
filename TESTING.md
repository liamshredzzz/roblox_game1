# Testing

## Automatic

`scripts/test.sh` builds the game and checks it without Roblox. It needs
[Rojo](https://rojo.space) and [Lune](https://github.com/lune-org/lune), and also
checks types if [luau-lsp](https://github.com/JohnnyMorganz/luau-lsp) is
installed. GitHub runs it on every pull request and before every publish.

- `tests/physics.luau` rides the real simulation: speed, braking, slopes, landings,
  wheelies, flips, loops, crashes, thin walls, obstacles, frame rates, and
  a bot that finishes the test track.
- `tests/difficulty.luau` counts how often a clumsy rider crashes on each of the
  first five levels, and fails if one is not clearly harder than the last.
- `tests/levels.luau` rides every level with a good rider and a clumsy one, from
  the start and from every checkpoint, and lands every flip that Flip School
  asks for. It checks one world, or a range of levels, if told which.
- `tests/rules.luau` tries to cheat the server, and checks what runs earn,
  what is unlocked, what bikes cost, and that saves survive failures, a second
  server, a dead server and damaged data.
- `tests/shop.luau` presses every button in the shop, buys, wears and rides with
  things, and tries to get them without paying: faked purchases, messages sent straight
  to the server, repeated receipts, failed saves, refunds and free trials.
- `tests/client.luau` runs the server and the client together against a stand-in
  for Roblox, and plays the levels with keys and touches.

The stand-in cannot show how the game looks, feels or performs.

## By hand, on a device

These have **not** been verified, because they need Roblox itself.

- [ ] The game opens and the bike appears
- [ ] Two thumbs work at once, and letting go stops
- [ ] Buttons are clear of the notch, the home bar and the Roblox buttons
- [ ] The shocks can be seen working: on landings, and when leaning on the spot
- [ ] The bike feels good: speed, braking, spin in the air, landings
- [ ] Crashes feel fair, and riding again is quick
- [ ] The explosion looks like one, and the wheels fly off
- [ ] With the bike on the left, obstacles are seen in time and never too small
- [ ] Tipping slabs, hanging bridges, boats and caves feel good to ride
- [ ] Wheelies: the timer is easy to read, hides nothing that matters, and the coins
      seem fair
- [ ] Dust, crash puffs and floating words look right
- [ ] The menu, world map, level picker, pause panel and results fit the screen
- [ ] Star times feel fair: three stars takes a good run, not a perfect one
- [ ] Confetti, star pops and the crash jolt look good, and are not too much
- [ ] Sounds: all play, levels are balanced and the engine is not tiring
- [ ] Coins, stars, bikes and settings are still there after leaving and rejoining
- [ ] The same after rejoining at once, and after a new version is published
- [ ] The garage: the bike is lit well and nothing covers it
- [ ] Settings: the sliders follow a thumb
- [ ] Falling planks and coins look right
- [ ] The horizon, the big sun and the beach behind the track stay put and do not flicker
- [ ] Each world looks right: canyon, snow, factory and volcano, with snow and ash
- [ ] Warnings are seen in time: presses, falling icicles and rocks, dynamite
- [ ] Moving platforms, trains and lifts feel fair to land on
- [ ] Being chased is exciting, not unfair
- [ ] The longest levels (7, 25, 30 and 50) are smooth on an older tablet
- [ ] The server accepts real runs, on a slow connection too
- [ ] The ride is smooth, with no stutter
- [ ] The Roblox menu pauses the ride
- [ ] The shop fits the screen, its pictures are drawn, and it scrolls under a thumb
- [ ] Each item in the shop: the price shows, a test purchase in Studio unlocks it, and it
      can be put on and taken off
- [ ] Things bought and worn are still there after leaving and rejoining
- [ ] Skip Level opens the next level, and can be bought again
- [ ] Trails and crash effects look good and stay smooth on an older tablet
- [ ] The VIP tag shows in the chat
- [ ] The shop works with a gamepad on a console
- [ ] Two players in one server do not see or affect each other
