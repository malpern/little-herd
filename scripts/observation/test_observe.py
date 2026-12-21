"""End-to-end synthetic hook events. No provider, machine settings or SSH."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import json, random, runpy, tempfile

h = runpy.run_path(str(Path(__file__).with_name("herd-handoff")))


def check(provider):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        air, mini = root/"air", root/"mini"
        settings = root/"hooks.json"
        unrelated = {"hooks":{"PostToolUse":[{"matcher":"Read","hooks":[]}]}}
        settings.write_text(json.dumps(unrelated))
        for action in ("enable","status","disable"):
            assert h["configure"](settings, air, provider, action, True) == (action != "disable")
        assert json.loads(settings.read_text()) == unrelated
        cwd = str(root/"PRIVATE")
        profiles = {"little-herd":dict(root=cwd, lanes=["full"]),
                    "keypath":dict(root=str(root/"other"),lanes=["full"])}
        payload = dict(session_id="PRIVATE-session", cwd=cwd, hook_event_name="UserPromptSubmit")
        if provider == "codex":
            payload["turn_id"] = "PRIVATE-turn"
        h["guidance"](payload,100,provider,air,profiles,{},lambda *args: {"inspectNext":"mini"})
        def event(name, at, command="swift test --filter PRIVATE", token="1", **kw):
            data = dict(payload,hook_event_name=name,tool_name="Bash",tool_use_id=token,
                        tool_input=dict(command=command))
            data.update(kw)
            h["observe"](air,provider,data,"air",profiles,at)
        def feed():
            events = h["live"]("air",1500,False,lambda role:h["local_events"](mini,role,1500),lambda:[],air)["events"]
            assert "PRIVATE" not in json.dumps(events)
            events = [e for e in events if e["choice"] != "build"]
            assert len(events)==1
            return events[0]
        pre, post = "PreToolUse","PostToolUse"
        for bad in ("echo swift test","ssh mini swift test","swift test | cat","swift test --help"):
            event(pre,101,bad)
        event(pre,101,session_id="other")
        event(pre,101,cwd=str(root/"other"))
        event(pre,1400)
        assert "observation" not in feed()
        command = f"ssh malpern@mini 'cd {cwd} && build-slot swift test'"
        event(pre,102,command)
        event(post,111,session_id="other")
        assert feed()["observation"]=="attempt"
        assert "consistent" not in feed()
        def receipt(key):
            for phase, at in (("start",104),("end",111)):
                h["slot_receipt"](mini,profiles,dict(id=key*32,directory=cwd,operation="swift-test",
                                                    phase=phase,remote=True,ok=True),at)
        receipt("a")
        assert feed()["consistent"] and feed()["observation"]=="corroborated"
        event(post,112)
        assert feed()["consistent"]
        event(pre,113,token="2")
        event(post,114,token="2",tool_response={"stdout":"PRIVATE"})
        assert feed()["observation"]=="mixed"
        receipt("b")
        assert feed()["observation"]=="local" and not feed()["consistent"]
        event(pre,115,token="3")
        event("PostToolUseFailure",116,token="3")
        assert feed()["at"]==114
        assert b"PRIVATE" not in (air/"suggestions.sqlite").read_bytes()


cases = ["codex","claude"] * 3
random.shuffle(cases)
with ThreadPoolExecutor(4) as pool:
    list(pool.map(check,cases))
print("Observation scenarios passed")
