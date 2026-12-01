#!/usr/bin/env python3
"""Backend for the KDE Quick Ask widget.

Holds a short conversation on disk and answers one turn at a time.

Primary path is a streaming call to the Messages API using the OAuth token
Claude Code already stores, which costs ~30 tokens of context per turn. The
fallback is `claude -p`, which always works but sends the whole CLI harness
prompt (~12k tokens) and takes about four times as long.

The token is never refreshed here -- Claude Code owns that lifecycle.

Usage:
    ask.py --ask <percent-encoded prompt>
    ask.py --history
    ask.py --reset
"""

import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

CREDENTIALS = os.path.expanduser("~/.claude/.credentials.json")
STATE_DIR = os.path.join(
    os.environ.get("XDG_CACHE_HOME", os.path.expanduser("~/.cache")),
    "claude-ask-widget",
)
CONVERSATION = os.path.join(STATE_DIR, "conversation.json")
STREAM = os.path.join(STATE_DIR, "stream.txt")
ENDPOINT = "https://api.anthropic.com/v1/messages"

DEFAULT_MODEL = "claude-haiku-4-5-20251001"
DEFAULT_SYSTEM = (
    "You are a quick-answer assistant living in a small desktop panel popup. "
    "Answer immediately and briefly -- usually one to three sentences. "
    "Use plain text: no markdown headings, no bullet lists unless the answer is "
    "genuinely a list, no preamble like 'Great question'. If the question is "
    "ambiguous, answer the most likely reading rather than asking to clarify. "
    "For code, give the snippet and one line of explanation."
)
# Sent to the model each turn, so keep the window short.
MAX_HISTORY_MESSAGES = 20
TIMEOUT = 120


def env_int(name, default):
    try:
        return int(os.environ.get(name, ""))
    except ValueError:
        return default


MODEL = os.environ.get("QUICKASK_MODEL") or DEFAULT_MODEL
SYSTEM = os.environ.get("QUICKASK_SYSTEM") or DEFAULT_SYSTEM
MAX_TOKENS = env_int("QUICKASK_MAX_TOKENS", 1024)


def ensure_dir():
    os.makedirs(STATE_DIR, exist_ok=True)


def load_conversation():
    try:
        with open(CONVERSATION) as fh:
            data = json.load(fh)
        return data if isinstance(data, list) else []
    except (OSError, ValueError):
        return []


def save_conversation(messages):
    ensure_dir()
    tmp = CONVERSATION + ".tmp"
    with open(tmp, "w") as fh:
        json.dump(messages[-MAX_HISTORY_MESSAGES:], fh)
    os.replace(tmp, CONVERSATION)


def emit(payload):
    # The widget polls streamFile for partial output, so every reply carries it
    # rather than making the UI reconstruct the cache path itself.
    payload.setdefault("streamFile", STREAM)
    print(json.dumps(payload))
    sys.exit(0)


def load_token():
    try:
        with open(CREDENTIALS) as fh:
            oauth = json.load(fh).get("claudeAiOauth") or {}
    except (OSError, ValueError):
        return None
    expires_at = oauth.get("expiresAt")
    if isinstance(expires_at, (int, float)) and expires_at / 1000 < time.time():
        return None
    return oauth.get("accessToken")


def stream_api(messages, token):
    """Stream one turn. Returns the answer text, writing partials to STREAM."""
    body = json.dumps(
        {
            "model": MODEL,
            "max_tokens": MAX_TOKENS,
            "system": SYSTEM,
            "stream": True,
            "messages": messages,
        }
    ).encode()
    request = urllib.request.Request(
        ENDPOINT,
        data=body,
        headers={
            "Authorization": "Bearer " + token,
            "anthropic-version": "2023-06-01",
            "anthropic-beta": "oauth-2025-04-20",
            "content-type": "application/json",
            "User-Agent": "kde-quick-ask-widget/1.0",
        },
    )
    parts = []
    with urllib.request.urlopen(request, timeout=TIMEOUT) as response:
        for raw in response:
            line = raw.decode("utf-8", "replace").strip()
            if not line.startswith("data:"):
                continue
            try:
                event = json.loads(line[5:].strip())
            except ValueError:
                continue
            if event.get("type") == "content_block_delta":
                delta = event.get("delta") or {}
                if delta.get("type") == "text_delta":
                    parts.append(delta.get("text", ""))
                    write_stream("".join(parts))
    return "".join(parts)


_last_stream_write = 0.0
STREAM_MIN_INTERVAL = 0.06


def write_stream(text, force=False):
    """Publish partial output for the widget to poll.

    Written via rename so a reader never sees a half-written file. Throttled
    because a fast model emits deltas far quicker than any UI can repaint.
    """
    global _last_stream_write
    now = time.monotonic()
    if not force and text and now - _last_stream_write < STREAM_MIN_INTERVAL:
        return
    _last_stream_write = now
    try:
        ensure_dir()
        tmp = STREAM + ".tmp"
        with open(tmp, "w") as fh:
            fh.write(text)
        os.replace(tmp, STREAM)
    except OSError:
        pass


def ask_cli(prompt):
    """Fallback: one-shot `claude -p`. No history, no streaming."""
    result = subprocess.run(
        [
            "claude", "-p",
            "--model", "haiku",
            "--output-format", "json",
            "--system-prompt", SYSTEM,
            "--restricted",
            "--strict-mcp-config",
            "--setting-sources", "",
            prompt,
        ],
        capture_output=True,
        text=True,
        timeout=TIMEOUT,
        cwd=STATE_DIR,
    )
    if result.returncode != 0:
        raise RuntimeError((result.stderr or "claude exited %d" % result.returncode).strip()[:300])
    return json.loads(result.stdout)["result"]


def do_ask(encoded):
    prompt = urllib.parse.unquote(encoded)
    if not prompt.strip():
        emit({"ok": False, "error": "Empty question"})

    write_stream("", force=True)
    messages = load_conversation()
    messages.append({"role": "user", "content": prompt})

    backend = "api"
    token = load_token()
    answer = None
    error = None

    if token:
        try:
            answer = stream_api(messages[-MAX_HISTORY_MESSAGES:], token)
        except urllib.error.HTTPError as exc:
            error = "API error %d" % exc.code
        except (urllib.error.URLError, ValueError, TimeoutError) as exc:
            error = str(getattr(exc, "reason", exc))[:200]
    else:
        error = "No valid token"

    if answer is None:
        # Fall back to the CLI, which carries its own auth handling.
        backend = "cli"
        try:
            answer = ask_cli(prompt)
        except FileNotFoundError:
            emit({"ok": False, "error": "claude CLI not found", "hint": error or ""})
        except Exception as exc:  # noqa: BLE001 - surface whatever went wrong
            emit({"ok": False, "error": str(exc)[:300], "hint": error or ""})

    if not answer:
        emit({"ok": False, "error": "Empty answer", "hint": error or ""})

    messages.append({"role": "assistant", "content": answer})
    save_conversation(messages)
    write_stream("", force=True)
    emit({"ok": True, "backend": backend, "answer": answer,
          "history": load_conversation(), "model": MODEL})


def main():
    args = sys.argv[1:]
    if not args:
        emit({"ok": False, "error": "No action"})
    if args[0] == "--reset":
        save_conversation([])
        write_stream("", force=True)
        emit({"ok": True, "history": []})
    if args[0] == "--history":
        emit({"ok": True, "history": load_conversation(), "model": MODEL})
    if args[0] == "--ask" and len(args) > 1:
        do_ask(args[1])
    emit({"ok": False, "error": "Unknown action"})


if __name__ == "__main__":
    main()
