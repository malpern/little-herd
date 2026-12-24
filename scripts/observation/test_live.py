"""Exercise the live feed without calling SSH, the queue or installed hooks."""

from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import json, random, runpy, tempfile

h = runpy.run_path(str(Path(__file__).with_name("herd-handoff")))


def check(provider):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        air, mini = root / "air", root / "mini"

        def suggest():
            with h["ledger"](air, 100) as db:
                return h["record_hint"](db, provider, "little-herd", "full", "mini", 100)

        token = suggest()
        job = dict(
            id="e" * 32,
            owner="air",
            requested=101,
            project="little-herd",
            agent=provider,
            lane="suite",
            state="planned",
            host="mini",
            reason="PRIVATE",
        )

        def feed():
            return h["live"](
                "air",
                105,
                False,
                lambda peer: h["local_events"](mini, peer, 105),
                lambda: [job],
                air,
                machine_activity=lambda _: {},
            )["events"]

        assert len(feed()) == 2  # Time and provider are not proof.
        portable = dict(
            job, id="f" * 32, lane="herd-portable", checkType="portable",
            checkTitle="Observation CLI tests", state="passed", host="linux",
            phase="complete", executionStart=103, count=7,
            route="Observation CLI tests run on Linux.",
        )
        result = h["timeline"]([], [portable], 105)[0]
        assert (result["source"], result["host"], result["executed"]) == ("air", "linux", True)
        assert (result["checkType"], result["verifiedCount"]) == ("portable", 7)
        assert result["checkTitle"] == "Observation CLI tests"
        assert "PRIVATE" not in json.dumps(result)
        blocked = dict(job, project="keypath", lane="portable",
                       checkType="portable", checkTitle="Kanata simulator and script checks",
                       host="linux", sha="b" * 40, state="blocked",
                       reason="KeyPath dependencies changed", sourceBlocker="dependencies-changed",
                       remedy="Review the KeyPath policy.")
        item = h["timeline"]([], [blocked], 105)[0]
        assert not item["executed"]
        assert item["state"] == "blocked" and item["revision"] == blocked["sha"]
        assert item["sourceBlocker"] == "dependencies-changed"
        assert item["routingReason"] == blocked["reason"] and item["remedy"] == blocked["remedy"]
        branch_check = dict(job, owner="linux", host="mini", project="keypath", lane="mac",
                            checkType="mac-test", checkTitle="Profile tests", branch="pilot/swift",
                            revisionPolicy=1, sha="c" * 40)
        item = h["timeline"]([], [branch_check], 105)[0]
        assert item["source"] == "linux" and item["host"] == "mini"
        assert item["branch"] == "pilot/swift" and item["revision"] == branch_check["sha"]
        assert not item["executed"]
        for edit in [
            dict(owner="mini"),
            dict(agent="manual"),
            dict(project="keypath"),
            dict(requested=90),
        ]:
            try:
                h["decide"](air, token, "followed", 105, dict(job, **edit), "air")
                assert False
            except ValueError:
                pass
        h["decide"](air, token, "followed", 105, job, "air")
        assert len(feed()) == 1 and "matched" not in feed()[0]
        job.update(state="running", executionStart=102)
        assert feed()[0]["matched"] is True
        job.update(host="air", state="failed", finished=104)
        assert feed()[0]["matched"] is False and feed()[0]["state"] == "failed"
        job["sharedWith"] = "c" * 32
        assert "matched" not in feed()[0]
        second = suggest()
        try:
            h["decide"](air, second, "followed", 105, job, "air")
            assert False
        except ValueError:
            pass
        with h["ledger"](mini, 105) as db:
            db.execute(
                "INSERT INTO coverage VALUES(?,?,?,?)",
                (103, provider, "otherBuilds", 2),
            )
        move = dict(
            id="a" * 32,
            source="air",
            target="mini",
            provider=provider,
            at=105,
            state="accepted",
            seal="PRIVATE",
            note="PRIVATE",
        )
        (mini / "sessions.json").write_text(json.dumps({"move": move}))
        rows = feed()
        assert any(r["choice"] == "handoff" for r in rows) and any(
            r.get("count") == 2 for r in rows
        )
        assert rows[-1]["choice"] == "unknown" and "PRIVATE" not in json.dumps(rows)

        def offline(*args):
            raise TimeoutError

        data = h["live"]("air", 105, False, offline, offline, air, machine_activity=lambda _: {})
        assert set(data["missing"]) == {"mini", "checks"} and len(data["events"]) == 2
        assert not h["local_events"](air, "air", 3 * h["WEEK"])

        reasons = h["wait_reasons"](
            dict(inspectNext="wait", reasons={"air": ["memory pressure"],
                "mini": ["VM and CI overlap"], "linux": ["outside lane"]}), "full"
        )
        with h["ledger"](air, 100) as db:
            h["record_hint"](db, provider, "keypath", "full", "wait", 100, reasons)
        wait, = h["local_events"](air, "air", 105)
        assert wait["lane"] == "full" and wait["target"] == "wait"
        assert wait["waitReasons"] == {"air": ["memory pressure"], "mini": ["VM and CI overlap"]}
        # A pick keeps why the other Mac was passed over. It says nothing of its own.
        assert h["wait_reasons"](
            dict(inspectNext="air", reasons={"air": [], "mini": ["low CPU idle"], "linux": ["outside lane"]}), "full"
        ) == {"mini": ["low CPU idle"]}

        observer = h["H"]
        sample = dict.fromkeys(observer["FIELDS"], 0)
        sample.update(at=100, pressure=1, slots=3, freeGiB=80, idlePct=60,
                      runners=1, guests=1, simulators=2, compilers=1)
        observer["save"](root, observer["snapshot"]({
            "mini": sample, "air": dict(sample, at=0), "linux": {"error": "timeout"}
        }, 100))
        assert h["live_machine_activity"](105, root) == {
            "mini": dict(runners=1, guests=1, simulators=2, compilers=1)
        }
        assert not h["live_machine_activity"](300, root)


if __name__ == "__main__":
    cases = list(h["PROVIDERS"])
    random.shuffle(cases)
    with ThreadPoolExecutor(2) as pool:
        list(pool.map(check, cases))
    print("Live placement evidence passed for both agents")
