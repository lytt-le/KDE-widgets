#!/usr/bin/env python3
"""Report Claude Code and OpenCode session status for the traffic light widget.

Claude Code keeps a live registry of running sessions at
~/.claude/sessions/<pid>.json (one file per running `claude` process, removed
when the process exits) and a persistent per-job status at
~/.claude/jobs/<jobId>/state.json ("working" / "blocked" / "done" / "failed",
plus a "needs" field when it is waiting on the user). Cross-referencing the two
gives exactly the background jobs currently being tracked, each with its
current lifecycle state. Foreground/interactive sessions (no jobId) are
skipped -- they don't have a "done" state, so they don't fit the red/yellow/
green model.

OpenCode has no live registry; its sessions live in a single SQLite database
under $XDG_DATA_HOME/opencode/opencode.db. The state is inferred from the last
message in each session:

  * a user message, or an assistant message that is still streaming or ended
    with finish=tool-calls, means the agent is working      -> yellow
  * a `question` tool part that is still running means the agent is blocked
    waiting for your answer                                 -> red
  * an assistant message that ended with finish=stop means
    the turn is complete                                    -> green
  * archived sessions are always considered complete         -> green

Open todos are only reported as detail text; they no longer decide the colour,
because a stale in-progress todo left over from an earlier turn does not mean
the agent is waiting on you.

Only sessions touched within the last --opencode-window minutes are reported,
so a long-abandoned conversation doesn't keep the light lit. Child sessions
spawned by subagents are ignored; their parent already reflects the work.

Prints a single JSON object on stdout; never raises, so a bad read just yields
an empty/ok:false result instead of crashing the widget.
"""

import glob
import json
import os
import sqlite3
import time
from datetime import datetime, timezone

CLAUDE_DIR = os.path.expanduser("~/.claude")
SESSIONS_DIR = os.path.join(CLAUDE_DIR, "sessions")
JOBS_DIR = os.path.join(CLAUDE_DIR, "jobs")

RED_STATES = {"blocked", "failed"}
YELLOW_STATES = {"working", "queued", "starting"}
GREEN_STATES = {"done"}

DEFAULT_OPENCODE_WINDOW = 30


def load_json(path):
    try:
        with open(path) as fh:
            return json.load(fh)
    except (OSError, ValueError):
        return None


def pid_alive(pid):
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except OSError:
        # Any other errno (e.g. EPERM) means the pid exists.
        return True
    return True


def color_for_state(state):
    if state in RED_STATES:
        return "red"
    if state in YELLOW_STATES:
        return "yellow"
    if state in GREEN_STATES:
        return "green"
    return "grey"


def to_ms(value):
    """Best-effort conversion of an ISO string or epoch number to milliseconds."""
    if isinstance(value, (int, float)):
        # Seconds and milliseconds are both plausible; treat big numbers as ms.
        return value if value > 1e11 else value * 1000
    if isinstance(value, str) and value:
        try:
            return datetime.fromisoformat(value.replace("Z", "+00:00")).timestamp() * 1000
        except ValueError:
            return 0
    return 0


def iso_from_ms(ms):
    try:
        return datetime.fromtimestamp(ms / 1000, tz=timezone.utc).isoformat()
    except (OverflowError, OSError, ValueError):
        return ""


def collect_claude_sessions():
    sessions = []
    for path in glob.glob(os.path.join(SESSIONS_DIR, "*.json")):
        data = load_json(path)
        if not data:
            continue

        job_id = data.get("jobId")
        if not job_id:
            continue

        if data.get("spare"):
            continue  # pre-warmed process not yet claimed by a real job

        pid = data.get("pid")
        if isinstance(pid, int) and not pid_alive(pid):
            continue

        job = load_json(os.path.join(JOBS_DIR, job_id, "state.json")) or {}
        state = job.get("state", "")
        updated = job.get("updatedAt") or data.get("updatedAt") or ""

        sessions.append({
            "source": "claude",
            "jobId": job_id,
            "sessionId": data.get("sessionId", ""),
            "pid": pid,
            "name": data.get("name") or job.get("name") or job_id,
            "cwd": data.get("cwd", ""),
            "state": state,
            "color": color_for_state(state),
            "detail": job.get("detail", ""),
            "needs": job.get("needs", ""),
            "updatedAt": updated,
            "updatedAtMs": to_ms(updated),
        })
    return sessions


def opencode_db_path():
    base = os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")
    return os.path.join(base, "opencode", "opencode.db")


