"""scripts/check against a throwaway repository, with fakes for everything outside it."""
import concurrent.futures
import json
import os
import pathlib
import shutil
import subprocess
import tempfile

CHECK = pathlib.Path(__file__).resolve().parents[1] / "check"
FAKE = """#!/usr/bin/env python3
import json, os, pathlib, subprocess, sys
root = pathlib.Path(os.environ["FAKE"]); name = pathlib.Path(sys.argv[0]).name; args = sys.argv[1:]
if name == "xcrun":
    print(json.dumps({"devices": {"com.apple.CoreSimulator.SimRuntime.iOS-27": [{"name": "iPhone 18", "udid": "PHONE"}]}}))
elif name == "build-slot":
    scheme = args[args.index("-scheme") + 1]
    if os.environ.get("EDITS") and scheme == "LittleHerd": open("tracked", "a").write("x")
    if os.environ.get("MAIN_MOVES") and scheme == "LittleHerd": subprocess.run(["sh", "-c", os.environ["MAIN_MOVES"]], check=True)
    if os.environ.get("BREAK") == scheme: sys.exit(1)
    if os.environ.get("EMPTY") != scheme: print("** TEST SUCCEEDED **")
elif name == "gh":
    with open(root / "gh.log", "a") as log: log.write(" ".join(args) + "\\n")
    if args[:2] == ["pr", "view"]:
        pr = json.loads((root / "pr.json").read_text())
        if (root / "merged").exists(): pr.update(state="MERGED", mergeCommit={"oid": (root / "merged").read_text()})
        print(json.dumps(pr))
    if args[:2] == ["pr", "merge"]:
        # As GitHub does it: a new commit on main, with the branch's files unless told otherwise.
        git = lambda *command: subprocess.run(["git", *command], check=True, capture_output=True, text=True).stdout.strip()
        tree = os.environ.get("LANDS", "HEAD") + "^{tree}"
        landed = git("commit-tree", tree, "-p", "origin/main", "-p", "HEAD", "-m", "merge")
        git("push", "-q", "origin", landed + ":main")
        (root / "merged").write_text(landed)
    if args[0] == "api" and args[1].endswith("/status"):
        print(json.dumps({"statuses": json.loads(os.environ["RECORDED"])}))
"""


def scenario(name, expect_merge, says="", state=None, pr=None, env=None, setup=None, args=("--merge", "7"),
             also_landed=None, passed=None):
    root = pathlib.Path(tempfile.mkdtemp(prefix="little-herd-check-"))
    try:
        repo, tools = root / "repo", root / "bin"
        tools.mkdir()
        for tool in ("gh", "build-slot", "xcrun", "xcodegen"):
            (tools / tool).write_text(FAKE)
            (tools / tool).chmod(0o755)
        environment = {
            "PATH": f"{tools}:{os.environ['PATH']}", "HOME": str(root), "FAKE": str(root),
            "LITTLE_HERD_CHECK_DIR": str(root / "work"), "GIT_CONFIG_NOSYSTEM": "1",
            **{f"GIT_{who}_{what}": "t@example.com" for who in ("AUTHOR", "COMMITTER") for what in ("NAME", "EMAIL")},
        }

        def git(*command):
            return subprocess.run(["git", "-C", str(repo), *command], check=True, capture_output=True,
                                  text=True, env=environment).stdout.strip()

        subprocess.run(["git", "init", "-q", "--bare", "-b", "main", str(root / "origin")], check=True, env=environment)
        subprocess.run(["git", "init", "-q", "-b", "main", str(repo)], check=True, env=environment)
        (repo / "scripts/observation").mkdir(parents=True)
        shutil.copy(CHECK, repo / "scripts/check")
        (repo / "scripts/observation/test_small.py").write_text("")
        (repo / "tracked").write_text("one\n")
        git("add", "-A")
        git("commit", "-qm", "main")
        git("remote", "add", "origin", str(root / "origin"))
        git("push", "-q", "origin", "main")
        git("switch", "-qc", "work")
        git("commit", "-q", "--allow-empty", "-m", "work")
        git("push", "-q", "origin", "work")
        if setup:
            setup(repo, git)
        head = git("rev-parse", "HEAD")
        (root / "pr.json").write_text(json.dumps(
            {"state": "OPEN", "isDraft": False, "baseRefName": "main", "headRefOid": head, **(pr or {})}))
        done = subprocess.run([str(repo / "scripts/check"), *args], capture_output=True, text=True,
                              env={**environment, **(env or {})})
        log = (root / "gh.log").read_text() if (root / "gh.log").exists() else ""
        posts = [line for line in log.splitlines() if "statuses/" in line]
        landed = (root / "merged").read_text() if (root / "merged").exists() else "none"
        on_landed = [line for line in posts if landed in line]
        posts = [line for line in posts if line not in on_landed]
        states = [line.split("state=")[1].split()[0] for line in posts]
        output = done.stdout + done.stderr
        assert (root / "merged").exists() == expect_merge, (name, output)
        assert says in output, (name, output)
        assert states == (["pending", state] if state else []), (name, states, output)
        assert all(head in line for line in posts), name
        assert len(on_landed) == (expect_merge if also_landed is None else also_landed), (name, on_landed)
        if passed is not None:
            assert (done.returncode == 0) == passed, (name, output)
            return
        assert (done.returncode == 0) == (state == "success" and (expect_merge or not args)), (name, output)
    finally:
        shutil.rmtree(root)


