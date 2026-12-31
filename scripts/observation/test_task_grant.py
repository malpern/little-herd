"""Synthetic, isolated multi-turn task grants. No provider, user files or system actions."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from contextlib import ExitStack
import fcntl
import os
import json
import random
import runpy
import subprocess
import tempfile
import time
import uuid


def case(mode):
    with tempfile.TemporaryDirectory() as tmp, ExitStack() as inherited:
        h = runpy.run_path(str(Path(__file__).with_name("herd-isolated")))
        if mode == "timeout":
            # Model an unrelated child retaining a descriptor across the
            # parent's close until exec. Replay must still reach the receipt.
            class Locks:
                def __getattr__(self, name):
                    return getattr(fcntl, name)

                def flock(self, file, flags):
                    fcntl.flock(file, flags)
                    if flags & fcntl.LOCK_EX and Path(file.name).name == "task.lock":
                        inherited.callback(os.close, os.dup(file.fileno()))

            h["run_task"].__globals__["fcntl"] = Locks()
        base = Path(tmp).resolve()
        root, vault = base/"demo", base/"state"
        root.mkdir()
        vault.mkdir(mode=0o700)
        def git(*args):
            return subprocess.check_output(["/usr/bin/git","-c","user.name=Test","-c",
                "user.email=fixture@example.invalid",*args],cwd=root,
                env=dict(PATH="/usr/bin:/bin",HOME=str(base),GIT_CONFIG_NOSYSTEM="1"))
        git("init","-qb","main")
        for name in ("units.py","checks.py","unrelated.py","private.py"):
            (root/name).write_text("value = 1\n")
        (root/"private.py").write_text('password = "fixture"\n')
        git("add",".")
        git("commit","-qm","fixture")
        (root/"units.py").write_text("value = 2\n")
        git("add","units.py")
        (root/"notes.txt").write_text("untracked")
        index = git("ls-files","--stage")
        files = h["task_files"](root)
        assert sorted(files) == ["checks.py","units.py","unrelated.py"]
        sid = "claude:"+str(uuid.uuid4())
        req = dict(id=str(uuid.uuid4()),session=sid,issued=time.time(),scope="verified",
            indices=[0],stopped=True,excluded=[2],ticket=str(uuid.uuid4()),action="takeover")
        plan = dict(scope="verified",project=root.name,source="A",destination="B",taskFiles=sorted(files),
                    excerpts=["Request\nFix units","Response\nDo not share"])
        sessions = [dict(state="waiting",id=sid,workingDirectory=str(root),helpers=0)]
        calls = []
        def invoke(prompt, deadline):
            assert "unrelated.py" not in prompt and "private.py" not in prompt and "Do not share" not in prompt
            calls.append(1)
            if mode == "timeout":
                h["watch_turn"]("Codex", lambda: False, 0)()
            if mode == "failure":
                raise RuntimeError("interrupt")
            if mode == "version":
                sessions[0]["updatedAt"]=1
            if mode == "resume":
                sessions[0]["state"] = "active"
            if mode == "drift":
                (root/"notes.txt").write_text("changed")
            if mode == "cancel":
                h["stop_task"](vault, req["id"])
            if len(calls) == 1:
                if mode == "hostile":
                    return json.dumps(dict(read=["../outside.py"]))
                return json.dumps(dict(read=["units.py","checks.py"]))
            if len(calls) == 2:
                return json.dumps(dict(edits=[dict(file="units.py",old="value = 2",new="value = 3"),
                    dict(file="checks.py",old="value = 1",new="value = 3")],
                    create=[dict(file="more.py",body="value = 3\n")]))
            if len(calls)==4:
                return json.dumps(dict(verified="Checked all working copies"))
            return json.dumps(dict(done="Updated the conversion and checks."))
        delays = []
        if mode == "stale-final":
            # Advance only this case's clock past the original 8s check.
            from types import SimpleNamespace
            local = h["run_task"].__globals__
            ticks = SimpleNamespace(offset=0, time=time.time)
            ticks.monotonic = lambda: time.monotonic()+ticks.offset
            local["time"] = ticks
            local["task_report"] = lambda *args: h["task_report"](*args, clock=ticks.monotonic)
        def read_sessions():
            if mode.startswith("stale") and len(calls)==4 and not delays:
                # Match an expiry between preparing a member receipt and
                # exchanging its file. Never call a provider to retry a read.
                stage = "applying" if mode=="stale-final" else "ready"
                if any(json.loads(p.read_bytes()).get("state")==stage for p in vault.glob("*.json")):
                    delays.append(stage)
                    if mode=="stale-final":
                        ticks.offset += 10
                    if mode=="stale-resume":
                        sessions[0]["state"]="active"
                    if mode=="stale-stop":
                        h["stop_task"](vault, req["id"])
                    raise h["StaleWatcher"]("stale")
            return sessions
        def run():
            return h["run_task"](vault,root,root,req,plan,files,invoke,read_sessions,lambda:mode!="identity" or not calls)
        if mode == "busy":
            sessions[0]["state"]="active"
        if mode == "consent":
            req["stopped"]=False
        if mode == "expired":
            req["issued"]-=46
        if mode == "wrong":
            req["scope"]="other"
        try:
            result = run()
        except (h["Refusal"],RuntimeError,ValueError):
            assert mode != "ok"
        if mode == "timeout":
            assert not result["finished"] and "Timed out" in result["taskSummary"]
            assert json.loads((vault/(req["id"]+".json")).read_bytes())["state"]=="interrupted"
            try:
                run()
                assert False
            except h["Refusal"]:
                assert len(calls)==1
        if mode.startswith("stale"):
            assert delays and len(calls)==4
        if mode in ("stale-stop","stale-resume"):
            assert not result["finished"] and result["changed"] == []
            assert (root/"checks.py").read_text()=="value = 1\n"
        if mode in ("ok","stale","stale-final"):
            assert sorted(result["changed"]) == ["checks.py","more.py","units.py"]
            assert len(calls)==4
            for file in result["changed"]:
                assert (root/file).read_text()=="value = 3\n"
            try:
                run()
            except h["Refusal"]:
                pass
            assert len(calls)==4
        else:
            assert (root/"units.py").read_text()=="value = 2\n"
            assert not (root/"more.py").exists()
            if mode in ("busy","consent","expired","wrong"):
                assert not calls
        assert git("ls-files","--stage")==index
        assert (root/"unrelated.py").read_text()=="value = 1\n"


def test_report():
    h = runpy.run_path(str(Path(__file__).with_name("herd-isolated")))
    for state,age,count in [("live",14.9,0),("live",15,49),("offline",16,0),("live",-4,0)]:
        waits=[]
        try:
            h["task_report"](lambda:h["check_watcher"](state,age), lambda:None,
                             lambda:None, lambda:sum(waits), waits.append)
            assert age==14.9
        except h["Refusal"] as err:
            assert age!=14.9 and isinstance(err,h["StaleWatcher"]) == bool(count)
        assert len(waits)==count


def test_last_request():
    evidence = runpy.run_path(str(Path(__file__).with_name("herd-isolated")))["source_evidence"]
    evidence.__globals__["from_codex"] = lambda *args: [("Request", v) for v in ("Fix units", "Change layout", "Fix units")]
    with tempfile.TemporaryDirectory() as tmp:
        notes, _ = evidence("codex:"+str(uuid.uuid4()), str(Path(tmp).resolve()), {"codex": "test"})
        assert notes == ["Request\nChange layout", "Request\nFix units"]
        evidence.__globals__["from_codex"] = lambda *args: [("Request","Start"), ("Request","Finish")] + [
            ("Response", "Progress "+str(n)) for n in range(8)]
        notes, _ = evidence("codex:"+str(uuid.uuid4()), str(Path(tmp).resolve()), {"codex":"test"})
        assert notes[:2] == ["Request\nStart","Request\nFinish"] and len(notes)==6


def test_unfinished():
    dialog = runpy.run_path(str(Path(__file__).with_name("herd-isolated")))["task_dialog"]
    answers = iter([dict(read=["a.py","b.py"]),
        dict(edits=[dict(file="a.py",old="1",new="2")]),
        dict(done="First part complete"),
        dict(edits=[dict(file="b.py",old="1",new="3")]),
        dict(done="Both complete"),dict(verified="Both working copies checked")])
    history = []
    def invoke(prompt, deadline):
        history.append(json.loads(prompt.split("Task data (JSON):\n")[1]))
        return json.dumps(next(answers))
    summary, updates, ok = dialog(["Request\nChange both"], {"a.py":"1","b.py":"1"},
        invoke, lambda:None, time.time()+60, lambda i:None)
    assert ok and updates=={"a.py":"2","b.py":"3"}
    assert history[3]["candidate"]=="First part complete"
    assert history[-1]["changed"]==["a.py","b.py"]
    assert history[4]["candidate"] is None
    assert "Both working copies checked" in summary


if __name__ == "__main__":
    test_last_request()
    test_unfinished()
    test_report()
    cases = "ok stale stale-final stale-resume stale-stop expired identity version resume cancel busy wrong consent drift hostile failure timeout".split()
    random.shuffle(cases)
    with ThreadPoolExecutor(max_workers=3) as pool:
        list(pool.map(case,cases))
    print("Task handoff checks passed")
