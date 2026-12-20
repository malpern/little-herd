"""Random parallel admission and verifier checks. No SSH, home writes or real jobs."""

import concurrent.futures as cf
import json
from pathlib import Path
import random
import runpy
import tempfile

h = runpy.run_path(str(Path(__file__).with_name("herd-job")))


def reject(fn):
    try:
        fn()
    except ValueError:
        return
    raise AssertionError("expected refusal")


def test(i):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        sample = dict(
            at=100,
            load=0.2,
            freeGiB=100,
            pressure=1,
            runners=0,
            guests=1,
            slots=6,
            busy=0,
        )
        row = dict(
            id="a" * 32,
            host="mini",
            state="planned",
            requested=100,
            lane="mac",
            policy="trusted",
            sha="1" * 40,
        )
        if i == 0:
            with h["transaction"](root, "queue") as rows:
                rows.update({str(k): dict(row) for k in range(10)})

            def compete(k):
                try:
                    with h["transaction"](root, "queue") as rows:
                        h["reserve"](rows, rows[str(k)], 105)
                    return True
                except ValueError:
                    return False

            with cf.ThreadPoolExecutor(10) as pool:
                assert sum(pool.map(compete, range(10))) == 1
            return
        if 1 <= i <= 7:
            change = [
                {},
                {"pressure": 2},
                {"freeGiB": 79},
                {"runners": 1},
                {"guests": 2},
                {"busy": 5},
                {"at": 1},
                {"error": "timeout"},
            ][i]
            assert h["limits"](dict(sample, **change), "mini", 105)
        elif i == 8:
            assert not h["limits"](sample, "mini", 105)
            assert h["limits"](dict(sample, busy=6), "mini", 105, True)
        elif i in (9, 10):
            rows = {"a": row}
            h["reserve"](rows, row, 101)
            if i == 10:
                row["state"] = "starting"
            h["expire"](rows, 200)
            assert row["state"] == ("unknown" if i == 10 else "refused")
            if i == 10:
                reject(lambda: h["reserve"](rows, dict(state="planned"), 201))
        elif i == 11:
            evidence = "".join(
                f"Test {name}() passed after 0.1 seconds.\n" for name in h["MAC_TESTS"]
            )
            for text in (
                "",
                "✅ All tests passed (5 passed)",
                "KarabinerProfileSelectionTests\n✅ All tests passed (4 passed)",
                "KarabinerProfileSelectionTests\n✅ All tests passed (5 passed)",
            ):
                reject(lambda: h["verify"]("mac", text, {}))
            assert (
                h["verify"](
                    "mac",
                    evidence
                    + "KarabinerProfileSelectionTests\n✅ All tests passed (5 passed)",
                    {},
                )
                == 5
            )
        elif i == 12:
            data = dict(
                phase="passed", kanata="stale", simulations=1, timelineSHA256="a" * 64
            )
            reject(
                lambda: h["verify"]("portable", json.dumps(data), {"kanata": "correct"})
            )
        elif i in (13, 14):
            row.update(
                state="running" if i == 14 else "starting",
                generation=1,
                expires=200,
                sent=101,
            )
            with h["transaction"](root, "queue") as rows:
                rows[row["id"]] = row

            def drop(action, item):
                raise TimeoutError()

            def finish(action, item):
                return dict(
                    id=item["id"],
                    policy="trusted",
                    lane="mac",
                    generation=1,
                    state="failed",
                    finished=203,
                    reason="test failure",
                )

            assert h["sync"](root, row["id"], "start", drop)["state"] == "unknown"
            assert h["sync"](root, row["id"], "reconcile", finish)["state"] == "failed"
            assert h["sync"](root, row["id"], "status", drop)["state"] == "failed"
        elif i == 15:
            row.update(
                state="passed",
                finished=200,
                sent=102,
                started=103,
                prepared=110,
                executionStart=111,
                executionEnd=199,
            )
            h["grade"](row)
            assert row["resourceGrade"] == row["issueGrade"] == "A"
            assert h["report"]([row])["mac"]["total"]["p95"] == 100
        elif i == 16:
            reject(lambda: h["valid_id"]("../bad"))
            reject(lambda: h["valid_id"]("0" * 32 + ";"))
        elif i == 17:
            reject(
                lambda: h["source"](
                    root, dict(sha="different", kanata="pin"), lambda *a: "untrusted"
                )
            )
        elif i == 18:
            reject(lambda: h["reserve"]({}, dict(state="failed"), 1))

        elif i == 19:
            request = dict(row, generation=2)
            assert h["worker"]("reconcile", request, "mini", root)["state"] == "refused"
            assert h["worker"]("start", request, "mini", root)["state"] == "refused"
        elif i == 20:
            with h["transaction"](root, "worker") as records:
                records[row["id"]] = dict(row, state="running", boot="old")
            assert (
                h["worker"]("reconcile", row, "mini", root, lambda: "old")["state"]
                == "running"
            )
            assert (
                h["worker"]("reconcile", row, "mini", root, lambda: "new")["state"]
                == "failed"
            )
        elif i in (21, 22):
            row.update(state="running", generation=1, expires=200, sent=101)
            with h["transaction"](root, "queue") as rows:
                rows[row["id"]] = row

            def forged(action, item):
                return dict(
                    id=row["id"],
                    state="passed",
                    policy="trusted",
                    generation=1 if i == 21 else 2,
                    lane="mac",
                    exit=0,
                    count=5,
                    cache="wrong",
                    environment="other",
                    resultHash="1" * 64,
                )

            assert (
                h["sync"](root, row["id"], "status", forged, lambda: {})["state"]
                == "unknown"
            )
        elif i == 23:
            assert not list(h["events"]([row]))
            row.update(sent=102, finished=120, state="failed", queue=2)
            assert list(h["events"]([row]))[-1]["exit"] == 1
        elif i == 24:
            assert h["limits"](dict(sample, freeGiB=29), "linux", 100)
            assert not h["limits"](dict(sample, freeGiB=30), "linux", 100)
        elif i == 25:
            assert h["limits"](dict(error="unreachable"), "mini", 100)
        elif i == 26:

            def fake(*args, cwd=None):
                if args[0] in ("cargo", "rustc"):
                    return args[0] + " 1.96.0"
                if args[0].endswith("xcodebuild"):
                    return "Build version 27C47"
                return "old"

            reject(lambda: h["toolchain"]("mac", root, fake))


if __name__ == "__main__":
    cases = list(range(27))
    random.shuffle(cases)
    with cf.ThreadPoolExecutor(6) as pool:
        list(pool.map(test, cases))
    print(len(cases), "job checks passed")
