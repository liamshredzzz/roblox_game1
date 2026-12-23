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

# The suites do not depend on each other, so they run side by side.
running=()
suites=(physics levels difficulty rules client)
for suite in "${suites[@]}"; do
	lune run "tests/$suite.luau" >"build/$suite.log" 2>&1 &
	running+=($!)
done
failed=0
for index in "${!suites[@]}"; do
	wait "${running[$index]}" || failed=1
	cat "build/${suites[$index]}.log"
done
exit "$failed"
