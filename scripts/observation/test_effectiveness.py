"""Exercise hook adoption without provider sessions, user state or real probes."""

from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import tempfile, random, runpy, json

h = runpy.run_path(str(Path(__file__).with_name("herd-handoff")))


def scenario(provider):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        profiles = {
            "sample": dict(
                root=str(root / "sample"),
                lanes=["simulator"],
                runtime="tvOS-27.3@24K310",
            )
        }
        payload = dict(
            hook_event_name="UserPromptSubmit",
            cwd=str(root / "sample-worktrees" / "one"),
            prompt="PRIVATE",
        )

        def plan(rows, lane, now, needs, spec):
            assert (
                lane == "simulator"
                and needs["runtime"] == profiles["sample"]["runtime"]
            )
            return dict(inspectNext="mini")

        assert not h["suggestions"](
            dict(payload, cwd="/elsewhere"), profiles, {}, 10, plan
        )
        picks = h["suggestions"](payload, profiles, {}, 10, plan)
        assert picks == [("sample", "simulator", "mini")]

        def record(i):
            return h["record_hint"](root, provider, *picks[0], 10)

        with ThreadPoolExecutor(4) as pool:
            ids = list(pool.map(record, range(6)))
        assert len(set(ids)) == 6
        for i, action in enumerate(["followed", "declined", "bypassed"]):
            h["decide"](root, ids[i], action, 11)
        try:
            h["decide"](root, ids[0], "declined", 11)
            assert False
        except ValueError:
            pass
        job = dict(
            lane="mac",
            requested=10,
            finished=12,
            owner="air",
            host="mini",
            state="passed",
            agent=provider,
        )
        summary = h["summary"](
            root,
            13,
            [
                job,
                dict(
                    job,
                    state="shared",
                    sharedState="passed",
                    sharedResult={"finished": 12},
                    sharedWith="abc",
                ),
                dict(job, state="failed"),
                dict(job, owner="mini"),
            ],
        )
        assert (
            summary["offloaded"] == 1
            and summary["passed"] == 2
            and summary["failed"] == 1
        )
        assert summary["reused"] == 1
        assert summary["decisions"] == dict(
            followed=1, declined=1, bypassed=1, unknown=3
        )
        assert "PRIVATE" not in json.dumps(summary) and tmp not in json.dumps(summary)
        assert h["summary"](root, 700000, None)["recent"] == []
        assert h["summary"](root, 700000, None)["passed"] is None


if __name__ == "__main__":
    cases = list(h["PROVIDERS"])
    random.shuffle(cases)
    with ThreadPoolExecutor(2) as pool:
        list(pool.map(scenario, cases))
    print("Both provider adoption scenarios passed")
