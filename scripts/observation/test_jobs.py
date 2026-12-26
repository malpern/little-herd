"""Random parallel admission and verifier checks. No SSH, home writes or real jobs."""

import concurrent.futures as cf
import json
import os
from pathlib import Path
import random
import runpy
import subprocess as sp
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

        elif 27 <= i <= 31:
            cases = [
                dict(
                    nodeIdentifier="HerdWorkloadTests/" + n + "()",
                    nodeType="Test Case",
                    result="Passed",
                )
                for n in h["TEST_NAMES"]
            ]

            def count():
                return h["test_count"](dict(testNodes=[dict(children=cases)]))

            if i == 27:
                assert count() == 10

                def suite():
                    return h["test_count"](dict(testNodes=cases), True)

                reject(suite)
                cases.extend(
                    dict(
                        nodeIdentifier=f"Other/test{n}",
                        nodeType="Test Case",
                        result="Passed",
                    )
                    for n in range(590)
                )
                reject(suite)  # Even 600 passes cannot replace the four regressions.
                regressions = [
                    "TransferClearingTests/aFailureWaitsToBeRead()",
                    "TransferClearingTests/aSuccessClearsItself()",
                    "TransferRehearsalTests/aRehearsalReportsProgress()",
                    "DesignatedWatcherTests/watcherDeliversAnAlertAndRecoveryAfterTheDashboardCloses()",
                ]
                cases.extend(dict(cases[0], nodeIdentifier=n) for n in regressions)
                assert suite() == 604
                live = dict(
                    cases[0],
                    nodeIdentifier="LiveTransferHarness/moveASessionFromThisMacToTheMini()",
                    result="Skipped",
                )
                cases.append(live)
                assert suite() == 604
                reject(count)
                live["result"] = "Failed"
                reject(suite)
                live.update(
                    result="Skipped", nodeIdentifier="LiveTransferHarness/anotherTest()"
                )
                reject(suite)
                cases.pop()
                cases[-1]["result"] = "Skipped"
                reject(suite)
                cases[-1]["result"] = "Failed"
                reject(suite)
                assert not any(
                    str(a).startswith("-only-testing")
                    for a in h["herd_command"]("suite", root)
                )
                return
            if i == 28:
                cases.pop()
            if i == 29:
                cases[0]["result"] = "Skipped"
            if i == 30:
                cases[0] = cases[1]
            if i == 31:
                cases[0]["result"] = "Failed"
            reject(count)
        elif 32 <= i <= 37:
            lane = "tvos"
            pin = h["manifest"](lane)
            sample.update(
                idlePct=90,
                swapMiB=0,
                simulators=0,
                tools=dict(
                    at=99,
                    wrapper=True,
                    projects={"little-herd": dict(swift="6.4.4", xcode="27C47")},
                    runtimes=[h["SIM"][lane][0]],
                ),
            )
            previous = dict(sample)
            if i == 33:
                sample["tools"]["runtimes"] = []
            if i == 34:
                sample["tools"]["runtimes"] = ["tvOS-27.3@wrong"]
            if i == 35:
                sample["simulators"] = 1
            if i == 36:
                previous["pressure"] = 2
            if i == 37:
                sample["tools"]["projects"]["little-herd"]["swift"] = "other"
            result = h["destination_cost"](
                lane, "air", sample, previous, [], 100, "mini", False, pin
            )
            assert bool(result["reason"]) == (i != 32)
        elif 38 <= i <= 42:
            row.update(lane="ios", project="little-herd", runtime="approved")
            other = dict(row, state="running")
            if i == 39:
                other["runtime"] = "other"
            if i == 40:
                other["policy"] = "other"
            if i == 41:
                other["state"] = "failed"
            if i == 42:
                other["host"] = "air"
            assert h["equivalent"](row, other) == (i == 38)
        elif i == 43:
            a = dict(row, state="running")
            b = dict(row, id="b")
            later = dict(row, id="c")
            assert not h["queue_turn"]([a], b, 100)
            a.update(state="passed")
            assert not h["queue_turn"]([a, b], later, 110)
            assert h["queue_turn"]([b, later], b, 112)
            h["expire"]({"b": b}, 701)
            assert b["state"] == "refused"
        elif i == 44:
            original = dict(row, state="failed", resultHash="abc")
            copied = h["outcome"](
                dict(state="shared", sharedWith="one"), {"one": original}
            )
            assert (
                copied["sharedState"] == "failed"
                and copied["sharedResult"]["resultHash"] == "abc"
            )
        elif i in (45, 46, 47):
            air = dict(host="air", seconds=8, n=2, margin=2, reason="", wait=0)
            mini = dict(air, host="mini", seconds=12)
            if i == 47:
                air.update(reason="slot reserve", wait=30)
                mini["seconds"] = 80
            pick, reason = h["choose"]([air, mini], "air", i == 46)
            assert pick["host"] == ("mini" if i == 45 else "air")
            assert bool(reason) == (i == 47)
        elif i == 48:
            row.update(
                lane="workload", state="passed", sent=100, finished=112, estimate=15
            )
            assert not list(h["events"]([row]))
            assert h["report"]([row])["workload"]["estimateError"]["median"] == -3

        elif i == 49:
            row.update(
                state="passed",
                reserved=101,
                sent=102,
                started=103,
                prepared=105,
                slotAcquired=105.1,
                executionStart=109,
                executionEnd=110,
                finished=111,
            )
            h["grade"](row)
            assert (
                row["queue"] == 0.1
                and row["preflight"] == 3.9
                and row["resourceGrade"] == "A"
            )
        elif i in (50, 51):
            source = root / "source"
            source.mkdir()

            def warm():
                return h["herd_verify"](
                    "warm",
                    source,
                    lambda *args: "524288" if i == 51 else "2000",
                    lambda: root / "cache",
                )

            if i == 51:
                reject(warm)
                assert source.exists()
            else:
                assert warm()[1] == h["HERD_PIN"]["sha"] and (root / "cache").is_dir()
        elif i in (52, 53):
            cache = root / "cache"
            cache.mkdir()
            pin = h["manifest"]("workload")
            calls = []

            def fake(base, *args):
                calls.append(args)
                if args[0] == "ls-remote":
                    return pin["sha"] + " refs/heads/main"
                if base == cache and i == 53:
                    return "0" * 40
                return pin["sha"]

            def stage():
                return h["herd_stage"](
                    root / "work", pin, fake, lambda: cache, lambda *_: None
                )

            if i == 53:
                reject(stage)
                assert not any(args[0] == "fetch" for args in calls)
            else:
                assert stage() and any(cache.as_uri() in args for args in calls)