def opencode_color(archived, message_count, role, finish, awaiting_question):
    if archived:
        return "green"
    if message_count == 0:
        return "grey"
    if awaiting_question:
        return "red"
    if role == "user":
        # Prompt submitted; the agent has not answered yet.
        return "yellow"
    if role != "assistant":
        return "grey"
    if finish is None or finish == "tool-calls":
        return "yellow"
    if finish == "stop":
        return "green"
    return "red"


def collect_opencode_sessions(window_minutes):
    path = opencode_db_path()
    if not os.path.exists(path):
        return []

    cutoff = int((time.time() - window_minutes * 60) * 1000)
    try:
        conn = sqlite3.connect("file:%s?mode=ro" % path, uri=True, timeout=5)
        conn.execute("PRAGMA query_only=ON")
        rows = conn.execute(
            """
            SELECT s.id, s.slug, s.title, s.directory, s.time_updated, s.time_archived,
                   (SELECT json_extract(m.data, '$.role')
                      FROM message m WHERE m.session_id = s.id
                      ORDER BY m.time_created DESC, m.id DESC LIMIT 1) AS role,
                   (SELECT json_extract(m.data, '$.finish')
                      FROM message m WHERE m.session_id = s.id
                      ORDER BY m.time_created DESC, m.id DESC LIMIT 1) AS finish,
                   (SELECT COUNT(*) FROM todo t
                      WHERE t.session_id = s.id
                        AND t.status IN ('pending', 'in_progress')) AS open_todos,
                   (SELECT COUNT(*) FROM message m WHERE m.session_id = s.id) AS message_count,
                   (SELECT COUNT(*) FROM part p
                      WHERE p.session_id = s.id
                        AND json_extract(p.data, '$.type') = 'tool'
                        AND json_extract(p.data, '$.tool') = 'question'
                        AND json_extract(p.data, '$.state.status') = 'running') AS awaiting_question
              FROM session s
             WHERE s.time_updated >= ?
               AND (s.parent_id IS NULL OR s.parent_id = '')
             ORDER BY s.time_updated DESC
            """,
            (cutoff,),
        ).fetchall()
    except sqlite3.Error:
        return []
    finally:
        try:
            conn.close()
        except Exception:
            pass

    sessions = []
    for (sid, slug, title, directory, updated, archived,
         role, finish, open_todos, message_count, awaiting_question) in rows:
        color = opencode_color(archived, message_count, role, finish, awaiting_question)
        needs = "Waiting for your answer" if awaiting_question else ""
        detail = directory or ""
        if open_todos:
            todo_text = "%d open todo%s" % (open_todos, "" if open_todos == 1 else "s")
            detail = "%s  ·  %s" % (detail, todo_text) if detail else todo_text
        sessions.append({
            "source": "opencode",
            "jobId": "",
            "sessionId": sid,
            "pid": None,
            "name": title or slug or os.path.basename(directory or "") or sid,
            "cwd": directory or "",
            "state": finish or "",
            "color": color,
            "detail": detail,
            "needs": needs,
            "openTodos": open_todos,
            "updatedAt": iso_from_ms(updated),
            "updatedAtMs": updated,
        })
    return sessions


def aggregate_color(sessions):
    colors = {s["color"] for s in sessions}
    if "red" in colors:
        return "red"
    if "yellow" in colors:
        return "yellow"
    if "green" in colors:
        return "green"
    return "none"


def parse_args(argv):
    opts = {
        "claude": True,
        "opencode": True,
        "opencode_window": DEFAULT_OPENCODE_WINDOW,
    }
    for arg in argv:
        if arg.startswith("--claude="):
            opts["claude"] = arg.split("=", 1)[1] not in ("0", "false", "no")
        elif arg.startswith("--opencode="):
            opts["opencode"] = arg.split("=", 1)[1] not in ("0", "false", "no")
        elif arg.startswith("--opencode-window="):
            try:
                opts["opencode_window"] = max(1, int(arg.split("=", 1)[1]))
            except ValueError:
                pass
    return opts


def main():
    opts = parse_args(os.sys.argv[1:])
    sessions = []
    if opts["claude"]:
        sessions += collect_claude_sessions()
    if opts["opencode"]:
        sessions += collect_opencode_sessions(opts["opencode_window"])
    sessions.sort(key=lambda s: s.get("updatedAtMs") or 0, reverse=True)

    print(json.dumps({
        "ok": True,
        "sessions": sessions,
        "aggregate": aggregate_color(sessions),
        "fetchedAt": time.time(),
    }))


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(json.dumps({
            "ok": False,
            "error": str(exc),
            "sessions": [],
            "aggregate": "none",
            "fetchedAt": time.time(),
        }))
