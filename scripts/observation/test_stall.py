"""Provider pipes with no provider accounts or project access."""
import os
import subprocess
import sys
import time
import tempfile
from pathlib import Path
import runpy
from types import SimpleNamespace

h = runpy.run_path(str(Path(__file__).with_name("herd-isolated")))


def test_private_server():
    # A GUI child can block opening a marketplace manifest before turn/started.
    # Verify the actual argv at the executable boundary without an account.
    with tempfile.TemporaryDirectory() as work:
        home = Path(work)
        binary = home / ".local/bin/codex"
        binary.parent.mkdir(parents=True)
        binary.write_text('#!/bin/sh\nprintf "%s\\n" "$@"\n')
        binary.chmod(0o700)
        local = runpy.run_path(str(Path(__file__).with_name("herd-isolated")))
        local["Codex"].run.__globals__.update(home=home, env={"HOME": work})
        with local["client"](work, "codex", "app-server", "--forced-login-method", "chatgpt") as proc:
            assert proc.stdout.read().splitlines() == [
                "app-server", "--forced-login-method", "chatgpt", "--disable", "plugins"
            ]


def test_pipe():
    read, write = os.pipe()
    with os.fdopen(read, "r") as source, os.fdopen(write, "wb", buffering=0) as sink:
        proc = SimpleNamespace(stdout=source)
        sink.write(b'{"id":1}\n{"id":2}\n')
        assert next(h["events"](proc))["id"] == 1
        assert next(h["events"](proc))["id"] == 2
        sink.write(b'{"id":')
        for stopped in (True, False):
            ticks = iter([0, 0, 91])
            proc.watch = h["watch_turn"]("Codex", lambda: stopped, 100, lambda: next(ticks))
            try:
                next(h["events"](proc))
                assert False
            except h["Refusal"] as error:
                assert ("Stopped" if stopped else "Codex") in str(error)


def test_early_completion():
    # Even when the turn notifications arrive before the RPC response,
    # they still need the matching turn ID and a checked account.
    server = """
import sys, json
for line in sys.stdin:
    request = json.loads(line)
    method = request["method"]
    if method == "initialized":
        continue
    result = {}
    if method == "thread/start":
        tid = "00000000-0000-0000-0000-000000000001"
        result = dict(thread=dict(id=tid, ephemeral=True), isolatedDynamicTools=True,
                      sandbox=dict(type="readOnly"), modelProvider="openai")
    if method == "turn/start":
        turn = dict(id="first", status="completed")
        result = dict(turn=turn)
        item = dict(type="agentMessage", text="ready")
        print(json.dumps(dict(method="item/completed",params=dict(threadId=tid,item=item))))
        print(json.dumps(dict(method="turn/completed",params=dict(threadId=tid,turn=turn))))
    print(json.dumps(dict(id=request["id"], result=result)),flush=True)
"""
    with subprocess.Popen([sys.executable, "-IB", "-c", server], stdin=-1, stdout=-1) as proc:
        proc.watch = h["watch_turn"]("Codex", lambda: False, 5)
        codex = h["Codex"](proc)
        accounts = iter(["personal", "personal"])
        codex.account = lambda _: next(accounts)
        assert codex.run(".", "personal", "test", time.time()+10) == "ready"
        assert next(accounts, None) is None


if __name__ == "__main__":
    test_private_server()
    test_pipe()
    test_early_completion()
