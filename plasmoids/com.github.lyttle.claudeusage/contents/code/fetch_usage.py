#!/usr/bin/env python3
"""Fetch Claude plan usage for the KDE Claude Usage widget.

Reads the OAuth token Claude Code already stores in ~/.claude/.credentials.json
and queries https://api.anthropic.com/api/oauth/usage -- the same endpoint the
`/usage` slash command uses. Prints a single JSON object on stdout.

The token is never refreshed here: Claude Code owns that lifecycle, and rotating
the refresh token from outside would invalidate its session. When the token has
expired we fall back to the last cached reading and mark it stale.
"""

import json
import os
import sys
import time
import urllib.error
import urllib.request

CREDENTIALS = os.path.expanduser("~/.claude/.credentials.json")
CACHE_DIR = os.path.join(
    os.environ.get("XDG_CACHE_HOME", os.path.expanduser("~/.cache")),
    "claude-usage-widget",
)
CACHE_FILE = os.path.join(CACHE_DIR, "last.json")
ENDPOINT = "https://api.anthropic.com/api/oauth/usage"
TIMEOUT = 10

# Windows we surface, in display order. Anything absent from the response
# (seven_day_opus is null on Pro, present on Max) is simply skipped.
WINDOWS = [
    ("five_hour", "Session", "5-hour window"),
    ("seven_day", "Weekly", "All models, 7-day window"),
    ("seven_day_opus", "Weekly Opus", "Opus only, 7-day window"),
]


def read_cache():
    try:
        with open(CACHE_FILE) as fh:
            return json.load(fh)
    except (OSError, ValueError):
        return None


def write_cache(payload):
    try:
        os.makedirs(CACHE_DIR, exist_ok=True)
        tmp = CACHE_FILE + ".tmp"
        with open(tmp, "w") as fh:
            json.dump(payload, fh)
        os.replace(tmp, CACHE_FILE)
    except OSError:
        pass


def fail(message, hint=""):
    """Emit an error, reusing the last good reading so the widget keeps a value."""
    out = {"ok": False, "error": message, "hint": hint, "checkedAt": time.time()}
    cached = read_cache()
    if cached and cached.get("windows"):
        out["windows"] = cached["windows"]
        out["fetchedAt"] = cached.get("fetchedAt")
        out["stale"] = True
    print(json.dumps(out))
    sys.exit(0)


def load_token():
    try:
        with open(CREDENTIALS) as fh:
            oauth = json.load(fh).get("claudeAiOauth") or {}
    except FileNotFoundError:
        fail("Not signed in", "Run `claude` and sign in to your account.")
    except (OSError, ValueError) as exc:
        fail("Cannot read credentials", str(exc))

    token = oauth.get("accessToken")
    if not token:
        fail("No access token", "Run `claude` and sign in to your account.")

    expires_at = oauth.get("expiresAt")
    if isinstance(expires_at, (int, float)) and expires_at / 1000 < time.time():
        fail("Session expired", "Start Claude Code once to refresh the token.")
    return token, oauth.get("subscriptionType")


def extract(raw):
    windows = []
    for key, label, detail in WINDOWS:
        block = raw.get(key)
        if not isinstance(block, dict):
            continue
        pct = block.get("utilization")
        if pct is None:
            continue
        windows.append(
            {
                "key": key,
                "label": label,
                "detail": detail,
                "percent": float(pct),
                "resetsAt": block.get("resets_at"),
                "lockedReason": block.get("locked_reason"),
            }
        )
    return windows


def main():
    token, plan = load_token()
    request = urllib.request.Request(
        ENDPOINT,
        headers={
            "Authorization": "Bearer " + token,
            "Content-Type": "application/json",
            "anthropic-beta": "oauth-2025-04-20",
            "User-Agent": "kde-claude-usage-widget/1.0",
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=TIMEOUT) as response:
            raw = json.load(response)
    except urllib.error.HTTPError as exc:
        if exc.code in (401, 403):
            fail("Not authorized", "Start Claude Code once to refresh the token.")
        fail("API error %d" % exc.code)
    except urllib.error.URLError as exc:
        fail("Offline", str(getattr(exc, "reason", exc)))
    except (ValueError, TimeoutError) as exc:
        fail("Bad response", str(exc))

    windows = extract(raw)
    if not windows:
        fail("No usage reported")

    payload = {
        "ok": True,
        "plan": plan,
        "windows": windows,
        "fetchedAt": time.time(),
        "checkedAt": time.time(),
    }
    write_cache({"windows": windows, "fetchedAt": payload["fetchedAt"]})
    print(json.dumps(payload))


if __name__ == "__main__":
    main()
