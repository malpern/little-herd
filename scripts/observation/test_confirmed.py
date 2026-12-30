"""Disposable repository, signed-client boundary replaced by synthetic inputs."""
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import random
import runpy
import subprocess
import tempfile
import time
import uuid

h = runpy.run_path(str(Path(__file__).with_name("herd-isolated")))


def scenario(case):
    with tempfile.TemporaryDirectory() as tmp:
        base = Path(tmp).resolve()
        root = base/"fixture"
        root.mkdir()
        folder = base/"private"
        folder.mkdir(mode=0o700)
        env = dict(HOME=str(base), PATH="/usr/bin:/bin", GIT_CONFIG_NOSYSTEM="1")

        def git(*args):
            return subprocess.check_output(["/usr/bin/git", "-c", "user.name=Fixture", "-c",
                        "user.email=fixture@example.invalid", *args], cwd=root, env=env)
        git("init", "-qb", "main")
        file = root/"units.py"
        file.write_text("def convert(n): return n\n")
        git("add", ".")
        git("commit", "-qm", "Fixture")
        before = "def convert(n): return n*100\n"
        after = "def convert(n): return n*1000\n"
        file.write_text(before)
        git("add", "units.py")
        (root/"notes.txt").write_text("Do not publish")
        index = git("ls-files", "--stage")
        sid = "claude:"+str(uuid.uuid4())
        work = dict(id=sid, workingDirectory=str(root), state="waiting", helpers=0)
        project = h["api"]["inspect_checkout"](root)
        plan = dict(scope="verified", project=root.name, source="A", destination="B",
                    excerpts=["Request\nFix units", h["source_excerpt"](root, project)])
        ticket = str(uuid.uuid4())
        request = dict(id=ticket, session=sid, server=str(uuid.uuid4()), offer=str(uuid.uuid4()))
        response = h["suggestion"](json.dumps(dict(summary="Fix", replacement=after, path="../notes.txt")),
                                   plan["excerpts"])
        preview = h["prepare_edit"](folder, request, plan, response)
        assert preview["file"] == file.name and preview["after"] == after
        approval = dict(request, id=str(uuid.uuid4()), ticket=ticket, scope=preview["scope"],
                        stopped=True, action="apply", issued=time.time())
        active = [work]
        if case == "busy":
            work.update(state="active")
        if case == "question":
            work.update(needs="approval")
        if case == "other":
            active.append(dict(work, id="codex:"+str(uuid.uuid4()), state="active"))
        if case == "git":
            (root/".git/index.lock").touch()
        if case == "changed":
            file.write_text("new user work")
        if case == "task":
            approval["session"] = "other"
        if case == "account":
            plan.update(scope="other")
        if case == "expired":
            approval.update(issued=time.time()-60)
        if case == "consent":
            approval.update(stopped=False)
        if case == "swap":
            approval.update(scope="different")
        if case == "missing":
            work.pop("helpers")
        if case == "helper":
            work["helpers"] = 1
        def watch():
            if case == "branch":
                git("switch", "-qc", "other")
            if case == "late":
                (root/".git/index.lock").touch()
            return active
        if case == "choice":
            capture = lambda session, directory, accounts, include, project, key, choices: (
                ["Request\nFix units", h["source_excerpt"](root, h["api"]["inspect_checkout"](root), key, choices)],
                "state")
            req = dict(request, includeFile=True, projectKey="registered")
            def propose(value):
                return h["proposal"](value, str(base), {"codex":"B","claude":"A"}, capture, {"registered":root})[0]
            preview = propose(req)
            assert preview["project"] == root.name
            assert propose(dict(req, fileKey=preview["fileKey"])) == preview
            for change in (dict(fileKey="../units.py"), dict(projectKey=str(root))):
                try:
                    propose(dict(req, **change))
                except h["Refusal"]:
                    pass
                else:
                    raise AssertionError("An arbitrary path was accepted")
            h["personal_checkout"](root)
            git("config", "remote.origin.url", "https://example.invalid/smirk-fixture/project")
            nested = root/"neutral"
            nested.mkdir()
            for foreign in (None, "registered"):
                try:
                    h["proposal"](dict(req, projectKey=foreign), str(nested), {"codex":"B","claude":"A"},
                                  capture, {"registered":base})
                except h["Refusal"]:
                    continue
                raise AssertionError("Protected source was accepted")
            try:
                h["personal_checkout"](root)
            except h["Refusal"]:
                return
            raise AssertionError("Protected work was accepted")
        old = file.read_text()

        def apply():
            return h["apply_edit"](folder, root, approval, plan, watch,
                                   lambda: h["api"]["inspect_checkout"](root) == project)
        if case == "alias":
            alias = base/"alias"
            alias.symlink_to(root)
            active.append(dict(work, id="other", state="active", workingDirectory=str(alias)))
        if case == "success":
            assert apply()["applied"] == file.name
            assert file.read_text() == after
            assert any(p.read_text() == before for p in folder.glob("*.original"))
            old = after
        try:
            apply()
        except (h["Refusal"], ValueError):
            pass
        else:
            raise AssertionError(case)
        assert file.read_text() == old and git("ls-files", "--stage") == index
        assert (root/"notes.txt").read_text() == "Do not publish"


if __name__ == "__main__":
    cases = "success busy question other git changed task account expired consent swap branch late missing helper choice alias".split()
    random.shuffle(cases)
    with ThreadPoolExecutor(max_workers=3) as pool:
        list(pool.map(scenario, cases))
    print("Confirmed edit checks passed")
