#!/usr/bin/env python3
"""Check a GitHub Actions run of jhaake2308/hermes-light-build.

Usage: check_build_run.py [run_id]
Token: GH_LIGHT_TOKEN from env (via terminal.docker_forward_env).
Exit 0 = run finished (result in stdout), 1 = still running, 2 = API error.
"""
import json
import os
import sys
import urllib.request

RUN_ID = sys.argv[1] if len(sys.argv) > 1 else "49134358010"
API = f"https://api.github.com/repos/jhaake2308/hermes-light-build/actions/runs/{RUN_ID}"
TOKEN = os.environ.get("GH_LIGHT_TOKEN")
if not TOKEN:
    print("GH_LIGHT_TOKEN missing from env")
    sys.exit(2)

req = urllib.request.Request(API, headers={
    "Accept": "application/vnd.github+json",
    "Authorization": f"Bearer {TOKEN}",
    "User-Agent": "hermes-light-run-check",
})
try:
    with urllib.request.urlopen(req, timeout=30) as r:
        run = json.loads(r.read().decode())
except Exception as e:  # noqa: BLE001
    print(f"API error: {e}")
    sys.exit(2)

status, conclusion = run.get("status"), run.get("conclusion")
head = (run.get("head_sha") or "?")[:7]
name = run.get("name") or "workflow"

if status == "completed":
    verdict = {"success": "SUCCESS", "failure": "FAILED"}.get(conclusion, conclusion or "?")
    print(f"Light-Build-Run {RUN_ID} ({head}): {verdict}")
    if conclusion == "success":
        print("Artifact 'hermes-light-zip' (hermes-light-%s.zip) is ready for download." % head)
    sys.exit(0)

print(f"Light-build run {RUN_ID} ({head}): still running ({status}) - check again later.")
sys.exit(1)
