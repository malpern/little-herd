"""Exercise hook adoption without provider sessions, user state or real probes."""

from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import tempfile, random, runpy, json

h = runpy.run_path(str(Path(__file__).with_name("herd-handoff")))


def scenario(provider):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        log = root / "usage.log"
        log.write_text(
            "10\t2\t3\t6\t1\t80\t0\tPRIVATE\n11\t1\t8\t6\t1\t80\t1\n12\t1\t8\t6\t1\t80\t1\n"
        )
        stats = h["slots"](log, 10, 12)
        assert stats == dict(n=2, failed=1, median=7, p95=9, waitMedian=1.5)
        assert h["slots"](log, 13, 14)["median"] is None
        assert h["slots"](root / "absent", 1, 9) is None
        a, b, c, d = h["bounds"](h["date"](2026, 12, 21))
        assert d - c == b - a == 5 * 86400 and c - a == 7 * 86400
        assert h["summary"](root, d, None, c, d)["recent"] == []
        log.write_text(
            json.dumps(
                dict(
                    stage="finished",
                    at=c,
                    job="full",
                    host="mini",
                    elapsed=31,
                    exit=0,
                    filter="PRIVATE",
                )
            )
            + "\n"
        )
        assert h["fleet"](log, c, d) == {
            "full / mini": dict(n=1, failed=0, median=31, p95=31, waitMedian=None)
        }
        assert not h["fleet"](log, a, b)
        profiles = {
            "sample": dict(
                root=str(root / "sample"),
                lanes=["simulator"],
                runtime="tvOS-27.3@24K310",
            )
        }
        payload = dict(
            hook_event_name="UserPromptSubmit",
            cwd=str(root / "Sample-worktrees" / "one"),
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
        assert picks == [("sample", "simulator", "mini", {})]

        generic = dict(payload, cwd=str(root / "Documents/Codex/demo"))
        data = root / "events"

        def deliver(e, age=0, pressure=2):
            return h["guidance"](
                e,
                100,
                provider,
                data,
                profiles,
                {
                    "air": dict(
                        at=100 - age,
                        pressure=pressure,
                        load=0.4,
                        idlePct=54,
                        swapMiB=0,
                        slots=3,
                        busy=0,
                    )
                },
                lambda *args: dict(inspectNext="mini"),
            )

        assert not deliver(generic, pressure=1)
        assert not deliver(generic, age=200)
        result = deliver(generic)
        assert "mini" in result["hookSpecificOutput"]["additionalContext"]
        assert "PRIVATE" not in str(result)
        assert "decision" in deliver(payload)["hookSpecificOutput"]["additionalContext"]

        def tool(command):
            return dict(
                generic,
                hook_event_name="PreToolUse",
                tool_name="Bash",
                tool_input=dict(command=command),
            )

        for cmd in [
            "echo 'swift test'",
            "herd plan full",
            "xcodebuild -version",
            "git status",
            "swift test --help",
            "cargo fmt",
            "swift test \\\n  --help",
            "echo 'start\\\nswift test'",
            "swift test\\\\\n",
            "build-slot status",
            "ssh air 'swift test'",
            "cat <<EOF\\nswift test\\nEOF",
        ]:
            assert not deliver(tool(cmd)), cmd
        for cmd in [
            "build-slot swift test --filter PRIVATE",
            "/tmp/example/swift test\\\n",
            "build-slot \\\n swift test --filter PRIVATE",
            "env FOO=PRIVATE cargo build",
            "xcrun xcodebuild -scheme PRIVATE test",
            "cd ./repo && build-slot -- swift build",
        ]:
            result = deliver(tool(cmd))
            assert set(result) == {"hookSpecificOutput"}
            assert result["hookSpecificOutput"]["hookEventName"] == "PreToolUse"
            assert "PRIVATE" not in str(result) and "permissionDecision" not in str(
                result
            )
        result = deliver(
            tool("cd " + str(root / "sample") + " && build-slot xcodebuild test")
        )
        assert "sample" in str(result)
        events = h["local_events"](data, "air", 101)
        assert any(e.get("nextTarget") and e["project"] == "sample" for e in events)
        assert "PRIVATE" not in str(events) and str(root) not in str(events)
        report = h["summary"](data, 101, [])
        assert report["coverage"][provider] == dict(
            prompts=4, matched=1, capacity=1, builds=7, projectBuilds=1
        )
        assert report["providers"][provider] == 2
        assert (
            h["summary"](data, 200, [], 110, 190)["coverage"][provider]["builds"] == 0
        )
        assert b"PRIVATE" not in (data / "suggestions.sqlite").read_bytes()
        assert str(root) not in str(report)
        h["decide"](data, report["recent"][0]["id"], "followed", 100)
        settings = root / "hooks.json"
        existing = dict(
            matcher="Bash", hooks=[dict(type="command", command="existing")]
        )
        settings.write_text(
            json.dumps(
                dict(
                    hooks=dict(
                        PreToolUse=[existing], UserPromptSubmit=[h["entry"](provider)]
                    )
                )
            )
        )
        for _ in range(2):
            assert h["configure"](settings, root, provider, "enable")
        hooks = json.loads(settings.read_text())["hooks"]
        assert len(hooks["PreToolUse"]) == 2 and hooks["PreToolUse"][0] == existing
        assert not h["configure"](settings, root, provider, "disable")
        assert json.loads(settings.read_text()) == dict(
            hooks=dict(PreToolUse=[existing])
        )

        def record(i):
            project, lane, target, reasons = picks[0]
            return h["record_hint"](root, provider, project, lane, target, 10, reasons)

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
