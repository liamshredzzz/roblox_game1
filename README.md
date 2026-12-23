# roblox_game1

A Roblox game kept as code. Every change merged to `main` is built with
[Rojo](https://rojo.space) and published to Roblox automatically.

## Setup

- `ROBLOX_PLACE_ID` in `.github/workflows/roblox.yml`: the Place ID to publish to.
  Publishing overwrites whatever is in that place.
- `ROBLOX_API_KEY` as an Actions secret: a key owned by a user account (not a group),
  limited to that game, with `universe:publish`. Never commit it.

## Layout

- `default.project.json`: the ground, spawn point and lighting, and where the code goes
- `src/server`: game rules and the level
- `src/shared`: code the server and players' devices both use
- `scripts/publish.sh`: uploads the built game to Roblox

Meshes made with EditableMesh, unions, and SurfaceAppearance textures can't be
published this way. They have to be published from Roblox Studio.
