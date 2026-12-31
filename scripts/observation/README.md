# Little Herd observation CLI

This optional Python 3.9+ observer works independently of the Mac app.
Work Placement reads its local JSON. Checks and `herd job` share one queue for Little Herd and KeyPath. The
[implementation plan](../../Documentation/HANDOFF.md#development-work-placement)
covers the four pilot phases and the planned rollout through Phase 9.

## Read the herd

Use `~/.local/bin/herd` when a noninteractive shell lacks the user bin directory.
The following commands read the latest local mirror without SSH.

```sh
herd status
herd status --json
herd plan focused
herd plan full --xcode 27C47 --swift 6.4.4
herd plan portable --rust 1.100.1
herd plan simulator --runtime iOS-27.3@24C64 --sdk 27.3 --json
herd tools
herd report
```

The first column names the hypothetical lane. The second names the host to
inspect next or says wait. A candidate still needs a trusted revision, verified
environment, available resources and authorization. The CLI never promises a
slot. Focused work prefers the Air. Full Mac and simulator work prefer the Mini.
Portable means a Linux Rust check in this pilot. Simulator plans require a
runtime, optionally qualified with its build. The SDK flag refers to the iOS
Simulator SDK or to tvOS for a tvOS profile. Version constraints use exact matches. An unconstrained full
plan makes no assumption about Rust. The CLI checks the development account,
not a CI account's toolchain.

`herd report` gives 24-hour sample counts and the longest internal or trailing
gap in seconds. Check the first and last Unix timestamps for actual coverage.
Pressure is 1 for normal, otherwise the machine is excluded. Idle is a percent
across cores. Load is the one-minute average divided by logical cores. Swap out
is MiB since the previous sample. CI, VM, simulator, compiler and agent figures
count matching processes. They cannot identify sessions or establish ownership.
Family CPU uses the host's ps percentages, which may exceed 100 across cores.
Linux ps averages over process lifetime. These values are clues, never a direct
cross-platform score. Slot increases are net changes between samples and can
miss starts. Mini slot figures cover the development account only. Runner and
guest counts are process proxies for demand, not reservations.

## Project readiness and Work Placement

In a build with Work Placement, choose Work in the menu bar or Work Placement
from Window. To use the same SwiftUI window alongside an older or independently
updated monitor, run `./install-window` here on each Mac with Xcode, build-slot
and the observer installed. It builds an ad hoc signed pilot in ~/Applications.
Launch with `herd window` or Spotlight. Quit and move that copy aside to remove
or replace it. It runs no collector. Closing it leaves the observer running.

Projects are explicit, local opt-ins. Create
`~/.config/little-herd-observe/projects.json` privately on each Mac. Use the same
short aliases and version requirements but local paths. Aliases and version
numbers are shared between the Macs. Never put sensitive names in aliases.

```json
{
  "bridge": {
    "root": "~/local-code/example",
    "lanes": ["focused", "full"],
    "requires": {"rust": "1.96.0", "cargo": "1.96.0", "swift": "6.4.4"},
    "rustDirs": ["engine"]
  },
  "tv": {
    "root": "~/local-code/example",
    "lanes": ["simulator"],
    "platform": "tvOS",
    "runtime": "tvOS-27.3@24K310",
    "requires": {"xcode": "27C47", "tvsdk": "27.3", "xcodegen": "2.49.1"}
  }
}
```

```sh
herd refresh
herd plan full --project bridge
herd plan simulator --project tv
herd dashboard --project tv
herd dashboard simulator --project tv --runtime tvOS-27.2@24K150
herd dashboard --fleet
```

Select a project, then a job or runtime. Copy CLI reproduces the displayed
plan. Check This Mac probes the local configuration. The next collection
distributes it. Command-R reads the mirror. The window reads every 15 seconds
and updates history once a minute. History counts generic plans only. Sidebar
badges count tool issues for each project's default requirements. Check the
host explanations for stale, unknown, absent checkout and pressure states.

Only configure trusted local Git directories. Use version strings for exact
requirements or null for any working version. Other keys include macsdk, sdk
(iOS simulator), swiftformat and xcodegen. Each profile represents one job
environment. Use separate profiles when different jobs need different tools.
A CLI constraint can narrow a profile. It cannot override a conflicting pin.
Requirements are operator policy, not inferred from arbitrary build scripts.
The observer runs version commands in the configured directory with a fixed
PATH and rustup auto-install disabled. Rust and Cargo must agree across the
root and listed subdirectories for each tool. A conflict or failed probe
reports no confirmed version. SwiftFormat checks a simple double-quoted
swiftformat pin in mise.toml against a versioned mise installation when that
file exists. No mise activation, builds or setup commands run. This does not
prove another worktree, CI account or exact revision has the same environment.

Missing tools exclude a machine for that job. No installation is suggested
just to match a peer. Compare shared versions and prefer a matching pin.
Different simulator releases can coexist. A release with disjoint build sets
is flagged in All machines. Profiles without a compatible target must wait.
Removing a profile and refreshing stops sharing its versions on the next poll.
Historical observations age out after seven days. Remove the file on both
Macs and refresh to revert to generic-only monitoring.

## Install

The pilot has three fixed roles. Use one macOS collector and two SSH aliases
configured with verified host keys and unattended access. Use only trusted
accounts. The observer creates no network listener, keys or credentials.
Install the two executable files together on each machine. Run the commands
below on the corresponding machines from this directory. Replace the example
SSH aliases with your own.

```sh
# On the interactive Mac
./install-observer air
# On Linux
./install-observer linux
# On the collector Mac, in its logged-in development account
./install-observer mini --air air --linux linux
```

The installer writes a private executable and role configuration. A different
configuration or unrelated executable stops installation. Rerun to update.
The collector also installs a user LaunchAgent. Its first poll starts discovery.
Wait two polling intervals for CPU deltas and the inventory. Use
`herd inventory` to inspect local executable resolution from the home directory
under the worker PATH. `herd refresh` updates the local tool cache immediately
and the next poll distributes it. This reads simulator runtimes without booting
a simulator. Discovery runs when pressure and load permit. After the first manual
refresh, configured projects refresh every 15 minutes with a ten-minute retry
floor and expire after 30 minutes. Generic discovery runs daily with an hourly
retry floor and expires after seven days. No license, signing, dependency,
origin or revision checks are implied.

## Operation and limits

The Mini runs `herd collect` at login and approximately every 30 seconds while
logged in. A local lock excludes overlapping collectors. Each peer runs
`herd sample` over SSH and `herd receive` to store the aggregate mirror. The Mini
uses a three-second connection timeout and six-second SSH deadline per routine
call. Polls of one machine share a connection, kept for two minutes, so they are
not a login each; starting work always opens its own. Parallel probes bound delays. Slower tool discovery runs separately after
the sample has been saved. No agent hook or app process is involved.

Samples expire at 90 seconds. Negative age, missing data, high pressure,
load/core of 1.5 or higher, idle below 15%, swap outs of 128 MiB or more per
interval, or less than 50 GiB free on Mac or 20 GiB on Linux exclude a host.
Two CI workers or a VM plus CI exclude the Mini. An existing simulator process
excludes that simulator destination. These are provisional observation rules.
Linux uses memory PSI some avg10 of at least 5% or under 20% available RAM.
A failed host is unknown. If the Mini is logged out or asleep peers stop
receiving snapshots. A disconnected peer misses history. Consult the Mini for
the most complete record. Reports retain seven days by timestamp on writes.

All three trusted accounts receive aggregate readings and tool versions.
The observer never reads agent transcripts, command arguments, build labels,
Git history or secret stores. Only the configured Mac peers exchange project
versions. Linux receives the generic mirror. It keeps no process names, IDs or paths in the
mirror. The inventory command prints executable paths only on the local terminal.
Private files live in `~/.local/state/little-herd-observe/`. Role and alias
settings are in `~/.config/little-herd-observe/config.json`.

## Verify and roll back

```sh
/usr/bin/python3 -B test_herd.py
launchctl print "gui/$(id -u)/com.littleherd.observation"
~/.local/bin/herd status --json
```

Check increasing run count, last exit 0, fresh timestamps on all three hosts and
non-null interval readings. An idle job between polls is normal. A successful
collector exit alone cannot prove all three hosts responded.

On the collector, stop the job and move the plist out of LaunchAgents to keep
it off at the next login. Keep the private history for inspection.

```sh
plist="$HOME/Library/LaunchAgents/com.littleherd.observation.plist"
launchctl bootout "gui/$(id -u)/com.littleherd.observation"
mv -n "$plist" "$HOME/.local/state/little-herd-observe/disabled.plist"
```

No service runs on either peer. Their last snapshot expires automatically.
Rerun the collector installer to resume. Build and agent entry points are
unchanged throughout.

## Run a check

Open **Little Herd Work** or run `herd window`. In **Checks**, choose the
project, check and destination. **Best Mac** keeps the Air free when the
estimated advantage of using it is small. **This Mac** restricts Little Herd
to the requesting Mac. Review the destination and revision, then click Run.
The app checks again before launch. If the preferred Mac changes, review
again. Availability and safety rules still apply to local runs.

Open a run for **Why here?**, **Timeline** and **Technical Details**.
The options menu offers Reserve Only, cancellation before launch, and pause
or resume for this check across both Macs. **Show All** includes blocked,
cancelled and shared requests. The top menu compares run times. The window
refreshes every three seconds during a run and every eight seconds otherwise.
Agent handoffs appear separately for up to ten minutes when the local monitor
writes a transfer event. No prompts or session contents enter the queue.

### Little Herd

```sh
herd job plan mac --project little-herd --agent codex
herd job plan mac --project little-herd --local
herd job plan simulator --project little-herd --runtime iOS-27.3@24C64
herd job plan simulator --project little-herd --runtime tvOS-27.3@24K310
herd job plan warm --project little-herd
herd job approve ID
herd job status ID
herd job disable tvos
herd job enable tvos
```

The reviewed policy in `herd-job` pins origin/main at 915e497, the package
lock and Apple silicon Xcode 27C47 with Swift 6.4.4 and SDK builds.
The Macs need the same reviewed worker, SSH access in both directions,
`build-slot` and the little-herd project inventory. The Air forwards decisions
to the Mini. Each target fetches into a new private clone under
`~/local-code/little-herd-worktrees/herd-ID`. A newer main requires review
and a pin update on both Macs. Local edits never enter the run.

* **Full Mac suite** runs with `herd job plan suite --project little-herd --agent codex`
  or Checks → Full Mac suite. Review the host and revision before approval.
  Verifier 2 requires the four timing regressions and the ten workload cases
  among at least 600 distinct passes. Only the five named live harnesses may
  skip. They never count as passes.
* **Workload tests** checks ten named cases in a private xcresult bundle.
  Derived data stays separate and package resolution uses the committed lock.
* **Simulator builds** compile HerdByteCount and SSHHostName into an arm64
  library. Each job checks a private simulator set and exact available runtime,
  SDK and platform. No simulator boots. These builds do not test an app UI.
  Missing runtimes exclude only the affected machine.
* **Prepare source** stages one immutable source cache per policy and host.
  It requires at least 75% idle CPU, 100 GiB available, no busy slots,
  CI or guests, and limits the saved checkout to 512 MiB. Subsequent runs
  verify the remote tip and fetch only that commit from the local cache.
  No DerivedData or signing state is shared. Existing evidence is retained.

The coordinator considers two healthy readings and ranks eligible Macs by
estimated queue, setup, transfer, final checks, execution, verification and
return. Initial costs are assumptions. Later estimates use medians for matching
host, policy and cache state. The Air carries a 15-second preference for
keeping it available. A small uncertain gain favors staying local. A recently
busy local Mac can warrant waiting one sample before a new review.

An identical active run can serve multiple requests. Follow the original
from the shared row. A different check waits up to ten minutes in approval
order. Choose Run again when capacity returns. Waiting never starts a job
unattended. Pause one check with `disable` using workload, ios, tvos, warm,
mac (KeyPath) or portable. Pausing closes pending reservations for that check
and leaves launched work alone. Use `enable` to reopen it. The global pause
below takes precedence.

## Reusable check types

Codex and Claude Code can split work by naming independent checks. The planner
and approval flow are shared. A recipe supplies the reviewed command, source
policy, host capabilities and verifier. The CLI accepts a check type or an
existing pilot alias. It accepts no command text or caller-selected source.

```sh
herd job types
herd job types --project keypath
herd job plan portable --project keypath --agent codex
herd job plan portable --project little-herd --agent claude
herd job plan-set portable,mac-test --project little-herd --agent codex
herd job status ID
herd live
```

`herd plan portable --project keypath` and `herd plan portable --project little-herd`
show Linux capacity for the reviewed recipe. Both agent hooks can surface that
candidate from the cached readings and point to `herd job plan portable` for a
reviewable check. The check still needs an exact source review and manual approval.

A plan-set returns a batch ID and a separate reviewable ID, revision, host and
reason for each check. It starts no jobs. Review and approve each ID individually.
In Work Placement, choose **Checks → More → Review Mac and Linux Checks…** for
the same split plan. **Live → Machines** shows a plan on the requesting Mac,
moves it when the worker confirms execution, and keeps its result on the worker
that ran it. An unavailable Linux worker holds its own queue without blocking
an unrelated Mac check. Mac reservation limits and the global pause still apply.

| Check type | KeyPath | Little Herd |
| --- | --- | --- |
| `portable` | Rust/Kanata simulations and script checks on Linux | Seven observation CLI suites on Linux |
| `mac-test` | Focused profile tests on the Mini | Workload tests on an eligible Mac |
| `mac-suite` | Use KeyPath's existing full verification workflow | Full Mac suite |
| `simulator` | — | Shared Swift build for a reviewed iOS or tvOS runtime |

### Request a Mac check from Linux

KeyPath’s recipe runs the focused profile tests. Little Herd’s recipe runs the
ten workload tests and uses the installed signed release as its review baseline.
Either assistant can ask for `mac-test` from a clean, pushed checkout on Linux.

```sh
herd job submit mac-test --project keypath --agent codex
herd job submit mac-test --project little-herd --agent claude
herd job status REQUEST_ID
```

Use `claude` for Claude Code. The CLI returns a durable request ID immediately.
The Mini’s existing observer pulls the request over its Linux SSH connection.
The Linux inbox keeps the same ID as the Mini reviews capacity and returns the
result. Retry an identical pending submission to recover its ID. The worker
can receive only the project, check type, branch, exact commit and provider
label. The label describes the submitter and does not authorize execution.

On a Mac, use **Work Placement → Live → Machines** to see the request on
Linux, then **Checks** to review the branch and commit. Only a Mac can approve
it through the UI or with `herd job approve REQUEST_ID`. The Mini stays the
destination and waits when its build checks are unavailable. A later push
preserves the approved commit as long as it is still on the permitted branch.
Submit again from Linux after addressing a source blocker.

The Mini opts into this route with the private configuration file
`~/.config/little-herd-observe/linux-requests.json`. The contents list reviewed
branch namespaces per project, for example
`{"keypath":["herd/keypath/"],"little-herd":["herd/little-herd/"]}`. A project
also needs an installed recipe. Deploy matching helpers on the Mini and Linux.
Without the file, the observer leaves the inbox alone. The Mini checks the
pinned origin, merged baseline, reviewed scripts and dependencies, macOS
toolchain, and approval at launch. The existing Mini-to-Linux SSH connection
carries only requests and receipts. Removing the file stops new imports and
prevents approvals for queued branch revisions. Reconcile any running check.

The same inbox, approval screen, and status protocol can serve other projects.
Give each project a reviewed origin, permitted check, source policy and
eligible machine. Keep the worker command in Herd’s reviewed recipe. Caller
inputs never select commands, SDKs, or toolchain overrides.

### Reviewing a KeyPath Linux check

```sh
herd job plan portable --project keypath --agent codex
herd job approve REQUEST_ID
herd job status REQUEST_ID
herd live
```

Review the destination and full `sha` in the plan before approving its ID.
Work Placement → Checks shows the commit in the approval sheet. A blocked
plan has `state: "blocked"`, a `sourceBlocker`, a readable `reason` and the
next action in `remedy`. Live shows it on the requesting Mac. Open the
inspector for the revision and blocker. Review again after addressing it.

The Mini resolves merged KeyPath master and compares its tree with the
operator-reviewed `keypath.json` baseline without checking out anything.
Regular Swift files in `Sources/` and `Tests/`, PNG fixtures in
`Tests/KeyPathSnapshotTests/__Snapshots__/`, app translations, and the
reviewed documentation paths can change without updating that baseline.
The Linux verifier scans Swift text and does not compile the Mac targets
or run their snapshot tests. A change to a submodule, lockfile, runner,
toolchain, or other input still needs operator review. Executable files,
symlinks, and gitlinks are excluded from these exceptions.
The approval is for the exact commit, and the Linux worker independently
checks the same review, branch ancestry, and checkout identity. A subsequent
merge leaves the approved check eligible while its commit stays on the
merged branch. A changed review requires a new plan.

Install matching coordinator and Linux worker versions before using this
lane. Policy version 2 keeps the existing baseline file and requires a fresh
plan for approvals prepared under version 1. The KeyPath Mac lane keeps
its exact-tip requirement. Linux submissions for a Mac branch check retain
their existing branch policy and approval format.

### Little Herd portable worker

Use the reviewed worker on Linux and the matching coordinator on the Mini.
The Linux checkout needs Git, Python 3.9 or newer, and jq. The verifier runs
the same seven Python suites used by Ubuntu CI. A pass requires a clean
exact-revision checkout, a stable toolchain, and positive evidence from every
suite. The source lives in a private checkout under `~/local-code/little-herd-worktrees`.
The test inputs and logs stay in the worker account.

Before enabling this lane, independently review the pushed Little Herd main
revision, then install the same private `little-herd-portable.json` under
`~/.config/little-herd-observe` on the Mini and Linux. It holds `sha` (the
reviewed 40-character main commit) and `implemented` (its Git committer time
as Unix seconds). Neither the request nor its agent can change this pin. The
worker refuses a moved main. Review a new revision before updating both pins.
The separate KeyPath trust file and verification rules still apply to KeyPath.

Disable the new lane with `herd job disable herd-portable`. Leave any in-flight
job to finish or reconcile. To roll back a worker upgrade, restore the previous
worker and its matching coordinator after the queue is clear. An isolated
qualification can instead use separate coordinator and worker stores and pins,
so its results and approvals stay outside the active trial.

## Opt-in KeyPath jobs

Choose **KeyPath** in Checks. Profile tests run on the Mini and portable
checks run on Linux. KeyPath uses the separate trust file described below.
The lifecycle commands work for both projects. Only KeyPath jobs enter
`herd job events` for its independent evaluator.

The CLI returns JSON. An agent can label a request with `--agent codex` or
`--agent claude`. This is a display label, never authorization.

```sh
herd job plan mac --agent codex       # or portable
herd job activity                    # route, evidence, history and timing
herd job reserve ID                  # after approval
herd job launch ID                   # or cancel ID before launch
herd job status ID
herd job reconcile ID                # after an interrupted connection
herd job report
herd job events                      # separate evaluator input
```

Use `approve ID` to reserve and launch together. Check the returned state.
Planning records a request without staging or launching anything. A reservation
blocks both lanes. A lost start holds capacity until the same worker confirms a
result or fences an undelivered request. An old worker on the same boot without
a heartbeat needs investigation. Do not remove its record or issue another start.
Tests that fail stay failed. The timing report includes review time, while
evaluator events measure dispatch through verification. Unsent requests produce
no evaluator events. Repeated checks of a revision count once for first success.

### Operator setup and trust

Pass `--jobs` to each observer install with `herd-job` beside the installer.
This adds no daemon. The pilot assumes trusted accounts with verified SSH keys.
The Air uses `malpern@mini`, the coordinator uses `linux-watchdog` for Linux
and `mini` for read-only CI slot occupancy. Keep the worker binaries and pins
outside all submitted checkouts. For KeyPath, only the collector and Linux need matching
private `~/.config/little-herd-observe/keypath.json` files (mode 0600).
An operator must review the exact pushed master, scripts, dependencies and
submodule before installing pins. The following prints a candidate from a
reviewed checkout with its pinned submodule already present. It installs nothing.

```sh
python3 - <<'PY'
import json, subprocess
def git(*args):
    return subprocess.check_output(["git", *args], text=True).strip()
sha = git("rev-parse", "HEAD")
assert git("ls-remote", "https://github.com/malpern-labs/KeyPath.git", "refs/heads/master").split()[0] == sha
kanata = git("rev-parse", "HEAD:External/kanata")
print(json.dumps(dict(
    sha=sha, kanata=kanata, implemented=int(git("show", "-s", "--format=%ct", sha)),
    modules=git("rev-parse", "HEAD:.gitmodules"),
    swiftLock=git("rev-parse", "HEAD:Package.resolved"),
    bridgeLock=git("rev-parse", "HEAD:Rust/KeyPathKanataHostBridge/Cargo.lock"),
    kanataLock=git("-C", "External/kanata", "rev-parse", kanata + ":Cargo.lock"),
    mac=git("rev-parse", "HEAD:Scripts/run-tests-safe.sh"),
    portable=git("rev-parse", "HEAD:Scripts/fleet/portable.py"))))
PY
```

The Mini runs five named profile tests under build-slot against pinned
master. Linux runs the portable verifier against the approved request
revision. Both workers verify origin, gitlink, dependency locks, verifier
and toolchain. Linux uses a fresh checkout under
`~/local-code/keypath-worktrees/herd-ID`. No signing or GUI session is needed.
Keep private evidence in `~/.local/state/little-herd-jobs` and check disk
space before further trials. No automatic cleanup runs.

To pause, create `~/.local/state/little-herd-jobs/paused` on the Mini, cancel
unstarted work and reconcile active IDs before replacing either trust file or
worker. Keep using the existing project workflow. Move the pause marker aside
to reopen admission. Run `python3 -B test_jobs.py` for isolated checks.

## Hand off a Little Herd task between Macs

Install the pilot with `install-observer --jobs --handoffs` and `install-window`
on each development Mac. Keep the Mini coordinator and observers running.
Use **Work Placement → Handoffs → New Session** or use Terminal.
New sessions and pickups have matching names such as
`🐑 Review test coverage · a1b2c3`. The suffix is the first six characters
of the handoff ID. Use the full ID for commands. Claude uses `--name`.
Codex creates an empty named thread before opening it with `resume`.
No prompt is submitted to set the title. Provider filters still determine
which CLI sessions appear in a desktop sidebar.

1. Run `herd handoff start codex review` or `herd handoff start claude plan`.
   Both support review, plan and tests. Each opens a fresh foreground session
   at the approved Little Herd revision. Check folder trust yourself. Exit
   normally with a clean tree. Changes remain in that checkout.
2. Review the route with `herd handoff list` or `herd handoff show ID`.
   On the source use `herd handoff confirm ID` or append `--note-stdin`
   and enter one nonsecret line (500 characters maximum). Use
   `herd handoff cancel ID` to withdraw before pickup.
3. On the other Mac run `herd handoff accept ID`. Check the revision and
   provider in Terminal. While it is open, choose **I See the Session**
   or run `herd handoff ack ID` in another terminal there. Ask the new
   agent to read `.git/little-herd-handoff.txt` if useful. Exit cleanly.
   Finished records the session lifecycle only. Verify work separately.

No transcript, credentials or edits travel. The optional note is private
to the Mini control record until pickup or cancellation and retained in
the destination checkout after delivery. Review and pickup each expire
after 24 hours. A dropped connection after exit can be reconciled on the
same Mac with `herd handoff recover ID`. This only resends a saved receipt.
If no receipt exists, inspect both terminals and checkouts before doing
anything else. Never repeat an uncertain launch. Keep the checkouts until
you have verified the outcome.

For optional cached placement hints use `herd hook codex status`, then
`herd hook codex enable` or `herd hook codex disable`. Substitute claude
for Claude Code. Preferences are separate on each Mac. Review any provider
trust prompts. Disable enabled hooks before uninstalling the pilot. Turn off
notifications in Handoffs and return to the previous CLI and Work app together
after all open sessions have exited. The existing manual transfer stays available.

### Starting and identifying sessions

Choose a development host before starting a build-heavy session. Check slots,
capacity and project eligibility. Use the existing desktop connection to that
host or a terminal there. Open the dedicated project worktree under
`~/local-code/<project>-worktrees/<task>`. For the Mini choose malpern.
A generic chat can stay where it is when only a check needs another Mac.

* [Codex CLI](https://learn.chatgpt.com/docs/cli/reference) supports
  `codex -C <worktree>`, `codex resume <id>` and `codex fork <id>`.
  [Worktree handoff](https://learn.chatgpt.com/docs/environments/git-worktrees)
  moves work between local checkouts. For future Herd-owned sessions use
  [App Server](https://learn.chatgpt.com/docs/app-server) with a specific
  cwd and thread/start, list, read, resume or fork. Track the active turn
  separately for turn/steer and turn/interrupt.
* [Claude Code](https://code.claude.com/docs/en/cli-reference) starts in
  the current worktree. Give it a descriptive name with `claude --name <name>`.
  Use `claude --bg <prompt>` for background work, `claude agents --json`
  for discovery and `claude attach <id>` or `claude stop <id>` for owned
  background sessions. Resume saved work with `claude --resume <id>`,
  adding `--fork-session` for a new branch of the conversation.
  The [Agent SDK](https://platform.claude.com/docs/en/agent-sdk/sessions)
  exposes the session ID for programmatic continuation.

For future controls, key sessions by host, account, provider and native ID.
Keep display names, process IDs, Herd job IDs and handoff IDs separate.
The current pilot tracks its launch and exit. It cannot steer arbitrary
desktop sessions. For a different host, finish the current turn and use a
confirmed handoff with an approved revision and short reviewed brief.
Start a fresh native session there. Leave transcripts and credentials behind.

### Measuring hook reach

[Codex hooks](https://learn.chatgpt.com/docs/hooks) and
[Claude hooks](https://code.claude.com/docs/en/hooks) supply context.
UserPromptSubmit is the opportunity to plan ahead. PreToolUse may only
inform the next decision. It never denies, rewrites or dispatches work.
The recognizer examines shell text in memory and counts at most one build
attempt per matching invocation. Opaque scripts and other tools can escape
detection. No prompt, shell text or path is stored in coverage records.

Open Work Placement → Effectiveness or run
`herd effectiveness --week 2026-12-21` on each Mac. Under coverage,
prompts counts observed prompt callbacks. Subtract matched and capacity
to find quiet callbacks. projectBuilds is a subset of builds. These are
attempts, including commands that might never run. Missing callbacks
remain unobservable. Check provider trust separately from installation.

## Live activity

Open Work → Live in the Mac app or run `herd live` on either configured
development Mac. Suggestions shows recent recommendations and reported
decisions. All also includes build attempts, managed handoffs and checks.
Checks filters to jobs. The window polls every five seconds while visible.
An unavailable source is flagged and retried. `herd live --local` reads
this Mac's events without SSH. The Mini also supplies handoff states.
The feed shows up to 100 suggestions and 50 build groups per Mac from the
last seven days. The stored metadata expires after 14 days on ledger access.
Only configured Mac peers exchange this data. No prompts, command text,
paths, session secrets or handoff notes are included.

When acting on a suggestion with a Herd check, use
`herd decision SUGGESTION_ID followed --job JOB_ID` on the suggesting
Mac, substituting the actual choice and exact job ID. The check must be
requested after the suggestion by the same provider on the same Mac
for the same project (capacity hints are generic). Link once. A report
alone cannot prove execution. Only a linked worker execution timestamp
confirms the destination. A failed test can still have run on the
recommended machine. Reuse, plans and build detection never prove this.
Build guidance applies to subsequent work and has no decision ID.

### Codex session status

Run `herd sessions enable` on a Mac with the Little Herd commands installed.
In Codex review the new hooks under Settings → Hooks or `/hooks` in the CLI.
Start a new conversation. The hooks record session, turn and tool-call
identifiers, status and times locally. They do not store prompts, arguments
or tool results. They never approve, deny or run a request.

`herd sessions status` checks configuration only. `herd sessions disable`
removes these entries and keeps unrelated hooks. Without hooks, the watcher
uses Codex’s thread index and recent rollout events. A quiet conversation
can be stalled without needing anyone’s permission.

## One simulator per task

Install the optional Little Herd helper beside the existing `herd` and
`build-slot` commands on both Macs from a reviewed checkout. Install only
to a free path or to update this helper.

```sh
install -m 755 scripts/observation/herd-sim ~/.local/bin/herd-sim
herd-sim acquire layout-42 --runtime iOS-27.3@24C64 --device "iPhone 18 Pro"
herd-sim status layout-42
```

Use a unique, opaque key for each task. Omitting the key uses the current
Codex or Claude conversation. Reuse the same key and options across edits.
On the Mini, Underway matches active assignments to the originating conversation.
Use `--underway <id>` with the ID printed by `underway start` to distinguish
tasks in one conversation. Repeat it on status and release when using the default key. The label includes the Mac, model and runtime.
Use the latest lease for cleanup. Each successful acquire renews it.
For a registered simulator profile add `--project <alias>`. Use `--local`
for local changes or other work that cannot run on the other Mac.

A ready response gives the host, Xcode destination and lease. Run on that
host in the correct checkout, with `build-slot xcodebuild test -destination
"id=<udid>"` and the project's existing test options. Use a separate derived
data directory per task. Xcode can still create temporary parallel test clones.
The command never sends code or starts a build. Remote work needs a clean,
trusted pushed revision checked on both sides.

The Mini serializes assignments, checks the existing simulator plan and probes
the actual slot and runtime. Idle Simulator processes alone do not block a free
slot. It prefers the Mini when both qualify. A two-minute start window spreads
simultaneous requests across the Macs. The device stays assigned afterward.
Only build-slot controls actual test concurrency. Exit 75 means wait. A busy
assigned host can produce an alternative. To use it without losing state,
start a separate key for a clean trial and release both when finished.

After the last run, use `herd-sim release layout-42 --lease <lease>`. Release
requires a free slot and verifies the exact shutdown device, name, model and
runtime. Never target a shared device. After an interrupted create, acquire
again to recover the original device. If the device is missing or was renamed,
inspect it first. `herd-sim forget layout-42 --lease <lease>` removes only the
record and leaves the simulator untouched.
