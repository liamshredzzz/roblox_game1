#!/usr/bin/env python3
"""Creates the shop's game passes and developer product on Roblox, and prints their IDs.

Usage: ROBLOX_API_KEY=... ROBLOX_UNIVERSE_ID=... python3 scripts/create_shop_items.py [--dry-run]

What to make is in scripts/shop_items.json. Something that already exists with the
same name is never made twice or changed, so it is safe to run again. The key needs
"game-passes" and "developer-products", both with read and write.
API: https://create.roblox.com/docs/cloud/features/game-passes
"""

import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ITEMS = ROOT / "scripts/shop_items.json"
CONFIG = ROOT / "src/shared/Config/MonetizationConfig.luau"
ICONS = ROOT / "assets/shop-icons"
API = os.environ.get("ROBLOX_API_BASE", "https://apis.roblox.com")
PAUSE = float(os.environ.get("PAUSE_SECONDS", "0.5"))  # Roblox allows 3 to 5 a second

KINDS = {
    "pass": ("game-passes/v1/universes/{}/game-passes", "gamePasses", "gamePassId"),
    "product": ("developer-products/v2/universes/{}/developer-products", "developerProducts", "productId"),
}


def call(url, key, body=None, content_type=None):
    for attempt in range(5):
        request = urllib.request.Request(url, data=body, headers={"x-api-key": key})
        if content_type:
            request.add_header("Content-Type", content_type)
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                return json.load(response)
        except urllib.error.HTTPError as problem:
            if problem.code == 429 and attempt < 4:
                time.sleep(2**attempt)
                continue
            hint = ""
            if problem.code in (401, 403):
                hint = " Check that the key has game-passes and developer-products, both with read and write, for this game."
            sys.exit(f"::error::Roblox returned HTTP {problem.code}.{hint} {problem.read().decode(errors='replace')}")


def existing(kind, universe, key):
    path, field, id_field = KINDS[kind]
    found, token = {}, None
    while True:
        query = {"pageSize": 50}
        if token:
            query["pageToken"] = token
        page = call(f"{API}/{path.format(universe)}/creator?{urllib.parse.urlencode(query)}", key)
        for item in page.get(field) or []:
            found[item["name"].strip().lower()] = item[id_field]
        token = page.get("nextPageToken")
        if not token:
            return found


def form(fields, icon):
    edge = uuid.uuid4().hex
    body = b""
    for name, value in fields.items():
        body += f'--{edge}\r\nContent-Disposition: form-data; name="{name}"\r\n\r\n{value}\r\n'.encode()
    if icon.is_file():
        body += (
            f'--{edge}\r\nContent-Disposition: form-data; name="imageFile"; filename="{icon.name}"\r\n'
            "Content-Type: image/png\r\n\r\n"
        ).encode()
        body += icon.read_bytes() + b"\r\n"
    return body + f"--{edge}--\r\n".encode(), f"multipart/form-data; boundary={edge}"


def create(item, universe, key):
    path, _, id_field = KINDS[item["kind"]]
    fields = {"name": item["name"], "description": item["description"], "price": item["price"], "isForSale": "true"}
    body, content_type = form(fields, ICONS / f"{item['key']}.png")
    return call(f"{API}/{path.format(universe)}", key, body, content_type)[id_field]


def say(line):
    print(line, flush=True)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a") as file:
            file.write(line + "\n")


def main():
    key, universe = os.environ.get("ROBLOX_API_KEY"), os.environ.get("ROBLOX_UNIVERSE_ID")
    if not key or not universe:
        sys.exit("::error::ROBLOX_API_KEY and ROBLOX_UNIVERSE_ID must be set.")
    dry = "--dry-run" in sys.argv[1:]
    items, config = json.loads(ITEMS.read_text()), CONFIG.read_text()
    have = {kind: existing(kind, universe, key) for kind in KINDS}
    say("### Shop items" + (" (nothing was created: this was a dry run)" if dry else ""))
    say("```")
    for item in items:
        current = re.search(rf"^\t\t{item['key']} = (\d+),$", config, re.M)
        if not current:
            sys.exit(f"::error::{item['key']} is not in MonetizationConfig.luau.")
        known = have[item["kind"]].get(item["name"].lower())
        if current[1] != "0":
            say(f"{item['key']} = {current[1]},  -- already in the game")
        elif known:
            say(f"{item['key']} = {known},  -- was there already")
        elif dry:
            say(f"{item['key']} = ?,  -- would be created: {item['name']}, {item['price']} Robux")
        else:
            # Printed one by one, so that nothing is lost if a later one fails.
            say(f"{item['key']} = {create(item, universe, key)},  -- created: {item['name']}, {item['price']} Robux")
            time.sleep(PAUSE)
    say("```")
    say("Put these numbers in src/shared/Config/MonetizationConfig.luau.")


if __name__ == "__main__":
    main()
