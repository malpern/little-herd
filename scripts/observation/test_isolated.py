"""Synthetic desktop bindings. No live login, project, defaults, or provider."""
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import random
import runpy
import sqlite3
import tempfile
import time
import uuid

h = runpy.run_path(str(Path(__file__).with_name("herd-isolated")))


def reject(call):
    try:
        call()
    except (h["Refusal"], ValueError, BlockingIOError):
        return
    raise AssertionError("unsafe action accepted")


def records(path, *values):
    path.write_text("".join(json.dumps(value)+"\n" for value in values))


def check(case):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp).resolve()
        sid = str(uuid.uuid4())
        actor = ("person", str(uuid.uuid4()))
        cwd = str(root / "project")
        if case == "personal":
            selected = dict(accountId="personal", kind=None, isDeactivated=False)
            session = dict(isActive=True, userId="one", email="me", sessionId="a",
                           selectedWorkspaceAccountId="personal", workspaces=[selected])
            account = dict(planType="pro", email="me")
            limits = dict(accountId="personal", rateLimits=dict(planType="pro"))
            def verify():
                return h["personal_workspace"](account, dict(sessions=[session],activeSessionId="a"),
                                                limits, "one")
            assert verify() == "personal"
            for key, bad in (("name", "Example"), ("kind", "workspace"), ("isDeactivated", True), ("canAccessWithSession", False)):
                selected[key] = bad
                reject(verify)
                selected[key] = None if key != "isDeactivated" else False
            account.update(workspaceName="other")
            reject(verify)
            account.pop("workspaceName")
            limits["rateLimits"]["planType"] = "team"
            reject(verify)
        elif case == "draft":
            source = root/"units.py"
            before = "def convert(n): return n*100\n"
            source.write_text(before)
            item = dict(path=source.name, status=" M")
            project = dict(changes=[item])
            part = h["source_excerpt"](root, project)
            assert before in part
            update = json.dumps(dict(summary="conversion", replacement="def convert(n): return n*1000"))
            answer = h["draft"](update, [part])
            assert "1000" in answer and source.read_text() == before
            item.update(status="??")
            assert h["source_excerpt"](root, project) is None
            item.update(status=" M")
            source.write_text("password = 'fake'")
            assert h["source_excerpt"](root, project) is None
        elif case == "codex":
            history = root/"sessions"
            history.mkdir()
            db = sqlite3.connect(root/"state_5.sqlite")
            db.execute("""create table threads(id,archived,source,thread_source,attached_thread_parent_id,
                       rollout_path,cwd,creator_user_id,creator_account_id)""")
            path = history/"a.jsonl"
            db.execute("insert into threads values(?,0,'vscode','user',null,?,?,?,?)",
                       (sid, str(path), cwd, *actor))
            db.commit()
            meta = dict(id=sid, account_scoped=True, cwd=cwd, creator_user_id=actor[0],
                        creator_account_id=actor[1])
            def write():
                records(path, dict(type="session_meta", payload=meta),
                        dict(type="event_msg", payload=dict(type="user_message", message="Convert units")),
                        dict(type="event_msg", payload=dict(type="agent_reasoning", message="hidden")))
            def read():
                return list(h["from_codex"](root, sid, cwd, actor))
            write()
            assert read() == [("Request", "Convert units")]
            for field in ("id", "creator_user_id", "creator_account_id", "account_scoped", "cwd"):
                original = meta[field]
                meta[field] = None
                write()
                reject(read)
                meta[field] = original
            write()
            db.execute("update threads set creator_user_id='other'")
            db.commit()
            reject(read)
            db.close()
        elif case == "claude":
            notes = root/"desktop"
            projects = root/"projects"
            path = notes/"person"/actor[1]/"local_1.json"
            path.parent.mkdir(parents=True)
            path.write_text(json.dumps(dict(cliSessionId=sid, cwd=cwd)))
            transcript = projects/"unit"/(sid+".jsonl")
            transcript.parent.mkdir(parents=True)
            def read():
                return list(h["from_claude"](notes, projects, sid, cwd, actor))
            message = dict(sessionId=sid, type="user", cwd=cwd, message=dict(role="user", content="Task"))
            org = dict(type="attachment", sessionId=sid, attachment=dict(type="credential_org", organizationUuid=actor[1]))
            records(transcript, message)
            reject(read)
            for bad in (dict(org, type="message"), dict(org, sessionId=str(uuid.uuid4()))):
                records(transcript, bad, message)
                reject(read)
            records(transcript, org, message, dict(message, isMeta=True))
            assert read() == [("Request","Task")]
            conflicting = notes/"another"/"team"/"local_2.json"
            conflicting.parent.mkdir(parents=True)
            conflicting.write_bytes(path.read_bytes())
            reject(read)
            conflicting.unlink()
            records(transcript, org, message, dict(org, attachment=dict(type="credential_org", organizationUuid="team")))
            reject(read)
        elif case == "scope":
            req = dict(session="codex:"+sid, server="a", offer="b")
            def capture(*args):
                return ["Request\nFix tests", "Response\nDo not share"], "stamp"
            plan, task = h["proposal"](req, cwd, {"codex":actor,"claude":"two"}, capture)
            assert "Do not share" not in h["share_text"](plan, [0])
            for selection in ([], [1], [0, 2], [0,0], [-1], [True]):
                reject(lambda: h["share_text"](plan, selection))
            other, _ = h["proposal"](dict(req, server="new"), cwd, {"codex":actor,"claude":"two"}, capture)
            assert other["scope"] != plan["scope"]
            for bad in ("password=value", "a@example.com", "sk-fixture", "Patient data", "BEGIN PRIVATE KEY"):
                assert h["excerpt"]("Request", bad) is None
        else:
            calls = []
            def launch(prompt, deadline):
                calls.append(prompt)
                if case == "interrupted":
                    raise ValueError("interrupted")
                return "Draft"
            def run(text="brief", end=1e10):
                return h["once"](root, "a"*64, "scope", text, launch, end)
            reject(lambda: run(end=1))
            assert not calls
            if case == "interrupted":
                reject(run)
                reject(run)
            else:
                assert run() == run() == "Draft"
                extra = []
                def again():
                    return h["once"](root, "a"*64, "file", "with a file",
                        lambda text, _: extra.append(text) or "Second", 1e10, structured=True)
                assert again() == again() == "Second" and extra == ["with a file"]
            reject(lambda: run("changed"))
            assert calls == ["brief"]
            assert all(not path.stat().st_mode & 0o077 for path in root.glob("*.json"))


if __name__ == "__main__":
    cases = ["personal", "draft", "codex", "claude", "scope", "interrupted", "duplicate"]
    random.shuffle(cases)
    with ThreadPoolExecutor() as pool:
        list(pool.map(check, cases))
    print("Desktop binding and isolated continuation checks passed")
