#!/usr/bin/env python3
"""Check upstream hermes-agent releases vs the tag pinned in our light-build workflow.

Cron-friendly: prints a one-line verdict, exit 0 = up to date, exit 1 = new
upstream release available (cron should deliver the message), exit 2 = check
failed (network etc.).
"""
import json
import re
import sys
import urllib.request

RAW_TAG = "https://raw.githubusercontent.com/jhaake2308/hermes-light-build/main/upstream-tag.txt"
RELEASES_API = "https://api.github.com/repos/NousResearch/hermes-agent/releases/latest"
TIMEOUT = 30


def fetch(url: str) -> str:
    req = urllib.request.Request(url, headers={"Accept": "application/vnd.github+json", "User-Agent": "hermes-light-update-check"})
    with urllib.request.urlopen(req, timeout=TIMEOUT) as r:
        return r.read().decode()


try:
    pinned_text = fetch(RAW_TAG)
    pinned = pinned_text.strip().splitlines()[0].strip() if pinned_text.strip() else None
    latest = json.loads(fetch(RELEASES_API)).get("tag_name")
except Exception as e:  # noqa: BLE001
    print(f"Update check failed: {e}")
    sys.exit(2)

if not pinned or not latest:
    print(f"Update check incomplete: pinned={pinned!r}, latest={latest!r}")
    sys.exit(2)

if pinned == latest:
    print(f"Light client up to date: {pinned} (upstream latest = {latest})")
    sys.exit(0)

print(f"New upstream release: {latest} (workflow pins {pinned}). "
      f"Light rebuild: bump upstream-tag.txt; the release-pipeline builds and publishes it.")
sys.exit(1)
