#!/usr/bin/env python3
"""Aggregate OpenCode usage into JSON for the KDE OpenCode Cost widget.

OpenCode stores everything in a SQLite database under
$XDG_DATA_HOME/opencode/opencode.db. Rather than shelling out to
`opencode stats` (which starts a full Node process and prints ASCII tables),
this reads the database directly and returns the same figures as one JSON
object on stdout:

    {
      "ok": true,
      "updatedAt": 1726142400.0,
      "overview": { "sessions": 6, "messages": 120, "days": 1 },
      "cost": {
        "total": 0.08, "avgPerDay": 0.08,
        "avgTokensPerSession": 532000, "medianTokensPerSession": 416100,
        "input": 102800, "output": 44400, "cacheRead": 3000000, "cacheWrite": 0
      },
      "models": [ { "id": "...", "messages": 109, ... } ],
      "tools":  [ { "name": "bash", "count": 92, "percent": 53.8 } ]
    }

The database is opened read-only; OpenCode may be running at the same time.
"""

import json
import os
import sqlite3
import statistics
import sys
import time

DAYS_DEFAULT = 0


def db_path():
    base = os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")
    return os.path.join(base, "opencode", "opencode.db")


def fail(message):
    print(json.dumps({"ok": False, "error": message, "updatedAt": time.time()}))
    sys.exit(0)


def want_days():
    for arg in sys.argv[1:]:
        if arg.startswith("--days="):
            try:
                return max(0, int(arg.split("=", 1)[1]))
            except ValueError:
                return DAYS_DEFAULT
    return DAYS_DEFAULT


def load(cutoff_ms):
    path = db_path()
    if not os.path.exists(path):
        fail("No OpenCode database at %s" % path)

    try:
        conn = sqlite3.connect("file:%s?mode=ro" % path, uri=True, timeout=5)
    except sqlite3.Error as exc:
        fail("Cannot open database: %s" % exc)

    try:
        conn.execute("PRAGMA query_only=ON")
        where = "WHERE time_created >= ?" if cutoff_ms else ""
        params = (cutoff_ms,) if cutoff_ms else ()
        messages = conn.execute(
            "SELECT session_id, time_created, data FROM message " + where, params
        ).fetchall()
        parts = conn.execute(
            "SELECT time_created, data FROM part " + where, params
        ).fetchall()
    except sqlite3.Error as exc:
        conn.close()
        fail("Cannot read database: %s" % exc)
    finally:
        conn.close()
    return messages, parts


def num(value):
    return value if isinstance(value, (int, float)) else 0


def collect(messages, parts):
    sessions = set()
    days = set()
    total_messages = 0
    total_cost = 0.0
    tokens_in = tokens_out = cache_read = cache_write = 0
    per_session = {}
    models = {}
    tools = {}

    for session_id, created, raw in messages:
        try:
            data = json.loads(raw)
        except (TypeError, ValueError):
            continue
        total_messages += 1
        sessions.add(session_id)
        days.add(time.strftime("%Y-%m-%d", time.localtime(created / 1000)))

        if data.get("role") != "assistant":
            continue

        tokens = data.get("tokens") or {}
        cache = tokens.get("cache") or {}
        tin = num(tokens.get("input"))
        tout = num(tokens.get("output"))
        treason = num(tokens.get("reasoning"))
        tread = num(cache.get("read"))
        twrite = num(cache.get("write"))
        cost = num(data.get("cost"))

        tokens_in += tin
        tokens_out += tout
        cache_read += tread
        cache_write += twrite
        total_cost += cost
        per_session[session_id] = per_session.get(session_id, 0) + (
            tin + tout + treason + tread + twrite
        )

        model_id = "%s/%s" % (
            data.get("providerID") or "unknown",
            data.get("modelID") or "unknown",
        )
        entry = models.setdefault(
            model_id,
            {"id": model_id, "messages": 0, "input": 0, "output": 0,
             "cacheRead": 0, "cacheWrite": 0, "cost": 0.0},
        )
        entry["messages"] += 1
        entry["input"] += tin
        # OpenCode reports reasoning as part of a model's output tokens.
        entry["output"] += tout + treason
        entry["cacheRead"] += tread
        entry["cacheWrite"] += twrite
        entry["cost"] += cost

    for _, raw in parts:
        try:
            data = json.loads(raw)
        except (TypeError, ValueError):
            continue
        if data.get("type") != "tool":
            continue
        name = data.get("tool") or "unknown"
        tools[name] = tools.get(name, 0) + 1

    return {
        "sessions": sessions,
        "days": days,
        "total_messages": total_messages,
        "total_cost": total_cost,
        "tokens_in": tokens_in,
        "tokens_out": tokens_out,
        "cache_read": cache_read,
        "cache_write": cache_write,
        "per_session": list(per_session.values()),
        "models": models,
        "tools": tools,
    }


def build(agg):
    session_count = len(agg["sessions"])
    day_count = len(agg["days"])
    total_tokens = (
        agg["tokens_in"] + agg["tokens_out"] + agg["cache_read"] + agg["cache_write"]
    )
    per_session = agg["per_session"]

    overview = {
        "sessions": session_count,
        "messages": agg["total_messages"],
        "days": day_count,
    }
    cost = {
        "total": round(agg["total_cost"], 6),
        "avgPerDay": round(agg["total_cost"] / day_count, 6) if day_count else 0,
        "avgTokensPerSession": round(total_tokens / session_count)
        if session_count else 0,
        "medianTokensPerSession": round(statistics.median(per_session))
        if per_session else 0,
        # Overview "Input"/"Output" exclude reasoning; per-model output includes it.
        "input": agg["tokens_in"],
        "output": agg["tokens_out"],
        "cacheRead": agg["cache_read"],
        "cacheWrite": agg["cache_write"],
    }

    total_tools = sum(agg["tools"].values())
    tools = [
        {
            "name": name,
            "count": count,
            "percent": round(count * 100.0 / total_tools, 2) if total_tools else 0,
        }
        for name, count in sorted(
            agg["tools"].items(), key=lambda kv: (-kv[1], kv[0])
        )
    ]

    models = sorted(
        ({**m, "cost": round(m["cost"], 6)} for m in agg["models"].values()),
        key=lambda m: -m["cost"],
    )

    return {
        "ok": True,
        "updatedAt": time.time(),
        "overview": overview,
        "cost": cost,
        "models": models,
        "tools": tools,
    }


def main():
    days = want_days()
    cutoff_ms = (
        int((time.time() - days * 86400) * 1000) if days > 0 else 0
    )
    messages, parts = load(cutoff_ms)
    print(json.dumps(build(collect(messages, parts))))


if __name__ == "__main__":
    main()
