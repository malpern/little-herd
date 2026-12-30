"""Run the same Codex probe fragment on fixture homes. No provider or user files."""
import base64
import concurrent.futures
import json
import os
from pathlib import Path
import random
import runpy
import sqlite3
import subprocess
import tempfile
import textwrap

HERE = Path(__file__).resolve().parent
HANDOFF = runpy.run_path(str(HERE / "herd-handoff"))
SOURCE = (HERE.parents[1] / "LittleHerd/MachineActivity.swift").read_text()
PROBE = SOURCE[SOURCE.index('    codex_db='):SOURCE.index('    # What everything on this machine')]
NOW = 1800000000000


def probe(home):
    script = f"little_herd_now_ms={NOW}; little_herd_recent_window_ms=43200000; little_herd_recent_turn_ms=7200000; little_herd_active_window_ms=120000\n" + textwrap.dedent(PROBE)
    result = subprocess.run(["/bin/sh", "-c", script], check=True, text=True,
                            capture_output=True, env={"HOME": str(home), "PATH": os.environ["PATH"]})
    assert not result.stderr, result.stderr
    rows, hidden = {}, set()
    for line in result.stdout.splitlines():
        f = line.split("\t")
        if f[0] == "agent_session=codex":
            rows[base64.b64decode(f[1]).decode()] = f
        if line.startswith("agent_retired="):
            hidden.add(line.split("=", 1)[1])
    return rows, hidden


def check(case):
    with tempfile.TemporaryDirectory() as tmp:
        home = Path(tmp)
        folder = home / ".codex"
        folder.mkdir()
        db = sqlite3.connect(folder / "state_5.sqlite")
        db.execute("CREATE TABLE threads(id, cwd, rollout_path, recency_at_ms, source, name, archived, thread_source)")
        def add(key, source="vscode", kind="user", age=60, event="task_started", archived=0, moved=False):
            path = folder / ("archived_sessions" if moved else "sessions") / (key + ".jsonl")
            path.parent.mkdir(exist_ok=True)
            at = NOW - age * 1000
            path.write_text(json.dumps(dict(type="event_msg", payload=dict(type=event, turn_id="turn", started_at=at//1000))) + "\n")
            os.utime(path, (at/1000, at/1000))
            db.execute("INSERT INTO threads VALUES (?,?,?,?,?,?,?,?)",
                       (key, "/somewhere", str(path), at, source, "Guardian review", archived, kind))
            db.commit()
            return path
        def hook(event, seconds, **kw):
            data = dict(session_id="mine", turn_id="turn", hook_event_name=event, tool_use_id="call",
                        tool_input={"command": "PRIVATE"}, prompt="PRIVATE")
            data.update(kw)
            HANDOFF["track_session"](home, data, NOW - seconds * 1000)
        if case == "filter":
            add("mine")
            for i in range(13):
                add("helper"+str(i), kind="guardian_review", age=i)
            add("spawn", source='{ "extra":true, "subagent":{} }')
            add("nested", kind="subagent")
            add("moved", moved=True)
            add("archive", archived=1)
            rows, hidden = probe(home)
            assert list(rows) == ["mine"], list(rows)
            assert {"codex:archive","codex:spawn","codex:helper1","codex:moved"} <= hidden
        if case == "stall":
            add("abandoned", age=1500)
            add("thinking", age=180)
            add("new", age=3)
            add("finished", event="task_complete", age=7300)
            rows, _ = probe(home)
            assert rows["abandoned"][2] == "stalled"
            assert rows["thinking"][2] == "active"
            assert rows["finished"][2] == "completed"
            assert int(rows["new"][18]) == NOW-3000
        if case == "exhausted":
            path = add("mine")
            def append(kind, offset, **fields):
                with path.open("a") as out:
                    print(json.dumps(dict(type="event_msg", payload=dict(
                        type=kind, completed_at_ms=NOW-offset, **fields))), file=out)
            append("error", 30000, codex_error_info="server_error")
            assert probe(home)[0]["mine"][20] == ""
            append("error", NOW, codex_error_info="usage_limit_exceeded")
            assert probe(home)[0]["mine"][20] == ""
            append("error", 22000, codex_error_info="usage_limit_exceeded")
            append("task_complete", 20000)
            hook("Stop", 19)
            row = probe(home)[0]["mine"]
            assert row[2] == "waiting" and row[20] == "usage" and int(row[3]) == NOW-22000
            append("task_started", 10000)
            row = probe(home)[0]["mine"]
            assert row[2] == "active" and row[20] == ""
        if case == "events":
            path = add("mine")
            hook("UserPromptSubmit", 60)
            hook("PermissionRequest", 20)
            hook("PostToolUse", 19, tool_use_id="another")
            with path.open("a") as out:
                print(json.dumps(dict(type="event_msg", payload=dict(type="item_completed",
                    completed_at_ms=NOW-18000, item=dict(type="CommandExecution",id="another")))), file=out)
            row = probe(home)[0]["mine"]
            assert row[2] == "waiting" and row[17] == "permission-prompt" and int(row[18]) == NOW-60000
            hook("PostToolUse", 17)
            assert probe(home)[0]["mine"][2] == "active"
            hook("PermissionRequest", 16, tool_use_id=None)
            hook("PostToolUse", 15, tool_use_id="other", tool_input={"command":"different"})
            assert probe(home)[0]["mine"][17] == "permission-prompt"
            hook("PostToolUse", 14)
            assert probe(home)[0]["mine"][2] == "active"
            hook("Stop", 12)
            hook("PostToolUse", 11)
            row = probe(home)[0]["mine"]
            assert row[2] == "waiting" and not row[17]
            hook("UserPromptSubmit", 10, turn_id="next")
            hook("Stop", 9)
            assert probe(home)[0]["mine"][2] == "active"
            hook("Interrupt", 8, turn_id="next")
            assert probe(home)[0]["mine"][2] == "waiting"
            hook("PermissionRequest", 3, session_id="../escape")
            assert not (home / ".local/state/escape.json").exists()
            for file in (home / ".local").rglob("*.json"):
                assert "PRIVATE" not in file.read_text()
        if case == "settings":
            path = folder/"hooks.json"
            prior = {"hooks":{"Stop":[{"hooks":[{"command":"mine"}]}]}}
            path.write_text(json.dumps(prior))
            for action in ("enable","enable","disable"):
                HANDOFF["configure"](path, home/"locks", "codex", action, lifecycle=True)
                if action == "enable":
                    assert len(json.loads(path.read_text())["hooks"]["Stop"]) == 2
            assert json.loads(path.read_text()) == prior
        db.close()


if __name__ == "__main__":
    cases = ["exhausted","filter","stall","events","settings"]
    random.shuffle(cases)
    with concurrent.futures.ThreadPoolExecutor() as pool:
        list(pool.map(check, cases))
    print("Session tracking checks passed")