def typed_plan(i):
    # Every test gets its own namespace and store. Stubs cannot change the
    # runner or admission state of a parallel test.
    instance = runpy.run_path(str(Path(__file__).with_name("herd-job")))
    resolve = instance["resolve_check"]
    assert resolve("keypath", "portable", None) == "portable"
    assert resolve("little-herd", "portable", None) == "herd-portable"
    assert resolve("little-herd", "mac-test", None) == resolve("little-herd", "mac", None)
    reject(lambda: resolve("keypath", "mac-suite", None))
    reject(lambda: resolve("little-herd", "simulator", "iOS-unreviewed"))
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        entry = instance["coordinator"]
        entry.__globals__.update(
            ROOT=root,
            manifest=lambda lane: dict(sha="a" * 40, implemented=1),
            placement=lambda *_: dict(host="mini", state="planned"),
            readiness=lambda _: ("", 100, {}),
        )
        if i == 0:
            reject(lambda: entry("plan-set", "portable,arbitrary-command", "mini", "codex", "little-herd"))
            assert not (root / "queue.json").exists()
        else:
            result = entry("plan-set", "portable,mac-test", "mini", "claude", "little-herd")
            linux, mac = result["checks"]
            assert linux["batch"] == mac["batch"] == result["batch"]
            assert (linux["host"], mac["host"]) == ("linux", "mini")
            assert (linux["checkType"], mac["checkType"]) == ("portable", "mac-test")
            assert linux["agent"] == mac["agent"] == "claude"
            assert all(row["state"] == "planned" for row in result["checks"])
            with instance["transaction"](root, "queue") as rows:
                mac = rows[mac["id"]]
                linux = rows[linux["id"]]
                instance["reserve"](rows, mac, 100)
                mac["state"] = "unknown"
                assert instance["queue_turn"](list(rows.values()), linux, 100)
                instance["reserve"](rows, linux, 101)
                reject(lambda: instance["reserve"](rows, dict(state="planned", host="linux"), 102))


