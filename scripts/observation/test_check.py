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
        if (root / "merged").exists(): pr["state"] = "MERGED"
        print(json.dumps(pr))
    if args[:2] == ["pr", "merge"]: (root / "merged").touch()
"""


def scenario(name, expect_merge, says="", state=None, pr=None, env=None, setup=None, args=("--merge", "7")):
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
        states = [line.split("state=")[1].split()[0] for line in log.splitlines() if "statuses/" in line]
        output = done.stdout + done.stderr
        assert (root / "merged").exists() == expect_merge, (name, output)
        assert says in output, (name, output)
        assert states == (["pending", state] if state else []), (name, states, output)
        assert all(head in line for line in log.splitlines() if "statuses/" in line), name
        assert (done.returncode == 0) == (state == "success" and (expect_merge or not args)), (name, output)
    finally:
        shutil.rmtree(root)


def main_moved(repo, git):
    git("push", "-q", "origin", f"{git('commit-tree', 'main^{tree}', '-p', 'main', '-m', 'other')}:main")


MOVE = 'git push -q origin "$(git commit-tree main^{tree} -p main -m other)":main'
SCENARIOS = [
    dict(name="passes", expect_merge=True, state="success"),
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
