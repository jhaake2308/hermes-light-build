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

RAW_YAML = "https://raw.githubusercontent.com/jhaake2308/hermes-light-build/main/.github/workflows/light-build.yml"
RELEASES_API = "https://api.github.com/repos/NousResearch/hermes-agent/releases/latest"
TIMEOUT = 30


def fetch(url: str) -> str:
    req = urllib.request.Request(url, headers={"Accept": "application/vnd.github+json", "User-Agent": "hermes-light-update-check"})
    with urllib.request.urlopen(req, timeout=TIMEOUT) as r:
        return r.read().decode()


try:
    yaml_text = fetch(RAW_YAML)
    m = re.search(r"^  UPSTREAM_TAG:\s*(\S+)\s*$", yaml_text, re.MULTILINE)
    pinned = m.group(1) if m else None
    latest = json.loads(fetch(RELEASES_API)).get("tag_name")
except Exception as e:  # noqa: BLE001
    print(f"Update-Check fehlgeschlagen: {e}")
    sys.exit(2)

if not pinned or not latest:
    print(f"Update-Check unvollstaendig: pinned={pinned!r}, latest={latest!r}")
    sys.exit(2)

if pinned == latest:
    print(f"Light-Client aktuell: {pinned} (upstream latest = {latest})")
    sys.exit(0)

print(f"Neues upstream-Release: {latest} (Workflow pinnt {pinned}). "
      f"Light-Rebuild moeglich: Tag in light-build.yml heben + Push triggert Run.")
sys.exit(1)
