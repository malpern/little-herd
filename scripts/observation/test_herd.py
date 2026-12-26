"""Run directly. All checks use isolated state, synthetic clocks and fake processes."""

import concurrent.futures
import random
import runpy
import subprocess
import tempfile
from pathlib import Path

h = runpy.run_path(str(Path(__file__).with_name("herd")))


def check(i):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        row = dict.fromkeys(h["FIELDS"], 0)
        row.update(
            pressure=1, at=100, idlePct=70, slots=3, freeGiB=80, total=500, idle=200
        )
        row["tools"] = dict(
            at=99,
            wrapper=True,
            xcode="27C47",
            sdk="27.3",
            swift="6.4.4",
            rust="1.89.0",
            runtimes=["iOS-27.3@24C64"],
        )
        rows = {k: dict(row) for k in h["ROLES"]}

        def pick(lane="full", now=100):
            return h["plan"](rows, lane, now)["inspectNext"]

        if i == 0:
            assert (
                pick() == "mini"
                and pick("focused") == "air"
                and pick("portable") == "linux"
            )
        elif i == 1:
            rows["air"]["pressure"] = 2
            assert pick("focused") == "mini"
        elif i == 2:
            assert pick(now=191) == pick(now=99) == "wait"
        elif i == 3:
            rows["mini"]["runners"] = 2
            assert pick() == "air"
        elif i == 4:
            rows["mini"].update(guests=1, runners=1)
            assert pick() == "air"
        elif i == 5:
            rows["mini"]["simulators"] = 3
            assert (
                h["plan"](rows, "simulator", 100, {"runtime": "iOS-27.3"})[
                    "inspectNext"
                ]
                == "air"
            )
        elif i == 6:
            rows["mini"]["swapMiB"] = 130
            rows["air"]["busy"] = 3
            assert pick() == "wait"
        elif i == 7:

            def offline(*args):
                raise subprocess.TimeoutExpired("fake", 6)

            rows["linux"] = h["observe"]("linux", {"linux": "host"}, request=offline)
            assert pick("portable") == "wait" and pick() == "mini"
        elif i == 8:
            assert h["observe"]("air", {"air": "host"}, request=lambda *_: "{}") == {
                "error": "invalid"
            }
        elif i == 9:
            old = dict(row, at=70, total=300, idle=50)
            assert h["interval"](row, old)["idlePct"] == 75
            assert (
                h["interval"](dict(row, idlePct=None, total=1), old)["idlePct"] is None
            )
        elif i == 10:
            obj = h["snapshot"](rows, 100)
            h["save"](root, obj)
            assert h["decode"]((root / "latest.json").read_text()) == obj
            h["history"](root, obj)
            h["history"](root, obj)
            assert h["report"](root, 110)["samples"] == 1
        elif i == 11:
            assert (
                h["families"]("3 /a/Runner.Worker\n12 /x/clang\n0 SimulatorTrampoline")[
                    "runners"
                ]
                == 1
            )
        elif i == 12:
            for key, value in [
                ("args", "private"),
                ("at", float("nan")),
                ("idlePct", 101),
            ]:
                try:
                    h["validate"](dict(row, **{key: value}))
                except ValueError:
                    continue
                raise AssertionError(key)
        elif i == 13:
            assert h["slots"](root, 9) == (3, 0)
            assert not list(root.iterdir())
        elif i == 14:
            rows["mini"]["load"] = 2
            rows["air"]["freeGiB"] = 2
            assert pick() == "wait"
        elif i == 15:
            rows["air"]["idlePct"] = None
            rows["mini"]["idlePct"] = 3
            assert pick() == "wait"

        elif i == 16:
            assert pick("simulator") == "wait"
        elif i == 17:
            assert (
                h["plan"](rows, "simulator", 100, {"runtime": "iOS-27.3@24C65"})[
                    "inspectNext"
                ]
                == "wait"
            )
        elif i == 18:
            rows["air"]["tools"] = dict(row["tools"], rust="1.99.1")
            assert (
                h["plan"](rows, "full", 100, {"rust": "1.99.1"})["inspectNext"] == "air"
            )
        elif i == 19:
            rows["mini"].pop("tools")
            rows["air"]["tools"] = dict(row["tools"], at=101)
            assert pick() == "wait"
        elif i == 20:
            assert (
                h["plan"](rows, "full", 100, {"sdk": "26.0"})["inspectNext"] == "wait"
            )
        elif i == 21:
            try:
                h["check_tools"](dict(row["tools"], runtimes=["private"]))
            except ValueError:
                return
            raise AssertionError("invalid runtime accepted")
        elif i == 22:
            obj = h["snapshot"](rows, 100)
            h["history"](root, obj)
            h["history"](root, h["snapshot"](rows, 100 + 86400 * 8))
            assert h["report"](root, 100 + 86400 * 8)["samples"] == 1

        elif i == 23:
            assert h["refresh_due"](row, 90000, 0)
            assert not h["refresh_due"](row, 90000, 89999)
            assert not h["refresh_due"](dict(row, pressure=2), 90000, 0)
        elif i == 24:
            obj = h["snapshot"](rows, 100)
            obj["plans"]["focused"]["inspectNext"] = "wait"
            h["history"](root, obj)
            assert h["report"](root, 120)["recommendations"]["focused"]["wait"] == 1

        elif i == 25:
            data = h["families"](
                "3.5 /dir/SimulatorTrampoline\n2.5 /dir/launchd_sim\n1.0 /private/path"
            )
            assert data["familyCpu"]["simulators"] == 6 and "private" not in str(data)
        elif i == 26:
            try:
                h["validate"](dict(row, familyCpu={"agent": "secret"}))
            except ValueError:
                return
            raise AssertionError("unexpected process field")

        elif i >= 27:
            spec = dict(
                id="example",
                root=str(root),
                lanes=["full"],
                requires={"rust": "1.96.0", "cargo": "1.96.0"},
            )
            for r in rows.values():
                r["tools"] = dict(
                    row["tools"], projects={"example": dict(spec["requires"])}
                )

            def selected():
                return h["plan"](rows, "full", 100, {"rust": "1.96.0"}, spec)[
                    "inspectNext"
                ]

            tools = rows["mini"]["tools"]
            if i == 27:
                assert selected() == "mini"
                tools["projects"]["example"]["rust"] = "1.99.1"
                assert selected() == "air"
                assert h["comparison"](rows, spec, 100, {})[0]["action"]
            elif i == 28:
                tools["projects"]["example"] = {}
                assert selected() == "air"
                del rows["air"]["tools"]["projects"]
                assert selected() == "wait"
            elif i == 29:
                tools["at"] = -1900
                assert selected() == "air"
            elif i == 30:
                obj = h["snapshot"](rows, 100)
                assert "projects" not in h["mirror"](obj, "linux")
                assert h["decode"](h["mirror"](obj, "air")) == obj
            elif i == 31:
                tools["projects"]["example"]["rust"] = "/private/path"
                try:
                    h["validate"](rows["mini"])
                except ValueError:
                    return
                raise AssertionError("unfiltered tool output")
            elif i == 32:
                (root / ".git").mkdir()
                (root / "sub").mkdir()
                spec["rustDirs"] = ["sub"]
                assert (
                    h["project_versions"](
                        spec, lambda cwd, key: "1.96.0" if cwd == root else "1.95.0"
                    )["rust"]
                    is None
                )
            elif i == 33:
                assert (
                    h["plan"](rows, "portable", 100, {}, spec)["inspectNext"] == "wait"
                )
                assert h["comparison"](rows, spec, 100, {})[0]["values"] == {
                    "mini": "1.96.0",
                    "air": "1.96.0",
                }
            elif i == 34:

                def fake(cmd, **options):
                    assert options["cwd"] == root
                    return "rustc 1.96.0 (abc)"

                assert h["probe_version"](root, "rust", fake) == "1.96.0"

            elif i == 35:
                rows["air"]["tools"]["runtimes"] = []
                spec.update(lanes=["simulator"], platform="iOS")
                needs = {"runtime": "iOS-27.3@24C64"}
                assert not h["comparison"](rows, spec, 100, needs)[-1]["action"]
                assert (
                    h["plan"](rows, "simulator", 100, needs, spec)["inspectNext"]
                    == "mini"
                )
                rows["mini"]["pressure"] = 2
                assert (
                    h["plan"](rows, "simulator", 100, needs, spec)["inspectNext"]
                    == "wait"
                )
            elif i == 36:
                tools["projects"]["example"]["rust"] = None
                assert not h["comparison"](rows, spec, 100, {})[0]["action"]
                assert selected() == "air"

            elif i == 37:
                tools["runtimes"] = ["iOS-27.3@24C65"]
                assert h["fleet_comparison"](rows, 100)[-1]["action"]
                tools["runtimes"].append("iOS-27.3@24C64")
                assert not h["fleet_comparison"](rows, 100)[-1]["action"]
                rows["air"]["tools"]["runtimes"] = []
                assert not h["fleet_comparison"](rows, 100)[-1]["action"]
            elif i == 38:
                spec["requires"]["rust"] = None
                tools["projects"]["example"]["rust"] = "1.95.0"
                assert h["plan"](rows, "full", 100, {}, spec)["inspectNext"] == "wait"
                assert selected() == "air"
            elif i == 39:
                spec.update(lanes=["simulator"], platform="tvOS")
                assert (
                    h["plan"](rows, "simulator", 100, {"runtime": "iOS-27.3"}, spec)[
                        "inspectNext"
                    ]
                    == "wait"
                )
            elif i == 40:
                tools["projects"]["example"]["rust"] = "1.95.0"
                rows["air"]["tools"]["projects"]["example"]["rust"] = "1.95.0"
                assert selected() == "wait"
                assert h["comparison"](rows, spec, 100, {})[0]["action"]



