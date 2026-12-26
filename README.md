# Flip Rush

A side-scrolling motorcycle stunt game for Roblox: ride, jump, flip, crash and
try again.

**Status: Phase 6, the shop.** A main menu, a world map and five worlds of ten
levels, with checkpoints, star times, coins, stunts, a garage of 16 bikes, a shop
and settings, on keyboard, touch and gamepad. Progress is saved, and its sounds are
original too. See [DEVELOPMENT.md](DEVELOPMENT.md) for what is done
and what comes next.

## Playing

| | Keyboard | Touch | Gamepad |
|---|---|---|---|
| Go | W or Up | GO | RT or A |
| Brake, then reverse | S or Down | BRAKE | LT or X |
| Lean back | A or Left | LEAN BACK | Left stick or D-pad |
| Lean forward | D or Right | LEAN FWD | Left stick or D-pad |
| Last checkpoint | R | Round arrow, top right | Y |
| Pause | P | Pause, top left | Start |

Escape always opens Roblox's own menu; games cannot change that. The ride pauses
while it is open.

## Getting it onto Roblox

Every change merged to `main` is tested, built with [Rojo](https://rojo.space) and
**published to the live game automatically**. Nothing needs Roblox Studio.

- `ROBLOX_PLACE_ID` in `.github/workflows/roblox.yml` is the game it publishes to.
  Publishing overwrites whatever is there.
- `ROBLOX_API_KEY` is an Actions secret: a key owned by a user account (not a
  group), limited to that game, with `universe:publish`. Never commit it.
- Publishing fails while the game is open in Roblox Studio. Close Studio, then
  re-run the failed job.

To check which version is running, pause the game: it is written at the bottom of the panel.

## The shop

Bikes, trails, rider skins, crash effects and passes for Robux. All of it is looks, except
2x Coins and Skip Level. Nothing is on sale until its ID is filled in:
[docs/SHOP_SETUP.md](docs/SHOP_SETUP.md) says what to create and where each ID goes.

## Adding or changing a sound

The game's sounds and music are original, made by `scripts/make_sounds.py`, and kept
in `assets/sounds`. Roblox plays a sound only after it is uploaded and has an ID.

1. In `SoundConfig.luau`, set the `id` of a new or changed sound to `""`, and merge that.
2. On the Actions page, run **Upload sounds**. It uploads only the sounds without an ID,
   and prints an ID for each. The API key needs the Assets API, with read and write.
3. Put the IDs in `src/shared/Config/SoundConfig.luau`.

## Opening it in Roblox Studio (optional)

1. Open the latest run on the repository's Actions page and download `game`
   from the bottom of the page. Unzip it to get `game.rbxl`.
2. Open that file in Studio and press Play.
3. To try touch controls there, turn on the device emulator in the Test tab.

To edit with live updates instead, install Rojo, run `rojo serve`, and connect
from the Rojo plugin in Studio.

## Not possible with automatic publishing

Meshes made with EditableMesh, unions and SurfaceAppearance textures have to be
published from Studio, so the game is built from plain parts.
