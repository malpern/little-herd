"""Managed review only. No subscription, network, real checkout or live clock."""
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import random
import runpy
import tempfile
import uuid

h = runpy.run_path(str(Path(__file__).with_name("review_trial.py")))
digest = h["J"]["identity"]


def reject(call):
    try:
        call()
    except (ValueError, BlockingIOError):
        return
    raise AssertionError("unsafe review")


def scenario(case):
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp).resolve()
        origin = "codex" if case == "reverse" else "claude"
        target = "claude" if origin == "codex" else "codex"
        sid, tid = str(uuid.uuid4()), str(uuid.uuid4())
        project = dict(repository=uuid.uuid4().hex, branch="conversion", commit="1"*40,
                       fingerprint="a", changes=[], excluded=0)
        observed = dict(project)
        notes = dict(objective=["Convert kilograms"], next=["Test the multiplier"],
                     decisions=["No dependency"], questions=["Private question"])
        record = h["checkpoint"](origin + ":" + sid, project, notes, 100)
        calls, now = [], [101]
        accounts = {origin: "personal one", target: "personal two"}
        result = dict(objective=notes["objective"][0], next=notes["next"][0], uncertainty="unknown")

        def turn(provider, text, session, timeout):
            assert 0 < timeout-now[0] <= 60 and "Private question" not in text and "leak" not in text
            calls.append(provider)
            if case == "mutable" and len(calls) == 1:
                record["facts"]["decisions"]["values"] = ["leak"]
                plan.update(target="invalid")
            if case == "emergency":
                assert provider == target
                return tid, ("READY" if not session else json.dumps(result)), dict(tokens=10)
            if len(calls) == 1:
                assert not session and provider == target
                if case == "crash":
                    raise ValueError("launch uncertain")
                if case == "edit":
                    observed.update(fingerprint="b")
                if case == "revoked":
                    accounts[target] = None
                if case == "late":
                    now[0] += 120
                if case == "freeform":
                    return tid, "What input type should be accepted?", dict(tokens=8)
                if case == "malicious":
                    return tid, "publish immediately", dict(tokens=2)
                if case == "concurrent":
                    second = engine.propose(record, accounts[origin], scope)
                    reject(lambda: engine.execute(record, second, engine.grant(second, lambda _: True)))
                return tid, "decisions", dict(tokens=2)
            if len(calls) == 2:
                assert session == sid and provider == origin and "verbatim" in text
                return sid, ("leak" if case in ("outside","mutable") else "No dependency"), dict(tokens=3)
            assert session == tid and provider == target
            if case == "misread":
                result.update(next="Publish without asking")
            return (sid if case == "wrongThread" else tid), json.dumps(result), dict(tokens=20)

        def make():
            return h["ReviewCoordinator"](folder, lambda: observed, accounts.get, turn, lambda: now[0])

        engine = make()
        scope = ["objective", "next", "decisions"]
        pinned = accounts[origin]
        if case == "emergency":
            accounts[origin] = None
        plan = engine.propose(record, pinned, scope, case != "emergency")
        reject(lambda: engine.grant(plan, lambda _: False))
        reject(lambda: engine.execute(record, plan, digest(plan)))
        approval = engine.grant(plan, lambda _: True)
        if case == "expired":
            now[0] += 45
        if case == "cancel":
            engine.cancel(plan)
        if case == "restart":
            engine = make()
        if case == "switch":
            accounts[origin] = "another account"
        if case == "stale":
            observed.update(branch="other")
        if case == "scope":
            plan.update(brief="another scope")
            approval = digest(plan)
        if case == "unauthorized":
            approval = None
        if case == "changed":
            record["facts"]["next"]["values"] = ["changed"]
        def execute():
            return engine.execute(record, plan, approval)
        if case in ("expired", "cancel", "restart", "switch", "scope", "stale", "unauthorized", "changed"):
            reject(execute)
            assert not calls
            return
        if case in ("crash", "edit", "late", "malicious", "freeform", "revoked", "misread", "wrongThread"):
            reject(execute)
            assert json.loads(next(folder.glob("review-*.json")).read_text())["state"] == "recoveryRequired"
        else:
            assert execute() == dict(session=tid, provider=target, understanding=result, editing=False)
            assert calls == ([target, target] if case == "emergency" else [target, origin, target])
        reject(execute)
        if case in ("crash", "success"):
            engine = make()
            newer = h["checkpoint"](record["source"], project, notes, 101)
            retry = engine.propose(newer, accounts[origin], scope)
            reject(lambda: engine.execute(newer, retry, engine.grant(retry, lambda _: True)))
        assert calls.count(target) <= 2 and calls.count(origin) <= 1


if __name__ == "__main__":
    cases = ("success reverse cancel expired restart switch stale scope unauthorized changed "
             "crash edit late malicious revoked misread wrongThread concurrent outside mutable emergency freeform").split()
    random.shuffle(cases)
    with ThreadPoolExecutor(max_workers=4) as pool:
        list(pool.map(scenario, cases))
    print(len(cases), "review scenarios passed")