def ci_checks(case):
    sha = "a" * 40
    alternate = "b" * 40
    repository = "malpern-labs/KeyPath"

    def workflow(number, status, conclusion=None, head=sha):
        return dict(id=number, run_attempt=2, head_sha=head, head_branch="feature/watch",
                    name="KeyPath\nCI", status=status, conclusion=conclusion,
                    updated_at="2026-12-21T12:05:00Z", html_url="https://example.net")

    def read(path):
        if path.startswith("repos/malpern/little-herd/"):
            raise subprocess.TimeoutExpired("fake", 7)
        if "/jobs?" in path:
            assert path.startswith(f"repos/{repository}/actions/runs/1/attempts/2/jobs?")
            if case == "job unavailable":
                raise OSError("fake")
            return {"jobs": [
                {"id": 4, "name": "Different job", "status": "queued"},
                {"id": 5, "name": "Build and test", "status": "in_progress"},
            ]}
        suffix = f"&head_sha={sha}" if case == "exact revision" else ""
        assert path == f"repos/{repository}/actions/runs?per_page=30" + suffix
        return {"workflow_runs": [
            workflow(1, "in_progress"),
            workflow(2, "queued", head=alternate),
            workflow(3, "completed", "success"),
        ]}

    projects = ["keypath"] if case == "exact revision" else ["keypath", "little-herd"]
    feed = h["ci_snapshot"](projects, sha if case == "exact revision" else None,
                            read=read, clock=lambda: 100)
    assert feed["at"] == 100
    project = feed["projects"][0]
    assert project["available"] and project["running"] == 1
    assert project["queued"] == (0 if case == "exact revision" else 1)
    first, *others = project["runs"]
    assert first["name"] == "KeyPath CI"
    assert first["url"] == f"https://github.com/{repository}/actions/runs/1/attempts/2"
    assert others[-1]["conclusion"] == "success"
    if case == "job unavailable":
        assert "job" not in first
    else:
        assert first["job"] == {"name": "Build and test",
                                "url": f"https://github.com/{repository}/actions/runs/1/job/5"}
    if case == "exact revision":
        assert all(run["sha"] == sha for run in project["runs"])
    else:
        assert not feed["projects"][1]["available"]



