#!/usr/bin/env bash
# Publishes a built place file over an existing Roblox place.
# Usage: ROBLOX_API_KEY=... ROBLOX_PLACE_ID=... scripts/publish.sh build/game.rbxl
# API: https://create.roblox.com/docs/cloud/guides/usage-place-publishing
set -euo pipefail

file="${1:?Usage: scripts/publish.sh <place file>}"
api="${ROBLOX_API_BASE:-https://apis.roblox.com/assets/v1}"
poll_seconds="${POLL_SECONDS:-3}"

fail() {
	echo "::error::$1"
	exit 1
}

[[ -s "$file" ]] || fail "Place file $file is missing or empty."
[[ "${ROBLOX_PLACE_ID:-}" =~ ^[0-9]+$ ]] ||
	fail "No Place ID is set. Put the game's numeric Place ID in .github/workflows/roblox.yml."
[[ -n "${ROBLOX_API_KEY:-}" ]] ||
	fail "The ROBLOX_API_KEY secret is missing. Add it under Settings > Secrets and variables > Actions."

# Calls the API and leaves the response in $body. The key goes in through a
# config on stdin so that it never appears in the process list.
call() {
	local response status
	response=$(printf 'header = "x-api-key: %s"\n' "$ROBLOX_API_KEY" |
		curl --config - --silent --show-error --max-time 120 --write-out '\n%{http_code}' "$@") ||
		fail "Could not reach Roblox."
	status="${response##*$'\n'}"
	body="${response%$'\n'*}"
	case "$status" in
	2??) ;;
	401 | 403) fail "Roblox refused the API key (HTTP $status). Check that it covers this game, has universe:publish, and allows any IP address. Response: $body" ;;
	*) fail "Roblox returned HTTP $status: $body" ;;
	esac
}

request=$(jq -nc --arg id "$ROBLOX_PLACE_ID" '{assetType: "Place", assetId: $id, published: true}')
call --request PATCH "$api/assets/$ROBLOX_PLACE_ID" \
	--form-string "request=$request" \
	--form "fileContent=@$file;type=application/octet-stream"

operation=$(jq -r '.path // empty' <<<"$body")
[[ -n "$operation" ]] || fail "Roblox did not return an operation to follow: $body"

for ((attempt = 1; attempt <= 40; attempt++)); do
	if [[ $(jq -r '.done // false' <<<"$body") == true ]]; then
		[[ $(jq -r 'has("error")' <<<"$body") == false ]] ||
			fail "Roblox could not publish the game: $(jq -c .error <<<"$body")"
		[[ $(jq -r '.response.isPublished' <<<"$body") != false ]] ||
			fail "Roblox saved the game but did not publish it: $body"
		echo "Published version $(jq -r '.response.revisionId // "unknown"' <<<"$body")."
		echo "Play: https://www.roblox.com/games/$ROBLOX_PLACE_ID"
		exit 0
	fi
	sleep "$poll_seconds"
	call "$api/$operation"
done

fail "Roblox accepted the upload but had not finished publishing it in time. Check the game before running this again."