def main_moved(repo, git):
    git("push", "-q", "origin", f"{git('commit-tree', 'main^{tree}', '-p', 'main', '-m', 'other')}:main")


MOVE = 'git push -q origin "$(git commit-tree main^{tree} -p main -m other)":main'
SCENARIOS = [
    dict(name="passes", expect_merge=True, state="success"),
    dict(name="lands differently", expect_merge=True, state="success", also_landed=False, env={"LANDS": "HEAD~1"},
         setup=lambda repo, git: ((repo / "tracked").write_text("two\n"), git("commit", "-qam", "two"),
                                  git("push", "-q", "origin", "work"))),
    *(dict(name=f"recorded {recorded}", expect_merge=False, args=("--passed",), passed=passed,
           env={"RECORDED": json.dumps([{"context": context, "state": state} for context, state in recorded])})
      for recorded, passed in [([("mac/check", "success")], True), ([("mac/check", "failure")], False),
                               ([("mac/check", "pending")], False), ([("other", "success")], False), ([], False)]),
    dict(name="only checks", expect_merge=False, state="success", args=()),
    dict(name="mac fails", expect_merge=False, state="failure", says="failed: mac", env={"BREAK": "LittleHerd"}),
    dict(name="phone fails", expect_merge=False, state="failure", says="failed: iphone", env={"BREAK": "LittleHerdMobile"}),
    dict(name="ran nothing", expect_merge=False, state="failure", says="failed: mac", env={"EMPTY": "LittleHerd"}),
    dict(name="script fails", expect_merge=False, state="failure", says="failed: test_small",
         setup=lambda repo, git: ((repo / "scripts/observation/test_small.py").write_text("raise SystemExit(1)"),
                                  git("commit", "-qam", "break"), git("push", "-q", "origin", "work"))),
    dict(name="edited meanwhile", expect_merge=False, state="failure", says="checkout changed", env={"EDITS": "1"}),
    dict(name="main moves meanwhile", expect_merge=False, state="success", says="main has moved on", env={"MAIN_MOVES": MOVE}),
    dict(name="behind main", expect_merge=False, says="main has moved on", setup=main_moved),
    dict(name="uncommitted", expect_merge=False, says="uncommitted",
         setup=lambda repo, git: (repo / "tracked").write_text("two\n")),
    dict(name="not pushed", expect_merge=False, says="push this commit",
         setup=lambda repo, git: git("commit", "-q", "--allow-empty", "-m", "local")),
    dict(name="another commit", expect_merge=False, says="not", pr={"headRefOid": "0" * 40}),
    dict(name="draft", expect_merge=False, says="not open, ready", pr={"isDraft": True}),
    dict(name="aimed elsewhere", expect_merge=False, says="aimed at main", pr={"baseRefName": "other"}),
]

if __name__ == "__main__":
    with concurrent.futures.ThreadPoolExecutor(6) as pool:
        list(pool.map(lambda case: scenario(**case), SCENARIOS))
    print(f"{len(SCENARIOS)} check scenarios passed")