def portable_policy(project):
    rows = {host: {"error": "unreachable"} for host in h["ROLES"]}
    linux = dict.fromkeys(h["FIELDS"], 0)
    linux.update(at=100, pressure=1, idlePct=80, freeGiB=100,
                 tools={"at": 100, "rust": "1.100.1", "projects": {}})
    rows["linux"] = linux
    spec = dict(id=project, lanes=["full"], requires={"swift": "6.4.4"})

    def decision(now=100, needs=None):
        return h["plan"](rows, "portable", now, needs, spec)

    assert decision()["inspectNext"] == "linux"
    assert decision()["checkType"] == "portable"
    assert decision(191)["inspectNext"] == "wait"
    linux["freeGiB"] = 25
    assert decision()["reasons"]["linux"] == ["disk reserve"]
    linux["freeGiB"] = 100
    linux["tools"]["rust"] = None
    if project == "keypath":
        assert decision()["reasons"]["linux"] == ["requires rust 1.100.1"]
        assert decision(needs={"rust": "1.96.0"})["inspectNext"] == "wait"
    else:
        assert decision()["inspectNext"] == "linux"
    rows["linux"] = {"error": "unreachable"}
    assert decision()["inspectNext"] == "wait"


def connections(case):
    with tempfile.TemporaryDirectory(dir="/tmp") as tmp:
        home = Path(tmp)
        shared = h["shared_connection"]
        if case == "no folder":
            assert shared(home) == ["-oControlPath=none"]
        elif case == "long path":
            home = home / ("x" * 60)
            (home / ".ssh").mkdir(parents=True)
            assert shared(home) == ["-oControlPath=none"]
        elif case == "shared":
            (home / ".ssh").mkdir()
            options = shared(home)
            assert "-oControlMaster=auto" in options and "-oControlPersist=120" in options
            assert f"-oControlPath={home}/.ssh/lhj-%C" in options
        else:
            seen = []
            h["remote"]("host", "sample", run=lambda args, **_: seen.extend(args) or "{}")
            assert all(option in seen for option in h["shared_connection"]())
            assert seen[-2:] == ["host", "~/.local/bin/herd sample"]


if __name__ == "__main__":
    cases = list(range(41))
    random.shuffle(cases)
    with concurrent.futures.ThreadPoolExecutor(6) as executor:
        list(executor.map(check, cases))
        ci_cases = ["exact revision", "job unavailable", "partial outage"]
        random.shuffle(ci_cases)
        list(executor.map(ci_checks, ci_cases))
        projects = ["keypath", "little-herd"]
        random.shuffle(projects)
        list(executor.map(portable_policy, projects))
        shared = ["no folder", "long path", "shared", "remote"]
        random.shuffle(shared)
        list(executor.map(connections, shared))
    print(len(cases) + len(ci_cases) + len(projects) + len(shared), "observation checks passed")
