"""Build results come only from completed, unambiguous build-slot receipts."""
import random
import runpy
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

h = runpy.run_path(str(Path(__file__).with_name("herd-handoff")))


def scenario(case):
    provider, host, result = case
    remote = host == "mini"
    hint = dict(id="h", source="air", provider=provider, project="keypath",
                target="mini", choice="unknown", at=10)
    call = dict(id="c", choice="attempt", hint="h", source="air", host=host,
                provider=provider, project="keypath", operation="swift-test",
                at=11, done=21, result="returned", slot=True)
    receipt = dict(id="receipt-a", choice="receipt", project="keypath",
                   operation="swift-test", remote=remote, source=host, at=12,
                   done=20, result=result, provider="manual")

    def rows(*events):
        return h["timeline"]([hint.copy(), *events], [], 100)

    status = "passed" if result == "finished" else "failed"
    for done in (21, None):
        row, = rows(dict(call, done=done), receipt)
        assert row["builds"][0]["outcome"] == status
        assert row["consistent"] == remote
        assert row["builds"][0]["host"] == host
        assert row["choice"] == "unknown"
    for other in (dict(receipt, remote=not remote), dict(receipt, done=None),
                  dict(receipt, project="other"), dict(receipt, at=25, done=30)):
        events = rows(call, other)
        assert not next(e for e in events if e["id"] == "h").get("builds")
    for more in (dict(call, id="d"), dict(receipt, id="receipt-b")):
        events = rows(call, receipt, more)
        assert not next(e for e in events if e["id"] == "h").get("builds")
        assert all(e["provider"] == "unknown" for e in events if e["choice"] == "build")
    alone, = h["timeline"]([receipt], [], 100)
    assert alone["builds"][0]["outcome"] == status and alone["provider"] == "unknown"
    retry = dict(call, id="d", at=35, done=42)
    second = dict(receipt, id="receipt-b", at=36, done=41,
                  result="failed" if result == "finished" else "finished")
    row, = rows(retry, second, call, receipt)
    assert [b["outcome"] for b in row["builds"]] == [status, "passed" if status == "failed" else "failed"]
    assert h["outcomes"]([row])[provider] == {"passed": 1, "failed": 1}
    assert not rows(dict(call, slot=False))[0].get("builds")
    unfinished = dict(receipt, done=None, result=None)
    assert h["receipt_counts"]([receipt, second, unfinished]) == dict(passed=1, failed=1, unknown=1)
    assert not rows(call, unfinished)[0].get("builds")
    linked = dict(hint, job="job1")
    assert not h["attribute"]([linked, call, receipt])[0].get("builds")
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        spec = {"keypath": {"root": tmp}}
        data = dict(id="a"*32, operation="swift-test", remote=remote, directory=tmp)
        for phase, ok, t in [("start", False, 12), ("end", result=="finished", 20), ("end", result!="finished", 22)]:
            h["slot_receipt"](root, spec, dict(data, phase=phase, ok=ok), t)
        try:
            h["slot_receipt"](root, spec, dict(data, phase="end", ok="false"), 23)
        except ValueError:
            pass
        else:
            raise AssertionError("text is not an exit status")
        r, = h["local_events"](root, host, 30)
        assert r["result"] == result and r["done"] == 20


cases = [(p, m, r) for p in ("codex", "claude") for m in ("mini", "air") for r in ("finished", "failed")]
random.shuffle(cases)
with ThreadPoolExecutor(4) as pool:
    list(pool.map(scenario, cases))
print("Build receipt outcomes passed for both Macs and providers")
