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


if __name__ == "__main__":
    cases = list(range(27))
    random.shuffle(cases)
    with concurrent.futures.ThreadPoolExecutor(6) as executor:
        list(executor.map(check, cases))
    print(len(cases), "observation checks passed")
