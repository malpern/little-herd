"""Isolated leases, clocks and simulated command responses. Run directly."""
import concurrent.futures
import fcntl
import random
import runpy
import tempfile
import uuid
from pathlib import Path

sim = runpy.run_path(str(Path(__file__).with_name("herd-sim")))
RUNTIME = "com.apple.CoreSimulator.SimRuntime.iOS-27-3"
PHONE = "com.apple.CoreSimulator.SimDeviceType.iPhone-18-Pro"


class Fleet:
    def __init__(self):
        self.blocked = {}
        self.devices = {"mini": [], "air": []}
        self.lost = False

    def reasons(self, request):
        return {host: self.blocked.get(host, []) for host in self.devices}

    def free(self, host):
        return not self.blocked.get(host)

    def retire(self, item):
        return sim["retire_local"](self, item, self.home)

    def call(self, host, *args):
        devices = self.devices[host]
        if args == ("list", "runtimes", "-j"):
            return {"runtimes": [dict(identifier=RUNTIME, version="27.3", buildversion="24C64",
                                      platform="iOS", isAvailable=True, supportedDeviceTypes=[
                                          dict(identifier=PHONE, name="iPhone 18 Pro")])]}
        if args == ("list", "devices", "-j"):
            return {"devices": {RUNTIME: devices}}
        if args[0] == "create":
            assert args[2:] == (PHONE, RUNTIME)
            udid = str(uuid.uuid4()).upper()
            devices.append(dict(udid=udid, name=args[1], deviceTypeIdentifier=PHONE,
                                isAvailable=True, state="Shutdown"))
            if self.lost:
                raise TimeoutError()
            return udid
        assert args[0] == "delete" and len(args) == 2
        devices.remove(next(d for d in devices if d["udid"] == args[1]))


def scenario(case):
    with tempfile.TemporaryDirectory() as tmp:
        fleet = Fleet()
        fleet.home = Path(tmp)
        local = fleet.home / ".local/state/build-slot/simulators"
        shared = fleet.home / ".config/build-slot/simulator-lock"
        for path in (local, shared):
            path.parent.mkdir(parents=True)
            path.touch()
        def act(key="a", verb="acquire", now=100, **kw):
            return sim["manage"](Path(tmp), fleet, dict(task=key * 64, action=verb,
                                 runtime="iOS-27.3@24C64", device="iPhone 18 Pro", **kw), now)
        if case == "race":
            with concurrent.futures.ThreadPoolExecutor(6) as pool:
                leases = list(pool.map(lambda _: act(), range(8)))
            assert len({v["udid"] for v in leases}) == 1
            assert act("b")["host"] == "air"
            assert act("c")["state"] == "wait"
            assert act("c", now=500)["host"] == "mini"
            assert len(fleet.devices["mini"]) == 2
        if case == "sticky":
            fleet.blocked["mini"] = ["busy"]
            lease = act()
            assert lease["host"] == "air"
            fleet.blocked = {"air": ["offline"]}
            assert act()["state"] == "wait" and act()["alternative"] == "mini"
            fleet.blocked = {}
            assert act()["udid"] == lease["udid"]
            assert act(local="mini")["state"] == "wait"
        if case == "release":
            lease = act()
            device = fleet.devices["mini"][0]
            original = device.copy()
            for path in (local, shared):
                with path.open("rb") as busy:
                    fcntl.flock(busy, fcntl.LOCK_EX)
                    assert act(verb="release", lease=lease["lease"])["state"] == "wait"
                    assert len(fleet.devices["mini"]) == 1
            release = lambda: act(verb="release", lease=lease["lease"])
            for attr, value in [("state", "Booted"), ("name", "Personal"),
                                ("udid", str(uuid.uuid4()).upper())]:
                device[attr] = value
                assert release()["state"] == "wait"
                assert len(fleet.devices["mini"]) == 1
                device.update(original)
            fleet.blocked["mini"] = ["busy"]
            assert release()["state"] == "wait"
            fleet.blocked = {}
            assert release()["state"] == "released"
            assert not fleet.devices["mini"]
            assert act()["udid"] != lease["udid"]
            assert release()["state"] == "wait"
            assert fleet.devices["mini"]
        if case == "lost":
            fleet.lost = True
            try:
                act(owner="one")
                assert False
            except TimeoutError:
                pass
            assert act(owner="two")["state"] == "wait"
            assert act(owner="one")["udid"] == fleet.devices["mini"][0]["udid"]
            assert len(fleet.devices["mini"]) == 1
        if case == "owner":
            assert sim["default_key"]("one", "layout") != sim["default_key"]("one", "render")
            current = act(owner="one", underway="layout")
            assert current["attached"] == 100 and current["underway"] == "layout"
            assert act(owner="two")["state"] == "wait"
            for action in ("status", "release", "forget"):
                assert act(verb=action, owner="one", underway="other", lease=current["lease"])["state"] == "wait"
            assert act(owner="one", underway="other")["state"] == "wait"
            assert act(owner="one", now=150)["attached"] == 150
        if case == "renew":
            old, current = act(), act()
            assert old["udid"] == current["udid"]
            assert act(verb="release", lease=old["lease"])["state"] == "wait"
            assert act(verb="forget", lease=old["lease"])["state"] == "wait"
        if case == "forget":
            original = act()
            assert act(verb="forget", lease="bad")["state"] == "wait"
            assert act(verb="forget", lease=original["lease"])["state"] == "forgotten"
            assert act(verb="status")["state"] == "unassigned"
            assert len(fleet.devices["mini"]) == 1
        if case == "capacity":
            free = "build-slot: 3 slots on this machine\n  slot 1: free\n  simulators: free"
            assert sim["available"](free)
            assert not sim["available"](free.replace("simulators: free", "simulators: busy on another account"))
            assert not sim["available"](free.replace("slot 1: free", "slot 1: pid 2"))
            assert not sim["available"]("")
            assert act(local="air")["host"] == "air"


if __name__ == "__main__":
    cases = ["race", "sticky", "release", "lost", "forget", "renew", "owner", "capacity"]
    random.shuffle(cases)
    with concurrent.futures.ThreadPoolExecutor() as pool:
        list(pool.map(scenario, cases))
    print("Task simulator checks passed")