def portable_revisions(case):
    instance = runpy.run_path(str(Path(__file__).with_name("herd-job")))
    entry = instance["coordinator"]
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        repo = root / "keypath"
        repo.mkdir()
        env = dict(os.environ, HOME=str(root), GIT_CONFIG_GLOBAL=os.devnull,
                   GIT_CONFIG_NOSYSTEM="1", GIT_TERMINAL_PROMPT="0",
                   GIT_ALLOW_PROTOCOL="file")
        def git(*args):
            return sp.check_output(
                ["git", "-c", "user.name=Test", "-c", "user.email=test@example.invalid",
                 "-C", str(repo), *args], env=env, stderr=sp.DEVNULL, text=True,
            ).strip()

        def commit(name, content):
            file = repo / name
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_text(content)
            git("add", "--", name)
            git("commit", "-qm", "Fixture revision")
            return git("rev-parse", "HEAD")

        git("init", "-q", "-b", "master")
        baseline = commit("Package.resolved", "reviewed dependency")
        pin = dict(sha=baseline, implemented=1, portable="c" * 40)
        calls = []

        def sync(queue, rid, operation):
            assert queue == root / "ledger" and operation == "start"
            row = json.loads((queue / "queue.json").read_text())[rid]
            calls.append(row)
            return row

        g = entry.__globals__
        real_sync = g["sync"]
        g.update(
            ENV=env, ROOT=root / "ledger", ORIGIN=str(repo),
            policy=lambda: pin, portable_worker_blocker=lambda _: None,
            readiness=lambda _: ("", 100, {}), sync=sync,
        )
        path, content = {
            "mac-only": ("Sources/KeyPathRulesCore/ANSIPositionTable+XY.swift", "struct Table {}"),
            "lockfile": ("Package.resolved", "unreviewed dependency"),
            "toolchain": ("Sources/KeyPathRulesCore/rust-toolchain.toml", "[toolchain]"),
            "script": ("Scripts/fleet/portable.py", "unreviewed verifier"),
        }[case]
        sha = commit(path, content)
        if case == "mac-only":
            commit("Sources/KeyPathInstallationWizard/Core/InstallerEngine.swift", "struct Installer {}")
            sha = commit("Tests/KeyPathSnapshotTests/__Snapshots__/Status/Ready.png", "new image")
        plan = entry("plan", "portable", "mini", "codex", "keypath")
        assert plan["sha"] == sha and plan["host"] == "linux"
        if case != "mac-only":
            assert plan["state"] == "blocked"
            assert plan["sourceBlocker"] == (
                {"lockfile": "dependencies-changed", "toolchain": "toolchain-changed",
                 "script": "checks-changed"}[case]
            )
            for action in ("approve", "reserve", "launch"):
                assert entry(action, plan["id"], "mini") == plan
            assert calls == [] and "sent" not in plan and "approvedBy" not in plan
            return

        assert plan["state"] == "planned" and "approvedBy" not in plan
        assert plan["revisionPolicy"] == instance["PORTABLE_REVISION_POLICY"]
        # Advance main before approving. The exact revision the user reviewed wins.
        tip = commit("Sources/KeyPathAppKit/NewView.swift", "struct NewView {}")
        row = entry("approve", plan["id"], "mini")
        assert row["sha"] == sha != tip and row["approvedBy"] == "mini"
        assert calls == [row]
        with tempfile.TemporaryDirectory(dir=root) as temp:
            work = Path(temp)
            main = instance["keypath_main"](work)
            assert main == tip
            policy = instance["request_manifest"](row)
            assert policy["sha"] == sha and policy["baseline"] == baseline
            instance["review_portable_source"](work, baseline, sha, main)
            branch_recipe = instance["BRANCH_RECIPES"]["keypath", "mac-test"]
            assert branch_recipe.changes(work, baseline, sha).code == "inputs-changed"
            reject(lambda: instance["request_manifest"](dict(row, revisionPolicy=1)))
            git("checkout", "--detach", baseline)
            unrelated = commit("README.md", "not on the merged branch")
            # The approved SHA must be fetched from main, not supplied by a caller.
            instance["git"](work, "fetch", "--no-tags", "origin", unrelated)
            reject(lambda: instance["review_portable_source"](work, baseline, unrelated, main))

        # A later operator review must not erase a receipt matched to this check.
        pin["portable"] = "d" * 40
        def finish(action, request):
            assert request["sha"] == sha
            return dict(id=request["id"], sha=sha, policy=request["policy"],
                        lane="portable", generation=request["generation"], exit=0,
                        count=525, state="passed", finished=row["sent"] + 4,
                        resultHash="a" * 64, environment="linux",
                        cache=instance["identity"](["linux", request["policy"], "portable"]))
        result = real_sync(root / "ledger", plan["id"], "status", finish)
        assert result["state"] == "passed" and result["sha"] == sha


