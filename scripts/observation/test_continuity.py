"""No external processes or real accounts. Each case has an independent home and broker."""
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from pathlib import Path
import json
import random
import runpy
import tempfile
import time
import uuid


def uid():
    return str(uuid.uuid4())


def reject(call):
    try:
        call()
    except Exception as error:
        assert type(error).__name__ == "Refusal"
        return
    raise AssertionError("expected refusal")


def check(case):
    h = runpy.run_path(str(Path(__file__).with_name("herd-isolated")))["start_chat"].__globals__
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp).resolve()
        h["vault"] = root
        who = dict(claude=("user", uid(), "personal"), codex=("user", uid()))
        source = case.split("-")[0]
        target = "codex" if source == "claude" else "claude"
        sid = source + ":" + uid()
        now = int(time.time())
        stamp = datetime.fromtimestamp(now, timezone.utc).isoformat()
        plan = dict(project="Example", destination=target, excerpts=["Request\nKeep factor 137", "Response\nNot selected"])
        if case.endswith("-chat"):
            created = dict(ticket=uid(), session=sid, indices=[0])
            chat = h["start_chat"](created, plan, who, "I will keep that factor.")
            assert "Not selected" not in str(chat)
            assert chat["info"]["provider"] == target
            reject(lambda: h["start_chat"](created, plan, who, "Duplicate"))
            request = dict(id=uid(), action="respond", session=sid, ticket=created["ticket"],
                           offer=chat["info"]["revision"], note="What factor?")
            calls = []
            def invoke(agent, prompt, deadline):
                assert agent == target and "137" in prompt and "Not selected" not in prompt
                calls.append(agent)
                return "137"
            def run(r, accounts=who):
                return h["continue_chat"](r, accounts, invoke, time.time()+30)
            reject(lambda: run(request, dict(who, codex=("user", uid()))))
            reject(lambda: run(dict(request, session=source+":"+uid())))
            reject(lambda: run(dict(request, note='password = "fake"')))
            assert run(request)["chat"]["messages"][-1] == "137"
            reject(lambda: run(dict(request, id=uid())))
            assert len(calls) == 1
            info, = run(dict(action="conversations"))["conversations"]
            assert info["id"] == created["ticket"]
            assert run(dict(request, action="open"))["chat"]["messages"][-1] == "137"
            retry=dict(request,id=uid(),offer=info["revision"])
            def stopped(*_):
                raise TimeoutError()
            try:
                h["continue_chat"](retry, who, stopped, time.time()+30)
            except TimeoutError:
                pass
            assert run(dict(retry, action="open"))["chat"]["pending"]
            reject(lambda: run(retry))
            fixed=run(dict(retry, action="recover"))["chat"]
            assert not fixed["pending"] and fixed["messages"][-1]=="137"
            reject(lambda: run(retry))
            assert len(calls)==1
            return
        folder = root/"previews"
        row = dict(id=sid, state="active", helpers=0, updatedAt=stamp, workingDirectory=str(root))
        calls = []
        def preview(*args, **kwargs):
            calls.append(True)
            return plan, "stamp"
        h["proposal"] = preview
        def assess(left, other=65, reset=now+7200, items=None):
            windows = {source:[("short", 20, now+600, None), ("weekly", 100-left, reset, None)],
                       target:[("weekly", 100-other, now+7200, None)]}
            return h["prepare_offers"](folder, items or [row], windows, who, {}, now)
        assert not assess(12) and not assess(10) and not assess(5.01)
        assert not assess(5,0) and not assess(5,reset=now-1)
        assert not assess(5,items=[dict(row,state="waiting")], reset=now+300)
        for change in (dict(state="completed"),dict(helpers=1),dict(needs="decision"),dict(activity="Compacting")):
            assert not assess(5,items=[dict(row,**change)])
        assert not calls
        token = assess(5)[sid]["token"]
        assert assess(2)[sid]["remaining"] == 2
        assert assess(0)[sid]["alternate"] == 65
        assert len(calls)==1
        h["scan_offers"](dict(action="keep",scope=token,session=sid))
        assert not assess(5)
        assert not assess(11)
        assert assess(5)
        assert assess(0,reset=now+60)
        assert h["limiting"]([("weekly", 95, None, "opus")],"Opus",now)[0]==5
        assert not h["limiting"]([("weekly", 95, None, "opus")],"Sonnet",now)
        assert len(assess(5,items=[dict(row,id=source+":"+uid()) for _ in range(12)]))==3
        assert "137" not in str(assess(5))
        token=assess(5)[sid]["token"]
        path=folder/(h["digest"](sid)+".json")
        stale=json.loads(path.read_bytes())
        stale["offer"]["validUntil"]=now-1
        h["atomic"](path,stale)
        with (folder/"scan.lock").open("a") as lock:
            h["fcntl"].flock(lock,h["fcntl"].LOCK_EX)
            h["consume_offer"](dict(window=token,session=sid))
        assert not assess(5)
        assert not assess(11)
        assert assess(5,reset=now+14400)
        assert assess(5)
        both={source:[("short",97,now+300,None),("weekly",96,now+6000,None)],
              target:[("short",10,None,None)]}
        assert h["offer_for"](dict(row,state="waiting"),both,who,now)
        both[target].append(("model-week",100,now+1800,"special"))
        assert not h["offer_for"](row,both,who,now)
        h["api"]["automatic_setting"]=lambda *_:dict(enabled=True)
        h["local_sessions"]=lambda:[row]
        assert h["scan_offers"](dict(action="scan", candidates=[])) == dict(offers={})
        sample=h["capacity_windows"]({"seven_day":dict(utilization=95,resets_at=stamp)},
            {"rateLimits":{"primary":dict(usedPercent=95,resetsAt=now+7200)}})
        assert not h["limiting"](sample["claude"], None, now)
        assert h["limiting"](sample["codex"], None, now)[0]==5


if __name__ == "__main__":
    cases = ["claude-offer","codex-offer","claude-chat","codex-chat"]
    random.shuffle(cases)
    with ThreadPoolExecutor(max_workers=4) as pool:
        list(pool.map(check,cases))
    print("Both subscription directions, private offers and conversation checks passed")
