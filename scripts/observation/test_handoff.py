"""No user settings, processes, clocks, checkouts or network in this suite."""

import concurrent.futures as cf
import json
from pathlib import Path
import random
import runpy
import tempfile
import uuid

h = runpy.run_path(str(Path(__file__).with_name("herd-handoff")))


def reject(call):
    try:
        call()
    except ValueError:
        return
    raise AssertionError("unsafe transition")


def scenario(case):
    agent, index = case
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        env = h["provider_environment"]({"PATH": "/usr/bin:/bin"}, root)
        assert env["PATH"] == f"/usr/bin:/bin:{root}/.local/bin:/opt/homebrew/bin"
        assert h["provider_environment"](env, root) == env
        rid = uuid.uuid4().hex
        tid = str(uuid.uuid4())
        title = "🐑 Review test coverage · " + rid[:6]
        calls = []

        def rpc(method, params):
            calls.append((method, params))
            if method == "thread/start":
                return {"thread": {"id": tid}}
            return {}

        def prepare(tool, work, env, name):
            return h["name_new_thread"](rpc, work, name)

        args = h["launch_args"]("tool", agent, "tests", rid, "wait", root, env, prepare)
        if agent == "claude":
            assert args == ["tool", "--name", title, "--append-system-prompt", "wait"]
            assert not calls
        else:
            assert args == ["tool", "resume", "--no-alt-screen", tid]
            assert calls == [
                ("thread/start", {"cwd": str(root)}),
                ("thread/name/set", {"threadId": tid, "name": title}),
            ]
            reject(lambda: h["name_new_thread"](lambda *_: {"thread":{"id":"--last"}}, root, title))
        proof = uuid.uuid4().hex
        src = "air" if index % 2 else "mini"
        dst = h["OTHER"][src]

        def step(op, host=src, now=10, reason="", token=proof):
            data = dict(
                action=op,
                id=rid,
                provider=agent,
                task="tests",
                note="next step",
                proof=token,
                seal=h["J"]["digest"](proof.encode()),
            )
            return h["serve"](root, host, data, now, lambda *_: dict(reason=reason))

        if index == 0:
            settings = root / "settings.json"
            initial = dict(other=True, hooks=dict(UserPromptSubmit=[{"other": 1}]))
            settings.write_text(json.dumps(initial))
            for action, expected in [
                ("enable", True),
                ("enable", True),
                ("status", True),
                ("disable", False),
            ]:
                assert h["configure"](settings, root, agent, action) == expected
            assert json.loads(settings.read_text()) == initial
            return
        step("start")
        reject(lambda: step("confirm"))
        step("opened")
        reject(lambda: step("confirm"))
        reject(lambda: step("accept", dst))
        reject(lambda: step("close", dst))
        reject(lambda: step("close", token="forged"))
        if index == 1:
            assert step("failed")["state"] == "stopped"
            reject(lambda: step("close"))
            return
        if index == 2:

            def dropped(op, key):
                step(op, token=key)
                raise OSError()

            assert h["receipt"](root, rid, "close", dropped, proof) is None
            assert (
                h["receipt"](root, rid, None, lambda op, key: step(op, token=key))[
                    "state"
                ]
                == "review"
            )
            reject(lambda: h["receipt"](root, rid, None, dropped))
            return
        step("close")
        reject(lambda: step("confirm", dst))
        reject(lambda: step("confirm", now=90000))
        reject(lambda: step("confirm", reason="stale"))
        step("confirm")
        assert "next step" not in json.dumps(step("list"))
        reject(lambda: step("accept"))
        reject(lambda: step("accept", dst, reason="memory pressure"))
        if index == 3:
            step("cancel")
            reject(lambda: step("accept", dst))
            return

        def take(_):
            try:
                assert step("accept", dst)["note"] == "next step"
            except ValueError:
                return False
            return True

        with cf.ThreadPoolExecutor(4) as pool:
            assert sum(pool.map(take, range(4))) == 1
        reject(lambda: step("cancel"))
        reject(lambda: step("ack", dst))
        step("launched", dst)
        reject(lambda: step("finish", dst))
        reject(lambda: step("ack"))
        if index == 4:
            assert step("failed", dst)["state"] == "stopped"
            reject(lambda: step("accept", dst))
            return
        step("ack", dst)
        assert step("finish", dst)["state"] == "finished"
        reject(lambda: step("accept", dst))
        assert proof not in json.dumps(step("list"))


if __name__ == "__main__":
    cases = [(a, i) for a in h["PROVIDERS"] for i in range(6)]
    random.shuffle(cases)
    with cf.ThreadPoolExecutor(6) as pool:
        list(pool.map(scenario, cases))
    print(len(cases), "handoff scenarios passed")