def portable_file_types(_):
    baseline, revision = "a" * 40, "b" * 40
    blocker = h["portable_change_blocker"]
    for path in ("Sources/KeyPathWizardCore/Thing.swift",
                 "Tests/KeyPathSnapshotTests/__Snapshots__/Status/Ready.png"):
        for source, dest in [("100644", "120000"), ("100644", "100755"), ("000000", "160000")]:
            # A familiar-looking source filename cannot hide a link, gitlink or executable.
            def read(*args, **kwargs):
                return f":{source} {dest} a b M\0{path}\0"
            assert blocker(Path("/unused"), baseline, revision, read).code == "inputs-changed"
    for path in ("Tests/KeyPathSnapshotTests/Resources/Ready.png", "Sources/Resources/Runner.py",
                 "Tests/.gitattributes", ".cargo/config.toml"):
        def read(*args, **kwargs):
            return f":100644 100644 a b M\0{path}\0"
        assert blocker(Path("/unused"), baseline, revision, read).code == "inputs-changed"


def portable_worker_versions(_):
    instance = runpy.run_path(str(Path(__file__).with_name("herd-job")))
    worker = instance["portable_worker_blocker"]
    pin = {"baselinePolicy": "reviewed"}
    reply = dict(pin, revisionPolicy=1)
    worker.__globals__["rpc"] = lambda *args, **kwargs: reply
    assert worker(pin).code == "worker-outdated"
    reply["revisionPolicy"] = instance["PORTABLE_REVISION_POLICY"]
    assert worker(pin) is None
    reply["baselinePolicy"] = "different"
    assert worker(pin).code == "worker-review-mismatch"


