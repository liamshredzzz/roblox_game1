# Testing

## Automatic

`scripts/test.sh` builds the game and checks it without Roblox. It needs
[Rojo](https://rojo.space) and [Lune](https://github.com/lune-org/lune), and also
checks types if [luau-lsp](https://github.com/JohnnyMorganz/luau-lsp) is
installed. GitHub runs it on every pull request and before every publish.

- `tests/physics.luau` rides the real simulation: speed, braking, slopes, landings,
  wheelies, flips, loops, crashes, thin walls, moving platforms, frame rates, and
  a bot that finishes the track from the start and from every checkpoint.
- `tests/client.luau` runs the whole client against a stand-in for Roblox and
  plays it with keys and touches.

The stand-in cannot show how the game looks, feels or performs.

## By hand, on a device

These have **not** been verified, because they need Roblox itself.

- [ ] The game opens and the bike appears
- [ ] Two thumbs work at once, and letting go stops
- [ ] Buttons are clear of the notch, the home bar and the Roblox buttons
- [ ] The bike feels good: speed, braking, spin in the air, landings
- [ ] Crashes feel fair, and riding again is quick
- [ ] Dust, crash puffs and floating words look right
- [ ] The ride is smooth, with no stutter
- [ ] The Roblox menu pauses the ride
- [ ] Two players in one server do not see or affect each other
