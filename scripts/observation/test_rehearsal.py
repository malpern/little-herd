"""Synthetic checkouts only. Real providers never run in the suite."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import json
import random
import runpy
import tempfile
import time
import uuid


def case(provider):
    path = Path(__file__).resolve()
    setup = runpy.run_path(str(path.parents[1]/"handoff-rehearsal"))
    h = runpy.run_path(str(path.with_name("herd-isolated")))["samples"].__globals__
    with tempfile.TemporaryDirectory() as temp:
        home = Path(temp).resolve()
        h["home"] = home
        h["vault"] = home/"vault"
        assert not h["samples"]()
        setup["start"](h)
        sid, = [key for key in h["samples"]() if key.startswith(provider+":")]
        root, stamp = h["samples"]()[sid]
        projects = h["allowed_projects"](sid, str(root))
        accounts = dict(claude=["example"], codex=["test"])
        target = "codex" if provider=="claude" else "claude"
        row = dict(id=sid, state="waiting", workingDirectory=str(root), helpers=0,
                   updatedAt=time.strftime("%Y-%m-%dT%H:%M:%SZ",time.gmtime(stamp)))
        windows = {provider:[("weekly",95,stamp+86400,None)],target:[("weekly",30,None,None)]}
        offer = h["prepare_offers"](home/"vault/previews",[row],windows,accounts,projects,stamp+4000)[sid]
        assert offer["remaining"]==5 and offer["alternate"]==70
        def uid():
            return str(uuid.uuid4())
        limited = dict(windows,claude=[("weekly",100,None,None)])
        simulate = h["rehearsal_windows"]
        paid = dict(extra_usage=dict(is_enabled=True,utilization=20))
        assert simulate("codex",stamp,limited,paid,stamp)["claude"]==[("paid",20,None,None)]
        assert limited["claude"][0][1]==100
        for extra in ({},dict(is_enabled=False,utilization=5),dict(is_enabled=True,utilization=100)):
            assert simulate("codex",stamp,limited,dict(extra_usage=extra),stamp)["claude"]==limited["claude"]
        request = dict(id=uid(),session=sid,server=uid(),offer=uid(),taskMode=True,includeFile=True)
        def preview(directory=root, **kwargs):
            return h["proposal"](dict(request,**kwargs),str(directory),accounts,projects=projects)[0]
        def refused(call):
            try:
                call()
            except h["Refusal"]:
                return
            raise AssertionError("rehearsal escaped its scope")
        refused(lambda:preview(home))
        refused(lambda:preview(projectKey="sample"))
        plan = preview()
        assert plan["source"].startswith("Simulated") and len(plan["taskFiles"])==2
        assert not plan.get("projects") and "stopped" in plan["excerpts"][0]
        request.update(issued=time.time(),scope=plan["scope"],indices=[0],excluded=[],stopped=True,
                       ticket=uid(),action="takeover")
        files=h["task_files"](root)
        name,=[n for n in files if not n.startswith("test_")]
        calls=[]
        def invoke(prompt,end):
            calls.append(True)
            if len(calls)==1:
                return json.dumps(dict(read=[name]))
            if len(calls)==2:
                return json.dumps(dict(edits=[dict(file=name,old="# Pending",new="# Checked")]))
            if len(calls)==4:
                return json.dumps(dict(verified="Checked all working copies"))
            return json.dumps(dict(done="Updated sample"))
        result=h["run_task"](home/"tasks",root,root,request,plan,files,invoke,
                             lambda:[row],lambda:h["sample_root"](sid,str(root))==root)
        assert result["finished"] and "# Checked" in (root/name).read_text()
        refused(preview)
        manifest=h["rehearsal_base"]()/"current.json"
        data=json.loads(manifest.read_bytes())
        h["atomic"](manifest,dict(data,started=stamp-86400))
        assert not h["samples"]()
        refused(lambda:h["source_evidence"](sid,str(root),accounts))


if __name__=="__main__":
    directions=["claude","codex"]
    random.shuffle(directions)
    with ThreadPoolExecutor(max_workers=2) as pool:
        list(pool.map(case,directions))
    print("Both private sample grants, expiry and path constraints passed")