def linux_request(case):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        def instance(role):
            h = runpy.run_path(str(Path(__file__).with_name("herd-job")))
            conf = root / role / "config"
            conf.mkdir(parents=True)
            h["coordinator"].__globals__.update(ROOT=conf.parent / "state", CONF=conf)
            return h, conf

        linux, _ = instance("linux")
        mini, config = instance("mini")
        project = "little-herd" if case == "herd-approved" else "keypath"
        agent = "codex" if project == "little-herd" else "claude"
        origin = linux["branch_recipe"](dict(project=project, checkType="mac-test")).origin
        request = dict(id="e" * 32, project=project, checkType="mac-test",
                       branch="pilot/swift-test", sha="c" * 40, agent=agent)
        launched = []
        calls = []
        linux_root = root / "linux" / "state"
        mini_root = root / "mini" / "state"
        ref = "refs/heads/" + request["branch"]
        def read(work, *args, **kwargs):
            assert work == root / "checkout"
            result = {
                ("remote", "get-url", "origin"): origin,
                ("status", "--porcelain", "--ignore-submodules=none"): " M Swift.swift" if case == "dirty" else "",
                ("branch", "--show-current"): request["branch"],
                ("rev-parse", "HEAD"): request["sha"],
                ("ls-remote", origin, ref): (
                    "d" * 40 if case == "unpushed" else request["sha"]
                ) + "\t" + ref,
            }
            return result[args]

        linux["submit_branch"].__globals__["git"] = read
        submit = linux["submit_branch"]
        if case in ("dirty", "unpushed"):
            reject(lambda: submit(project, "mac-test", agent, root / "checkout"))
            assert not linux["branch_inbox"]({"action": "pull"})
            return

        first = submit(project, "mac-test", agent, root / "checkout")
        rid = request["id"] = first["id"]
        assert first == submit(project, "mac-test", agent, root / "checkout")
        assert first["state"] == "submitted"
        reject(lambda: mini["validate_submission"](dict(request, argv=["sh"])))
        reject(lambda: mini["validate_submission"](dict(request, branch="pilot/../payload")))
        reject(lambda: mini["validate_submission"](dict(request, project="any-repository")))

        pin = dict(sha="a" * 40, implemented=1)
        availability = ["CI reserve"]
        def source(item):
            assert item == request
            if case == "unapproved":
                return None, mini["PortableSourceBlock"]("branch-unapproved", "Branch needs review")
            return mini["branch_manifest"](pin, item["sha"], 2, item), None

        def exchange(host, endpoint, message, timeout):
            assert host == "linux-watchdog" and endpoint == "inbox"
            calls.append(message["action"])
            return linux["branch_inbox"](message)

        def start(path, job_id, operation):
            assert path == mini_root and job_id == rid and operation == "start"
            row = json.loads((mini_root / "queue.json").read_text())[rid]
            launched.append(row)
            return row

        mini["coordinator"].__globals__.update(
            manifest=lambda _: pin, rpc=exchange, plan_branch_source=source,
            readiness=lambda _: (availability[0], 100, {}), sync=start,
        )
        assert mini["collect_requests"]() == {"enabled": False, "imported": 0}
        assert calls == []
        (config / "linux-requests.json").write_text(json.dumps({project: ["pilot/"]}))
        assert mini["collect_requests"]()["imported"] == 1
        assert not launched
        stored = json.loads((mini_root / "queue.json").read_text())[rid]
        assert (stored["owner"], stored["host"], stored["agent"]) == ("linux", "mini", agent)
        assert stored["state"] == "blocked" and stored["sha"] == request["sha"]
        with linux["transaction"](linux_root, "inbox") as inbox:
            assert inbox[rid]["result"]["state"] == "blocked"
        if case == "unapproved":
            assert stored["sourceBlocker"] == "branch-unapproved"
            assert mini["coordinator"]("approve", rid, "mini") == stored
            assert not launched and not linux["branch_inbox"]({"action": "pull"})
            return

        availability[0] = ""
        assert mini["collect_requests"]()["imported"] == 0
        with linux["transaction"](linux_root, "inbox") as inbox:
            assert inbox[rid]["result"]["state"] == "planned"
        if case == "policy-moved":
            (config / "linux-requests.json").write_text(json.dumps({project: ["herd/"]}))
            assert mini["coordinator"]("approve", rid, "mini")["state"] == "refused"
            assert not launched
            return
        approved = mini["coordinator"]("approve", rid, "mini")
        assert (approved["owner"], approved["approvedBy"], approved["sha"]) == ("linux", "mini", request["sha"])
        assert len(launched) == 1 and approved["state"] == "starting"
        if project == "little-herd":
            assert approved["lane"] == "workload"
            assert mini["request_manifest"](approved)["sha"] == request["sha"]
            reject(lambda: mini["request_manifest"](dict(approved, host="air")))


