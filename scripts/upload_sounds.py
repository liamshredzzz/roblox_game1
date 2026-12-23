#!/usr/bin/env python3
"""Uploads the sounds that have no ID yet, and prints the ID of each.

Usage: ROBLOX_API_KEY=... ROBLOX_PLACE_ID=... python3 scripts/upload_sounds.py
The key needs the Assets API, with read and write, as well as what publishing
needs. Every sound belongs to whoever owns the game.
API: https://create.roblox.com/docs/cloud/guides/usage-assets
"""

import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CONFIG = ROOT / "src/shared/Config/SoundConfig.luau"
API = os.environ.get("ROBLOX_API_BASE", "https://apis.roblox.com")
GAMES = os.environ.get("ROBLOX_GAMES_BASE", "https://games.roblox.com")
WAIT = float(os.environ.get("POLL_SECONDS", "3"))


def call(url, key=None, body=None, content_type=None):
    request = urllib.request.Request(url, data=body)
    if key:
        request.add_header("x-api-key", key)
    if content_type:
        request.add_header("Content-Type", content_type)
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            return json.load(response)
    except urllib.error.HTTPError as problem:
        hint = ""
        if problem.code in (401, 403):
            hint = " Check that the key includes the Assets API with read and write."
        sys.exit(f"::error::Roblox returned HTTP {problem.code}.{hint} {problem.read().decode(errors='replace')}")


def owner(place):
    universe = call(f"{API}/universes/v1/places/{place}/universe")["universeId"]
    creator = call(f"{GAMES}/v1/games?universeIds={universe}")["data"][0]["creator"]
    kind = "groupId" if creator["type"] == "Group" else "userId"
    return {kind: str(creator["id"])}


def form(details, file):
    edge = uuid.uuid4().hex
    head = (
        f'--{edge}\r\nContent-Disposition: form-data; name="request"\r\n\r\n{json.dumps(details)}\r\n'
        f'--{edge}\r\nContent-Disposition: form-data; name="fileContent"; filename="{file.name}"\r\n'
        "Content-Type: audio/ogg\r\n\r\n"
    )
    return head.encode() + file.read_bytes() + f"\r\n--{edge}--\r\n".encode(), f"multipart/form-data; boundary={edge}"


def upload(name, file, creator, key):
    details = {
        "assetType": "Audio",
        "displayName": f"Flip Rush {name}",
        "description": "Original sound for Flip Rush",
        "creationContext": {"creator": creator},
    }
    body, content_type = form(details, file)
    operation = call(f"{API}/assets/v1/assets", key, body, content_type)
    for _ in range(40):
        if operation.get("done"):
            if "error" in operation:
                sys.exit(f"::error::Roblox refused {name}: {operation['error']}")
            return operation["response"]["assetId"]
        time.sleep(WAIT)
        operation = call(f"{API}/assets/v1/{operation['path']}", key)
    sys.exit(f"::error::Roblox took too long over {name}. Check the account's audio before running this again.")


def main():
    key, place = os.environ.get("ROBLOX_API_KEY"), os.environ.get("ROBLOX_PLACE_ID")
    if not key or not place:
        sys.exit("::error::ROBLOX_API_KEY and ROBLOX_PLACE_ID must be set.")
    waiting = re.findall(r'^\t(\w+) = \{ id = "", file = "([\w-]+\.ogg)"', CONFIG.read_text(), re.M)
    if not waiting:
        print("Every sound already has an ID.")
        return
    creator = owner(place)
    for name, file in waiting:
        # Printed one by one, so that nothing is lost if a later one fails.
        print(f"{name} = {upload(name, ROOT / 'assets/sounds' / file, creator, key)}", flush=True)
    print("Put these IDs in src/shared/Config/SoundConfig.luau.")


if __name__ == "__main__":
    main()
