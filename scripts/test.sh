#!/usr/bin/env bash
# Builds the game and runs every check that works without Roblox.
# Needs rojo and lune; also uses luau-lsp for type checks if it is installed.
set -euo pipefail
cd "$(dirname "$0")/.."

mkdir -p build
rojo build default.project.json --output build/game.rbxl

if command -v luau-lsp >/dev/null && [[ -f "${ROBLOX_TYPES:-build/globalTypes.d.luau}" ]]; then
	rojo sourcemap default.project.json --output build/sourcemap.json
	luau-lsp analyze --platform=roblox --sourcemap=build/sourcemap.json \
		--definitions=@roblox="${ROBLOX_TYPES:-build/globalTypes.d.luau}" src
	echo "Types: no problems"
else
	echo "Types: skipped (luau-lsp is not installed)"
fi

for suite in physics levels rules client; do
	lune run "tests/$suite.luau"
done