def little_herd_branch_source(case):
    instance = runpy.run_path(str(Path(__file__).with_name("herd-job")))
    g = instance["request_manifest"].__globals__
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        repo = root / "fixture"
        repo.mkdir()
        env = dict(os.environ, HOME=str(root), GIT_CONFIG_GLOBAL=os.devnull,
                   GIT_CONFIG_NOSYSTEM="1", GIT_TERMINAL_PROMPT="0", GIT_ALLOW_PROTOCOL="file")
        g.update(ENV=env, HERD_ORIGIN=str(repo))
        recipe = g["BRANCH_RECIPES"]["little-herd", "mac-test"]
        g["BRANCH_RECIPES"]["little-herd", "mac-test"] = recipe._replace(origin=str(repo))

        def git(*args):
            return instance["git"](repo, "-c", "user.name=Test", "-c",
                                   "user.email=test@example.invalid", *args)

        def commit(name, content):
            path = repo / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content)
            git("add", "--", name)
            git("commit", "-qm", "Fixture revision")
            return git("rev-parse", "HEAD")

        git("init", "-qb", "main")
        lock = instance["HERD_LOCK"]
        baseline = commit(lock, "reviewed dependency")
        g["HERD_PIN"] = dict(sha=baseline, implemented=1, lock=git("hash-object", lock), verifier=1)
        conf = root / "config"
        conf.mkdir()
        (conf / "linux-requests.json").write_text('{"little-herd":["herd/little-herd/"]}')
        g["CONF"] = conf
        branch = "herd/little-herd/workload"
        git("checkout", "-qb", branch)
        path, body = {
            "swift": ("LittleHerd/Workload.swift", "struct Fixture {}"),
            "lockfile": (lock, "unreviewed dependency"),
            "project": ("project.yml", "unreviewed build input"),
        }[case]
        sha = commit(path, body)
        request = dict(id="a" * 32, project="little-herd", checkType="mac-test",
                       agent="codex", branch=branch, sha=sha)
        pin, blocker = instance["plan_branch_source"](request)
        if case != "swift":
            assert not pin
            assert blocker.code == ("dependencies-changed" if case == "lockfile" else "checks-changed")
            return

        assert blocker is None and pin["sha"] == sha
        tip = commit("LittleHerd/New.swift", "struct New {}")
        assert instance["plan_branch_source"](request)[1].code == "branch-unavailable"
        work = root / "job"
        assert instance["herd_stage"](work, pin) is False
        assert instance["git"](work, "rev-parse", "HEAD") == sha != tip
        command = instance["herd_command"]("workload", work)
        assert "-only-testing:LittleHerdTests/HerdWorkloadTests" in command
        assert "CODE_SIGNING_ALLOWED=NO" in command

        # A rewritten branch no longer vouches for the submitted commit.
        git("reset", "--hard", baseline)
        reject(lambda: instance["herd_stage"](root / "rewritten", pin))


def portable_result(failing):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        calls = []

        def run(args, **kwargs):
            assert kwargs["cwd"] == root
            assert args[:2] == ["/usr/bin/python3", "-IB"]
            calls.append(Path(args[-1]).name)
            return 1 if failing and len(calls) == 2 else 0

        log = root / "result"
        with log.open("wb") as output:
            assert h["portable_suite"](root, output, run) == int(failing)
        if failing:
            assert calls == ["test_herd.py", "test_jobs.py"]
            reject(lambda: h["verify_portable_suite"](log.read_bytes()))
        else:
            assert h["verify_portable_suite"](log.read_bytes()) == 7
            reject(lambda: h["verify_portable_suite"](
                b'{"portableSuites": ["herd", "jobs", "live"]}'
            ))


def connection(endpoint):
    seen = []

    def run(args, **_):
        seen.extend(args)
        return sp.CompletedProcess(args, 0, "{}", "")

    h["rpc"]("linux-watchdog", endpoint, {}, run=run)
    shared = runpy.run_path(str(Path(__file__).with_name("herd")))["shared_connection"]()
    if endpoint == "inbox":
        assert all(option in seen for option in shared)
    else:
        assert "-oControlPath=none" in seen and "-oControlMaster=auto" not in seen


if __name__ == "__main__":
    cases = [(test, i) for i in range(54)]
    cases += [(typed_plan, i) for i in range(2)]
    cases += [(portable_result, failing) for failing in (False, True)]
    cases += [(portable_revisions, case) for case in ("mac-only", "lockfile", "toolchain", "script")]
    cases += [(portable_file_types, None), (portable_worker_versions, None)]
    cases += [(linux_request, case) for case in ("dirty", "unpushed", "unapproved", "policy-moved", "approved", "herd-approved")]
    cases += [(little_herd_branch_source, case) for case in ("swift", "lockfile", "project")]
    cases += [(connection, endpoint) for endpoint in ("inbox", "worker", "client")]
    random.shuffle(cases)
    with cf.ThreadPoolExecutor(6) as pool:
        list(pool.map(lambda case: case[0](case[1]), cases))
    print(len(cases), "job checks passed")
