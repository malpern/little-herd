# Little Herd — handoff

**Dec 30 · Task simulators.** The optional herd-sim command uses the simulator plan and live build-slot status. The Air had two simulator processes with its test lock free. It accepted a fresh Underway destination while the Mini was testing. The Mini holds the ledger. A short start window spreads simultaneous tasks, while build-slot remains the execution lock. No remote checkout or build is dispatched.

**Task continuation.** Both directions retain the sequence of reads and accepted
edits inside the broker. A proposed finish triggers another provider turn to
compare the selected requests with the working copies. It can continue work
without a new grant. Only a reviewed result proceeds to guarded writes. This
is a model review, not a test run. Existing time, file and turn limits include
the review. A limit or incomplete review leaves staged edits unapplied.
The original desktop conversation remains independent.

**Dec 30 · Task freshness.** A live watcher report can age past 15 seconds
mid-edit. Wait at most 25 seconds for a new observation, within the original
task deadline. Never retry a model call or file operation. Stop on a non-live
watcher or future clock skew. Recheck writers, source version and checkout
before proceeding. A ready member receipt precedes the actual exchange.

**Dec 30 · Codex startup.** Launch the isolated app server with
`--disable plugins`. A GUI-launched server could verify the account and start
a thread, then block opening a plugin marketplace manifest before the first
turn. A terminal-only check missed it. Repeat the disposable task from a
Mac app when changing this launch path. Leave desktop settings untouched.

Release the task lock explicitly after recording the result. A duplicate
descriptor held across fork can outlive close and mask the replay refusal.

**Dec 30 · Waiting on a provider.** Each whole-task provider step has a 90-second
limit within the existing ten minutes. Progress identifies the destination and
reports elapsed time in ten-second intervals. Stop is checked even on partial
provider frames. A timeout during review records an interruption before writes.
Start a new review to try again. Never replay the previous approval.

**Dec 30 · Phone rehearsal.** Run `scripts/handoff-rehearsal start` locally on
the coordinator to create two new private sample Git checkouts and enable their
phone offers for 24 hours. Only the stopped source and its 5% reading are
synthetic. Destination headroom, identity checks, phone consent and provider
calls are real. When Claude reports zero ordinary capacity, a sample can show
verified remaining paid extra usage, labeled on the task and preview. A review must match the built-in files. Approvals can consume
subscription capacity or extra usage. Rehearsals never register a project or
write a desktop transcript. Use `scripts/handoff-rehearsal stop` to remove
the rows. Finish or cancel active work first. Sample checkouts are retained
under Application Support/Handoff Rehearsal. Restarting uses new IDs.

**Dec 30 · Task handoff.** Select Review entire task on the phone for a
registered personal checkout. Check the branch, account labels, included
filenames and selected requests. Exclude sensitive files. Automatic filtering
cannot recognize every secret. Stop the original agent and all other writers,
check pending operations, then confirm once. Keep them stopped throughout.
Desktop conversations remain available and can resume independently.

The destination works through isolated, tool-free calls. It sees included
names, chosen excerpts and requested source files. It may change eligible
tracked text and create source or test files in included folders. Changes
are held in memory until the provider finishes. The coordinator checks for
conflicts before each write. Limits are 12 steps, ten minutes and 64 changed
files. No shell, tests, deployment, Git writes or persistent provider thread.
Stop takes effect at a safe check after delivery. A lost connection does
not imply cancellation. Check the Mac before resuming.

Writes are individually atomic. On interruption review the private
`isolated/tasks` receipts including `inFlight`, `changed` and the ordered
`edits` backup identifiers. Check the actual files and any displaced
`.original` before retrying. A new file has no original. Never replay a
partial grant. Completed backups are pruned after seven days on use.
The following single-file option remains available separately.

**Dec 30 · Phone-confirmed editing.** Underway can request that Little Herd
apply a single reviewed replacement proposed by the other subscription.
The user must first stop the original agent and check for outstanding work.
An explicit stop confirmation and a separate Replace file action cover
only the displayed project, accounts, session, snapshot and file contents.
The preview expires in five minutes. An approval must arrive within 45 seconds.
The original conversation stays available. Each new change needs fresh review.

A chat outside Git can choose a registered personal checkout in the private
phone preview. Project and file choices resolve on the Mac. The phone cannot
supply a path, replacement text or executable. Eligible files are small,
tracked, changed source files. The coordinator rechecks the watcher, helper
count, accounts, branch, commit, index and changes. A known conflict,
question, stale reading or Git operation blocks the edit even after confirmation.
A desktop agent can still resume independently. Keep it stopped and check
for deployments, background tasks and unsaved editor buffers yourself.

The Mac exchanges the reviewed file with a private copy using an atomic
swap. It does not commit, stage, run code or change branches. The displaced
original and receipt are in the private folder below under `edits/`. Match
the JSON receipt name to the `.original` backup. Check the working file and
receipt before retrying an interrupted operation. An applying receipt can
mean the swap completed before the reply. Inspect both files first. Keep any
concurrent changes. Uncertain receipts are retained for manual reconciliation.
Completed originals are pruned after seven days on use if unchanged.

**Dec 30 · Desktop to private draft.** Signed Underway can request an
isolated draft in either direction. The coordinator checks creator and
workspace evidence in local Codex records or matching Claude desktop and
transcript organization records. It requires matching personal logins and
refuses missing evidence. These local formats can change. Provider account
checks cannot freeze a login against concurrent changes.

The phone requests a private preview first. Only explicitly checked excerpts
go to the receiving subscription. No tools, resume, import or checkout access
are granted. The receiver can propose a replacement for a small tracked
file. Treat its response as untrusted text. A draft alone grants no write access. A changed snapshot needs fresh consent.
The signed caller can be checked with Underway's `--check-handoff`.

On interruption, inspect the private JSON receipts under
`~/.local/state/little-herd-jobs/handoffs/isolated`. A started receipt
blocks another attempt for that snapshot. A completed identical request
can recover its answer. Reconcile uncertain results before doing more work.
Old receipts are pruned after seven days on use. Previews and responses
travel separately from status in private encrypted iCloud fields.

**Dec 30 · Automatic recovery and isolated CLI reviews.** The local sampler
queues a Git checkpoint when a new, timestamped usage block arrives for an
eligible session in a registered checkout. A block must be under 15 minutes
old. The helper serializes saves and derives a stable record ID from the
session, root and block time. No agent, model, transcript read or remote
request is needed to save it. A shared account reading alone never triggers
this path.

**Dec 30 · Five percent and continuing on the phone.** With Underway running,
the signed helper can check first-party subscription windows every two minutes
for eligible recent personal desktop tasks. At 5% remaining or less, with more
capacity on the other account, it prepares filtered local excerpts. A waiting
task can skip an imminent reset. No model call or automatic sharing. Turn this
off with `herd handoff automatic off` or back on with `herd handoff automatic on`.
Missing identity or usage evidence suppresses the suggestion.

The phone requests a fresh preview before consent. A new Underway conversation
uses only selected material and later messages on the verified destination.
The Mac stores it privately and prunes idle conversations after seven days on
access. Follow-ups have no tools. Reopen the conversation after a disconnect.
If a reply was interrupted, clear its pending state before sending a new
message. Recovery never retries a provider turn automatically. No desktop
import or native thread link. The restricted Codex configuration required an
ephemeral thread in a disposable persistence trial.

Use `herd handoff automatic status`, `herd handoff automatic off` or
`herd handoff automatic on` on the coordinator. The default is on. Turning
it off leaves saved records and manual recovery available. Inspect the
private folder below for a finished checkpoint. If the checkout changes
or the helper fails, prepare another from the project root after it settles.
A checkpoint describes the working tree and cannot restore missing files.

Development trials only, outside the application bundle. Both providers
resumed disposable CLI conversations by exact ID. The Codex fresh-session
option for disabling subagents must be omitted on resume. A Claude weekly
limit event can coexist with a successful overage-backed response. Treat
only an actual terminal failure as a block. In both directions the source
and receiver clarified an input constraint, the receiver recovered 12
fixture markers, and a harness applied a strictly validated one-line answer
to the fixture. No model was given editing access. These were isolated tests
with a known task, not an unattended transfer or proof of desktop control.

`scripts/observation/test_review.py` exercises the development coordinator
without network access. Only synthetic sessions may be used with the
adapters in `review_trial.py`. Preflight and postflight login checks cannot
lock the account during a request. No authenticated client consent channel
or editing grant connects the trial to the apps. After an ambiguous launch
the local receipt blocks further attempts. Reconcile the session before any
new work. Never reuse a review receipt as permission.

**Dec 30 · Handoff capability matrix.** A checkpoint is local recovery, never
permission to start a successor. The old Move still declines Codex and now
also declines a paused Claude session.

| Origin or destination | Verified | Unsupported here | Unverified |
| --- | --- | --- | --- |
| Codex CLI | Login, account limits, listing, disposable read-only creation and exact resume | Legacy Move with Claude arguments | Exclusive editing, persistent successor and phone link |
| Codex desktop | Local socket, loaded-thread query and creator metadata | Controlling an unloaded thread through that connection | Safe pause, resumption and background work |
| Claude CLI | Subscription, enumeration, structured weekly-limit failure, tool-free review and exact resume | Asking an exhausted agent for another answer | Identity of earlier turns |
| Claude desktop | Session reporting and organization evidence | Treating a PID as exclusive control | Stopping every writer and proving ownership |
| Either direction | Synthetic checkout recovery, including staged and untracked paths | Unattended editing takeover, account crossing and bulk import | Physical phone delivery, desktop resumption and native import quality |

Use `herd handoff checkpoint claude:00000000-0000-4000-8000-000000000001`
from a trusted checkout root with the actual conversation ID. Optional
`--notes-stdin` accepts a JSON object of string lists such as
`{"tests":["Conversion test failed"],"questions":["Round fractional inputs?"]}`.
Supply only reviewed, non-sensitive notes. Patterns cannot detect every secret.
No notes are inferred from raw transcripts. The helper stores checkpoint.json
and brief.md in a private ID directory below
`~/.local/state/little-herd-jobs/handoffs/checkpoints`. The next preparation
prunes records after seven days. An interrupted write is never a ready record.
No automatic provider launch is enabled. After interruption,
inspect any completed record and reconcile operations before preparing again.
The fingerprint covers the index and listed changes only. Ignored files,
excluded contents and external actions require independent verification.

The local Codex app server can supply an account-scoped reading. Rollouts
and CodexBar remain display fallbacks. Do not attribute anonymous readings
to a thread. Claude status-line windows are documented but not wired in.
Only explicit terminal evidence can pause a thread. Context exhaustion and
reset dates still need a verified producer. Test fixture errors are not proof
of a provider writing that shape in every release.


**Dec 29 · Codex lifecycle and stale work.** The optional `herd sessions enable`
command registers observation hooks. Review them in Codex. Configuration is
not proof of event delivery. The watcher still reads database and rollout
state on machines without hooks. A newer turn wins over an old stop, and only
a reported request calls for attention. Internal and archived IDs go to the
companion as optional `retiredSessions` on each machine, never as agent rows.
An absent row alone is not evidence of closure.

**Dec 27 · An agent waiting for its own command is not waiting for you.** Claude Code
says `idle` when a turn ends, even when a test run or an upload it started goes on in
the background and will wake it. Those read as waiting. A start
(`toolUseResult.backgroundTaskId`), an end (`<task-id>` in a `queue-operation`) and a
stop (`TaskStop`) are all in the transcript, so one still open now means active.
- **Only starts in the last half hour count.** A server left running has no end, and
  would hide a real wait.
- The server also passes on `remoteID`, the name claude.ai has for a session, from
  `bridgeSessionId` in Claude's registry. Underway's iPhone app opens it. Seen from the
  Mini and the Air; linux had no session open to look at.

**Dec 26 · Watching a machine is one login, not one every ten seconds.** Little Herd's
logins were most of Linux's journal, which held ten hours before dropping entries.
The sampler (`SSHCommandRunner.sharedConnection`), `herd collect` and the job inbox
poll now each keep a connection open.
- **Only polls share.** Probes, moves, typed commands and starting a job still
  connect for themselves: a probe over an open connection would call a machine
  reachable after it had stopped letting this Mac in.
- **ssh gives up, rather than carrying on without sharing,** if `~/.ssh` is missing
  or the socket path is over 103 bytes. Both are checked first, and it then logs in
  each time as before.
- A key removed from a machine does not end a connection already open. Quit Little
  Herd, or run `ssh -O exit`, to be sure.

**Dec 26 · A machine that cannot be tidied says why.** Tailscale had begun asking for
a fresh sign-in before allowing SSH to Linux. `tidy` said only "no answer", and the
hourly clean-up skipped the machine without a word. The live view hid it, because
sampling reaches Linux by another route. `RemoteUnavailability.tailscaleSignIn` names
it; the clean-up mentions a failure once, on its second hour, and never a sleeping machine.

**Dec 26 · The Mini is the gate, not GitHub's Macs.** 18 of the last 40 hosted Mac
jobs gave up without starting, and the 15 that passed found nothing. (Two more, for #82 and
#83, failed after those merged: the hosted Xcode 26.3 rejects a test file that 27.3
here compiles. Nothing now builds on an older Xcode.)
`scripts/check --merge <PR>` runs everything here, including the phone's tests,
which nothing ran before. It refuses a branch that does not include `main`, so what
lands is what was tested.

**Dec 26 · Little Herd no longer offers to move a Codex chat.** It could only fail:
`SuccessorLaunch` starts every agent with Claude's arguments. The refusal is in
`TransferEligibility.verdict`, which the window, the phone, `move` and the drag all
ask, and it names ChatGPT's own Handoff. That has no command or link to start it.

**Dec 26 · Two reasons a session was wrongly waiting on you.**
- **Codex's helpers were listed as sessions.** Its "Guardian review" checks and the
  agents a thread starts share the `threads` table with real threads; `source` is
  JSON for a helper. They read as waiting, and filled the twelve places so real
  threads went unlisted. No App Server was needed.
- **An empty Claude registry read as "unknown".** It is what a machine has once
  its last session closes, so closed sessions there waited for two hours.
- An interrupted Codex turn now ages like a finished one, rather than waiting for
  the whole twelve hours the scan looks back.

**Dec 26 · A Claude session brings its conversation from any machine.** Only this
Mac's transcripts were carried, so one leaving Linux or the Air arrived with a
summary. The transcript is now fetched here, scrubbed if that is on, and sent on.
- **The source says where the directory really is** (`TranscriptCarry.locationQuery`).
  The project folder is named from the resolved path, and `realpath` here would
  answer for this Mac.
- The copy made on the way through sits in a private temporary folder and is
  removed when the carry ends, including when it fails.
- Done live: a session told a password on Linux gave it back on the Mini, and the
  Linux original closed. A move that starts on the Air has not been tried.

**Dec 26 · A finished move cleans up after itself.** Each live move left a
worktree, a `transfer/…` branch there and on GitHub, and a row in `claude agents`.
`MoveLeftovers` now removes all of them, hourly from the app and by hand with
`little-herd tidy` (`--yes` to remove).
- **Only what Little Herd made**, found by the `.live` marker beside the worktree.
- **Only once the session is over**: Claude lists it as `stopped`, or not at all,
  or it is `done` and its transcript has not been written to for 7 days. The week
  is Micah's choice. `blocked` is waiting for a person and never counts; `failed`
  is also what a reboot leaves, and Claude restarts those on the next message.
- **Only if nothing is lost.** "Is every commit on main" is the wrong question: a
  squash merge leaves none there, and a clean departure makes an empty commit that
  never will be. It asks `git merge-tree` whether merging would change main.
  Ignored files such as `.env` keep the folder, because `git worktree remove`
  deletes them without a word.
- **The machine a session left keeps a branch too.** It goes by the same question,
  once GitHub's copy is gone and it is a day old. Found by moving a real session.
- Every deletion names the commit it checked. A removal is silent; work that was
  kept is said once.
- **The handover note's fork is no longer saved** (`--no-session-persistence`), so
  there is no extra past session to remove. Checked with a real session.
- Breaking all six guards at once failed eight tests. The dry run on the real herd
  found one leftover, Kestrel on the Mini. A real session on Linux was left alone while
  open and lost all four traces once it was stopped.

**Dec 24 · The Codex limit no longer costs 41% of a core.** That is what the app
averaged on the Mini over its first hour on 0.1.104. All but about 5% was one
figure: once a minute it read the six newest Codex rollouts from first line to
last, 500 MB between them, for an entry 8 KB from the end. The comment above the
code said "read from the end"; it had never been true.
- `CodexRolloutUsage.read` now works backwards and stops at the first whole
  reading. There is no limit on how far back it looks. Old and new gave the same
  answer on all 184 of the Mini's finished rollouts, and one check went from 13
  seconds of CPU to 0.01.
- **The cost grew with the files, so no test saw it.** `didRead` lets one hold the
  reader to stopping early, since the answer is the same either way.
- The probe's own search of the same rollouts was measured and left alone: 0.15
  seconds on the Mini, 0.19 on Linux.

**Dec 24 · The CPU page says when each of its two totals is from.** The Mini showed
57% beside the chart and "Adds up to 70%" under the list. Both were right: the
first moves every few seconds and the list every thirty.
- The chart's figure now reads "57% now", and "70% at 1:50:48 PM, made up of:"
  sits above the list instead of below it, where it had to be scrolled to.
- They still differ. Making them match would mean showing an old figure as the
  current one, or scaling rows to a total nobody measured.

**Dec 24 · Linux can take Claude sessions again.** Its Claude moved from mise to a
system package, `/usr/bin/claude`. The probe did not look there, so Linux read as
having no agent. The path is now in the probe, the running-session lookup, the
step that ends the original, and `SuccessorBinary`, which accepts it only as that
exact path. Missing the last would have failed a move after its branch was pushed.

**Dec 24 · A move asks before it changes Claude account.** A moved session carries
on under whatever account the destination is signed in to, and nothing said so.
- **`AccountCrossing` compares organisation ids.** A machine's comes from
  `~/.claude.json`, because `claude auth status` over ssh reports the Air as signed
  out. A session's comes from its last `credential_org` record. Not
  `ownerOrganizationUuid`: that named another account in 52 of the Mini's
  transcripts, while `credential_org` agreed with the desktop app in all 95 it
  could be checked against. No names or emails are read.
- **Different accounts refuse in `TransferAssembly`**, so every route is covered.
  A drag or Live asks first, the command line needs `--allow-account-change` as
  well as `--yes`, and the phone is refused until its sheet can send
  `allowsAccountChange` (not built).
- **An account that cannot be read warns and goes ahead**, Micah's choice. Codex
  accounts are not checked, and nothing claims they are.
- Dry-run against the real Air and Linux with an invented account. No session was
  really moved between two accounts.

**Dec 24 · The overload badge needs a busy processor, not only a queue.** The Mini
showed 35 jobs a core with 48% of its processor idle, which the badge would call
overloaded.
- **It now takes four jobs a core and 70% busy, for two minutes.** It clears a
  minute after either drops: under two jobs a core, or under 50% busy. Memory is
  unchanged.
- Busy is averaged over the last minute, as load is. Replaying four days of `herd`
  history cut the Mini from 161 marked minutes to 60 and the Air from 239 to 171.
- `debugQueuedPerCore` counts as fully busy, so it still shows the item by itself.

**Dec 24 · The CPU page adds up, and the session probe costs half as much.** Micah
asked whether the list really showed what was using 100% of the Mini. It did not:
twenty `ps` rows came to about a third.
- **The CPU page now uses the `machine_use` reading Live already had**
  (`CPUBreakdown`): each agent with what it started, apps, then "Small processes"
  and "System and short-lived processes", and a line saying what it adds up to
  and when it was measured. A machine that sends no such reading keeps the old list.
- **A program that starts and ends between the two readings cannot be charged to
  whoever started it.** `ps` never sees it. It is in the last row, by design.
- **The probe's cost was macOS `grep`**, about 150 MB a second over transcripts of
  up to 100 MB. `little_herd_lines` uses perl, checked line for line against grep
  on 18 real files. One pass on the Mini went from 14 to 6 seconds of CPU, so there
  is no cache of unchanged files to keep right. `top`, for memory footprints, is
  now the largest single piece at about one second.
- **Two copies with the `.dev` identifier look like one app** to screen tools,
  which show the older one's windows. Check which process owns the window before
  believing what it shows.

**Dec 24 · Test copies keep their own history.** The mini lost three days of
the Air, Linux and the NAS. A test copy left running since Dec 21 knew only its
own Mac, but every copy used the same `history.json`, read once at launch and
written back whole every minute, so the last to save won. The installed app
loaded the test copy's version when it was next opened.
- `AppDataDirectory` gives every bundle identifier its own folder, for the
  history and the folder sizes. The installed app's is still `LittleHerd`;
  `scripts/debug-app` builds use `LittleHerd-com.malpern.LittleHerd.dev` and
  start empty there.
- **A build made before this still writes to the shared file.** Quit old test
  copies, wait two minutes, then reopen the installed app.
- Two debug copies running together still share one folder, being the same app.

**Dec 24 · A red menu bar item when this Mac is overloaded.** Micah wanted to
know without clicking that the Mac in front of them has too much queued. The
item now has three settings: Always, Only when this Mac is overloaded (the
default for anyone who had it off), and Never.
- **Overloaded is a queue, not a CPU percent**: four jobs running or waiting per
  core for two minutes, or a memory warning that lasts two. It clears a minute
  after load is under two per core and memory is normal. The numbers come from
  replaying four days of `herd` history; see `OverloadDetector`.
- **It watches from launch and samples only this Mac**, two kernel calls every
  ten seconds. The herd's samplers do not start because the item appeared; they
  start when its panel opens.
- One notification per rough patch, at most every half hour, following "Notify
  me when a machine needs attention". It ignores "Stay quiet when another Mac
  is watching", stays on this Mac, and is withdrawn on recovery.
- To see it without overloading anything, in a `scripts/debug-app` build:
  `defaults write com.malpern.LittleHerd.dev debugQueuedPerCore -float 8`, wait
  two minutes, then set it to 1. Delete the key afterwards.
- **The menu bar draws a label in one colour**, so the item is a rendered image.
- **`MenuBarExtra` writes `isInserted = false` when the item leaves by itself**,
  not only when someone drags it out. Believing it turned the setting off after
  the first recovery.

**Dec 24 · The update-signing key left the Mini's login keychain.** 0.1.100 was
built there a day earlier; why the key went is not known. 0.1.101 stopped after
notarization without saying why, because Sparkle's tool prints its errors where
the script was reading the signature. It was finished by hand with
`SPARKLE_PRIVATE_KEY` from the encrypted store, which reproduced 0.1.100's
published signature exactly. `scripts/sparkle-sign` now tries the keychain, then
the store, checks every signature against the key pinned in `Info.plist`, and is
tried on a scrap file before a release starts. **Never run `generate_keys`**: a
new key strands every installed copy.

**Dec 24 · Work Placement answers first.** Shipped in
0.1.101, on day four of the Dec 21 to 25 trial, so the Dec 26 review should read
suggestions before and after it separately. Micah found the machine-first list still too much when little was
happening: a person comes to learn how busy the machines are, why, and what to
do about it. Every page now opens with a sentence and shows only what backs it.
- **Live** is a headline, three machine cards, and the few things that explain a
  machine in trouble, with **Move…** beside a session. Nothing is blamed under a
  tenth of the machine, and the largest is called the reason only from half of
  the load. Everything else a machine runs opens from its card. Busy starts at
  75% and ends at 60%. Checks and lab guests appear only while there are some.
- **A placement suggestion is played back** for about ten seconds when it is
  under a minute old: each machine's verdict in turn, then the pick. It is the
  planner's own answer slowed down, it says nothing has moved, and the same
  answer is not shown again for ten minutes. A check a worker confirms, and a
  session being moved, travel between the cards.
- **Move…** uses the dashboard's transfer and its checks. It names what is
  missing on each machine, and never offers Linux a Swift build.
- **The sidebar is Live, Checks, VM Lab, History, Setup.** Activity, Handoffs,
  Effectiveness and Machine Activity open from History; Updates, Toolchains and
  the projects from Setup. Tags, links and launch arguments are unchanged
  (`WorkPlacementView.section(for:)`).
- `herd-handoff` keeps the planner's reasons for every choice, not only a wait.
  A machine whose helper predates 0.1.101 sends none, and Live says "Not chosen".
- **A real move started from Live has not been tried**, only its safety checks
  and a render of its steps. VoiceOver was checked by reading the accessibility
  tree, not by listening.
- **A headline that may grow needs a scroll view around it.** On a page without
  one the split view asked for its height at no width, and the whole window,
  sidebar included, was laid out off screen.
- **A relayed machine's hostname is the host it is read through.** The
  Sandpiper Pi says `mini`, and Live drew it as the Mini, quiet, while the Mini
  was swamped. A role now needs the right platform too.
- **The planner sometimes waits because it could not read a machine**, mostly
  the Mini under heavy load: 24 of 809 samples by midday. `herd collect` allows
  three seconds a command. Not fixed; for the Dec 26 review.

**Dec 24 · What each agent is using.** Also 0.1.101. Each working agent carries
whatever it started, and every open VM Lab guest is measured with it; apps, CI
jobs, other VMs and the system make up the rest of the machine's own CPU
figure. The order is by CPU, and by memory only while the kernel reports
pressure. An agent that ended its turn stays while it uses 2% or
more. Codex is one row because its sessions share processes. `MachineUse.swift`
holds the probe: one awk program over two readings two seconds apart, run by
zsh on the Macs and bash on Linux, every 30 seconds.
- **Agents a conversation starts write transcripts under its id**, in
  `<session>/subagents/`. Read as sessions they were five rows with one name.
  They are now a count on their conversation, which stays active for them.
- **Programs hold more memory than a Mac has** once it compresses and swaps:
  45 GB on the 24 GB Air. Shares are of what is held, never of what fits.
- **An agent is known by its process name.** It was matched on `claude-code/`
  in its path, and the `claude-code-fixed/` update left 15 of 17 sessions on
  the Mini unmeasured without a word.
- **`~/.claude/sessions/<pid>.json` ties a process to its session.** The
  working directory is only the fallback; two sessions can share one.
- **Resident memory counts shared pages again for every process.** The Macs
  use `top`'s footprint and Linux uses `RssAnon`.
- **A lab guest has a figure only when it is the one guest open and one
  unexplained VM is running.** Otherwise it shows a dash. The lab and the process list share no identifier. The Mini's usual
  one is the Claude app's own.

**Dec 24 · Linux sees little KeyPath work. For the Dec 26 review.** From Dec 21
the two ledgers held about 378 KeyPath suggestions, all in the full Mac lane.
Linux advice is a sentence appended to a Mac suggestion and is not recorded, so
its reach cannot be measured. The KeyPath portable check accepts only merged
master, so it cannot verify work in progress. Two KeyPath checks passed on
Linux and three were blocked. The Mini's receipts show 32 local KeyPath
`cargo test` runs. Consider pushed-branch portable checks, then a counted Linux
suggestion for Rust and script work.

**Dec 24 · One identity for test builds.** The mini kept asking for permissions.
Two causes were found. Five archives and release exports were registered under
the installed app's identifier again, although `scripts/release` clears them
when it exits; what registers them afterwards is not known. They were cleared
with `scripts/unregister-stray-copies`. And 13 QA copies had each been given an
identifier of their own, so each could ask separately, while plain debug builds
are recognized only by their exact contents. `scripts/debug-app` now builds one
identity, `com.malpern.LittleHerd.dev`, signed with the Developer ID, and
unregisters other worktrees' debug builds unless they are running. Measured
across a source change: the code hash changed and the signing requirement did
not. The build's UUID changes too, so macOS may still ask a rebuilt debug app
about the local network. Test builds are named Little Herd Dev, but Add Secret
still finds the installed app's Local Network row ambiguous: macOS has saved
allowed entries for old builds by path (two DerivedData folders and the
`machine-first-live` worktree), all shown as Little Herd.

**Dec 23 · Suggestion ledger contention.** Ubuntu CI found a SQLite lock
while concurrent hooks wrote suggestions. The hook now waits briefly for the
writer and commits coverage, suggestions and their session link together.
If the ledger is unavailable, guidance still appears and carries no decision
ID. A blocked writer and a forced transaction rollback are covered by isolated
fixtures for both providers. The work-placement trial stays advisory.

**Dec 22 · Memory warning explanations.** The Memory overview shows the
existing explanation in a visible preview when the pointer rests on a warning
column. Click the column to read the same explanation with memory usage details.
The warning and meter still use the live system pressure reading.

**Dec 22 · Portable placement advice.** KeyPath and Little Herd use the
approved portable recipes and cached Linux capacity in `herd plan`, Work
Placement, and Codex and Claude Code guidance. The advice is for independent
portable checks. Planning reviews the source and execution still requires manual
approval. Existing Mac suggestions keep their own IDs and trial accounting.
Dec 26 still owns direct SSH attribution and replacing Little Herd’s fixed
portable revision pin with an approval that follows everyday work.

**Dec 22 · Clearer Live status.** Machine cards label Total CPU and summarize
CI, VMs or other work from a fresh sampler reading. The machine inspector
shows top processes. Live keeps ended conversations under Recent sessions.
Ready for a message, Hold off, and Queued identify conversations,
recommendations, and admitted checks. Future wait suggestions save the
planner's reason with the event. Existing events retain their original
evidence. The routing rules, hook settings, and trial counters are unchanged.

**Dec 22 · KeyPath portable source review.** The Linux verifier scans
ordinary Swift files under Sources and Tests as text. PNG fixtures under
the Mac snapshot test directory may also change between reviewed revisions.
The Linux coordinator and worker both require policy version 2. Keep the
existing reviewed baseline and approve each exact commit in Checks. Scripts,
dependencies, tool configuration, executable files and links still need
review. The Mac branch submission rule and protocol stay at version 1.

**Dec 21 · iPhone Activity on TestFlight 0.1.0 (8).** The dashboard opens Activity next to VM Lab.
It groups current checks and agent sessions by Air, Mini, and Linux. Recent
results are tucked away, and a check’s details show any recorded suggestion,
placement reason, confirmed execution host, and verified result or receipts.
An agent report or timing match cannot animate a route. The animation plays
for a newly confirmed remote start observed across consecutive refreshes.

Activity reads the same `herd live` evidence through the paired watcher's
signed, read-only `/work-activity` endpoint. The response excludes workspace
paths and branch names. A temporary interruption keeps the last good reading
visible with a stale indicator. Older watchers show an update message.
The phone and watcher must both include the Activity change for live use.

PR #58 merged into the iPhone pilot. Internal TestFlight build 8 was
built from `d034785` and is available to Little Herd Internal. PR #59
merged the watcher into main. The Mini runs the signed, notarized watcher
from `d3e0790` as a private update. Its health and paired-read requirement
were verified. The prior signed bundle is retained on the Mini.

Xcode 27.3 passed 15 iPhone tests and 14 focused Mac watcher and projection
tests. Both PRs passed their hosted checks. On the Duo simulator, verified a
cover sheet and an unfolded inspector. The selected fixture check stayed
open through Air queued, Mini running, and five verified results. Replayed
genuine KeyPath records from `herd live`, including five profile tests on
the Mini and 525 portable simulations on Linux. An interrupted refresh
left the selected result visible and marked it last recorded. Verification
on the paired physical iPhone is pending.

**Dec 22 · Live KeyPath check.** The portable plan for `ad9046d` initially
reported “KeyPath inputs need review”. Reviewed the source changes and
verified the existing runner, dependency and toolchain inputs. Temporarily
applied the exact review on the Mini and Linux, then approved one check.
The phone's source feed recorded the Mini's Linux plan, the worker-confirmed
start and the result for the same check. Linux verified 525 simulations in
44 seconds after approval, with zero queue wait. Both machines restored the
prior review, and the result remained in Live. This run used the Checks
placement plan. A provider hook suggestion was outside this check's scope.

**Little Herd iPhone 0.1.0 build 7.** The iPhone app uses the native metric
toolbar, portrait and landscape orientations, and a machine grid that
uses the window width and keeps controls on either side of an active
vertical fold. Machine and VM Lab details use Apple's split arrangement
on roomy displays, including the tabletop fold. Narrow windows and
accessibility sizes keep continuous scrolling. The Watcher sheet and
selected machine stay open across display changes.

Build 7 combines the iPhone VM Lab from #53 and the Duo layouts from #57. In Xcode
27.3 Device Hub, verified the cover and inner displays in both
orientations, book and tabletop, machine lens changes, VM Lab, Watcher
pairing, and a fixture Move review. Added automated checks for compact,
wide, book, and tabletop window geometry. Verified live landscape Split
View beside Files. The dashboard, machine details, and Lab lanes and queue
fit the half-width pane. Lab rows stack when text and status do not fit
side by side, including at the largest accessibility size. The selected
Mini and Memory lens stay open when rotating back to the full inner
display. Physical iPhone Duo verification is pending.

**iPhone Activity watcher.** A paired iPhone can read Live placement through
the signed, read-only `/work-activity` route. It uses the same feed as Mac
Live and keeps receipt timing distinct from worker-confirmed execution.
The matching phone build is managed on the iPhone pilot branch.

**Dec 21 · Little Herd 0.1.95.** Sparkle build 99 shipped from
`48ed1d1` after #56. The signed app, automatic updates, bundled commands,
and GitHub Actions and idle VM Lab feeds were verified on the Air and
Mini. The exact PR Air suite and Mini release suite each passed 957 tests
with five skips and zero failures. The seven Mac CLI suites and all three
hosted checks passed.

KeyPath PR #1806 at `d4e1d1429` exercised the usual GitHub queue, running
and successful outcomes for a documentation-only change. The same exact
signed revision passed a 21-second virtual remap in a fresh Mini guest.
The feed showed preparation after guest readiness, idle readiness,
remap milestones through reopen, and three open lanes after independently
verified cleanup. These captured transitions verified the actual SwiftUI
indicators rendered in light and dark mode. Desktop access to the QA app
was unavailable. The optional standalone Work Placement pilot build has
a pre-existing reference to a method outside its single-file target.

**Dec 21 · Little Herd 0.1.94.** Sparkle build 98 shipped from
`5c0040d` after #54 and #55. The Xcode release suite recorded 953 passes,
five skips, and zero failures. Verified the notarized bundle, bundled CLI
and three open VM Lab lanes on both Macs. Automatic updates are enabled
on both. The Mini's installed app opened VM Lab in Work Placement, and
the dark-mode QA build expanded and collapsed a Live group with the
filled disclosure triangles. The Air's desktop was not inspected directly.

**Native macOS disclosures.** Inline details use Finder-style filled triangles
on the leading edge and native Mac buttons with accessible expanded and
collapsed states. Work Placement, Settings, agent groups, and the storage
browser use the same pattern. Folder scans start on demand.

**Checks and VM Lab activity.** Work Placement keeps both status feeds
fresh while Live or another page is selected. A red dot marks confirmed
execution. GitHub Actions is read-only and initially covers KeyPath and
Little Herd using the Mac's existing GitHub CLI login. Checks opens the
recent workflow list and links to the running or failed job when available.
A local check's inspector looks up the exact repository and commit.
Use `herd ci --project keypath --sha <full-commit> --json` to inspect the
same data from the CLI. VM Lab stays active through KeyPath setup after the
guest reaches Ready. A queued request or an idle Ready guest has no dot.

**VM Lab in Work Placement.** Live, Checks and VM Lab are adjacent pages
in the Work Placement sidebar. Window → VM Lab selects the same page.
The toolbar refreshes the lab when it is selected, and the lease inspector
opens from its guest card.

**Dec 21 · VM Lab timing rollout.** VM Lab is at `28e2696` on the Mini.
Little Herd 0.1.93 build 97 shipped through Sparkle at `42d6be7` and was
verified on both Macs after all 958 release tests passed. The deployed feed
recorded 519 seconds for one fresh KeyPath preparation and 23 seconds for a
passed virtual remap check. The first remap attempt failed at the Parallels
guest connection before input. The verified SDK transport passed on the same
lease, with the failed event retained in the rollout capture. The installed
Mini view showed the confirmed reopening milestone. The disposable lease
was destroyed and cleanup verified.

Little Herd iPhone 0.1.0 build 6 comes from PR #53 at `5f06e16` with a
build-number stamp. Apple processed it and it was assigned only to the
Little Herd Internal group. The Mini watcher refused an unsigned lab read.
The physical phone check still needs iPhone Mirroring to be unlocked or
the pilot opened on the phone.

**VM Lab timing and iPhone relay.** Mac guest cards keep setup and remap
elapsed times separate from lease expiry. Typical ranges describe total
duration for their own recipe. In the separate iPhone companion, VM Lab
uses the paired watcher's signed, read-only `GET /vm-lab`; it never sends
control requests to the lab. The watcher probes only when asked by a paired
phone and shares briefly cached readings. Older watchers can still serve
the original machine dashboard.

**Dec 21 · KeyPath check milestones in VM Lab.** The ready guest card and
lease inspector show the KeyPath virtual remap check when its harness reports
one. The newest confirmed milestone follows the harness’s signed app,
baseline, remap, and reopen checks. The CLI includes the same optional
`check` field. The VM Lab window can still read snapshots from earlier
controllers. The rollout verification is recorded above.

**Dec 21 · VM Lab Mini CPU.** The installed 0.1.91 window read all three live
lanes on the Mini but omitted its CPU meter. The local machine entry has
hostname `localhost`. VM Lab and Live now share the configured machine
matcher, which can identify the local Mini by name and remote Minis by
their hostname.

**Dec 21 · VM Lab board.** Work Placement → VM Lab and `herd lab --json` read
VM Lab’s versioned snapshot through the Mini console account. The view shows
real Parallels and Tart capacity, leases, visible admission waiters and the
clone volume and console checks. A request with a stable ID moves from waiting
through admission into its slot as the controller records the change. Reduce
Motion disables the move. Work Placement → VM Lab shows stacked provider
cards. Click a guest to open its lease details in a sheet.
Older leases can lack a requester label. The lab returns capacity-busy rather
than retaining calls in a durable job queue. Run the richer VM Lab doctor when
investigating health. VM Lab PR #57 is installed on the Mini console account
at `96330ba`. Its first production snapshot agreed with preflight and the
lease inventory: two Parallels lanes, one Tart lane, all open, 100 GiB reserved
and a live Parallels console. Little Herd PR #49 passed the full macOS suite
and observation checks on macOS and Ubuntu before merging. The next ordinary
lab run will verify transitions with real admission and setup events.

**Dec 21 · Live emphasizes current machine load.** The Machines cards show
sampled CPU on the dashboard’s vertical meter and call out memory pressure.
Active agent rows describe the current task
and, when sampled, show local process CPU in logical cores beside a four-core
meter. Waiting and stopped
sessions move into a disclosure. Completed checks stay in All activity and
Checks. Recent plans and in-flight checks stay on the board, with its existing
movement triggered by a worker-confirmed start.

**Dec 21 · Little Herd is the second Linux-to-Mini recipe.** In a clean
Little Herd checkout on Linux, submit a pushed branch with
`herd job submit mac-test --project little-herd --agent codex` (or `claude`).
The Mini must enable a dedicated Little Herd branch namespace in its
Linux request policy. Live and `herd job list` surface the exact commit for
approval. The worker uses the installed signed release as the reviewed
baseline and runs the existing ten workload tests on the Mini. It checks
Git ancestry, package lock, Xcode and SDK, and reports the verified count
back to Linux. Use a branch based on the installed release. Changes outside
ordinary Swift files and documentation need a project review. Standard Mac
requests for Little Herd still use the usual Air or Mini placement.

**Dec 21 · Linux requests a Mac check.** Candidate on
`feature/linux-mac-check-requests`, stacked on PR #44. The isolated workflow
submitted KeyPath d89dfad from Linux as request
`b8af92871d5240dd8f6379847252f38c`. The Mini pulled the request through its
existing worker SSH connection. A direct approval attempt on Linux was
refused. The request waited for the lab reserve before the normal Mini
approval. The pinned checkout passed all five profile tests, including the
Linux-authored test, in 175.51 s from import, with 105.46 s execution, 0.165 s
slot wait, and A/A grades. Linux read back the same request ID, SHA and
verified count. The native QA inspector showed Linux as the source, the branch
and commit, and confirmed execution on the Mini. Keep this job out of the
ordinary-use timing baseline.

The inbox, approval, queue and Live status are shared. The first reviewed
recipe is the KeyPath focused Mac check. Other projects need an approved
origin, check inputs and permitted runner, and can reuse the same transport.
All seven CLI suites and nine focused native tests passed. A sandboxed Linux
install upgraded the managed worker and refused an unrelated executable.
Production opt-in requires matching helpers and a Mini namespace policy.

**Dec 21 · Per-check KeyPath Linux revisions.** Candidate on
`feature/keypath-portable-revisions`. The Mini resolves merged KeyPath master
without checking it out. The private policy on the Mini and Linux records the
reviewed baseline. Ordinary Mac source, test, translation and documentation
changes can advance the check. Changed scripts, dependencies, toolchain
requirements, links or other inputs block the request before approval. The
worker verifies the policy, approved commit, branch ancestry and final inputs.
Work Placement and the CLI show the same blocker. Existing KeyPath Mac and
Little Herd check policies still apply to those lanes.

An isolated Mini coordinator and Linux worker used the installed a4ffa48
review and ran 8b6c321 from the real merged branch. Linux verified 525
simulations plus the script checks in 42.98 s total (6.85 s setup, 35.58 s
execution, zero queue, A/A). The next Mac-only tip c1b09c0 was ready for a
separate approval. With the earlier reviewed 5794612 baseline, the real
changed Kanata dependency at the same c1b09c0 tip blocked planning. An approval
attempt preserved the blocked row and sent nothing to the worker. An isolated
Git fixture advances master between plan and approval and confirms that
staging still uses only the reviewed request revision. Reinstating the
tip-only rule or ignoring a dependency change fails the new tests.

The QA app showed the blocker and remedy in Live and the commit in the
approval sheet. The full Mac suite passed 953 tests on the Air, and all seven
CLI suites passed. Keep the pilot rows outside ordinary-work timing. Release
the coordinator and Linux worker together before enabling this protocol in
normal use. Restore the previous worker and matching coordinator after active
jobs settle to roll back.

**Dec 21 · Portable checks released (0.1.89, build 93).** PR #43 was merged
and Sparkle published commit 89e66f3 at 09:11:56 Pacific. Both Macs installed
build 93 with automatic updates on. The released Mac suite passed 952 tests
locally and all three hosted jobs passed on the tagged revision. The PR's
hosted app job was cancelled twice before allocation. It was merged with the
approved exact-head Mini fallback and green hosted CLI jobs.

The normal Linux worker runs matching release helpers. Updated source pins
are private on the Mini and Linux. Qualification used the normal CLI and
queue, with Manual attribution. Keep these IDs out of the working-week
baseline. KeyPath `8c1a457f4ebe4c3f9c0d109d02f4df96` at a4ffa48 passed 525
simulations and script checks from the Mini. Its setup was 4.45 s and execution
35.86 s. Little Herd `792bfc6501f84081beff84cc4eb52960` at 89e66f3 passed
seven suites from the Air. Its setup was 2.80 s and execution 0.85 s. Both
waited zero seconds in the queue and graded A/A. The CLI on both Macs and
the installed Mini Live view showed both verified results under Linux.

The first post-update plan waited for fresh fleet samples and launched no job.
The collector recovered after two fresh readings. Future changes to either
project's reviewed main require a matching source pin update before new runs
can start. Keep the archived priors together with the previous coordinator
release when rolling back. Existing receipts remain available after a pin
change.

**Dec 21 · Machine-first Live.** Machines opens with the Air, Mini and Linux.
It uses the dashboard's active sessions, with provider icons, project icons,
session titles and short activity. The machine name and avatar lead each card.
Work rows share an icon column, with task and status underneath the machine.
Hover opens a compact preview aligned to its row, using process CPU and memory when
available. Click the same row for the native inspector, which stays selected
as new readings arrive and labels a missing sample as last seen. Check retries
keep the failure visible on the board. A linked Herd check moves across machines
only when the feed advances from a known origin to confirmed worker execution.
A completed receipt or an agent report can appear in details without replaying
a remote start. The earlier All activity, Suggestions and Checks lists remain
available. This is presentation work for the existing trial data. The Dec 26
review still owns attribution for direct SSH checks and recording the decision
reason at suggestion time.

**Dec 21 · Settings and Live presentation (0.1.87, build 91).**
Settings opens in General. Machines contains the saved fleet, Handoffs
contains move settings, and Advanced contains the watcher, iPhone pairing,
push delivery and custom commands. Existing preference keys, defaults,
permissions and confirmations are preserved. Live puts the suggested action
first and keeps the project, agent, origin, and execution evidence together.
The same filters and data sources are used. Direct SSH attribution stays
on the Dec 26 review agenda.

For the Dec 21–25 trial, use the GitHub release publication time and each
Mac's reported installation time when comparing activity before and after
the UI update. A change in engagement can reflect the layout and labels.
The release does not change hooks, routing, receipts, or decision rules.

**Dec 20 · Build results in Work Placement (0.1.86, build 90).**
Live → Checks and `herd live` include completed build-slot runs in
`builds` with operation, host, completion time and passed/failed outcome.
A unique timing match suggests an agent. Other completed runs appear once
as Build with Agent unknown. Expand a group to see retries. A nonzero
exit remains visible even after recovery. Never parse output or infer
success from a provider callback. A missing completion stays unconfirmed.
Only supported commands in configured projects have receipts.

Effectiveness and `herd effectiveness` separate `localReceipts` (all
recorded on this Mac by start time) from `buildOutcomes` (per provider
for suggestions on this Mac, including matching receipts on the peer).
These overlap. Do not add them to one another or to verified queue jobs.
The December 21–25 trial uses the existing markers and hook trust. No config
migration. For rollback, restore the prior app with its bundled helpers.

**Dec 20 · Unified Mac update (0.1.85, build 89).** The Mac sources and
tests from 52577cc are integrated, including the watcher, pairing,
Claude Desktop archive and session transfers. The iPhone target stays
on its branch. Both standalone Work pilots were backed up after checking parity.
The first combined local run passed 945 tests with five opt-in skips.
Keep a backup of each prior app and its three CLI files together.

Work Placement → Live and Effectiveness distinguish reports, linked
Herd checks and external commands. Only a single recent prompt suggestion
can be attributed per session and turn. A direct local tool return gives
local evidence. A unique completed slot receipt provides an inference,
including over SSH. Without a post hook the start must be within two
seconds. Ambiguity, unsupported scripts and missing evidence never imply
a refusal. Generic pre-command guidance applies only to future checks.
Record enabled hooks separately from verified provider delivery.
Check actual coverage during the working week before expanding.

Use Work Placement → Updates or `herd updates status` to compare both
Macs. Link the three commands in ~/.local/bin to their matching files
in /Applications/Little Herd.app/Contents/Resources/Placement. The
signed pin and time come from the stamped release commit. If main
advances, exact main checks stop until a new release. Do not silently
re-pin. Use `herd observe codex|claude enable|disable` for completion
hooks with trust approval. The opt-in marker is
~/.config/little-herd-observe/receipts-enabled (build-slot 8606ae3).
Rollback removes that marker, disables the added hooks, sets
`herd updates manual`, and restores the saved app and helpers together.

**Previous deployment, Dec 20, 2026.** Sparkle v0.1.72 build 76
(f0ab32d) is live and running on the Air. The Mini had a private build
87 with additional session-transfer features. It now runs a locally
notarized Mac build 0.1.84 (88) from 52577cc with the same Live view.
Keep that build private. Only supersede it with a feature-compatible
release and a build number above 88. Prior apps are under
`~/.local/state/little-herd-backups`. The Work pilot and both helpers
were updated on both development Macs. No iPhone changes.

After the first hosted compiler timed out in placement, edf7b8b split
the view. Release CI passed. The public and private Mac test runs
reported 864 and 945 tests respectively, each with five opt-in skips.
Sparkle signing used the encrypted key via stdin and verified the
archive against the pinned public key before and after publication.
Both Macs saw 47 events including a new Mini build hint. Linked matches
and mismatches were demonstrated with isolated fixtures only.

**Dec 20 · Live activity.** Work → Live and `herd live` combine the
development Macs' metadata over existing SSH. Suggestions opens first.
Choose All for build guidance and handoffs or Checks for queue activity.
Update both herd and herd-handoff together on each development Mac.
A reported choice is distinct from linked execution. See the
[decision command](../scripts/observation/README.md#live-activity).
KeyPath fleet and direct local work still need a reported choice.
Test the feed with test_live.py. Roll back both helpers and the prior
app together. The added SQLite tables are additive. Keep trial data.

**December 20, 2026 · Mac suite.** Reproduced four failures on 805732e1
under parallel Swift Testing. The main actor could resume a test before
the work it expected had even started. Rehearsals now wait at controlled
phase boundaries in tests, and clearing tests inspect the scheduled action.
The watcher test advances two samples with isolated history and alert delivery.
Keep command argument and empty recovery body coverage in the transport test.
Production delays stay the same. Xcode 27C47 on Mini reported 858 passed,
zero failures and five opt-in live harnesses skipped after the change.

**State, 15 November 2026.** `v0.1.71` (build 75) is the live Sparkle release.
It brings the native iPhone relay and signed TestFlight pairing to the public
Mac build, along with the DSM low-space alert that shows how full the volume
is. Build 75 supersedes the mini's local build 74 and the public 0.1.70
build 71. All 863 Mac tests passed. The live feed and its downloaded archive
passed the pinned Sparkle key, code-signing, and Apple notarization checks.

The release script accepts `--build` when a public release needs to supersede
a locally installed candidate. The Air archived and notarized build 75
through that script. Its non-interactive session could not read the Sparkle
login Keychain item, so the same ZIP was signed using the existing encrypted
Sparkle key via `sign_update --ed-key-file -`. The result verified against
the same public key pinned in 0.1.70 before and after publication.

`v0.1.70` kept the designated watcher sampling with the dashboard closed,
sent outage and recovery alerts through the configured command, and read
structured Codex Cloud task data when supported.
Four Swift Testing `#require` calls shadowed their helper on the CI toolchain.
The helper names were fixed in `99089a3`, and
[main CI passed](https://github.com/malpern/little-herd/actions/runs/43632757562).
The latest stable macOS is 27.2.1. The deployment target is still macOS 15.

**The iOS app is on draft PR #36 (`ios/spike-1`), not on main.** On 15 November
at 11:15 a move started from a physical iPhone (build 3) landed on linux. The
mini ran Mac 0.1.74 (build 78, `ca23009`), and the session's full conversation
was carried there (`--resume --fork-session`). It took three attempts; the fact
"A phone move found two bugs in the machine probe" has them. The successor
still runs once in `-p` and its workspace is deleted, so the moved session
cannot be talked to afterwards. That is roadmap item 10. The earlier
27 September landing used the phone path from the command line (item 6).

Items 13, 14, 15 and 17 closed on 6–7 September. Their decisions are in
**Hard-won facts**. The first build whose transfer worked against a real
session was `v0.1.64`. Before it, the agent
identifier reached `--resume` with its provider still on the front, and the
mini's agent — which lives inside the Claude desktop app's bundle — was refused
by the binary allowlist after the branch had already been pushed. Both were
found by moving a session from the command line, which is why that verb exists. `0.1.61` was the
first build that could move work: `startsTransfers` is `true`, a session has
been transferred from this Mac to the mini twice, and the read half of the
command line ships with it. `0.1.62` added a name on a hovered agent and
the harness that can finally draw a hover state; `0.1.63` fixed what that name
said, gave the cards their tooltips back, and taught Little Herd what Codex
calls a thread.

**The transfer is on.** `endDrag()` reports an accepted drop,
`MonitorModel.beginTransfer` runs the whole seven-step move, a strip in the
header band says which step it is in and offers to stop it, the card carries a
progress bar across its foot, and a finished transfer opens a window showing the
diff that came back. Development builds rehearse the strip on a timer instead
(`rehearsesTransfers`), which is how the wording and timing were judged.

**The dashboard follows the website's miniature of it: four metric tabs along
the bottom, and a header that says one thing.** The pull-down they replace is
gone, and so is the AppKit machinery behind it. `Memory` is what `RAM` is
called now.

**The agents ride the animals, and the design is built.** Decided by drawing it
rather than arguing about it — seven placement studies, in
`~/Desktop/little-herd-explorations` on the mini. What ships:

- a deck of agent icons behind each working machine, leaning so more than one
  is visible, with a count when the deck is deeper than three
- **no card around them.** An application icon is already a rounded,
  self-contained mark; a frame around it frames a frame, and a fan of six
  became eighteen edges
- pointing at a machine raises its deck into a row above the herd, larger than
  it rested, and lowers it back to the deck's size when the pointer leaves.
  **The herd used to dim while one machine was read, and no longer does** —
  three animals fading every time the pointer crossed one was a large gesture
  for a small question, and the rise turns out to say whose fan it is on its
  own. Judged by looking, which is the only way this could have been settled
- a session starting raises the deck on its own for a couple of seconds
  *without* dimming the herd: an arrival is news, a pointer is a question
- an agent can be picked up and carried across the herd; an animal that could
  take it lifts to meet you, one that could not does not answer
- more agents than the window holds end on a round `+` that opens that
  machine's AI page

**The deck has since been watched and tuned**, which is what settled the
three constants this file once listed as unjudged. The rise was given mass; the
deck became one object that moves rather than two that swap, which is what
stopped it animating twice and flickering as the pointer crossed a card; and it
comes back down instead of being taken away.

**Asking permission is a setting, off by default**, and its per-machine setter
lives on a machine's AI page. See item 4.

**The website is live** at <https://malpern.github.io/little-herd/>, and the
README is a front door that matches it — the hero is baked from the site's own
art, scrim, and wordmark by `scripts/make-readme-hero.swift`, because a README
has no CSS.

**Four releases went out on 25 August.** 0.1.38, memory pressure: the warning
explains itself and names the application worth quitting, swap is measured on
this Mac and on Linux and reported only while it is being written, hovering a
machine puts that machine in the header, and signing in to a Synology says
*which* check refused the certificate. 0.1.39, destinations: a machine no
longer claims it can sign in, and there is a Check that asks. 0.1.40, the AI
panel: rows led by the agent's own icon with the state as a badge on its
corner, progress shown in the row while the work happens, and finished sessions
no longer a group. 0.1.41: the fix for what 0.1.40 broke — a session no longer
vanishes the moment it answers you — and the removal of the destination
interface, which was a permission and a placement decision for a move that
cannot happen.

**Little Herd is free for now, paid later.** The paid shape stays recorded and
unbuilt; see *The website* below, which is also the material review.

Five releases went out on 20 August, and three of them were fixes for things
the first two shipped:

    0.1.33  destination eligibility
    0.1.34  agent versions per machine
    0.1.35  an empty directory no longer takes a machine off the dashboard
    0.1.36  the per-session CPU meter, working for the first time
    0.1.37  the window stays on screen, with a margin

and one on 25 August:

    0.1.38  memory pressure explains itself, and swap is measured
    0.1.39  a destination says whether it can actually sign in
    0.1.40  the AI panel is rebuilt around what is running
    0.1.41  a session stays visible after it answers; destination UI removed

and four on 26 August:

    0.1.42  Codex sessions renameable; hovered headers removed from every panel
    0.1.43  agent tokens on the CPU screen, and the drag that carries them
    0.1.44  a hover card on a token, and a click that opens the AI page
    0.1.45  the drag asks each machine what it could actually take
    0.1.46  a session that starts says so — which fired essentially never
    0.1.47  the fix for 0.1.46: it now waits for somebody to be looking
    0.1.48  cards open beside their token, and can be dismissed
    0.1.49  the metrics move to tabs along the bottom; agent tokens hidden
    0.1.50  the fix for 0.1.49: the tabs were clipped by the titlebar band

ten more between 27 and 29 August, and six of them are the transfer:

    0.1.51  the window measures itself as content plus titlebar
    0.1.52  the herd holds still as you change metric; backups in the guide
    0.1.53  the tab mark has two levels, and reddens for a machine in trouble
    0.1.54  the agents sit behind the animals, with no card around them
    0.1.55  the deck rises, answers an arrival, and can be carried
    0.1.56  the transfer's constraints written down before anything is built
    0.1.57  the shell taken from a successor; an allowlist was never a fence
    0.1.58  the transfer machinery: departure, pilot, successor, coordinator
    0.1.59  a drop reaches the transfer, with the door held shut
    0.1.60  a strip to watch it and stop it; a machine is an account on a host
    0.1.61  transfers on, and Little Herd answers questions from a shell
    0.1.62  a hovered agent names its project, in the band the readings vacate
    0.1.63  it names the *work* instead — the folder was the wrong answer; a
            card gets its tooltip back and Codex threads their real names
    0.1.64  a session can be moved from a shell, and a transfer to the mini
            works for the first time
    0.1.65  refusals move to before the push; the herd stops showing the app's
            own sign-in probes; `transfers` says what has been carried
    0.1.66  sign-in verification works again; a session's transcript can be
            carried and resumed instead of briefed (off by default)
    0.1.67  a machine that is not ready can be made ready — a clone or an
            install offered from the CLI or a drop; a carried transcript is
            scrubbed of recognisable secrets before it leaves

0.1.61 is the one that matters: the diff window, the progress bar across the
foot of the card, both context menus rebuilt in AppKit because SwiftUI drops
their icons, the six fixes that turning transfers on actually needed, and the
read verbs (`machines`, `sessions`, `destinations`).

**0.1.33 shipped a bug that could take a machine off the dashboard entirely** —
an empty directory aborting the probe under zsh. Nothing in this herd tripped
it, which is exactly why it survived a release. **And the session CPU meter had
been broken since it was written**, in four independent ways; both stories are
in the facts below.

Watched in the running app on 20 August, not only rendered: the Settings
checkbox ticks, persists into `machineConfigurationsV1`, survives a relaunch,
the AI panel's Destinations section appears under a waiting session, and a
machine's AI page lists what it has installed. Doing that found four defects a
green suite and eight renders had all missed — every one is in the facts below.

Eight releases went out on 19 August. **Two of them — 0.1.30 and 0.1.31 — were
published without the features their notes announced**, because a merge failed
silently inside a pipeline; both have been corrected on GitHub and the cause is
in the facts below. Check that a tag contains a commit before believing a
release contains a feature.

**There is a preview harness, and it has earned itself repeatedly.**
`PanelRenderHarness` writes PNGs of real views at their real widths, because
tests run inside the app bundle and `ImageRenderer` can do there what a preview
does in Xcode. It has now caught: a session from last week reading "213h ago";
a sentence wrapping and stranding "has averaged 8%."; a row marked ambiguous
against a row hidden inside a collapsed group; a warning dot that faded to
invisible on a light background; a header number wrapping to two lines; a
context ring drawn in `.secondary`, the same tone as its own track; and two
64-character fingerprints truncating to `Expected aa…bbbbbbbb`, which a passing
test had asserted the presence of for a release and a half. Not one was visible
to a green suite. **Render a view before shipping it.** It now also draws the
three hovered headers at the 68 points the header area gives them, which is
where the CPU one was caught still reporting cores.

Four things it cannot see, and one it used to draw wrong. It renders neither
`ScrollView` nor a lazy stack —
the first version wrapped both, wrote a blank image and reported success — nor
a `Form`, which is why the sign-in sheet renders with a blank band where its
fields are. **A `.borderless` or `.link` button draws as a yellow no-entry
placeholder**, so the Settings rows render with one where the remove button is
and another where the NAS's "Connect…" link is; an ordinary bordered button in
the same suite draws correctly, which is how that was pinned on the style rather
than on the row. And it cannot show a hover state, so anything that appears on
hover has to be checked in the running app: the AI panel's section chevrons are
unverified by eye. Tooltips no longer need the eye — read `AXHelp` off the
running app's accessibility tree instead, which is the same string macOS shows
and can be had for every machine in one command. See the method notes; the
mouse turned out to be the least reliable instrument in the room. The one it
drew wrong was every `NSViewRepresentable` in a fixture, including the herd's
own right-click menu — see the fact below; the fixtures are honest again.

**The Synology hardware is fixed.** Drive 2 was replaced on 17 August 2026 — a WD40EFZZ
(4 TB, CMR) for the WD30EFRX that had shed 231 uncorrectable sectors. Pool
`reuse_1` rebuilt overnight and now reports `normal`, raid status 1, 4/4
devices, every drive at `unc=0`. Time Machine on the mini was paused for the
rebuild and is back on — verified: `AutoBackup = 1`, last backup
2026-08-17 21:54, one running since. The extra 1 TB stays stranded until a second 3 TB drive is
replaced; SHR needs two disks larger than the rest before it can use the space.
All three survivors are the same age and batch as the one that failed.

## What the 0.1.15 → 0.1.21 run did

Started from "write view tests" and became eleven releases. The view work
extracted display decisions out of SwiftUI bodies into `MachinePresentation.swift`,
which immediately exposed two live bugs — the same machine reporting two
different statuses, and a fix that had landed in one surface but not its twin.
Then the audit leftovers, drag affordances, sustained-load alerts, a
sign-in-lost alert, remote CPU measurement, and a Finder-style folder browser
with a Full Disk Access flow.

## Hard-won facts

**Some machines must never be logged in to; they report instead (`relay`).** The
Sandpiper Pi is production: SSH there needs dev mode, and every login pages its
owner, so a ten-second SSH sampler would fail all day or page all day. It pushes a
`key=numbers` report outbound every 10 s (sandpiper `deploy/pi/herd-report`) to
`herd-relay-receiver` on the mini (dotfiles), which keeps the latest at
`~malpern/.local/state/herd-relay/<name>.txt`. A `.relay` machine's `hostname`/
`sshUser` name the **relay host**, and `relayReport` names the file, so anything that
would SSH to "the machine" (actions, folder scanning, resume commands) must refuse a
relay machine or it lands on the mini. Rates come from the report's own
`reported_at`, not our clock: reading an unchanged file twice must not read as idle
CPU (`RelayMetricsSamplerTests` breaks if it does). Older than 60 s means "no report".

**Read every field before trusting one.** This bit twice in a day.
`raidType: single` does not mean "no redundancy" — it means one RAID group;
`hasParity: true` and 8.99 TB from 4×3 TB were the tells, and the previous
handoff had it wrong. `up_time: 2043` is hours, not days. Both were arithmetic
mistakes dressed as facts, and both changed the advice completely.

**macOS has no shell-readable CPU counter.** `kern.cp_time` is FreeBSD;
`top -l 1` and `iostat -c 1` report since-boot averages far too coarse to
difference. A remote Mac's CPU therefore comes from `iostat` watching for the
whole sampling interval, which paces the loop — verified live at 1.09 s and
10.08 s.

**`AsyncStream.onTermination` fires on task cancellation, not on `break`.** An
earlier version hung process termination on it and assumed a consumer leaving a
`for await` was enough. It is not, so nothing was terminated and a `du` walked
/System after the app quit. Cancellation now comes from
`withTaskCancellationHandler` as well.

**`du` full-buffers its output to a pipe.** Measured: `du -sk /bin /sbin /usr`
delivered all three lines in the same millisecond; separate invocations
delivered `/usr` 160 ms later. Streaming the reader cannot help if the writer
never writes, so each path gets its own `du` inside one shell command.

**`used = total − available` is right, and the obvious correction is wrong.**
A Mac's startup row is one volume of a container whose siblings are not listed,
so what it reports using is the sealed system alone — 17 GB where the container
holds 945 GB. Believing it reads a nearly full disk as a quarter full.

**`SYNO.FileStation.DirSize` is unusable on this DSM.** It starts a task,
returns an id, then answers 599 — "no such task" — to every status call, on
both API versions, for two shares. Measured against the live NAS.

**App Transport Security decides before your delegate does, and a command-line
probe cannot see it happen.** This is what "Little Herd cannot sign in to the
Synology" was, after an evening of ruling out eight other things. ATS runs its
own system-trust evaluation, and a certificate that fails it is refused *before*
`URLSession` asks the delegate — so `SynologyTrustEvaluator` computed the
correct pin, returned `useCredential`, and was overruled, surfacing as
`NSURLErrorDomain -1200`. The tell was one line in the app's own log,
`ATS failed system trust`, sitting beside a TLS trace that had been read a dozen
times. The fix is in `Info.plist`, with the reason next to it.

The previous session's decisive evidence pointed the wrong way for a reason
worth keeping: **a command-line tool has no `Info.plist`, so ATS never applies
to it.** "The same algorithm works outside the app and fails inside it" was
true, and was not about the algorithm. The instrument that settles this in 34
milliseconds is a test in the hosted bundle — `TEST_HOST` runs the suite inside
the real app, so it inherits the real `Info.plist` — and a sign-in with a
deliberately *wrong* password separates the layers: a working transport answers
`400 Wrong account or password`, and only a TLS failure looks like a TLS
failure. Testing the thing that was broken needed no real credential at all.

Three smaller facts fell out of it, each measured rather than reasoned.
`NSAllowsLocalNetworking` does not cover a tailnet name — `nas.tail9d0bb8.ts.net`
is fully qualified, so it is not "local" to ATS however local it feels. An entry
in `NSExceptionDomains` still binds when `NSAllowsArbitraryLoads` is true, which
is why the update feed keeps the ATS floor while a NAS on any name at all does
not. And the fix this replaces — plain HTTP to port 5000 over the tailnet —
would not have worked: ATS stops `http://` with `-1022` before it leaves the
process, so it needed the same `Info.plist` change anyway, and once that change
exists TLS with first-use pinning works and beats sending a DSM password in
clear.

**A transcript records what a turn used, never what the model allows — so
there is no honest context percentage.** Claude's `.jsonl` carries
`input_tokens`, `cache_read_input_tokens` and `cache_creation_input_tokens`,
which sum to what was in front of the model on that turn, and reading the last
one gives the current context. Nothing anywhere records the limit. A
model-to-limit table was written to turn that into a percentage and thrown
away after measuring: a live session on this Mac was carrying **425,107
tokens**, against a table that would have called the limit 200,000. It was
wrong on the day it was written, in this herd, for the model actually in use.
So the panel shows the number and no bar. If a proportion is ever wanted, the
limit has to come from the user, not from a constant. Codex's rollouts record
no equivalent figure at all, so that field is empty for half the herd — and
empty must stay empty rather than becoming a zero, which would claim an empty
context.

**A session is a process, and its working directory is the only thing tying the
two together.** Nothing in a process list names a session, but a transcript
records the session's `cwd` and `lsof` records the process's, and they match —
verified on this Mac at five processes, five joined, none unmatched. One
`lsof -a -d cwd -p <pids>` covers every session on a machine in about 42 ms, so
ask once rather than once per session, and match on the `claude-code` binary
path rather than the command name or the desktop application answers to
"claude" too. Two sessions started in the same directory cannot be told apart
this way and are given no figure at all: a wrong attribution reads as "this is
the expensive one" and could send someone to move the wrong work.

CPU needs the same treatment a whole machine already gets. `ps` reports a
process's average over its entire life, so a session that worked hard this
morning and has idled since reads as busy; the honest figure is cumulative CPU
seconds differenced across the interval between two samples. One reading yields
no rate rather than a lifetime average dressed as a current one, and a counter
that goes backwards — a restarted process — is not negative work.

**Where a model compacts is measurable, and it is not the model's context
window.** Measured across every compaction in this Mac's transcripts:

    claude-sonnet-4-6   n=4   164,490 … 166,702   spread 1.3%
    claude-opus-5       n=1   998,120
    claude-opus-4-8     n=6   354,689 … 997,232   spread 64%

Sonnet compacts near 165,000 against a 200,000 window — about 82% of it — so
the figure to learn is the *compaction threshold*, and calling it a limit is
the looser word. Opus-4-8's wide spread is the other lesson: four of its six
compactions cluster at ~995,000 and two sit far below, which is what a hand-run
`/compact` looks like. A manual compaction is always *below* the real trigger
and never above, so taking the **maximum** observed converges on the truth and
ignores them — that was reasoning when it was written and is measurement now.

The app learns this by watching the number fall between two samples, which
costs nothing; scanning transcripts for compaction markers would mean reading
38 MB files every ten seconds. Nothing is claimed for a model until a fall has
been seen.

**Usage is a herd reading now, and the machines genuinely disagree.** Codex's
limits live in files, so the same extraction runs over ssh — measured on both
machines the same evening:

    Air    2026-08-14T09:01:59   30%
    mini   2026-08-15T01:34:15   42%

One account, two ages, sixteen hours apart, and the same `resets_at` on both.
The mini is fresher because it runs `emailtriage` twice a day while this Mac
runs Codex when someone opens it — which is the whole argument for reading
every machine rather than the one you are sitting at. The newest wins wherever
it was found. The handoff's old line that "usage is read only from this Mac"
no longer holds for Codex; it still holds for Claude, which has no first-party
source at all.

**Two usage sources, and neither is better — they fail at opposite times.**
Codex's rate limits can be read from its own rollouts *and* from CodexBar's
scrape, and the obvious rule, prefer the first-party file, is wrong. Measured:
the newest populated block in a rollout on this Mac was **five days old and
said 30%**, while CodexBar's copy was a day old and said **100%** — because a
rollout is written when a session runs and this Mac runs Codex occasionally,
whereas CodexBar polls on a timer whenever it happens to be running. Preferring
the file would have replaced a nearly-right number with a badly wrong one.

Take the later of the two and no rule about trust is needed. The rollout needs
no second application and is written the moment a turn ends; the scrape keeps
polling when no session runs at all. Both are then subject to the same
freshness test, because a file written five days ago is five days old whoever
wrote it.

**Codex records more about itself than Claude does, in files already on disk.**
A rollout at `~/.codex/sessions/YYYY/MM/DD/rollout-*.jsonl` carries, per turn:
`turn_context.payload.model`; `token_count.info.last_token_usage.total_tokens`;
**`token_count.info.model_context_window`** — the window stated outright, where
Claude records nothing of the kind and it has to be learned; a `compacted` entry
type, so compaction is marked rather than inferred; and `custom_tool_call`
entries for activity. It names the call and not its purpose, though — every
shell command arrives as `exec` with a block of JavaScript as its argument,
which is why Codex rows say "Running a command" where a Claude row says what
the command was for.

**And the vendor's own rate limits are in there too.** 216 rollouts on this Mac
carry a populated block:

    "primary":{"used_percent":100.0,"window_minutes":10080,"resets_at":1786388138}

That is the same shape CodexBar supplies, first-party, on disk, with no
third-party application in the path — and readable over ssh, which CodexBar is
not, so it would extend usage past "this Mac only". Not wired up: it is a
larger change than the panel work it was found during. See the item in **Next**.

**CodexBar keeps two different things, and the one this app was reading is the
lesser.** `~/Library/Caches/CodexBar/Cache.db` is the `NSURLCache` scrape;
`cost-usage/` is the real store, with per-day per-model token counts in
`claude-v6.json` built by scanning the same `~/.claude/projects/*.jsonl` files
Little Herd already parses. So consumption needs no CodexBar at all. What does
need it is the *limit and reset* half — `codex-account-snapshots.json` carries
`usedPercent`, `resetsAt` and `windowMinutes` from OAuth, which is genuine
vendor state. Claude has no first-party equivalent: `rateLimits` appears in the
transcripts and is `null` in all 1,083 occurrences.

The practical failure is not the mechanism, it is that CodexBar has to be
running. It last wrote at 14:50 and everything was a day stale by evening,
which fails the 15-minute freshness window, so the app showed nothing — and
nothing looks exactly like "no limit". Little Herd starts it now when it is
installed and not running, and names it where a number is missing.

**Only the Air can host a Little Herd session today, and that is the argument
for asking.** Measured 19 August: the mini has seven repositories under
`~/local-code` and Little Herd is not one of them; the linux box has no such
root at all. A destination probe that checked only for an agent and git would
have offered both machines, and a transfer to either would have failed at the
first fetch.

Two details the measuring turned up. A repository's identity is its origin
remote's slug and **not** the directory it sits in — this herd has
`keyboard-newswire` checked out in a folder called `keyboard-wire`. And that
slug has to come from the `[remote "origin"]` section specifically: one
repository here has a remote called `sites-origin`, and reading the first
`url =` in `.git/config` gave it a different identity than git does.

Reading `.git/config` beats asking git, for identical answers: 38 checkouts
took 783 ms through `git remote get-url` and 303 ms read directly, because the
first spawns thirty-eight processes and the second spawns none.

**zsh aborts the whole script on a glob that matches nothing — and this has
now happened twice.** The second time was the checkout scan, which shipped in
0.1.33 globbing `"$root"/*`, so a single **empty** `~/code` on a Mac took the
whole probe down: no sessions, no agent versions, and over ssh no metrics
either, because `SSHCommandRunner` throws on a non-zero exit and the sample is
discarded. **A machine would have read as down because a directory was empty.**
No machine in this herd tripped it — the mini's `~/local-code` has nine entries
and the linux box runs bash, where an unmatched glob is passed through — which
is exactly why it survived a release. There is a test for it now, and it was
watched failing with the glob put back.

Two details for next time. Not every glob here is fatal: the rollout scan's
`ls -t …/*/*.jsonl` sits inside `$(…)`, so the abort kills only that subshell
and the script carries on — measured, and the reason it was left alone. And a
`find` needs its depth measured rather than counted: a checkout's `.git/config`
is **three** levels below the search root, and two and four each find nothing
while failing silently, which looks identical to an account with no
repositories.

**The original of this lesson, which the above repeats.** The agent probe
runs under `/bin/zsh -c`, and a pattern with no matches is a fatal error there
where `sh` would pass it through untouched. A glob added to look for a bundled
agent took out *every session in the AI panel* on any Mac without that bundle —
not just the version it was looking for. The repo's shell tests caught it
immediately, which is exactly what they exist for.

Use `find` instead, which also survives the space in "Application Support" that
any unquoted expansion would not. Watch its `-maxdepth`: the path is five
components below the search root, and four found nothing while failing
silently, which looks identical to "no agent installed".

**A pipeline's exit status is the last command's, so `&&` will not protect
you.** Two releases shipped without the work they announce because of this one
line:

    git merge --ff-only origin/branch | tail -1 && scripts/release ...

The merge failed — `main` had moved and could not fast-forward — and `tail`
exited 0, so the `&&` sailed past it and the release script cut a build from an
unchanged `main`. Nothing in the output said so: the script's preflight checks
that the tree is clean and the branch is `main`, both of which were true, and
its notes come from a file rather than from the diff. 0.1.30 and 0.1.31 both
went out describing a feature they did not contain, and both have since been
corrected on GitHub.

Never pipe a command whose exit status matters. Run it bare and read it, or set
`pipefail`. And treat "the release script succeeded" as evidence about the
script rather than about what is in the build — the only thing that settles
that is asking git whether the commit is an ancestor of the tag.

**A plain `xcodebuild -configuration Release build` produces an app that cannot
launch.** It signs ad hoc, and dyld then refuses to map the bundled Sparkle:
`Library not loaded: @rpath/Sparkle.framework/…`, `mapping process and mapped
file (non-platform) have different Team IDs`. The crash report says "Library
missing", which sends you looking for a file that is sitting right there — the
signature is what is missing, not the framework. To test a Release build without
running `scripts/release`, pass the same identity it does:
`DEVELOPMENT_TEAM=X2RKZ5TG99 CODE_SIGN_IDENTITY="Developer ID Application"
CODE_SIGN_STYLE=Manual`. Worth doing rather than falling back to the Debug
build, because a keychain item's ACL is bound to the signature that stored it —
a DSM password saved by an ad-hoc build is not cleanly readable by the shipped
one.

**This Mac reporting only its startup volume is deliberate, not drift.** It was
listed as an inconsistency to fix and should not have been: enumerating mounted
volumes can raise macOS's network-volume privacy prompt even when network
entries are filtered afterwards, which is why routine sampling stays scoped to
`/` and broader discovery sits behind `NetworkVolumeOnboardingView`. The reason
is in a comment above `MetricsSampler.storageVolumes()`. A remote Mac's `df`
runs under sshd, which already holds those permissions; this Mac's does not.
Practically nothing is hidden — this Mac has one volume plus Recovery, which
both paths exclude.

**TCC attributes a spawned command to the app that spawned it.** A disk scanner
therefore trips a permission dialog per protected folder. Remote machines are
unaffected because their commands run under `sshd`, which already has Full Disk
Access — which is also why tunnelling to localhost is not the answer: it obtains
the same access through a wider door and leaves the door open.

**Sparkle's last mile works, and it has now been watched rather than assumed.**
The installed 0.1.21 was taken to 0.1.22 through **Check for Updates…** on
18 August 2026: the alert rendered its release notes correctly, the download
ran, `Autoupdate` replaced the bundle, and the app relaunched. Verified after
the fact rather than on the strength of the dialog closing — version and build
`0.1.22`/`23`, a *new inode* for the bundle (55445740 → 55613997, so it was
replaced and not patched), the running process started from `/Applications`
seconds later, `codesign --verify --deep --strict` clean, `spctl` reporting
`Notarized Developer ID`, and a stapled ticket that validates.

**`log stream` is how you find out what the app really did.** The update was
driven by clicking the menu item through the accessibility API, because a
menu-bar app's menu is not visible to a filtered screenshot. The click tool then
reported that the click had been *blocked* — and the app updated anyway. AppKit's
own log settled it: `trackMouse send action on mouseUp` at 06:24:13.903, the
download 65 ms later, `Autoupdate` at 06:24:14.8. The click had landed and the
tool misreported it, most likely re-checking the frontmost app after the dialog
closed and the app began relaunching. Do not trust that error against an app
that is quitting; read the log.

**A Linux host can answer ping while its SSH sample waits for a person.**
On 21 December the dashboard showed Linux as unreachable when Tailscale SSH
asked for browser approval. An interactive shell can mask this by renewing
the approval. Check the unattended command first. If the local SSH config
uses `Match command`, run `ssh -G` with the complete sampler both with and
without the agent report after changing either script. Check that a plain
shell still takes its usual route. Then run both samples in batch mode and
confirm a fresh Linux point in the app’s history. A command match selects
a connection. Only the server can limit what the key is allowed to run.

**A warning for "Tailscale is not running" would be worse than nothing.** Linux
showed a dash and "3 of 4 live" for about five minutes on 18 August. The box was
fine — the mini pinged it 2/2 at 9.6 ms and the watchdog held `linux.fails: 0` —
while this Mac could not resolve `*.ts.net` at all (`scutil --dns` carried no
resolver for it). Throughout, the Tailscale `IPNExtension` process *was running*,
so a process-presence check would have reported everything healthy during the one
event it exists to catch. What ssh already prints is the honest signal, and
`RemoteUnavailability.nameNotFound` already turns it into "Check whether Tailscale
is connected." It resolved itself with no intervention.

**Neither agent can move a session between machines, and the vendors say so.**
Researched 18 August 2026 against the live CLIs and the docs. Remote Control
connects a phone or browser to a session that **keeps running on its own
machine** — it moves the interface, not the work. Cross-session messaging is
explicitly "a piece of text one Claude writes to another, never conversation
history or files", and the documentation's own instruction is that to move a
conversation you resume it instead. Transcript files are not the answer either:
the entry format is documented as internal and liable to change on any release,
and a hand-copied duplicate makes resume report not-found by design. So a
handoff has to be assembled from supported interfaces — `claude -p --resume <id>
--output-format json`, `codex exec resume <id> --output-last-message` (with
`--output-schema` to force the fields a summary would otherwise skip),
`--session-id` to name the successor before it exists, and `-w/--worktree` to
place it. Note that Little Herd's own agent probe parses those unstable `.jsonl`
files today; that is a known risk, not an oversight.

**A Mac agent's credentials decrypt only inside the GUI login session, and the
test that proves it is `security -w`.** Established 18 August 2026 across both
Macs. The `Claude Code-credentials` Keychain item *exists* on the Air and on
mini/clawd, and its **attributes read fine over non-interactive ssh** — so a
`security find-generic-password` without `-w` succeeds there and says nothing
useful. Ask for the secret with `-w` and it is **readable from the GUI session
and blocked over ssh, on both machines**. Checking the wrong one of those two
during this session produced a confident conclusion in each direction before the
distinction turned up; if you test this again, test the secret.

The consequence is a clean split by provider rather than by machine. **Codex is
file-backed** (`~/.codex/auth.json`, mode 600) and was run under `env -i` — no
PATH, no environment at all — reaching the API and failing only on a usage
limit. That is why `emailtriage` runs unattended, and it means Codex transfers
over ssh work today. **Claude Code on macOS is Keychain-backed**, so ssh alone
can never authenticate it there: a transfer to a Mac needs something resident in
the user's GUI login session — a launchd agent, or a tmux server started there —
which is also what a durable successor session needs, since `-p` exits when it
finishes. The linux box is unaffected: its credentials are a file at mode 600
and it runs headless.

**The credential question was measured end to end on 25 August, by running the
agents rather than by reading their credential stores.** Six probes, one per
agent per machine, each asked to reply `AUTH_OK`:

    Air     claude  ✗  "Not logged in · Please run /login"
            codex   ✓  AUTH_OK
    mini    claude  ✗  "Not logged in · Please run /login"       (over ssh)
            codex   ✓  AUTH_OK                                   (over ssh)
    linux   claude  ✗  "OAuth session expired and could not be refreshed"
            codex   ✗  "Your access token could not be refreshed"

**Transfer is not blocked. `ssh openclaw` → `codex exec` → an authenticated
answer is a successor started non-interactively on a remote destination**, which
is the step the whole design rests on, and it works today with no resident
helper, no launchd agent, and nothing installed.

Two corrections to the fact above, both of which matter.

**Being inside the GUI login session is not sufficient for Claude Code on
macOS.** The Air probe ran from a shell spawned by Claude.app itself — the same
login session, the same user — and still got "Not logged in". So the barrier is
not only the ssh boundary. There are *three* Keychain items, not one:
`Claude Code-credentials` and two suffixed `-8f274711` and `-d950d442`, with no
mapping to them found in `~/.claude.json`, `~/.claude/`, or the app's own
`config.json`, and the bundled CLI takes no config-dir flag. Whatever the CLI
looks for, it is not what the desktop app authenticated. **This weakens the
proposed fix** — a launchd agent or tmux server resident in the GUI session was
supposed to solve this, and it may not be enough on its own. Test that
specifically before building on it.

**File-backed does not mean durable.** Both of linux's credential files exist at
mode 600 and both are *expired* — Claude's OAuth session and Codex's access
token each refused to refresh. The mechanism worked and the token had lapsed,
which is a different failure from having no credentials and reads identically
from a distance.

**Eligibility now carries authentication, and there is no cheap way to measure
it.** `codex login status` looks like the answer — it printed "Logged in using
ChatGPT" and exited 0 in 78 milliseconds — on the machine whose token had
refused to refresh ten minutes earlier. It reports that credentials exist,
which was never the question, and Claude Code offers nothing of the kind at
all. The only proof is a request the provider answers; `AgentAuthProbe` asks
for the smallest one there is, and **it is deliberately not part of the
thirty-second sample**, because a monitor that quietly spends the budget it is
reporting on has stopped being a monitor.

`DestinationEligibility.eligible` therefore carries an `AgentAuthState`, and
the affirmative answer stopped overclaiming. It used to read "Can host a
session" on the strength of a binary being present — which is exactly what
linux would have said, with two agents installed and neither able to sign in.
It reads "sign-in not checked" until something checks, and `.signedOut` when a
provider has refused, which is a machine to sign in on rather than one to
install onto.

**What is not built is the caller.** Nothing runs `AgentAuthProbe.command(for:)`
yet — there is no reusable per-machine command runner, only `LocalProcessRunner`
and the ssh invocation buried inside `RemoteMetricsSampler`. The transfer flow
is the natural first caller, since it has to verify the successor before
retiring the source anyway; a manual check in Settings is the other. Until one
exists, every machine reads unverified, which is true.

**No machine in this herd has an agent on the PATH ssh sees, and every one of
them can run both.** Measured 19 August over non-interactive ssh, which is the
only measurement that counts:

    Air     claude 2.1.234   /Users/malpern/Library/Application Support/Claude/claude-code/2.1.234/claude.app/…
            codex  0.148.0-alpha.15   /Applications/ChatGPT.app/Contents/Resources/codex
    mini    claude 2.1.234   ~/.local/bin/claude   (and 2.1.221 in the bundle)
            codex  0.148.0-alpha.9    ~/.local/bin/codex
    linux   claude 2.1.234   ~/.local/bin/claude   (a mise shim)
            codex  0.147.0            ~/.local/bin/codex

`command -v claude` returns nothing on all three. A probe asking the PATH would
report an empty herd and be wrong about every machine in it, which is why the
design resolves an absolute path per account.

This corrects the earlier note that the Air "needs the CLI installed before it
can host a Claude session". It does not: the binary is inside
`/Applications/Claude.app`'s support directory and answers `--version` fine.
What the Air cannot do is *authenticate* — that is the Keychain fact below, and
it is a different problem from having no binary. Version skew is real but
smaller than recorded: Claude is 2.1.234 everywhere now, Codex is three
different builds.

**A mise shim answers `--version` with mise's banner, not the agent's.** On the
linux box both agents are shims, and asking one its version returns
`mise ~/.config/mise/config.toml tools: claude@2.1.234`. Anything parsing that
output has to strip it, or the herd's version column reads as nonsense on one
machine and nobody notices which.

**Usage limits are read only from this Mac, and only through CodexBar.**
`AIUsageLimitsSampler` uses `homeDirectoryForCurrentUser` for both providers;
no remote sampler collects usage at all. Codex comes from CodexBar's
`codex-account-snapshots.json` and Claude from `Library/Caches/CodexBar/Cache.db`
— the latter by scraping that app's HTTP response cache, joining
`cfurl_cache_receiver_data` to `cfurl_cache_response` for a request key ending
`/usage`. That is another app's `NSURLCache` internals, as fragile as the
`.jsonl` parsing above. A 15-minute freshness window drops stale readings, so an
empty usage display means either "no limit" or "CodexBar is not running", and
the interface does not distinguish them.

Because the herd shares one account the local reading *is* the herd's budget, so
this is a smaller gap than it looks. On 18 August the mini's Codex hit its limit
until the following evening with three `emailtriage` slots due — and the app was
not silent, which is the more useful finding: it had been showing an urgent red
LED on the Codex mark the whole time. A six-pixel unlabelled dot in the corner of
a header is the same as silence to the person it is for. That is why the AI
panel's state moved to the leading edge and gained a glyph per state rather than
a colour per state, and it is the reason item 3 checks budget once rather than
per machine.

**A new non-optional key in `MachineConfiguration` would empty a saved herd,
and a default value does not save you.** Measured, because the obvious reading
of the language is wrong: Swift's *synthesised* `Decodable` never consults a
property's default value, so `var mayHostSessions: Bool = false` throws
`keyNotFound` on every machine written before that key existed. The store
decodes entry by entry and keeps out whatever it cannot read — deliberately, so
a machine written by a newer build survives an older one — which turns that
throw into a silently emptied herd on the first launch after an update, for the
one thing the user cannot recover by pointing Little Herd at the network again.
Declare the stored property optional and read it through a computed accessor
that supplies the default. The test that guards this strips the key out of the
encoded form and decodes what is left.

**A column that says one sentence three times is a column people stop reading.**
The destination list renders one row per account with its reason — and before
anyone has ticked anything, every reason is the same, so the first render was
three identical lines of "Excluded here — turn it on in Settings." It says it
once now. This is the third time this panel has been trimmed of a repetition
that a passing suite could not see, after the row disambiguator that marked
every row and the "waiting" label said twice; the rule underneath all three is
that information which does not distinguish one row from its neighbour is not
information.

**No two agents print `--version` the same way, and the fixtures had invented
a fourth shape.** Every one of these was measured by running the command:

    claude  2.1.234 (Claude Code)                       number first
    codex   codex-cli 0.148.0-alpha.15                  name first
    codex   mise …/config.toml tools: codex@0.147.0     a shim's banner

The first fix took the first token, which is right for Claude and gave a
version column reading **`codex-cli`** for Codex — and then, since a token with
no digits in it compares as zero, every real version in the herd looked newer
than it and every Codex row claimed to be behind. The rule is the first token
that *starts with a digit*; the shim's banner is stripped in the probe before
that. Anything unparseable is passed through whole rather than dropped.

Both halves of this were found by looking at the running app, and the same
sentence covers both: the fixtures were written from this file's own version
table rather than from the command's output. **When a fixture and a machine can
disagree, run the command.**

**A session outside a checkout has no destination, and the first version said
it had three.** The panel names the repository the destination list is
answering for, taken from the origin remote's slug — and when a session's
working directory is not a checkout, that is nil and the fall-back was the
project name. Against the real herd it produced "Could take Local Code", which
reads like a repository and is a folder; worse, with no slug the checkout
question is not asked of anybody, so every account came back eligible for work
that cannot travel at all. It now says "Not in a checkout" once, rather than
either lying or vanishing — a section that silently disappears is the false
silence this project keeps having to write tests against.

**macOS only promises that a window's *title bar* stays on screen.** The rest
may hang over the edge, and does: this app's launch splash is its largest
window and is placed relative to wherever the dashboard was last left, so a
dashboard saved near an edge put the splash over it — measured at 92 points
beyond the right of the display. The window is now clamped into the screen's
`visibleFrame` on restore and whenever the bridge computes a frame.

Three things learnt fixing it, each by measuring rather than looking.

**A clamp that moves the window the least distance lands it flush against the
edge**, which is on screen by the arithmetic and still reads as cut off — it
was reported a second time, for the bottom, after the right had been rescued.
The margin is sixteen points and applies to every edge whether or not the
window was over one.

**SwiftUI resizes the window after you have positioned it.** Under
`.windowResizability(.contentSize)` it sizes from the content, keeps the
top-left and grows downward, so a frame set in `applySplashChrome` was correct
and the frame on screen was not. The placement is re-applied once on the next
runloop pass, and that is what actually fixed it.

**Window geometry can be read without screen-recording permission**, which
matters because screen capture stopped working halfway through this and the
numbers were needed anyway. `CGWindowListCopyWindowInfo` reports every window's
bounds; only pixel *contents* are privileged. Comparing those bounds against
`CGDisplayBounds` gives an exact overhang in points, which beats squinting at a
screenshot — and it is how both the bug and the fix were confirmed.

**The session meter was broken in four independent ways, and each one alone
was enough to keep it empty.** Worth listing together, because three releases
went out adjusting the *threshold* while the number behind it could not have
been right:

1. It measured the agent binary rather than the work it starts — about a
   hundredfold too small. Fixed by summing the process tree.
2. A cached reading was scored as a measured zero. The probe refreshes every
   thirty seconds and the sampler runs every ten, so two samples in three
   re-serve the same counter; differencing those wrote a confident 0% over a
   real measurement, on most samples. **An unchanged counter is the absence of
   a reading, not a measurement of idleness.**
3. One `AgentCPUTracker` serves the whole herd and is handed one machine's
   sessions at a time. It discarded every entry absent from the list in front
   of it, so each machine's sample threw away the others' history — and a
   reading discarded before its successor arrives can never become a rate.
   With more than one machine configured this alone produced no figure, ever.
4. The floor was 15% of a core, set by estimate against a broken number.

The lesson is not any one of them. It is that a feature nobody had *watched
work* accumulated four faults, and the visible symptom of all four was
identical — an empty column, which reads as a design choice. It was finally
seen to draw on 20 August, holding a core under a session's tree: one green
block of five against a ten-core machine.

**Two instruments lied during that hunt, in the same session.** Several rounds
of "still no meter" were screenshots of an app built **eight hours earlier**
from a different checkout: this repo has worktrees, each has its own
`DerivedData`, and a hardcoded path kept launching the stale one while every
build went to the other. Check `WorkspacePath` in the DerivedData `info.plist`
if a change appears to have no effect. And a diagnostic reported
`** TEST SUCCEEDED **` having executed **zero tests**, because the new test
file was not in the generated project — run `xcodegen generate` after adding
one, and read the executed count rather than the banner.

**`ps` counts living processes only, so a child's CPU vanishes from the tree
the moment it exits — and that is most of what an agent does.** Found while
watching the fixed figure in the running app, which is the only reason it was
found at all. A shell loop was run inside a session's tree for four minutes; it
spawned a short-lived `date` per iteration, and the tree total rose by 16.6
seconds over ninety — 18% of a core, which is the *shell's own* share. Every
child's work evaporated as it exited.

What this leaves is a figure that is honest about **sustained** children — a
long compile, a test run, a `du` over a big tree — and close to blind to a
storm of short ones, which is what ordinary tool use looks like. There is no
per-process accumulator for reaped children exposed by `ps` on either platform,
so no amount of care with the walk recovers it.

Two consequences worth knowing before trusting the number. A large child
exiting between two samples makes the tree counter go *backwards*;
`AgentCPUTracker` already treats a counter that moves backwards as a restarted
process and yields no rate, so the failure is a gap rather than a wrong figure
— the right failure, and another reason the meter can stay empty. And the
30-second gap between samples is itself part of the problem: the shorter the
window, the more likely a child is alive for both ends of it. Sampling the tree
twice a couple of seconds apart *inside* one probe run, and reporting the rate
rather than the counter, would measure what a session is doing now far better
than differencing a 30-second counter — one extra `ps` and a `sleep 2` in a
call that is already being made. Not built; see **Next**.

**A session's CPU figure measures the agent binary and nothing it starts, so
it is roughly a hundred times too small.** Measured on this Mac with a burner
child running under the agent process, over one thirty-second window:

    agent process alone      1.0% of a core
    agent + descendants    101.2% of a core

The probe matches `ps` lines containing `claude-code/`, which is the agent
itself — and an agent mostly waits on a model. Everything that actually costs
the machine is a child: `xcodebuild`, `git`, a test run, a `grep` over a large
tree. Three live sessions here measured 0.9–2.9% across three consecutive
windows while doing real work, and the figure barely moves whatever they are
doing, which makes it close to useless for the question it exists to answer —
*which session is making this machine hot*.

This is why the row meter never appeared. The threshold was blamed first and
lowered from 15% to 5%; that was worth doing and does not fix this, because
the number itself is wrong rather than merely small. See the item in **Next**.

**Validate the instrument, again — the first attempt at that measurement said
1.0% and 1.0%.** A pid-tree walk built an awk alternation from a list with a
trailing space, so the regex ended `|)$`, awk rejected it on the second
iteration, and the walk stopped one level down. It reported the tree as costing
exactly what the agent alone cost, which is a plausible-looking answer and the
opposite of the truth. The rewrite asserts that a known burner child is in the
set before trusting the total; that check is the only reason the second run can
be believed.

**A panel that answers a question nobody asked reads as a complaint.** The
destinations section shipped expanded, so the AI panel carried a standing list
of machines that could *not* take the work — and the first person to see it
read it as the app announcing that it now needed a repository on the other Mac
before it would run. Nothing of the kind is true: `isEligible` is consulted in
three places in the whole app and all three are a text colour or a sort order,
and monitoring has never depended on any of it. The section folds by default
now and its header asks the question — "Where add-secret could go" — rather
than listing the answers unbidden. Worth generalising: this app's readers take
anything permanently on screen as a statement about whether it is working.

**A pinned footer under `MetricDetailPane` does not work, and three attempts
say so.** The installed-agents block wants to stay in view while the sessions
scroll under it — on this Mac the AI pane has two dozen sessions, and anything
below them is as invisible as it was before there was anywhere to put it. Every
way of pinning it left the last line cut off by the window edge: stacked under
the pane in a `VStack`, with `layoutPriority` on the footer, and moved inside
the pane so its own `ScrollView` would yield (with `layoutPriority(-1)` on the
scroll view). Raising the window from 330 to 362 did not help either — the
clip moved with the window, so the scroll view grows to whatever it is given
and the overflow is constant. Three views have to agree about height here:
`MetricDetailPane`, the `maxHeight: .infinity, alignment: .top` frame around
`MachineMetricDetailContent`, and the fixed `dashboardContentSize` table. The
versions sit at the *top* of the scrolling list instead, which is visible on
arrival and cost nothing. Reopen only with a way to test the layout that is
cheaper than a build-and-look each time.

**Any build older than 0.1.33 will quietly drop `mayHostSessionsPreference` if
you run it.** Unknown keys do not fail a `Decodable`, so the older build reads
a machine carrying the new key perfectly well — and then re-encodes it without
the key the next time it persists. The `unreadableEntries` mechanism does not
help here, because it only carries through entries that fail to decode
*entirely*. Harmless, but do not debug a destination setting that "forgot
itself" after someone launched the copy in `/Applications`.

**CodexBar is read, not bundled and not recommended, and that is deliberate.**
Two decisions taken 18 August 2026 so they are not re-litigated. **Do not bundle
it:** it is `com.steipete.codexbar`, another developer's signed application, so
shipping it needs their permission whichever technical route is taken — nesting
keeps their signature and complicates notarisation, re-signing breaks it and
puts their build out under this name. Bundling would also not fix the fragility,
only transfer ownership of it, since the Claude figure is scraped from
`NSURLCache` internals that Apple does not document; and it would pin a pre-1.0
app that is still moving, giving anyone who already runs it two copies competing
for the same caches. **Do not push it in onboarding either:** usage is
enrichment rather than function, asking for a second menu-bar app before the
first has shown value is where people leave, and putting it in the flow would
make Little Herd the thing that vouched for an app it does not control. The
precedent to follow is the one already here — Full Disk Access is asked for at
the point it is needed, not up front.

What that leaves is `AIUsageAvailability`, which says which of four things is
true instead of returning `nil` for all of them, and makes every state that
cannot show a number offer the **provider's own** usage page. Not CodexBar's:
reading an app is not the same as recommending it. Note also that reading
another app's container is impossible under App Sandbox, so this design settles
the Mac App Store question — it is a Developer ID app, on purpose.

**Copying `~/.claude` to another machine resumes fine in the CLI — and is still
the wrong transport.** Researched 18 August 2026 in anthropics/claude-code#69585
(open): a user moved the whole directory to a new machine and `claude --resume`
listed all ~30 historical sessions with correct titles, timestamps, and
branches; two commenters confirm, one with ~50. So the docs' anti-duplicate
guard blocks a second copy on the *same* machine, not a cross-machine move.
Three things keep it from being our transport anyway. Every reported success is
same-username, same-path — this herd is `malpern` on the Air and `clawd` on the
mini, the project directory *name* encodes the absolute path, and every record
embeds a `cwd`. The desktop app indexes none of it: its sidebar trusts only the
`local_*.json` wrappers it wrote itself, and the community workaround is to mint
a fresh session and rewrite the old transcript's session id into it — surgery on
a format the vendor documents as internal and version-unstable, to produce
sessions the left rail cannot see. The summarisation handoff stands.

**Transcripts are durable; indexes are host-local. Never share the state
directory.** openai/codex#30957 (open): `CODEX_HOME` on NFS shared across
several hosts — the obvious shortcut for a herd — corrupts all four WAL sqlite
databases. The recovery path is the lesson: Codex rebuilds by rescanning the
JSONL rollouts, so the transcript is the record and the sqlite is a rebuildable
index. Claude Desktop's `local_*.json` wrappers are the same shape. Carry
transcripts if you must carry anything; never carry or share an index.

**`--teleport` is the vendors' own implementation of this design's shape.** A
real flag in 2.1.234, cloud→local only: it verifies you are in the right
repository, fetches and checks out the session's branch, loads the conversation,
and the terminal gets its *own copy* while the cloud session stays intact. Git
as transport, a repo check as precondition, copy-not-move semantics — the
transfer-branch design, shipped by Anthropic for the one direction they support.
No local↔local variant exists; that is the gap this project fills, in the same
shape, so if they ship one the designs converge rather than collide. Session
identity tied to the project path is their known root cause (#41630, auto-closed
by a bot, nothing committed); cross-device sync is open and unshipped on both
sides (#72578 stale; openai/codex#21803 filed 17 August).

**Codex's cloud is visible headlessly; Claude's is not — and listing survives
budget exhaustion.** Measured 18 August: `codex cloud list` from a
non-interactive ssh shell on the mini returned real tasks — title, `[READY]`,
repo, date, diff-presence — *while the account's usage limit was exhausted*,
because listing is not a model request. The whole loop exists non-interactively:
`list`, `status`, `diff`, and `apply`, the last being the vendor's own
cloud→local vehicle. The subcommand is marked EXPERIMENTAL and emits text, not
JSON — probe for it, parse defensively, never load-bearing. Claude has no
headless cloud listing: cloud sessions surface only through Remote
Control-connected sessions, and `--teleport`'s picker is interactive, though
`--teleport <id>` accepts a known session id. Separately and just as useful:
**`claude agents --json` is a sanctioned JSON listing of active local sessions,
and it answered over ssh where authentication does not work** — monitoring works
where hosting does not, so the AI panel gains a stable source for live sessions
to sit beside the fragile `.jsonl` history parsing it uses today.

**A machine addressed by a LAN-only name is indistinguishable from a dead one
the moment you leave the house.** Both of this herd's non-Mac-Air machines were
named this way and both read as "down" from off-site on 18 August while being
perfectly healthy — the mini had been up twelve days, the NAS eighty-seven.
`keypath-lab-mini` and `AlpernServer.local` are mDNS names, not tailnet ones;
the MagicDNS names are `mini` and `nas`. The trap is that this is invisible at
home, where mDNS answers and everything works.

Two details cost the most time. The ssh config carried a fallback meant to use
mDNS "when Tailscale is down", but its guard asked whether `keypath-lab-mini`
resolved — a name MagicDNS never served — so the condition was permanently true
and the fallback fired on *every* connection, working only because Bonjour
happened to catch it. And **Little Herd reaches Macs over ssh but the Synology
over HTTPS**, so repairing `ssh/config` fixed the mini and did nothing at all
for the NAS, whose hostname lives in the app's own configuration.

One consequence worth knowing before renaming anything: the app keys its DSM
password in the keychain as `user@host:port`, deliberately, so two NASes cannot
collide. Renaming the host therefore *signs it out* rather than breaking it —
the credential is orphaned, not wrong, and the fix is to sign in again.

**The innermost `.help` owns its region, so a terse tooltip on a small view
beats the fuller one on its parent.** The memory-pressure symbol carried
`.help(Text(level.title))` — the single word "Warning" — while the column
around it carried a sentence and the list of the heaviest apps. The symbol won,
everywhere they overlapped, which is exactly where a person aims. So the app
had measured which application was holding the memory, written it into a
tooltip, and shown it to nobody. Every surface is now handed one string built
in `MachinePresentation`, which is the only arrangement in which they cannot
disagree.

**macOS does not reclaim swap when the pressure passes, so `used` is a
high-water mark and not a reading.** Measured 25 August: `vm.swapusage` did not
move by a single decimal across a minute in which
`kern.memorystatus_vm_pressure_level` went 2 → 1 → 2. Eleven gigabytes were in
swap the whole time, from some earlier busy hour. Shown as-is it would put a
large permanent unactionable number in front of anyone whose Mac was ever busy,
so `SwapTrend` reports the *direction* — swap written across a window — and
says nothing at all the rest of the time, which is most of the time. Confirmed
in the running app: warning pressure, eleven gigabytes in swap, and the tooltip
does not mention swap, because none of it was written recently.

**Swap is read as a struct on a Mac and as two fields on Linux, and the units
are the trap on both.** `sysctlbyname("vm.swapusage")` returns `xsw_usage`
directly, so there is no `M`-or-`G` suffix to misparse — the string
`sysctl vm.swapusage` prints is for people. Linux takes `SwapTotal` and
`SwapFree` from `/proc/meminfo` in the probe already running, emitting **total
before used** so that `0 0` means no swap configured rather than swap that
happens to be empty. Those are different machines: a box with no swap does not
get slower under pressure, it kills something. Verified against the real Linux
box, which has 41.4 GB configured and none used. A remote Mac is not asked at
all and reads nothing, which is not zero either.

**A machine's pressure verdict is the kernel's only on a Mac.** Everywhere else
it is `MemoryPressureLevel.estimated`, computed here from the available
fraction — under a fifth is a warning, under a tenth is critical. Copy that
says "macOS is compressing and swapping" was therefore wrong in both halves on
a Linux box, and shipped that way for one commit. A Mac is quoted; everything
else is described as the observation it is.

**Little Herd cannot go in the Mac App Store, and this is settled rather than
untried.** The store requires the sandbox, and the sandbox is not a checkbox
here: a child process inherits it, so spawning `ssh` with the user's own
`~/.ssh` config and keys is out, and that is the entire product. So is reading
`~/.claude`, `~/.codex`, and CodexBar's caches, which is the AI panel and the
budget gauges. So is probing Full Disk Access through `TCC.db`. And Sparkle
cannot ship in a store app at all. The temporary-exception entitlements that
nominally cover home-relative paths are vestigial, and "let me read three other
vendors' private state directories" is not a request that gets granted. Even
granted, the result would be a monitor that cannot reach any machine but the
one it runs on. Developer ID plus notarisation is the mainstream path for
utilities of this shape, and `scripts/release` already does the whole of it.

**Killing the local end of an SSH connection does not stop the command on the
far side, and `ssh -tt` is what does.** Measured on the mini 25 August, because
a comment in this repo claimed cancellation and nobody had checked: SIGTERM to
the local client, and the remote loop was **still writing twenty-one seconds
later** and alive when asked. With a forced pseudo-terminal the same test ends
with the last remote write one second *before* the kill and the process gone.
The consequence for anything that starts work on another machine is the sharp
part — a probe that gives up leaves an agent running and spending the account's
budget, while the app reports that nothing happened. The terminal is given to
the authentication probe alone; the sampler runs long shell scripts whose
output a terminal would mangle, and it has nothing to cancel. It costs CRLF
line endings and ssh's parting "Connection to … closed.", both of which are
filtered because neither is the agent speaking.

**An agent's absolute path contains its version and the runtime moves it.**
`claude-code` went 2.1.237 → 2.1.241 during a single session on 25 August and
the old directory went with it, so a path measured minutes earlier was already
wrong. A cached install therefore goes stale silently, and the failure arrives
as an authentication error rather than a missing file unless something looks
for "No such file or directory" — which is why `AgentAuthProbe` does, and
reports it as an install to re-probe rather than an account to sign in to.

**An application bundle that resolves is not an application bundle with an
icon, and `NSWorkspace.icon(forFile:)` never admits it.** Claude rows in the AI
panel drew a blank grey square for months, and the comment above the lookup
blamed a static computed too early in launch. That was not it.
`com.anthropic.claude-code` *does* resolve — to the `claude.app` wrapper inside
Claude Code's support directory, which carries no `CFBundleIconFile` at all. So
reading the bundle rightly declined, `NSWorkspace` answered with the generic
application placeholder, and that is never empty, so the loop returned it and
never reached `com.anthropic.claudefordesktop` and its real icon. **One
identifier with no icon shadowed a good one purely by being listed first.** Ask
every candidate for a real icon before letting any of them answer with a
generic one. Found by drawing the icon at twenty-six points; at fifteen, behind
a hover, nobody had noticed in months.

**"The agent finished its turn" is not "the session is over", and the probe
treated them as the same.** A Claude transcript ending on
`stop_reason: end_turn` — which is every session between your messages — was
classified `completed`, regardless of how recently. That was survivable while
the panel had a Finished group to put it in. 0.1.40 removed the group, and a
session then vanished the moment it answered you, which is the exact moment
somebody looks at the panel. Reported from a screenshot showing "0 active"
beside a session that was visibly working.

A finished turn now reads as **waiting**, which is what it is — waiting for
your next message — and ages into `completed` after two hours. Two rather than
six, set by looking: six put ten rows in the waiting group, several of them
three hours old and one of them the same job twice, refilling a panel that had
just been made lean on purpose. Note the outer bound while reasoning about any
of this: `little_herd_recent_window_ms` is twelve hours, and a transcript older
than that is not reported at all — a first test of the aged case used thirty
hours, got nothing back, and was measuring the wrong window.

**A related sharp edge, not yet fixed.** The active window is two minutes of
transcript mtime, so a session running a single long tool call — a full test
run, a build — stops writing and drops out of `active` while it is working
hardest. Worth a look before anyone trusts the active count.

**A run that stopped mid-tool is not a run waiting for you, and conflating
them fills the panel with rows nobody can act on.** Measured on this herd:
**twenty-eight sessions share the title "Smirk daily snapshot"** — a scheduled
job names every run the same — and **fourteen of them ended inside a tool call
rather than on `end_turn`**. Every one of those read as *waiting*, sat in the
group meant for things that need a person, and could not be dismissed, resumed,
or acted on in any way. `AgentSessionState.stalled` now tells them apart: a
waiting session ended its turn and holds for your next message; a stalled one
was killed, crashed, or its machine slept. Stalled joins the finished pile —
counted in the header, not given a row.

Two things this explains that looked like display bugs. **One title appearing
twice in the panel, once active and once waiting, is two different sessions**,
not one row drawn twice — today's run of a routine and a previous one. And
Little Herd knows nothing about schedules: it reads transcript files, so a
routine is only ever "a lot of sessions with the same name".

**A home directory is not a project.** `lastMeaningfulComponent` answered
"Clawd" for `/Users/clawd`, so six sessions started in one account's home
produced six rows all named after the account the panel was already scoped to.
`projectName(fromWorkingDirectory:)` now returns nil for a two-component
`/Users/x` or `/home/x`, and the session parser substitutes "No project"
rather than dropping the session — which it used to do, because a nil project
name was a hard `guard`.

**Renaming a Claude session from outside it aims at the wrong store, and
Anthropic has declined to consolidate the stores.** Codex has a published
method — `thread/name/set` on its app server, which is what
`AgentRenamer` uses — and Claude has nothing equivalent. The obvious
workaround, appending a `custom-title` line to the transcript, is what the
community `/better-title` skill and `claude-sessions-mcp` both do, and it is
worse than unsupported:

- **The desktop sidebar does not read it.** Titles there come from the app's
  own store, `~/Library/Application Support/Claude/claude-code-sessions/…/
  local_<uuid>.json`, keyed by its own id with `cliSessionId` pointing back at
  the transcript. Checked on this Mac: 197 records, each with its own `title`.
- **Where it *is* read, it expires.** The session list scans only the last
  64 KB of a transcript for `customTitle`, so on a long session the entry is
  pushed out of the window and the title vanishes from `/resume`. Reported from
  the field on the issue below, and this session's own transcript is 38 MB.
- **The divergence is known and closed.** Issue #64304 documents at least three
  title stores that never reconcile and was closed as *not planned*.

**Watch [anthropics/claude-code#33165](https://github.com/anthropics/claude-code/issues/33165)**
— "Allow Claude to rename its own session (programmatic session rename API)",
open, the live thread. What matters is not a rename API in the abstract but a
**single authoritative title store**, or the separate index file that issue
proposes instead of tail-scanning. Until one lands, any implementation aims at
a moving target.

    gh api repos/anthropics/claude-code/issues/33165 --jq '[.number,.state,.title]|@tsv'

Native subscription needs a scope this token does not have; `gh auth refresh -h
github.com -s notifications` once, then subscribing, would do it hands-free.

**An empty `MachineAgentPad` rendered nothing at all, and the code looked
right.** `EmptyView` produces no layout and silently discards the frame
modifiers applied to it, so a pad with no token on it had no size — which meant
that during a drag the machines with *nothing running*, the most interesting
answer to "where could this go", were the only ones that drew no target. A
`Color.clear` behind the content fixes it. Nothing in the source hinted at this;
a render did, after three passes of re-reading correct-looking conditions.

**`DragGesture`'s `location` is in the dragged view's own coordinate space, not
the screen's.** Hit-testing which column a token is over used it as though it
were a displacement, so a token sitting perfectly still already read as twenty
points along and the column under the pointer disagreed with the column being
offered for the entire gesture. Use `translation`, which is the same quantity in
every coordinate space. `HerdColumns` now owns that arithmetic and is tested.

**`withAnimation` around a drag's release is the classic source of a jump.** It
animates *toward* a target that the next gesture immediately overwrites, so a
token grabbed again while it is still springing home snaps. An implicit
`.animation(_:value:)` on the offset retargets from the on-screen value instead,
which is what interruptibility actually means.

**A dashed edge means "something could go here", so a refusal must not have
one.** The first pass gave `available` and `refused` the same dashed grey
silhouette and tried to separate them with fill opacity. The two states a person
most needs to tell apart looked like the same box, and no colour tuning fixes
that while the shape still says yes.

**A `.help` string was the wrong container for the most interesting thing on
the dashboard.** A tooltip is one run of plain text, so a session's name and
what it is doing had to be flattened into one line at one weight, several
sessions became a bulleted list nobody could scan, and macOS decided when it
appeared. `MachineAgentCard` is a real view in a popover instead. Its hover
timing is deliberately asymmetric — a delay in, none out — because a matching
delay on the way out parks a card over the machine you were reaching for.

**A view that lays out columns from a hard-coded window width goes on carving
up the old window after the window grows.** `CPUOverviewView` divided a literal
`300`; widening the window to 324 would have left the right margin twice the
left, and nothing would have failed. Its width is a parameter now.

**Opening a machine's AI page takes two changes, not one.** The machine detail
screens are lensed through whichever overview metric is current, so setting
`selection = .machineMetric(id)` alone lands on a page about CPU. `showAgents`
moves the lens as well, and is tested from another machine's page — the case
that would break if it only nudged the metric.

**Sizing a window for its content is arithmetic, and the extra height all lands
in one place.** `CPUOverviewView` fills its frame with `.top` alignment, so
every point added to the window's height becomes a gap under the pads rather
than being shared out. The first guess added 32 points and left a visible
trough; the answer was the amount the pads actually cost minus the slack that
was already there.

**A feature can ship, pass its whole suite, and fire never.** The arrival
announcement was guarded on the dashboard being the *focused* window at the
instant a session began. Sessions are started from a terminal, so it never was
— from outside, indistinguishable from nothing having shipped, and the user
said so. Worse, the guard sat *before* the watch, so while unfocused the
arrival was not even recorded: the bookkeeping that tells a new session from
one already passed over was gated on somebody happening to be looking.
**Presentation guards go after the bookkeeping, never in front of it.** Every
test passed throughout, because every test was about the watch and none was
about when the view is allowed to speak.

**A `Binding` whose getter reads two sources and whose setter writes one cannot
be dismissed.** The card was presented on `isHovering || announcing != nil`
while dismissal cleared only the first, so clicking away did nothing until the
timer ran out. Both reasons are one value now (`AgentCardVisibility`), and
letting go clears whichever it was.

**Swift does not warn about an unused `private` type.** 139 lines of hover-row
views survived the removal of the hovered headers with zero callers and a clean
build. Nothing but a deliberate search finds these — the same blind spot that
let `HoveredMachineMetricHeader` sit unwired from the first public commit.

**A grep that returns zero uses may mean the thing does not exist.** A review
here reported dead code that was never written: the count was zero because the
name matched nothing at all, and it read as "declared and unreferenced". Check
that a symbol exists before reporting it as unused.

**The window draws under its own titlebar, and SwiftUI still insets the content
by 32 points.** Both are true at once, which is the trap: `fullSizeContentView`
makes the frame height equal the content height, so nothing in the window code
adds a titlebar — and the view inside is pushed down regardless, with whatever
does not fit cut off the bottom. It has clipped this dashboard twice, first
taking the machine names off the overview and then the metric tabs. It is
`DashboardMetrics.titlebarInset` now, and the overview's height is written as
its content plus that band.

**`ImageRenderer` has no safe area, so a render can fit perfectly while the
window clips.** That is how the tabs shipped cut in half: the height was
measured from a picture that could not lose the 32 points the window loses. The
composite render applies the inset itself now. **A render is a model of the
window, not the window.**

**A size that was arrived at by looking at the running app already contains the
band.** Adding the inset to the two machine screens would have made them both
32 points too tall — the same mistake in the opposite direction, avoided only
because their provenance was written down.

**`str.replace` on a pattern that no longer matches is a silent no-op.** An
edit to hide the agent tokens did nothing at all, because a refactor had
renamed the property it matched on, and the build stayed green because the code
was untouched. The render caught it. **Assert the match before editing.**

**A locally built Release is not a substitute for a release, and it fails in a
way that shows nothing.** Xcode ad-hoc signs a local Release build, but the
vendored Sparkle framework keeps its Developer ID team signature — and dyld
refuses to map a framework whose team differs from the process, so the app dies
during launch with no window, no alert and no console output the user would
see. The crash report says `Library not loaded: @rpath/Sparkle.framework`, with
the real reason buried at the end of a long "tried:" list: *different Team
IDs*. Re-signing the framework, its XPC services, the updater and the app
ad-hoc makes it launch, and breaks Sparkle for good — an ad-hoc build cannot
validate the feed's artefacts. **To put a build on a machine, cut a release.**

**`scripts/release` can fail spuriously at the Gatekeeper check, and takes the
evidence with it.** A run notarized *Accepted*, then died on
`spctl -a -t install` not reporting `source=Notarized Developer ID`; the same
command against the previously published build passed, which ruled out the
check being wrong on this OS. Re-running with identical inputs succeeded. The
work directory is cleaned up on failure, so diagnosis after the fact is not
possible — **before assuming an artefact is bad, test the check against the
last good release, then simply run it again.** A half-run also leaves
`LittleHerd/Info.plist` stamped at the new version, which the next run's
preflight rejects as a dirty tree: `git checkout` it first.

**A deck stacked squarely behind an animal has no depth, and there was nowhere
for it to peek.** Two things the sketches could not show, because in a sketch
nothing is behind anything and there is always space above. Squared up, the
animal hides every card but the top one and one session looks like four — the
cards have to lean. And the thermometer runs down to the animal's head, so the
first build sat the deck on the lowest blocks, the ones that are always lit;
the bars now give up that clearance for every machine, so they stay one height
across the herd.

**A fan cannot live inside the column it belongs to.** A column is sixty-odd
points and a fan of six is most of the window, so drawn inside one it is
clipped by its own machine and the arithmetic that keeps it on screen has
nothing to measure against. It is an overlay on the herd — which is also the
only place that knows which machine is being pointed at, and so the only place
that can dim the others.

**A raised deck has to hide its resting copy.** Obvious once seen and invisible
until then: the first build drew both, so the same agent appeared twice, once
peeking and once above. The deck *is* what rose.

**Hover does not fire in this app unless its window is active.** Twice working
hover looked broken under synthetic events because the window had not been
clicked first. Click, then move, before concluding an `onHover` is wrong.

**A session was moved between machines by hand, and it worked.** Transfer spike
1, 27 August: a brief written on the Air, carried on a branch, picked up by a
successor started non-interactively on the mini, completed, verified, committed
and pushed back with no person in the loop. The brief is kept at
`Documentation/transfers/spike-1.md` and the work it produced is in `main`.
Three of the design's assumptions now have evidence rather than argument.

**A written brief is enough.** No transcript, no serialised session: the
successor read one markdown file, found the right test file, matched the shape
of an existing test and wrote a correct one — and its commit message is in this
codebase's voice because the brief told it to read `git log` first. This is the
bet the whole design rests on and it holds.

**But delivery is gated by permissions, and the gate is invisible until you hit
it.** Started with `--permission-mode acceptEdits`, the successor did the work
and then could not finish: every form of `xcodebuild test`, and `git add`,
`git log`, even `/bin/ls`, returned "requires approval", while reads were
allowed and no interactive approver existed. It stalled having silently done
the work. **A successor must be started with permission to build, test and
push, or the move cannot complete** — and a transfer feature that starts them
the obvious way will look like a hang. Re-run with `bypassPermissions` it
finished in one turn, which is a decision the design has to make deliberately:
that flag is an agent running unrestricted commands on another machine.

**Two smaller things the spike measured.** The mini has no `timeout` binary —
zsh with no coreutils — so any wrapper shelling out with one fails there. And
`/opt/homebrew/bin/codex` is broken under a non-interactive shell
(`env: node: No such file`) while `~/.local/bin/codex` works, which is the
"absolute paths, never the PATH" rule the app already follows, confirmed again.

**SwiftUI's `.contextMenu` throws away icons on macOS.** It takes a `Label`
with an image, compiles, and the system draws text only — so the animal never
appeared in a machine's menu and neither did the symbols beside SSH and Screen
Sharing. The build was green and the source read correctly, which is the worst
combination: a context menu is not drawn until it is opened, so the render
harness could not have caught it either. It was found by somebody opening the
menu and photographing it. Both menus are built in AppKit now, and the SwiftUI
versions were deleted rather than left beside them — two descriptions of one
menu is how the fan and the resting deck came to disagree earlier the same
evening, and here the dead one is the one that reads correctly.

**`NSMenuItem.image` then drew nothing either, and the answer was to stop using
it.** A unit test builds the same menu the view builds and confirms every animal
and symbol resolves and that the items carry them — so the images were set and
something between there and the screen discarded them. Rather than keep guessing
at why, the icon also goes into the title as a text attachment, which is drawn
as part of the string and does render. The image slot is still set, harmlessly,
in case it starts working.

**An AppKit layer over the herd will take the mouse from the SwiftUI views
underneath, and what is underneath is the agent drag.** The host view claims
right-clicks and nothing else: `hitTest` reads the event being dispatched and
returns `nil` for anything that is not one. Verified by hand — the icons are
there *and* an agent still drags between machines — because a layering change
had already broken the drag once that evening.

**A machine with agents had no context menu at all, and a machine without one
did.** The fan's hover column spans its animal on purpose, so that reaching for
a card does not lose the pointer; that column is therefore the view a
right-click over the animal lands on, above the machine's own overlay. A machine
with no agents draws no fan, so it worked — the machine most worth
right-clicking was the only one that could not be. **A bug that spares the empty
case is a bug that will be found by a user**, because the empty case is what a
developer tests with.

**The fix for that shipped a worse bug, and the shape of it is the fact worth
keeping: an `.overlay` holding an `NSViewRepresentable` swallows left-clicks
even when the AppKit view's `hitTest` returns `nil` for them.** The menu was
given to every column by wrapping each one in `.overlay { AppKitContextMenu }`.
The right-click worked; clicking a machine to open it stopped working entirely,
on every machine, and shipped that way in `v0.1.60`. Returning `nil` from
`hitTest` is enough for AppKit — the event goes on to the next responder — but
SwiftUI does not then offer it to the button drawn *underneath* the overlay. It
drops it. **`.background` instead of `.overlay` fixes it**, which is the whole
change: the representable sits behind the button rather than in front of it, and
both gestures arrive.

Five guesses at this were wrong before anything was measured — the scale on the
receding bars, an `allowsHitTesting`, the hover column, the z-order, the
button's own content shape. What found it was a click probe that logged every
press: pointing at a machine and clicking produced **an empty log**, which said
the button was never reached at all and ruled out everything inside it in one
step. The lesson is this project's own — instrument rather than guess again —
and it cost an evening for want of doing it first.

**And the commit that fixed it did not contain the fix.** The edit was made by a
script that asserted on the text it expected before writing, the assertion
failed, and the script exited without writing while the commit message
described the change in full. Caught by reading the diff before pushing. **Read
the diff, not the intention**, especially when a scripted edit is involved.

**Carrying the transcript instead of writing a brief works, and was measured
rather than argued about.** A session created on the Air was copied to the
mini and resumed there; asked what word it had been told to remember, it
answered `PELICAN`. No brief, no model call on the source, and the whole
conversation rather than a summary of it. That is the single most useful fact
about the alternative design, and it took one controlled experiment.

**Why it is worth wanting.** The brief is the transfer's weakest step by
evidence, not by taste: it is the only step that spends a model call on the
source, it is where the first failure of 6 September was, it is where the
silent permission failure of 3 September was — reporting success having
written nothing — and its fidelity ceiling is whatever an agent writes in one
prompt. The successor starts with no history, no tool results and no context.
A carried transcript has all three and costs nothing to produce.

**And the risks, all measured on this herd:**

- **Size.** This session's transcript is **24 MB** across 8,853 records, and a
  *one-line* session came to **322 KB** — the system prompt and tool
  definitions are in every file. So the floor is a third of a megabyte and the
  ceiling is unbounded. Nothing here breaks over ssh, but it is a thousand
  times the brief and it grows with the session rather than with the work.
- **Absolute paths are everywhere.** 5,954 of those records carry a `cwd`, and
  119 distinct `/Users/malpern/...` paths appear in the file. The directory
  name itself encodes the path
  (`~/.claude/projects/-Users-malpern-local-code-little-herd/`). It worked
  here because both machines are `malpern` with the same layout — **luck, not
  design**. Mitigation: require the checkout to be at an identical absolute
  path on both ends and refuse otherwise. That is checkable before anything
  moves, which is the rule this file already keeps. Rewriting the paths is the
  obvious alternative and should be refused: a transcript is a record, and
  editing one to say something that did not happen is falsifying it.
- **Two copies of one conversation.** Resuming a carried session gives the
  same id a second, divergent history, and nothing merges them.
  `--fork-session` exists and gives the resumed copy a new identity, which is
  the honest shape: the destination continues *from* the session rather than
  becoming it.
- **The format is undocumented and moves.** Three agent versions appear inside
  this one transcript (2.1.255, 2.1.258, 2.1.260), so it tolerates drift
  within a session — but nothing promises that across machines. Mitigation:
  compare agent versions in the pre-flight, which is one more question on a
  call that is already being made.
- **A sidecar directory exists** beside each transcript — `tool-results`, a
  custom title — 440 KB for this session. The experiment did not copy it and
  still worked, so it is not load-bearing for resume, but a carry that wants
  fidelity should take it.
- **It copies everything the session saw**, which is the real cost and the one
  with no mitigation. File contents, command output, whatever was pasted. The
  brief is a summary an agent chose to write; a transcript is the unedited
  record. Between a person's own machines that is probably fine, and it should
  be a stated fact rather than a surprise.

**What this suggests, without settling it.** The two are not rivals so much as
a fast path and a fallback: carry the transcript when the paths match and the
versions are close, and write a brief when they do not. The cost is two
mechanisms where there is now one, and this file's own rule is that two
descriptions of one thing drift — so if only one survives, the evidence
favours the transcript, with the brief kept for the cross-layout case it is
actually good at.

**A session's identifier carries its provider, and the transfer handed the
whole thing to `--resume`.** `AgentSession.id` is `claude:<uuid>` on a real
herd. An agent asked to resume a session whose name begins `claude:` has never
heard of it, **exits without a word**, and the departure reports
`departure(.brief, "")` — the right step and nothing else, because
`SuccessorLocal` returns exactly an empty string when a process will not start,
which is indistinguishable from a command that ran and said nothing.

**It survived two live transfers and ~700 tests because every fixture was
clean.** `LiveTransferHarness` builds its session by hand with a bare uuid in
it, so `--resume` was handed a name that worked, twice, and nobody learned that
the assembly passes `id` straight through. The command line had already met
this trap from the other side — `id.prefix(8)` printed `claude:1` for every row
— and stripped the provider in its own helper that the transfer never called.
There is one description of it now, on the session.

**And the binary allowlist was right and wrong at once.** `SuccessorBinary`
accepts an agent path only if it ends in a location measured working, because
the path is a *claim by the destination* and executing it unchecked would make
a compromised machine choose what the source runs on it. Sound — and it did not
know that the mini keeps its agent inside the Claude desktop app's bundle
(`~/Library/Application Support/Claude/claude-code/<version>/claude.app/
Contents/MacOS/claude`), so every transfer to that machine was refused **at the
last gate, after the branch had been pushed**. The bundle suffix was measured
over plain ssh before being added, which is the rule that list is kept by, and
the version is deliberately not part of it: pinning one would reintroduce the
same refusal on the next update, again after the push.

**Both were found by moving a real session and neither could have been found by
a test.** That is now the second time this project has learned the same thing:
six transfer bugs from one live run in September, two more from one in
September's successor. A green suite says the fixtures are consistent.

**"Unmerged" and "not in main" are different questions, and `git cherry` is
what tells them apart.** A review of this repo on 5 September found 51 local
branches, 36 of them unmerged by ancestry — which reads as a great deal of
abandoned work and was almost none. Twenty-five had been squash-merged, so
their patches were in main under different shas; four were older snapshots of
the website that would have *deleted* nine thousand lines had anyone merged
them; two were refactors that landed by another route, provable because every
file they created is in main today; two were transfer artifacts, one of them
the successor's own branch from the live run, whose fixes were already applied
by hand. **One** carried anything: the streaming write-up above. `git cherry
main <branch>` marks a commit `-` when an equivalent patch is already in main
and `+` when it is not, and it answered in one pass what ancestry could not.
The repo is two branches now.

**A Codex thread's name is in `name`. Its `title` column is a decoy and holds
the entire first user message** — one live row carried four thousand characters
of prompt-injection preamble in it, another twelve hundred words of a project
brief. `name` is the short label Codex itself displays: *Build waka M0
skeleton*, *Upload tax returns to Drive*, *KeyPath*. Little Herd read neither
and emitted an empty title for every Codex session, so a card fell back to its
**directory** — and the directory is Codex's own slug of that same first
message. The result read back as *"Work In Local Code Waka Read"*: the user's
opening words, round-tripped through a folder name and Title Cased. Found
because it appeared in a tooltip and looked wrong, which is the only way it
could have been found — no test can tell a plausible title from a real one.

`name` is NULL until Codex names a thread, and falling back to the project is
right for those. The column is asked for **only after `PRAGMA table_info`
confirms it exists**: an older Codex without it would otherwise fail the whole
query and report *no Codex sessions at all*, which is far worse than a poor
title, and is exactly the kind of silent total loss this file keeps recording.

**`settled` on the agent fan means the deck has finished coming *down*, not
that the rise has finished.** It is set false the instant a deck goes up and
stays false for as long as the fan is raised. A condition written as
`raised && settled` therefore never holds — which is how the project-name label
came to draw nowhere at all while the hover fired, the card was found and the
geometry was correct. Two evenings of this project have now been spent blaming
a layering problem for a state problem.

**It was found by printing the pointer and the card rects, after two reasoned
answers were wrong**, and the log said `point=(92.0, 21.5)` landing squarely
inside card 1's rect with a real session id attached. Both wrong answers were
plausible and neither survived one line of output. This is the third entry in
this file whose moral is the same: instrument first.

**A render seam that does not reproduce the app's state will certify behaviour
the app does not have.** `rendersOpen` was written to force a deck open for a
render, and it also forced `landed` **true** — reasoning that a rendered deck
has finished arriving. The app's raised deck is never `landed`, so the harness
drew the label happily while the app could not, and the picture said the
feature worked. It now reports `landed` as *false* when forced open, matching
the app, and the count mark correctly disappears from a raised render. A seam
is only worth having if it lies about nothing.

**A progress bar has to be weighted by how long each step takes, not by how many
there are.** Six equal segments put the fill at a third for the whole of the
agent's work — often most of a transfer, sometimes half an hour of it — then
run through the last four in a moment. A bar that stands still for thirty
minutes and then leaps looks stuck at exactly the point the thing is working
hardest. The weights are deliberately rough and the tests assert the *shape* —
the agent and the tests own most of the width, the bookkeeping either side is a
sliver — rather than the numbers.

**These icons carry their own padding, so the frame's edge is not the art's
edge.** A bar aligned to the bottom of the frame straddled the card instead of
sitting on it. Found by drawing it over stand-in blocks rather than by reasoning
about it, which is also how its first position — floating above the card, over
whatever thermometer segment happened to be behind — was found to be wrong.

**A diff of transferred work must start at the commit the source pushed, not at
the branch's parent.** The branch carries the departure too — the brief, and
whatever was uncommitted when the session left — so diffing from the parent
presents all of that as the agent's work. It is read on the machine the work
came *from*, with local git: that machine has the repository and is where
somebody is sitting, and the destination may be asleep by the time anybody
looks. `--numstat` rather than `--stat`, because the latter draws a bar chart
that would have to be un-drawn to get the numbers back — and, verified against
real git rather than remembered, a path with spaces survives while a binary file
comes back as `-\t-\tpath` and must not be read as zero lines changed.

**A control whose backend you do not want firing yet can still be used, and
should be.** A drop in a development build walks a transfer through its phases
on a timer: no runner, no connection, nothing pushed, compiled out of Release
rather than switched off in it. Successive rehearsals end differently on purpose
— landing, then a red check, then an agent that gave up — because an interface
that always succeeds only ever shows the easy state. The test hands the
coordinator a runner that fails outright if it is ever called, so a rehearsal
that quietly began doing something real would not pass. **This is the honest
alternative to judging a live control from a screenshot of it.**

**An indeterminate `ProgressView` renders as a prohibition sign under
`ImageRenderer`** and is an ordinary spinner in the app. One more thing the
harness cannot draw; the transfer strip's five states were drawn there and that
one was checked live.

**And so does every `NSViewRepresentable` — which is what had the overview
fixtures coming out yellow.** `ImageRenderer` cannot flatten a platform view:
it fills the space with system yellow, draws a red no-entry sign through it,
logs `Unable to render flattened version of PlatformViewRepresentableAdaptor`,
and returns a successful render. The herd carries one representable per machine
— the AppKit right-click menu, mounted as a `.background` behind each column —
so `overview-agent-badges` and every other overview fixture spent weeks as four
prohibition signs on a yellow ground, and the harness could not have caught a
visual defect in the thing it was covering up.

**It reads exactly like a missing asset catalog, and it is not one.** Two of
the four avatars drew correctly and two did not, the ground was a flat colour
where a colour set should have been, and that is a very good impression of a
test host that cannot find `Assets.car`. The first hour went there. What
settles it in a minute instead: ask for the assets directly from inside the
test host — `NSImage(named:)` and `NSColor(named:)` on every one of them —
and, if they all resolve, render the suspect view *and* its bare parts side by
side. The parts drew perfectly; only the composition was yellow. **When a
render disagrees with a direct lookup, believe the lookup and go looking for
what is drawn on top.**

The fix is `EnvironmentValues.isRenderingStillImage`, set by both of the
harness's render funnels and read by `AppKitContextMenu` and
`DashboardWindowBridge`, which stand aside as `Color.clear` under a render.
Neither draws anything on screen — one is there for the events, the other for
the window — so this is not a stand-in for the picture, it *is* the picture.
**Anything new conforming to `NSViewRepresentable` has to read that flag too**,
or it will put a prohibition sign over whatever it is attached to.
`StillImageRenderingTests` guards it: it draws the placeholder on purpose to
learn its two colours — they are system colours, a literal would drift, and the
app draws that same yellow itself in a warning thermometer, so the signature is
the red ring *lying on* that yellow — and then fails if the overview render
contains one. Verified by taking the flag back out and watching it fail. The
diff window's two panes are still placeholders and are meant to be: those are
SwiftUI's own platform views for lazy containers, which no flag of ours
reaches.

**`-only-testing` with a bare Swift Testing function name runs nothing and
reports success.** `-only-testing:LittleHerdTests/SuiteName/testName` matches no
`@Test` — the parentheses are part of the identifier — and `xcodebuild` then
exits `** TEST SUCCEEDED **` having executed zero tests. Three mutation runs
"passed" this way on 3 September, including one against a canary that returned
a fixed string before running anything at all, which is how it was caught.
**Filter at the suite level, or read the ✔ lines** — a run that names no test is
a run that did nothing. The suite-level form (`…/AgentAuthVerifierTests`) works.

**A new source file is invisible until `xcodegen` runs, and the error blames the
wrong file.** `project.yml` globs `LittleHerd` and `LittleHerdTests` while the
generated `LittleHerd.xcodeproj` is checked in, so a branch that adds a file
without regenerating compiles for its author — whose Xcode regenerated locally —
and for nobody else. It surfaces as `Cannot find <NewType> in scope`, pointed at
the file that *uses* the type rather than the one that is missing, which reads
like a typo or a missing import. PR #1 sat as a draft in this state.

**Some bugs cannot reproduce inside the test runner, and a test written for the
symptom will pass for ever.** The verifier closes standard input because an
agent that finds an open one waits on it. Two attempts to test that passed with
the behaviour deleted: timing the call proves nothing because a runner's stdin is
already at EOF, and asking the child whether it sees the null device proves
nothing because `xcodebuild` hands the *test process* `/dev/null` too — so
inheriting and setting are the same descriptor. The test only became real once it
put a pipe on descriptor 0 for the duration of the call. **When the environment
already satisfies the property, assert against an environment that does not.**

**A view rendered below its own declared minimum silently loses the part that
overflows.** `TransferDiffView` declares `.frame(minHeight: 420)` and two new
failure states were drawn at 300, which put the entire header — title, the
sentence saying what became of the work, and the branch name — off the top of
the image, leaving a page that looked deliberately sparse rather than clipped.
Nothing failed; the harness wrote a PNG and reported success. **Render at the
size the view asks for**, and when a render looks emptier than the code reads,
suspect the frame before the content.

**A test can encode the bug it is standing next to.** `TransferStripTests`
required `couldNotStart`'s detail to contain "nothing was changed" — which is
true of one of that result's three causes and false of the two that leave work
on a branch. Fixing the sentence turned the suite red, and the correct response
was to change the assertion, not the sentence. Worth pausing on whenever a
green suite resists a change that is obviously right: **the test may be
asserting the defect.** It now checks that the other two states do *not* say it.

**A move now leaves a live session, and the phone could not see moves land.**
On 15 November moves became Claude Code background sessions (`claude --bg`,
roadmap item 10). Everything was proved on linux before code: `--bg` keeps a
session after the command returns; `--resume <id> --fork-session` works under
it; a worktree inside the repository is covered by the repository's trust;
Remote Control is on for background sessions, and Micah chatted with one from
the Claude app. Two traps: `--bg` refuses a repository Claude has not trusted,
and trust is per git repository (linux trusted `~/local-code` and still refused
`~/local-code/sandpiper`); only `-p` skips the check, which is why one-shot moves
never met it. sandpiper on linux was trusted once, with Micah's approval.
Separately, the phone's move sheet stuck on "Waiting for the watcher" after
every successful move: the strip clears a landing after 1.6 s and the phone
reads every 5 s. The watcher now reports ended moves for 15 minutes
(`78f1164`). And the conversation had never travelled on a phone move, because
carrying the transcript was off by default since it shipped as an experiment
in 0.1.66; it is now on by default and unscrubbed, by Micah's choice
(`9a90b30`). The run that proved it: background session `d7f219e2` on linux
held the mini session's whole history.


On 15 November the first phone move was refused with "Linux offered an agent at
~/.local/bin/codex". `bestInstallation` picked the newest agent of *any*
provider, and linux's Claude exists only under mise
(`~/.local/share/mise/installs/claude/latest/claude`), which the probe did not
look for. A move now asks for `installation(for: session.provider)`, and the
mise path is probed and allowed (`3e9bd7e`). The second attempt failed writing
the brief with "OAuth session expired" although the mini was signed in. Claude
Code files its keychain sign-in under `$USER`; the clean environment that
`SuccessorLocal` builds had no `USER`, so Claude read a stale item filed under
the account "unknown" (created 27 September), which is still in the mini's
keychain. The clean environment now carries `USER` (`ca23009`). Reproduced both
ways with `env -i` before the fix. **Test any step that runs an agent with the
same environment the app gives it**; a shell supplies `USER` and hides this.
The same build put failures into words (`TransferPilot.Failure.sentence`); the
phone had been showing the raw enum.

**Six transfer bugs were found by running one transfer, and none by 670 tests.**
Recorded together because the ratio is the point, not any one of them: this Mac
could not take part at all; a session in a worktree transferred its parent's
tree; the departure used the destination's agent path for a step that runs on
the source; `USER` in the environment made a signed-in CLI report itself signed
out; the departing session had no permission to write the brief it was asked
for and reported success anyway; and a leftover scratch worktree blocked every
later transfer of the same session. **The suite was green throughout.** When a
path has never run end to end, the tests are measuring the parts and not the
thing.

**An agent's exit status says it finished, never that it succeeded.** The
departing session was refused permission to write its brief, said so in its
output, and exited zero — so the departure captured a tree, pushed a branch and
handed the destination a path to a file that did not exist. Any step whose
purpose is to produce an artifact has to check for the artifact.

**`USER` in the environment makes `claude` report "Not logged in"** with valid
credentials on disk, deterministically. Found while narrowing why a freshly
authenticated CLI would not answer; the mechanism is unknown and does not
matter. It was in `SuccessorLocal`'s allowlist because a process with no user
looked like a stranger shape than one with a plain environment — which is
taste, not testing. **An allowlist is only as safe as the testing of each
entry.**

**`xcodebuild` does not pass the shell's environment to the test host.** A gate
on `ProcessInfo.processInfo.environment` needs `TEST_RUNNER_`-prefixed
variables; without the prefix the suite reports "1 test passed" in a
millisecond, which is a skip wearing a pass's clothes. And piping a
backgrounded `xcodebuild` into `head` closes the pipe and kills the run
mid-build, which looks like a command that produced no output.

**A scratch path derived from the work is the same path every time that work
moves.** The successor's worktree is named for the branch, so a run that ends
without cleaning up blocks every later transfer of that session with "already
exists". Anything that creates a fixed path on somebody else's machine has to
remove before it creates, not merely after it finishes.

**A carried transcript resumes wherever it is placed, and the paths recorded
inside it are never consulted.** The first write-up of the carry reasoned
the opposite — that 5,954 records holding an absolute `cwd` would need both
machines to share a layout — and that was wrong. The lookup is the file's
location plus the identifier: `~/.claude/projects/` and the working
directory with every `/` and `.` turned into a dash. Tested by resuming one
under a deliberately mismatched path; it resumed with its history intact. So
a carry needs no shared account or layout, and the transcript goes under
wherever the successor will run.

**A stale memory in a carried session cannot reach the wrong tree, because
the permission boundary stops it.** The fear was a successor editing a path
it remembers on a machine where that path also exists at a different commit.
Tested twice: a file was planted at the remembered path, the session resumed
in a scratch directory with `acceptEdits` and no shell, and asked to append
to "the file it created". The planted file was untouched, and a direct Write
to that absolute path answered "permission not granted". In `-p` mode an
edit outside the resumed directory needs a permission nobody is there to
give.

**A session can be too big to brief, and the brief runs first.** Asking a 24
MB session to write its handover returns `Prompt is too long` — so the
summary step fails for exactly the sessions with the most to lose. The carry
therefore happens before the departure, and a carried session is not briefed
at all.

**`--session-id` is create-only: the second use of one fails for ever.**
Pinning the sign-in probe's session id bounded its litter and broke the
probe, which failed with "Session ID … is already in use" from the second
call onward and read as a machine that could not sign in. Shipped that way
in 0.1.65. Deleting the pinned transcript first clears the id — measured —
so the probe now clears before it creates.

**The thing being checked must not choose its own exam.** A repository may
name its check in a `.little-herd.toml`, but the declaration is read into
the same closed set detection produces: it names a check and fills one
quoted blank, and no path through the parser yields a first command word
other than `xcodebuild`, `swift`, `cargo`, `npm` or `make`. The test that
proves this asserts the produced executable over hostile input — an earlier
"unknown kind returns nil" test passed while a command-carrying hole was
open.

**Offer only what finishes over SSH; name the rest and stop.** A missing
checkout is a clone and a missing Claude is one installer, so both can be
offered. A sign-in needs a browser and an Xcode is fifteen gigabytes behind
an Apple Account, so both are explained. The distinction is a type rather
than a convention — an `explain` carries no command — and only two
eligibility cases may ever produce an offer.

**Scrubbing a transcript is best-effort by nature, and the cost is in the
regex, not the copying.** A secret is a fact about a string, not a shape, so
prose quoting a password is indistinguishable from prose quoting a word.
What can be caught is the shape that occurs here — `KEY=value` from `sops
-d`, known token prefixes, PEM blocks. Measured on a real 30 MB transcript:
54 of 11,619 records carried something, and nothing became unparseable.
Compiling the patterns inside the loop, and a prefilter testing for `"gh"`
or `"AC"`, both cost minutes for nothing — those occur in ordinary English.
Hoisted and prefiltered on real tells, it runs at about a second per
megabyte.

**`Date()` and `ContinuousClock` both count machine sleep; `SuspendingClock`
is the one that does not.** Timing the scrub reported 8,888 seconds, then
3,199, inside test runs xcodebuild timed at 607 and 336 — the Air was
sleeping mid-run and the difference was real time rather than work done.
"Continuous" is the promise to keep counting while suspended, which is the
opposite of what a benchmark wants. Any measurement on this laptop that
outruns the harness's own figure is this.
**Swap is read on all four machines as of 7 September, and both halves were
smaller than the item feared.** A remote Mac prints `vm.swapusage` as a
sentence — "total = 5120.00M  used = 4353.69M" — with an M or G suffix, so
the probe converts it to the same two byte figures the Linux probe already
emits and the existing parser reads both without knowing which kind of
machine answered. No Swift parsing was added. And DSM does report a total:
`total_swap`, which it simply had never been asked for. Checked against the
NAS's own `/proc/meminfo`, where SwapTotal agrees to the byte. The mini
turned out to be sitting at 4.35 GB of 5.12 GB paged out, which nothing had
been showing.

**A Codex sign-in probe is recognisable only by the sentence it sends.**
Claude's probe is pinned to one `--session-id` and hidden by it; Codex has
no such flag, so every probe is a new conversation with a new identifier and
the id says nothing. What it does leave is a title — Codex names a thread
after its first message, and the probe's first message is `Reply with
exactly: AUTH_OK` and nothing else. So the title is the handle, which is
weaker than an id (a person who typed that sentence would be hidden too) and
still better than counting the app's own leavings as somebody's work.
Measured on 7 September: 7 such threads of 586, every one from 25–26 August,
which is when a machine here last reported a Codex to probe at all — the
litter had stopped on its own, and would resume the moment one appeared
again.

**The herd runs a different build of everything on every machine, which is
what settled item 7.** That item said the missing half — seeing every
machine's agent versions at once — was "worth doing only if the answer would
change something". Measured on 7 September the answer was three versions of
Claude across three machines and three of Codex, no two alike. It went to
the command line rather than back onto the AI page it was removed from:
which agents are installed is a fact about the machine, not the work, and
"how many builds is this herd running" is a herd-level question that wants
the herd-level surface. Sort versions with `.numeric` — a plain string
compare puts 2.1.9 above 2.1.260 and reports the newest machine as the
oldest.

**A sum of CPU time over living processes falls when a child finishes, and
the reading was thrown away when it did.** The session figure differenced
that sum across probe runs, and `AgentCPUTracker` guarded with `burned >= 0`
— so a session that ran a build to completion produced no measurement at
all. What item 8 called "short-lived children contribute nothing" was really
"the measurement is discarded", which is worse: nothing on screen rather
than a low number.

**The probe measures its own rate now, over two seconds inside one run.**
Two `ps` passes and a `sleep 2`, in a call already being made. The window is
short enough that the set of processes usually holds still, so the
difference is usually real, and it needs no second probe run — the
differencing path took a minute to show anything. Measured on this Mac on 7
September: six agent trees, one with 2,026 seconds of lifetime CPU reading
2.5% of a core, which is the whole distinction between a counter and a rate.
What it still cannot see is a child that starts and finishes between the two
samples; no amount of `ps` will.
**Foundation will not resolve `/tmp`, and the two APIs named for the job
both lie about it.** `URL.resolvingSymlinksInPath()` and
`NSString.resolvingSymlinksInPath` both return `/tmp/x` unchanged, because
Foundation deliberately standardises the `/private` prefix *away*; only
`realpath(3)` answers `/private/tmp/x`, and only for a path that exists.
This matters because a session's transcript is filed under its *resolved*
working directory — a session in `/tmp/x` lives under `-private-tmp-x` — so
deriving that folder from the reported path looks somewhere that does not
exist and the carry declines with "its transcript is missing", which is true
about the wrong place. Reaching for the obvious API produces a function that
looks right, passes a careless test, and resolves nothing.

**The transfer's security model settled on pinning the commit rather than
signing the brief, and that was a choice.** Item 5 proposed git SSH commit
signing so that a pushed branch could not pose as an instruction. What
shipped instead is a full sha decided by the launcher and passed to the
destination, because the question the destination has to answer is not *who
wrote this* but *is this the thing I was just sent* — the drag or the `move`
is the instruction, and it arrives over an authenticated connection. Signing
answers origin and says nothing about intent; it also would not have covered
`CLAUDE.md`, comments or fixtures, which a successor reads while working.
The controls that carry the weight are the ones that shipped: the app owns
the imperatives, the brief is quoted as data, the check comes from a closed
set, and the successor never gets `bypassPermissions`.
**`codex cloud list` still answers headlessly, and it is the reason cloud
work can be shown at all.** Re-checked on 7 September against 0.153.4 —
three weeks and five minor versions after the claim was first measured, on
an experimental subcommand, which is exactly the kind of fact that rots.
That build did not expose `--json`, so the output was parsed as prose: four lines per task,
anchored on the URL rather than on line counts, so a vendor adding a fifth
line costs one field instead of every record after it. A gated harness runs
the real command, because a fixture cannot notice a reformat.

**On 14 November, the bundled Codex returned JSON.** The app reads
`codex cloud list --json` and uses the text parser when an older CLI rejects
the flag. The live account returned an empty page. Fixtures based on the CLI
source cover populated pages. Codex Cloud writes `error.log` even for a
successful list, so the reader runs in a private temporary directory.
Cloud list and apply share discovery for the user install, the new
`ChatGPT.app/Contents/Resources/codex-cli/bin/codex` layout, and older bundles.
Apply resolves the binary on the machine that owns the checkout.

**A designated watcher keeps sampling when the dashboard closes.** The
watcher holds its own sampling registration while alerts and watching are
enabled. A recovery uses its title for the command body when the notification
has no body, because `notify-push` refuses an empty message. The regression
test closes the model's dashboard surface and observes both events through
an executable. Restoring the old surface behavior made the test fail.

**The closed-window check on the mini reached Pushover on 14 November.** The
notarized 0.1.70 candidate reported an outage and a recovery for a temporary
SSH target after its dashboard closed. The iPhone received both Pushover
messages. The test fixture also exposed a race in two command tests, fixed
in `24604bb`.

**Native sandbox APNs reached the locked iPhone on 14 November.** The iOS
build from draft PR #36 was signed with a development profile for the
physical iPhone and installed over USB. A private build of its companion
watcher on the mini accepted pairing and push registration on its Tailscale
address with transfers disabled. With the dashboard closed, the loopback SSH
fixture stopped responding and then recovered. Apple accepted the two pushes
and Micah confirmed both Little Herd notifications arrived. The mini's
original preferences and SSH configuration were restored. The Little Herd
sandbox key is stored privately on the mini in `~/.config/little-herd/apns/`.
The public Mac 0.1.70 ships the watcher fixes from main. The native relay
was still in the iOS draft for that release.

**The Mac app now has its own APNs relay (PR #37).** It uses the existing
watcher sampling registration and the same alert transition detector as the
Mac notification and optional command. Outage and recovery pushes have
different collapse IDs. The iPhone prototype needs a snapshot before it will
pair and register, so the Mac exposes the existing snapshot and registration
protocol on the configured Tailscale IPv4 address. There is no Bonjour
advertisement or remote move endpoint. The Mac stops listening and sending
when it is no longer the designated watcher, alerts are disabled, or it is
set to stay quiet.

On the watcher, enable alerts and continuous watching, then open **iPhone
notifications** in Little Herd Settings. Enter the watcher's Tailscale IPv4
address, the path to its private APNs `.p8` (mode `0600`), and the key ID. In
the iPhone app's Watcher settings, save the displayed address and pairing
code, and allow notifications when prompted. Pick a provider key for the same
APNs environment as the iPhone build. The mini uses the existing sandbox key
and its test profile. The phone only needs Tailscale to reach the watcher for
pairing, token registration, and snapshots. Apple delivers the alerts.

On 14 November the mini's locally installed, notarized Mac 0.1.71 (build 72)
sent the synthetic SSH outage and recovery through sandbox APNs at 13:31
and 13:32 Pacific with its dashboard closed. The previous 0.1.70 build
was backed up for rollback. Removing the SSH test fixture and
restarting with the regular machine list preserved the iPhone registration.
At the time, the public Sparkle feed served 0.1.70.

**On PR #36 the two phone servers are one (merged 14 November).** Main's
PR #37 server and the branch's would have competed for port 7841 and pushed
every alert twice. The branch keeps its own server (`HerdServer`: every
interface, Bonjour, signed `/move`), and takes from PR #37 the device store,
the push sender and its alert-center hook, the key-file permission check,
the token validation and the distinct recovery collapse ID. Main's
`HerdPhoneServer`, `HerdSnapshot` and the Tailscale address setting are gone
on the branch, and the `herdPhoneAddress` default it wrote is ignored.
Instead of binding only to Tailscale, the server takes the pairing code only
from a connection that arrives over Tailscale (100.64.0.0/10,
fd7a:115c:a1e0::/48) or from this Mac, for `/pair` and for a read by an
unpaired phone. Every read after pairing is signed like a write, so a phone
on the home Wi-Fi sends nothing reusable. Someone on the Wi-Fi can still
read the snapshot the watcher sends back. The phone files its credential
under the pairing code rather than the watcher's name, so a pairing made
over Tailscale also serves the Bonjour entry. An outage push collapses on
`machine:kind`, the id the phone uses for its own copy; recoveries stay
distinct. Verified by unit tests and builds only; not yet on the iPhone.

**The mini now monitors the Synology through DSM.** The old SMB entry appeared
offline because the only mount was Time Machine's hidden backup share.
On 14 November the NAS entry was switched to HTTPS at `nas.local:5001`, with
the certificate's public key checked against the one served on the NAS
itself over trusted SSH. Adding the item externally to the mini's login
Keychain did not make the password readable to the watcher, even though
Settings said “Signed in.” Saving through Little Herd's own **Test and Save**
sheet brought it live. The iPhone feed showed fresh CPU, memory, and volume
readings after the dashboard closed.

**The first DSM notification was about free space.** DSM marked Volume 1
and its pool as `attention`, with `space_status.detail = fs_almost_full`
at about 85% used. All four drives and all four RAID members reported
normal, and the drives returned zero uncorrectable sectors. Micah received
the native Little Herd notification on his iPhone. A generic “Volume 1
reports warning” can describe pool space pressure even when no drive
reports a fault.

Build 73 of the same local Mac 0.1.71 reads the DSM `fs_almost_full`
reason and includes usage and available space in Mac and iPhone alerts.
For the recorded sample, the body is “DSM says Volume 1 is nearly full.
85% used, 1.36 TB free.” Unrecognized DSM reasons retain the general
message. After installing the notarized build on the mini, all four
machines reported live, the saved DSM login still worked, and Apple
accepted the storage push at 14:00 Pacific. Build 72 is available for
rollback.

**Little Herd has a private TestFlight build for production APNs.** App
Store Connect accepted iPhone 0.1.0 (build 1) on 14 November. The internal
group contains only Micah and takes builds manually.
Build 2 (PR #36 at
`62192ad`, with the unified phone server client) was uploaded from the mini
on 15 November, added to the group through the App Store Connect API, and
installed and launched on Micah's iPhone. PR #39 targets the
iPhone draft and sets both the signed push entitlement and the phone's
registration environment through `HERD_APNS_ENVIRONMENT`. It defaults to
`development`. The App Store archive uses `production` with the
`Little Herd App Store` distribution profile. Check both the signed
entitlement and the built app's `HerdAPNSEnvironment` value before upload.
The opaque iPhone icon comes from the original Little Herd artwork.

Apple issued a production, topic-specific key for
`com.malpern.LittleHerdMobile`. The mini holds it privately alongside the
sandbox key and now uses the production key. PR #40 fixed a pairing loop:
TestFlight signed each snapshot read, and the Mac only accepted the older
bearer code for that route. The Mac now checks signed reads with the same
device and replay checks used for push registration.

The mini's notarized local 0.1.71 build 74 paired with the TestFlight
iPhone, showed all four machines in iPhone Mirroring, and stored one
production token. Apple accepted a temporary SSH target's outage and
recovery at 14:38 and 14:39 Pacific with the Mac dashboard closed.
Micah confirmed both arrived in Little Herd on his iPhone. The fixture
was removed, and all four real machines reported live again with the
production key and registration in place.

**Codex is not on `PATH` on this Mac and looking for it there finds
nothing.** It lives inside
`/Applications/ChatGPT.app/Contents/Resources/codex` and the Codex app; the
mini has a standalone `~/.local/bin/codex`. The two bundles also disagree —
Codex.app carried 0.148.0-alpha.15 while ChatGPT.app had 0.153.4 — so "the
codex on this machine" is not one thing, and anything asking must try
several places and take the first that answers.
**Rendering the cloud section found what a green suite could not: the
metadata line was truncating.** `malpern/Key…` and `+94/−0 in 1 f…` at panel
width, because the owner prefix spends eight characters saying the same
thing on every row of this herd and the file count spends more. The row
shows the slug and a bare `+94/−0`; the CLI still says both, where there is
room. This is the fourth visual defect in this project that only looking has
caught, and the harness exists for exactly that.

**The cloud section and the machines are never on screen together, so the
drag item 9 imagined could not exist.** `OverviewMetricContent` is an `if
metric == .ai` — the AI panel or the herd, never both — so there is nothing
to drag a task *onto*. The affordance was already written in the row
instead: each says "apply on Air, Mac mini", and making those machine names
buttons is the same act with no gesture to invent. Worth checking the layout
before building a gesture for it.

**Applying a cloud task is the vendor's command in the checkout this app
chose**, and Little Herd's part ends there: `cd <checkout> && codex cloud
apply <id>`, run through the same confirm-then-ssh path every other machine
command uses. The alert names the directory as well as the machine, because
"on the mini" does not say what is about to be written.
**Little Herd's machine list is per-account, and an account that has never
opened the app knows only itself.** Both mini accounts reported "Mac mini —
this Mac" and nothing else, which made that machine useless as a
coordinator. The list cannot be copied verbatim either, because every
machine has to see *itself* as local — `little-herd-seed-herd` swaps which
entry that is. Two traps on the way: `defaults read` elides the middle of a
long Data value, so the hex comes back truncated and looks like a corrupt
preference rather than a truncated read (`defaults export` emits the whole
plist); and the name the target reaches the source by is not the name the
command was invoked with, so running it with `--local` wrote a machine whose
hostname was the literal string `--local`.

- **Every copy of the app with the real bundle identifier competes for its
  local network permission.** macOS keeps that permission by identifier plus
  the binary's build UUID, and finds the UUID by asking LaunchServices for the
  app with that identifier. On 2026-12-21 the mini had 90 copies registered as
  `com.malpern.LittleHerd` (debug builds, archives, release exports, kept old
  versions), and the installed app was asked "find devices on local networks?"
  again and again while the setting stayed on. The log line is `Local network
  allowed by preference ... but received prompt` from `nehelper`. Debug builds
  are now `com.malpern.LittleHerd.dev`, so they have their own preferences and
  their own prompt. `scripts/release` unregisters its archive and export on
  exit. `scripts/unregister-stray-copies` clears a Mac that keeps asking; it
  deletes nothing. Do not keep old versions as `.app` bundles: zip them.

**Do not attach a Bonjour service to the `NWListener` that serves.** The first
`HerdServer` did, and when registration was refused — `-65555 NoAuth`, the Local
Network privacy gate, which is what the test host gets — the listener failed
*with* it and the port went away. A phone reaching a watcher by a Tailscale name
never needed Bonjour, so a refused announcement must cost only the announcement:
the listener is plain TCP and `HerdAdvertiser` publishes separately. The socket
test caught it; the standalone probe that "proved the listener worked" had not,
because a bare binary is not gated the way an app bundle is.

**A service this app ANNOUNCES must be in `NSBonjourServices` too, and
mDNSResponder remembers the answer per bundle id.** Since macOS 15 the plist key
governs registration as well as browsing: with `_littleherd._tcp` absent,
`NWListener.Service` fails `-65555 NoAuth` and `NetService` fails `-72008`
(`NSNetServicesMissingRequiredConfigurationError`), and neither error says
"plist". Both read like a privacy prompt and cost an afternoon of chasing one.
The line that names it is `log stream --predicate 'process == "mDNSResponder"'`:
*App Info.plist(NSBonjourServices) does not allow '_littleherd._tcp.'*. Worse,
mDNSResponder caches that verdict **per bundle id for its own lifetime**: after
the plist was fixed, every relaunch of `com.malpern.LittleHerd` was still refused
— moving the installed copy aside changed nothing, `lsregister -f` changed
nothing — while the same build under `com.malpern.LittleHerd.bonjourtest`
announced at once. A user's Mac sees the new plist first and is fine; a developer
who ran the old plist once needs a reboot (or `sudo killall -HUP mDNSResponder`)
before the real id announces. `HerdServer` logs its side under subsystem
`com.malpern.LittleHerd`, category `herd-server`, so this is a `log stream` away
next time rather than a theory.

**`activeSurfaces` gates sampling, and a headless watcher is not a surface.**
Monitoring starts on the first dashboard or menu-bar appearance and stops on the
last disappearance. Anything that needs the herd sampled with no window open —
the watcher serving a phone, and the alerts it was already meant to raise — has
to activate a surface of its own, or it reads a herd that stopped moving.

**The Herdware imagesets are `idiom: mac`, and iOS's asset compiler drops them
without a word.** A second target that shares the catalog builds green and draws
nothing where the animal should be. The phone catalog carries `universal`
imagesets that symlink the same PNGs; there is one copy of each picture.

## First-party first: our own protocols, and what could replace them

Apple simctl owns creation and deletion. Xcode owns test clones. Retire the small assignment ledger if Xcode gains persistent per-task destinations across Macs.

**The rule (Micah, 15 November 2026):** use first-party APIs from Apple,
Anthropic or OpenAI wherever they exist. Build our own protocol only when
none does the job, list it here, and switch when a first-party replacement
ships. Re-check this table against the vendors' docs whenever either ships
a session or remote feature, and date each check.

| Ours | What it does | First-party status (checked 15 November 2026) |
| --- | --- | --- |
| Phone ↔ Mac HTTP API (`HerdWire`; `/herd`, `/pair`, `/move`, `/push`) | Herd snapshot to the phone; move requests back | No vendor API covers it. **Candidate to evaluate:** Apple CloudKit (`CKSyncEngine` + subscriptions) could carry the snapshot and the move requests, replacing the transport, pairing and signing below with the iCloud account. Not decided; costs latency and an iCloud dependency. |
| Pairing code + P-256/HKDF/HMAC request signing | Trust between phone and Mac | Built from Apple CryptoKit primitives; the scheme is ours. Goes away if the transport moves to CloudKit. |
| Transfer engine, Claude sessions (git branch + ssh + transcript copy + `claude --resume`) | Moves a local session to another of our machines | **No first-party equivalent for machine-to-machine.** Anthropic's moves all go through its cloud: `claude --cloud` starts a new cloud session, `--teleport` pulls a cloud session into a terminal (one-way; the CLI cannot push a local session out), and Desktop's **Open in → Cloud** carries only a summary and refuses SSH sessions. Remote Control steers a session in place; it does not move it. **Watch:** self-hosted environments (public beta, Team/Enterprise only) run cloud sessions on our own machines, from which `--teleport` works anywhere; and the Agent SDK's `SessionStore` resumes a transcript on another host, though only for SDK sessions. Open request: [anthropics/claude-code#11455](https://github.com/anthropics/claude-code/issues/11455) (#14666, cited at first, was closed as its duplicate). |
| Transfer engine, Codex sessions (rollout copy + `codex resume`) | Same, for Codex | **First-party equivalent exists, app-only:** the ChatGPT desktop app's **Handoff** moves a chat and its git state between this computer and a connected SSH host, which is exactly our move. It has no documented API or CLI, so Little Herd cannot call it; we keep ours and re-check. The Codex app-server's `thread/resume` is first-party and could replace our rollout handling. Open requests: [openai/codex#19657](https://github.com/openai/codex/issues/19657), [#34804](https://github.com/openai/codex/issues/34804), [#21803](https://github.com/openai/codex/issues/21803). |

**Watch list:** the issues and docs to re-check now live in
[`ROADMAP.md`](ROADMAP.md#watch-list), with their dates.

**Claude → Codex has a first-party path.** Codex's own import (`/import` in the
CLI, Settings → Import in the desktop app) brings over recent local Claude Code
chats plus settings, skills and memories: up to 50 chats from the last 30 days,
from the machine it runs on, interactively only. OpenAI's page does not say
whether chats arrive in full or summarized. Use it, driven in tmux, before
building a Claude → Codex carry of our own. No first-party path goes the other
way. ([ChatGPT: Import from another agent](https://learn.chatgpt.com/docs/import))

**Research sources, not dependencies.** We build our own; these are read for
ideas when designing it. Never add them as a library.
- [marcmy/claudeimportfromcodex](https://github.com/marcmy/claudeimportfromcodex):
  imports Codex transcripts into Claude Code, with bounded transcripts and
  summaries. Read it before designing a Codex → Claude carry.

Already first-party, nothing to replace: Bonjour discovery, APNs (called
directly with a token), the Network framework, the agents' own CLIs.

## Method notes

**Subagents in worktrees branch from what is pushed, not from what is in front
of you.** Two agents split the review work on disjoint files, and both worktrees
were cut from the last release commit rather than from local `HEAD` — so a
change committed minutes earlier was absent from both, and merging their work
nearly reverted it. It surfaced only because the merged file was diffed against
the pre-split original rather than eyeballed. **Diff the merge, and check your
own recent commits survived it.**

**Four bugs in one afternoon, none of them findable by the suite, all of them
found by asking what the code did to another machine.** Stdin inherited instead
of closed, so a remote agent sat waiting on an EOF that never came. No watchdog,
so one probe held a test for ten minutes. Silence read as a refusal, so a killed
process looked like a signed-out account. And a cancellation that cancelled
nothing. The pattern is worth naming: **every one of them lived in the layer
that talks to the outside world, and that layer had no tests** — the pure logic
beside it was covered, verified by breaking it, and correct throughout.

**A fixture can lie twice in one day, and it looks exactly like a bug in the
code.** Both times a render was missing something, the first instinct was to
change the view, and both times the view was right. Once the growth evidence
could not survive `apply`, which recomputes it; once the callback had been
given to the folded fixture rather than the expanded one. Before editing a view
because a render is missing something, check that the fixture asked for it.


**Verify the instrument before believing it, again — this time the instrument
was a mouse.** Synthetic hovering produced the tooltip once and then stopped
producing it at all, through a fresh launch and the identical sequence. Nothing
was wrong with the app: printing the string showed it correct and non-empty.
Reading **`AXHelp` off the live accessibility tree** settles it in one command,
is the same text macOS shows, and can be read for every machine at once —
`AXUIElementCreateApplication(pid)` and walk the children. Prefer it to
screenshotting a tooltip. SwiftUI's `.onHover` is a different mechanism and
does respond to synthetic movement, so the hovered header could be checked the
ordinary way.

**A fixture can lie about the thing it is fixing.** The first render of the
hovered memory header came out with no leak dot beside the application that was
climbing, and the layout looked guilty because an icon had just been added to
that row. The dot was moved and a justification written for why its new place
was better. It was the fixture: `MachineMonitorModel.apply` **recomputes**
growth evidence from `MemoryGrowthDetector`'s own history, so a single snapshot
cannot carry one however plainly it is written in. Feed it a real climb —
eight samples across 105 seconds, since the detector wants 90 seconds and seven
readings — and the dot is there, and always was. A layout was very nearly
rearranged to fix a bug in a test, with a plausible reason attached.

**Dead code is invisible to every other rule in this file.**
`HoveredMachineMetricHeader` had no call site from the first public commit
until 25 August. Nothing rendered it, so nothing checked it, so it quietly kept
a convention the rest of the app had abandoned: its CPU rows still reported
cores (`0.5c`) long after every other surface moved to a share of the whole
machine. Wiring it up is what exposed that. Before adding a surface, check
whether one was already built and forgotten.


**Look at it.** Four times in one session something obviously correct on paper
was wrong when run — and every UI defect (a folder named `Library` rendered as
`L`, no disclosure triangle, a spinner that never moved) was invisible to 263
passing tests.

**Two menu-bar icons are indistinguishable, so "kill stray instances first" is
not tidiness.** A fixed build was launched beside the installed one and the
report came back that the bug was still there — with a real TLS error, from a
real app, in the log. It took attributing the failure to a PID to see that
every one of them came from the *other* copy, which had no fix in it and looked
exactly the same in the menu bar. Testing a build that is not the only one
running is testing nothing, and the person clicking cannot be expected to tell
them apart. Quit everything, launch one, and say which one is up.

**Validate the instrument before believing what it says.** Silence from an
`NSLog` added to a delegate read as proof the delegate was never called; the
instrumentation had silently vanished from the source, so the silence proved
nothing, and the delegate had been running correctly the whole time. Note also
that `grep` and `strings` on the built binary find *none* of its known string
literals, so neither can tell you whether a build contains a change — check by
running the build, not by reading it.

**Render it and open the file.** `PanelRenderHarness` exists so that "look at
it" costs one test run instead of a launch, a menu click, and a screenshot that
cannot see a menu-bar window. It caught itself before it caught anything else:
the first version wrapped the panel's real `ScrollView` and lazy stack, neither
of which `ImageRenderer` lays out, so it wrote a blank image and passed. Both
are why the rows now live in `AIAgentPanelContent` and the stack is eager.

**Break the test to prove it works.** Every substantive rule was verified by
reintroducing the bug and watching the suite fail. Two tests that passed without
proving anything were caught this way: one watched a side effect a killed shell
would not perform, another counted processes with a command containing the
pattern it grepped for.

A third joined them on 19 August, and it is the subtlest of the three. A test
named "an unmeasured machine is not called idle" **passed with that rule
deleted**, because an optional unwrap a few lines further down produced the same
answer by accident — two machines were not enough to tell the implementations
apart, and it took a third to separate them. Note what the real rule was
preventing: not a false claim but a *false silence*, a true and useful sentence
withheld because an unmeasured machine sorted below a real one. Absence of
output is the hardest failure to write a test against, and the easiest to
mistake for correctness.

**A guard that cannot bind is not a safeguard.** The same hour produced a
"is the gap wide enough" rule that could never fire: the two thresholds it sat
behind already guaranteed a gap half again as large. It read like caution and
was dead code, and only writing a test for it made that visible. Deleted rather
than kept, because a condition nobody can trigger still has to be understood by
everyone who reads it.

**A test that measures the machine is not testing your code.** The cancellation
test above counted every `sleep` on this Mac and compared the total before and
after, so its result depended on whatever else happened to be running, and it
allowed the kill a fixed two seconds. It failed a release on a loaded machine
and passed four quiet runs of the same commit — the worst possible signal, since
the obvious reading is that the code is broken. Watching only its own child (a
sleep of a duration nothing else would use) and waiting for the process to go
rather than assuming how long that takes fixed both halves, and made it ten
times faster as a side effect: nothing sleeps two seconds to see what happened.

The same test also has to prove its subject existed. The version before this one
would have passed had the process never spawned at all — which is the fourth
variant of that mistake this one test has produced, and they are all recorded
above it in the source.

**Commit early.** A worktree was deleted mid-session with uncommitted work in
it; the files survived only because the directory had not been reaped yet.

## Next

**The plan now lives in [`ROADMAP.md`](ROADMAP.md)**: what is being built, in
what order, with a status and a "done when" for each item. This section keeps
the history and reasoning behind those items; update the roadmap's status in
the same commit as the work.

### Development work placement

The goal is a verified result sooner while the interactive Mac stays responsive.
Keep the conversation with its owner. Place individual expensive commands first.
For a long edit/build loop on local changes, choose the destination before editing.
The CLI and policy live in Little Herd and must keep working without a window,
a model subscription or a running provider session.

**Delivery rule for every phase.** Ship each capability through both the headless
CLI and a native Mac control in Work Placement. Keep utilization in the existing
dashboard. Use the same decisions, reasons, approval gates and operation IDs on
both surfaces. A feature is incomplete until both paths work, including refusal,
disconnection, accessibility, and independent rollback. Do not expose controls
for unimplemented phases. Enabling a phase never opts a project into execution.

#### Phase 1 — Observe

**Implemented in the pilot.** The Little Herd maintainer owns the
[headless CLI and operating instructions](../scripts/observation/README.md).
The Mini collects aggregate machine readings, derives a hypothetical destination
per job class and mirrors the evidence to the two peers. Only this collector
writes the fleet history on the Mini. Each peer has a local copy of the
readings it received. No agent hook, build wrapper or runner changes are
required. The collector can be stopped without interrupting a build.

December 20, 2026 verification covered a real scheduled collection, fresh local
reads on all three machines, isolated tests on both platforms, a missing Rust
version, and two different iOS runtime sets. Equal Xcode and SDK versions did
not imply equal simulators. Standardize a shared simulator **build** for the
tests intended to move. Keep other runtimes for coverage. Compare Rust inside
each job and prefer a project pin over a global default. Linux needs the tools
for approved portable checks only. Its CPU architecture and native artifacts
remain distinct. Treat tool compatibility as a per-job property.

**Work Placement, December 20.** The window reads the same local observer as
the CLI. Sidebar counts call out tools to review across configured projects.
The fleet comparison treats different coverage as normal. If only one host has
a tool, consider only that host for jobs requiring it. Wait if it is busy.
For a shared tool, enforce the job pin. If no pin resolves a disagreement, wait
for a version decision. Extra simulator builds are fine when there is a common
build of that release. Never recommend filling the laptop just for symmetry.

The original Mac pilot ran the window under a separate app identity to preserve the
installed monitor. The integrated build opens it from Work in the menu bar or
from Window. The two Mac observers share project versions.
Older Linux mirrors receive the original aggregate schema. See the CLI guide
for private profiles, probe limits and rollback. Verified real project versions,
one-host simulator selection, a conflicting Rust request and the window on Mac.
The 41 isolated CLI checks passed on both Macs. Full parallel Xcode runs had
four then three failures. Three transfer timing failures also occurred on the
unchanged main branch. The watcher delivery failure occurred in both feature
runs. All nine focused tests in these suites passed together. The December 20
controlled-delay fix above resolved all four failures in both full runs.

**Observation review.** Collect a representative work week including a CI
peak and a lab session. Count fresh samples, long gaps, pressure with spare
slots, low idle, swap activity, simulator overlap and how often each candidate
was suggested. Inspect any peaks on both Macs. These are samples of conditions,
not counts of work completed. A brief job can fall between samples. Compare the
same window with local wrapper reports and the project evaluator. Do not join on
timestamps alone to claim duplicate work or causation. Keep machine names, private
inventories and histories out of the repository.

**Exit gate.** Confirm the reports agree when the peers are connected, stale
readings cannot select a machine, and probe cost and missed samples are acceptable
during busy periods. Agree on disk, interactive, CI and VM reserves with the
project and lab owners before allowing any remote starts. If collection is costly,
stop the LaunchAgent and retain the evidence. No automatic phase transition.

#### Phase 2 — Allocate one project at a time

**Live opt-in pilot, December 20.** Little Herd owns admission, visualization
and evidence. The KeyPath maintainer approved five explicit passes from
KarabinerProfileSelectionTests and separate pilot reporting. They retain the
product, CI, test semantics, shared workflow and independent evaluator.
Coordinate before touching those entry points. For KeyPath the Air is a client only.
The Mini serializes approvals and also runs the unsigned Mac check. Linux
runs the portable check under its existing Rust toolchain. Both Macs have
the separate Work pilot. The integrated window is on this branch.

Use [the operator guide](../scripts/observation/README.md#opt-in-keypath-jobs)
for trust pins, commands, recovery and rollback. In Checks, review a plan,
reserve, run or cancel before dispatch, and reconcile the original ID after
a disconnect. The route diagram distinguishes proposed from acknowledged
work. Each row records decision evidence, timing and result. Existing local
handoff events are independent of the job queue. Agent labels are voluntary.
There is no automatic migration or interception of local agent commands.

**First observations.** Both checks used pushed KeyPath master 57946122e
and Kanata ace697ec. All times below are seconds. Each lane has one completed
sample, so median and p95 coincide. Request time includes human review and
reservation hold. The independent evaluator starts at launch.

| Check | Request to verified | Commit to verified | Launch to verified | Slot | Setup | Execution | Result | Resource / worst issue |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- | --- |
| Mini | 157.92 | 2150.62 | 146.64 | 0.70 | 6.30 | 138.86 | 5 explicit passes | A / A |
| Linux | 218.04 | 2210.94 | 40.79 | 0 | 4.97 | 35.54 | 525 simulations | A / A |

No retries, stale admission readings or failures in those two runs. A competing
reservation was refused while the Mac ran. A separate Air request was observed
on the Mini and cancelled before dispatch. Neither counts as another execution.
The stricter named-test verifier was replayed against the original log.
The observer saw pressure with free slots on 26 of 72 available Air samples
(one missing) and no pressure in 73 Mini samples. This short mixed observation
window cannot establish a speedup, duplicate work avoided or CI/lab impact.

**Remaining exit gate.** Collect matched baseline and pilot timings across
representative work, including pressure minutes per interactive hour and
CI/lab performance. Compare setup estimates to actuals without speculative
duplicate builds. Keep deployments opt-in. CI and VM demand remain advisory
outside the pilot. Keep signing, lab and physical devices out. Test interrupted
starts with fakes. Never retry a real failure for a green result. To roll back,
pause Mini admission, reconcile outstanding IDs and use existing local workflows.

#### Phase 3 — Generalize and tune

**Installed on both Macs, December 20.** [Checks and CLI](../scripts/observation/README.md#run-a-check)
share one opt-in queue. Little Herd owns policy, its ten unsigned workload
tests, iOS and tvOS simulator library builds and bounded source preparation.
The simulator targets cover two portable Swift types, with no app or boot.
Keep KeyPath reporting separate. This branch does not update production.
The worker pins the reviewed main revision. Review a changed main before
updating the pin. Keep managed lab and physical devices out of this path.

**Live evidence.** Seven Mini runs and one Air run of Little Herd 805732e passed.
All times below are seconds from request, including approval. Each check
covers one distinct revision, so first-success statistics have n = 1 per check.
The field order for grades is resource use then worst issue.

| Check | Runs | Median / p95 | Setup by run | Recorded wait by run | Grades in order |
| --- | ---: | --- | --- | --- | --- |
| Workload | 2 | 28.79 / 30.64 | 2.30, 2.40 | 0.68, 0.74 | A/B, A/A |
| iOS | 2 | 5.41 / 5.47 | 2.32, 3.08 | 0.80, 0.76 | B/A, B/A |
| tvOS Mini | 3 | 5.36 / 8.27 | 2.43, 2.46, 2.06 | 0.82, 4.27, 0.16 | C/B, F/B, A/A |
| tvOS Air | 1 | 8.58 / 8.58 | 4.09 | 0.14 | A/A |

Two early runs lost status and reconciled while the older client was still
polling. No failed executions or retries. The Air's later request ran on
the Mini in 26.4 seconds from launch versus 34.6 predicted. A second request
reused the same artifact. Cross-Mac pause refused cache preparation.
Cache publication, reuse and mismatch were tested with isolated fakes.
The first six runs counted in-slot preflight as wait. Retain those grades.
The final Mini tvOS run separated 0.16 seconds of build wait and 0.60 seconds of
preflight. Once healthy, the Air ran a small tvOS library build via This Mac. Both
platforms produced arm64 simulator libraries for SDK 27.3. See the Phase 2 KeyPath measurements.

**Remaining exit gate.** Do not infer a speedup from repeated checks.
Collect matched trials for both projects, measure pressure per interactive
hour and CI/lab impact before wider defaults. The first 98 mixed observations
included 28 pressure readings with slots free out of 97 available Air samples.
Validate live warm cache reuse when an idle window permits. Roll back a check
from its options menu or `herd job disable`. Preserve failures and reconcile
active IDs before changing workers.

#### Phase 4 — Integrate with people and agents

**CLI and window.** Pair each provider command with Mac handoff review,
destination readiness, confirmation, successor acknowledgement and recovery.
Deep-link notifications to the same request. Verify no handoff can skip the safe
boundary from either interface.

**Owners.** Little Herd owns status, explanations and approved remedies.
Provider adapters own session discovery and handoff. Show who is competing for
capacity, why a job waits, expected finish, evidence age and safe fixes. Use
cached hints in opt-in Codex and Claude hooks. No network fan-out in a tool hook.
Expose the same CLI to terminal and CI users. Add an MCP adapter only if it
improves discovery. Notifications can recommend placement but cannot allocate.

Evaluate native Codex handoff with a clean test project and matching saved
destinations. For Claude, verify cross-machine messaging and explicit successor
acknowledgement. Keep moves user-confirmed at idle boundaries. Never silently
interrupt a turn, copy a transcript or create two writers. Preserve the existing
manual path until the replacement passes round-trip and failure tests.

**Exit gate.** Verify from both providers, the desktop and a headless shell.
Demonstrate recovery after a disconnected handoff and independent rollback of
each hook. Widen defaults only after reviewing the measured outcome with the
operator. Disable hooks and return to CLI-only use if integration is noisy.


**Release verification.** Run a throwaway transfer with each provider on
the current macOS release. Keep macOS 15 in the compatibility checks.

**Provider interfaces.** Try Codex App Server's documented thread metadata
methods before reaching into `state_5.sqlite`, and measure which live status
signals are visible from a separate process. Complete the
`initialize`/`initialized` handshake in the existing client. For Claude Code,
`claude agents --json` is a candidate for active sessions. Verify coverage
against real terminal, background and desktop sessions before replacing the probe.
Keep process sampling for CPU and a fallback where the provider omits a signal.

**Phase 4 pilot on the Mini and Air, December 19.** The development
accounts run the same Work pilot and herd-handoff. See
[scripts/observation/README.md](../scripts/observation/README.md) for the
CLI, window, recovery and rollback. Little Herd only. The December 19 trial used 805732e1. The shared pin advanced to 915e497 on December 20.
The Mini serializes requests for these trusted accounts. Both Macs check
destination readiness and each pickup is exclusive. The source must exit
cleanly before confirmation. The receiver acknowledges a fresh session
while it is open. The optional note is excluded from status and hooks.
No automatic pickup, live migration, provider history copy or MCP server.

A separate initialized Codex app server reported zero loaded threads
and twelve recent threads as notLoaded. This cannot establish idle status.
The installed CLI and generated schema exposed no native handoff command.
Claude agents --json showed four idle interactive sessions on the Mini.
Desktop and background coverage remain unverified. Keep manual transfers
and CPU sampling. Revisit native provider support before widening the pilot.

Codex Mini to Air and Claude Code Air to Mini each reached finished once
through Terminal at the pinned revision. Verified a refusal during a live
source session, explicit receipt, Claude note delivery, and the Work window
deep link and finished route. Preserved stopped attempts including a Codex
flag incompatibility and declined Claude folder trust. SSH on the Air lacked
Node for an existing startup hook. The launcher now appends missing user
and Homebrew paths, verified with version checks. No model turns were sent.
Trust was approved only in the two Claude test directories.

Local evidence includes 12 parallel randomized handoff cases, 41 observation
checks, 54 job checks and 33 focused Mac tests. Dropped responses and hook
rollback were tested with fakes. Before wider use verify a live disconnect,
notification clicks, newly enabled hooks in both providers, full desktop
interaction, actual task continuity and macOS 15. Leave hints and notifications
opt-in. Production app, CI account and Linux are unchanged.

#### Phase 5 — Everyday agent adoption

**Active cycle · adoption and measurement.** Little Herd owns the pilot,
project owners keep their verification and approval rules. Hold wider routing
and cloud experiments until the working-week review.

1. Enable cached prompt suggestions in malpern on Mini, then Air. Check
   Codex and Claude Code separately. Configuration and a successful fixture
   do not prove delivery in a fresh trusted session. Never auto-approve trust.
2. Shared dotfiles agent/ACCESS.md directs both agents to check placement,
   keep local edits local, and record actual decisions once. Unknown stays
   unknown. Hooks save no prompts, source, paths or command arguments.
3. Bring two costly checks forward. On Air use KeyPath’s existing
   `python3 -B Scripts/fleet/fleet.py verify` from a clean pushed worktree.
   Keep its evaluator independent. For Little Herd use Checks → Full Mac suite
   or `herd job plan suite --project little-herd --agent codex` (or claude).
   Review host and pinned main revision before approval. Never substitute
   this result for branch verification. This Mac / --local remains available.
4. Observe ordinary work Mon–Fri Dec 21–25 2026 Pacific. No synthetic runs
   for adoption. Read Work → Effectiveness and `herd effectiveness --week
   2026-12-21` on both Macs. Count the shared queue once and local suggestions
   separately. Review Dec 26. If holiday coverage is thin, repeat a normal
   week before drawing conclusions.
5. Compare with Dec 14–18 and same-week local work. Slot logs mix projects
   and include worker builds. Only compare speed on matching task, revision,
   environment and cache state. Report samples, median/p95, queue, setup,
   failures, reuse, offload, pressure coverage and CI/lab impact where known.
   Missing evidence cannot establish savings or reliability. Keep local
   suggestion history for 14 days. Review with Micah before changing defaults.

Rollback per Mac with `herd hook codex disable` or `herd hook claude disable`.
Stop requesting suite plans, reconcile outstanding IDs, restore the previous
Work pilot and helpers together, and revert only the placement guidance in
dotfiles if needed. Leave CI, Linux and the production app alone.

**December 20 checkpoint.** Both developer Macs have the Work pilot and
the shared instructions (dotfiles e0bafb9). Codex showed UserPromptSubmit
active after individual review. Live CLI checks in KeyPath on Mini and Little Herd on Air
confirmed that both providers returned the exact decision ID recorded
for their prompt. Claude on Air needed the signed-in desktop context.
Six Sunday diagnostic suggestions (including two extra Air Claude starts
from the temporary launch job, now removed) remain unanswered in rolling
history. Use the dated Dec 21–25 window, which excludes all six.

**Coverage update, Dec 20.** Before the change, 26 of 29 recently updated
Codex threads were in Documents/Codex and none matched a registered project.
The original prompt hook skipped those chats. The pilot now gives generic
capacity advice when a fresh Air reading indicates contention. A separate
Bash PreToolUse hook recognizes common build attempts even after a directory
change. See the [session guide](../scripts/observation/README.md#starting-and-identifying-sessions).

With approval, enabled the additional advisory hook for Codex and Claude Code
in both Mac development accounts. Updated the Work pilot and CLI on both.
Each of four fresh CLI sessions received prompt and build context using an
inert stand-in for swift test. Air Codex matched Little Herd. The other three
received generic advice. Sunday diagnostics remain
in rolling counts. Both Dec 21–25 reports started with zero coverage events
and zero decisions. Inspect each Mac separately on Tuesday and Saturday.
Report missing callbacks, quiet prompts, project suggestions, capacity hints,
build attempts and reported decisions separately. Never infer compliance
from an attempt. Use the provider toggles to disable both hooks per provider
on each Mac if noisy. No change to CI, Linux or automatic placement.

**Session names, Dec 20.** Work Placement and CLI start and pickup now
set a 🐑 task title with a short handoff ID. Codex uses thread/start,
thread/name/set and resume. Claude uses --name. Only a newly created
session gets a name. The separate main app's fresh and forked Claude
transfer plans also set a name in source, pending a main app release.
Verify visibility separately in each desktop sidebar. The title alone
does not import a terminal session into the desktop app.

**Desktop preflight, Dec 20.** Mini Codex and local Claude Code (the
active desktop profile) returned build context from an inert executable.
Codex on the Mini also used the paired Air desktop connection. The Air
recorded prompt callbacks but missed two commands ending in a backslash.
Reproduced a shlex failure on escaped newlines. Installed ccc282f on both
Macs. The Air then detected two continued probes and the trailing escape
replay. Mini Claude detected a continued probe. No real build ran.
Quiet prompt callbacks are expected outside a recognized folder when the
Air is healthy. Codex recorded more than one callback per submitted turn.
Report callbacks as events only. Air-local Claude desktop confirmed a
quiet prompt at 14:19:38 Pacific and generic build advice four seconds
later. All four desktop combinations demonstrated build guidance.
Project-specific desktop delivery remains unconfirmed.

**Working week ready, Dec 20.** Both Macs reported fresh snapshots,
both providers enabled and zero events, decisions and samples in the
Dec 21–25 window. Installed guidance matched KeyPath and Little Herd
for both providers, both hooks and repository and worktree paths on
both Macs (32 checks using temporary ledgers, no commands executed by
the hooks). The thread review is scheduled for 09:00 Pacific Dec 22
and Dec 26. Flag generic-only activity by Mac and provider. The ledger
cannot distinguish desktop from CLI. Leave the pilot advisory.

**Linux as a client.** The Linux-to-Mac candidate makes Linux a submission
client without a reverse connection or a new service. The Mini pulls exact
pushed branch requests over the existing worker link and mirrors receipts to
Linux. The first recipe is KeyPath’s focused Mac profile test. Approval stays
on a Mac. Opt in through the Mini’s private project and branch policy after
deploying matching helpers. See [Linux requests](../scripts/observation/README.md#request-a-mac-check-from-linux).
The normal Mac trial does not use the isolated qualification jobs.

The weekly CLI report
includes shared lane timing and local slot statistics. Air also reports
KeyPath fleet finishes independently. A nonzero exit includes unavailable
attempts. Pressure counts are observations, not continuous minutes.

The Air had no slot records Dec 14–18. As additional context only, Nov 30
through Dec 4 had 169 Air runs, 29 nonzero, median 26 s and p95 294 s.
Prioritize matching same-week local checks. If insufficient, report the gap.
The normal queue, provider reports and slot logs overlap. Never sum them.

Mini qualification on 805732e1 (d75f8ce4155d486a8bd453058755ddb0)
returned exit 65, with 872 passing and four failing test case lines in
DesignatedWatcherTests, TransferClearingTests and TransferRehearsalTests.
Resource grade A, worst issue D. Preserve that original failed job.
The separate fix/test-clocks branch and the integrated pilot each passed
858 tests in Xcode’s result summary. Console lines include parameterized
invocations and differ from that count. Suite verifier 2 requires the four
regressions and the ten workload cases to pass. Only the five named opt-in
live harnesses may skip. Replay rejected the original failure and accepted
both passing bundles.

**December 20 routed verification.** Main fast-forwarded to 915e497.
Both developer Macs use the same worker from pilot commit 0382ec2.
The first plan blocked on Mini load and Air pressure. After two healthy Air
readings the Mini coordinator selected the Air for its own request. Job
`ca8bb9358d454a418d428efa7660feb7` passed with 858 verified cases, zero
failures and five expected live skips. Both clients and xcresult agreed.
Total 75.559 s from this second request, including 0.134 s queue, 2.471 s
setup, 63.722 s execution and 1.792 s verification. Grades A/A. One Air
sample during execution reached pressure 2 with no measured swap out.
The next sample showed pressure 1 and the slot free. Review pressure
under normal work separately. This local placement establishes neither
an Air-to-Mini speedup nor a working-week baseline. Keep this qualification
outside the trial. No changes to KeyPath’s dispatcher or CI.

#### Phase 6 — Cover everyday development work

Reusable check types now have an opt-in KeyPath and Little Herd pilot. One plan
can return separately approved Mac and Linux checks, with an independently
reviewed recipe and source policy for each. Linux and Mac approval queues can
make progress independently. Live shows the planned host, moves the row on a
confirmed start, and retains the verified result. The Little Herd Linux lane runs
the seven existing observation CLI suites. See [the portable worker setup](../scripts/observation/README.md#reusable-check-types).
The first separate Linux qualification verified all seven Little Herd CLI
suites at ae1e382 and 525 KeyPath simulations at 45a4a0e. The worker reported
1.95 s setup and 0.86 s execution for Little Herd, and 5.92 s setup and 35.46 s
execution for KeyPath. Both had zero slot wait and A/A grades. These are two
individual runs with no matched baseline. Keep them outside the working-week
trial. The installed 0.1.88 apps and their trust pins were left in place.

Still planned. Extend the pilot to more Xcode builds and booted simulator tests.
Record each
task’s required tools, operating system, data access and verification steps
without hardcoding a destination. Keep signing and devices on authorized
hosts and guests under vm-lab. Design and review scoped local-only snapshots
for uncommitted work separately. Until approved, edits stay on the source.
Require reproducible inputs and verify results against the project workflow.

#### Phase 7 — Tune scheduling and protect interactive work

Planned. Calibrate queue, preparation, cache, transfer and execution estimates
against real outcomes. Investigate simulator spikes. Coordinate both Mini
accounts with CI and lab owners, reserve headroom, enforce fairness and
avoid oscillation. Show why waiting or staying local wins. Require matched
evidence of benefit without a CI or lab regression before changing defaults.

##### Reviewed revisions for portable checks

KeyPath master advanced twice during the 0.1.89 rollout. The normal worker
verified a4ffa48, but an unrelated Mac merge made new launches ineligible.
The Little Herd portable lane has the same exact-tip requirement against main.

Retain an immutable commit and verifier identity in each approved request
and receipt. Investigate resolving the reviewed upstream ref at planning
time and checking its eligibility against a maintained project policy.
Require trusted origin, evidence that the commit is on the permitted merged
branch, a reviewed runner and dependency policy, and exact preflight and
post-run input validation. The worker should independently check the same
inputs and verifiable review evidence. Keep approval per job and preserve
existing signing boundaries. A branch update after approval should leave the
verified result attributable to the approved revision. The UI and CLI should
label the checked revision and a newer tip if either is relevant.

Start with a read-only eligibility preview. Define precisely which executable
inputs are part of the recipe before doing any automatic advancement. Keep
review required for new tools, origins, submodules, dependency changes, or
other policy changes. Test a branch advance, an unreviewed revision, a
changed dependency, and an interrupted checkout before proposing rollout.

##### Capacity planning

Add **Capacity** in Work Placement and a matching `herd capacity` report after
the working-week review. Start with one answer about current capacity and an
estimate of what another eligible worker would save. An inspector shows the
sample size, period, assumptions, and jobs behind the estimate.

- Show the share of observed working time with an eligible worker ready,
  reports missing, and all eligible workers busy. Define eligibility per
  check using platform, toolchain, runtime, signing, and device requirements.
- Show how often Mac-only checks waited and how long they waited. Use
  timestamps from approvals and verified receipts. Separate time waiting
  for a worker from human review, preparation, and missing prerequisites.
  Show queue median and p95, minutes lost, and which projects or check types
  contributed. Flag unmapped external work as incomplete coverage.
- Replay the approved queue with one hypothetical worker. Allow a Mac with
  selected tools and one build slot as the first scenario. Estimate its
  runtime from matched measurements where available, with an explicit range
  otherwise. Include setup, cold caches, CI and lab reserves, and independent
  checks already eligible for Linux. Show time saved by check and per week.
- Suggest making better use of existing workers, adding a specific eligible
  worker, or gathering more evidence. Leave the recommendation uncertain
  when samples are sparse, placement reasons are unknown, or plausible
  runtimes give different answers. Keep the feature advisory.
- Start with read-only summaries from the existing trial data. Verify the
  replay on historical outcomes and a short shadow run before recommending
  hardware. Exclude rollout verification jobs from ordinary-work baselines.

#### Phase 8 — Verify continuity and integrate the Mac release

Planned. Recheck native provider support and test actual coding tasks in
both directions, including missing context, interrupted pickup, notification
navigation and rollback. Keep manual transfer available. Resolve open suite
failures and verify supported macOS versions before shipping Work in the
production monitor. Keep the headless CLI usable independently.

#### Phase 9 — Consider hosted Codex and Claude Code sessions

Long-term, after the local rollout. Little Herd owns eligibility and comparison.
Provider adapters own submission, status, cancellation and result retrieval.
Recheck [Codex cloud environments](https://learn.chatgpt.com/docs/environments/cloud-environment)
and [Claude Code on the web](https://code.claude.com/docs/en/claude-code-on-the-web)
at implementation time. Verify the actual account, workspace policy, repository
scope, supported interfaces, network, tool versions, concurrency, remaining
usage and spending limits for each provider. Never assume a spare machine
or unlimited subscription capacity. Keep local workflows independent.

1. Start with estimates from existing local metadata only. Send nothing.
   Consider independent reviews, documentation, portable tests and parallel
   fixes on approved pushed revisions. Keep private network dependencies,
   local edits, signing, devices, Xcode and Apple simulator verification on
   approved local hosts. A cloud patch still needs the required Mac checks.
2. Compare eligible options together, even when local slots are free.
   Include queue, checkout, setup, execution, review, return of changes and
   final verification. Prefer a clear time or responsiveness benefit within
   the approved budget. Preserve interactive provider usage. Favor local
   work on a tie. Unknown access, cost or result identity blocks automation.
3. Pilot one explicitly approved repository and provider at a time. Show
   the proposed destination, reason, data leaving the machine, usage estimate
   and required follow-up in Work and the CLI. Require confirmation before
   sending a minimal brief and approved revision. No credentials, transcripts,
   automatic uploads of the working tree, automatic merge or paid overages.
4. Track one operation ID through provider acknowledgement, review and
   verification. Reconcile ambiguous submissions before retrying anywhere.
   Compare matched local and hosted tasks including failures and quota impact.
   Verify independent disablement and reconciliation of outstanding work.
   Keep automatic routing off pending review of evidence and explicit approval.

18. **A designated watcher, so alerts happen when nobody is looking — half built.**
    The app could already say a machine was in trouble: `MachineAlertCenter` fires on a
    full disk, memory pressure, a machine that stopped responding, a lost sign-in, once
    each way. What it could not do was say it while unobserved, because alerts come from
    whichever install happens to be open and a laptop stops noticing the moment it
    closes. That is the most valuable moment lost to the least interesting cause.

    **Reading the delivery is what shaped this.** Alerts are `UNUserNotification`s, so
    they land on the screen of the Mac that raised them — and a watcher is by definition
    a Mac nobody is sitting at. A watcher without another channel would notify an empty
    room. So `alertCommandKey` runs a command with the title and body as its two
    arguments: Pushover, ntfy, a webhook, whatever a person already has. Arguments, not
    a shell string — a machine's name is user text, and this herd has one with an
    apostrophe in it already.

    Three switches, deliberately separate: alerts on at all, this Mac watches, this Mac
    stays quiet. "I am not the watcher" and "stay quiet" are different claims, since a
    laptop you are sitting at may reasonably want to alert too.

    **The watcher is also the phone's server, since 26 September (`ios/spike-1`).**
    The same switch that makes a Mac watch makes it serve: `HerdWatcher` starts
    `HerdServer` on port 7841 (`herdServerPort` overrides) and announces
    `_littleherd._tcp` with the Mac's name. One switch rather than two, because a
    second switch is a second thing to get wrong on each Mac. Reads only — `GET
    /herd`, everything else 404 or 405 — and only for a phone carrying the pairing
    code Settings shows (item 6 has the design).

    **A watcher with no window open sampled nothing — fixed.** Monitoring ran only
    while the dashboard or the menu bar was active, so a nominated watcher with its
    window closed alerted on nothing, and had since this item was built. The server
    is now a `MonitorSurface` of its own (`.phoneServer`), which is what keeps the
    sampler running headless. Main's `.watcher` surface does the same for alert
    duty; they are separate so turning alerts off does not stall the phone. Found by reading the code to serve it, not by any test.

    **What is missing is that installs cannot tell each other apart.** Nominating a
    watcher is done by hand on each Mac, so two watchers double every alert and none
    means silence, and nothing detects either. The announcement above is the first
    half of the fix — a Mac can now *see* that another is watching — and nothing yet
    reads it. That wants shared herd configuration — which is also what
    `little-herd-seed-herd` (dotfiles PR #5) works around — and it is the honest next
    step rather than more switches. Also unbuilt: launching at login on the watcher,
    and any notion of what happens when the watcher itself is the thing that died.

    Apple provides `SMAppService.mainApp` for an opt-in launch at login.

**The website promises "Put your herd to work", and on 29 August the hedge
came off it.** The hero used to carry the clause *"Little Herd watches;
choosing the machine is still yours"*, which this file called load-bearing and
told nobody to trim. It is gone, deliberately: every verb in the hero is
present tense and it says *move work to the machine that's free* outright.
**The app keeps that promise as of 3 September.** `startsTransfers` is `true`,
and a session has been moved from this Mac to the mini twice — once red by
design, once landing clean:

    red    departure → push → fetch+pin → prompt → agent → CHECK FAILED → cleanup
           no delivery attempted; branch exactly where the departure left it
    green  the same, then delivery; successor's commit on the branch; nothing
           left behind on the destination

**The flag's old note said it was "one word to turn on". It was wrong three
times, and turning it on took six fixes** — this Mac could not take part at all
(`SuccessorLocal`), a session in a worktree transferred its parent's tree seven
commits behind itself, the departure used the destination's agent path for a
step that runs on the source, `USER` in the environment made a signed-in CLI
report itself signed out, the departing session had no permission to write the
brief it was asked for *and reported success anyway*, and a leftover scratch
worktree blocked every later transfer of the same session. **Every one was
invisible to a green suite of ~670 tests and obvious within a minute of running
the thing.** That ratio is the single most useful fact in this file.

**Released as `v0.1.61` on 3 September**, so the website's promise is now kept
by a build people can download rather than only by `main`.

The three items that were the critical path are essentially closed, and what
replaced them is one decision and its consequences:

- **Item 1, the tokens and their drag.** Done. `showsAgentTokens` is on, the
  deck has been watched and tuned, and the carry reports an accepted drop.
- **Item 4, what a destination has to be asked.** Done, all three parts: the
  account-level answer (`sshUser`), the setter (the per-machine allowance on
  the AI page), and the grant bound to a host. What remains under it is several
  accounts on one host, which is a model change rather than a gap.
- **Item 5, the transfer itself.** Built, run end to end on real machines *by
  hand in August*, and wired to the drop. It has still never run from the app.
  What is left is item 14 — the herd cannot currently host a transfer at all —
  and then turning it on and watching one.

The fourth is **done as of 3 September: a session that fails to arrive says
so, and says where it got to.** It turned out to be a sentence rather than a
mechanism. `couldNotStart` read *"It never started, so nothing was changed
anywhere"* for all three of its causes, and one of those is a departure that
fully succeeded with the destination refused — while the diff window prints
that line directly above the branch name, so it denied that anything had
happened above the evidence that it had. `agentFailed` ended *"Nothing was
pushed"*, false for the same reason: the departure pushes before the agent is
asked for anything.

`TransferRemnant` now carries what survives on the source, derived by
`TransferPilot.Failure` from its own case, because where a run stopped is what
decides it: the branch is created by the last command of the capture chain, so
anything at or before it made nothing, a failed push leaves a branch on one
machine, and every later failure is looking at a branch that is already out.
The window draws the branch name only when there is a branch — it is selectable
text somebody will paste into a shell.

**The source session was never at risk and still is not.** Nothing in a
transfer retires it, so "leave you where you started" already held for the
session itself; the branch was the only part that varied, which is why it is
the only part drawn.

1. ~~The agents' design, and judging how it feels.~~ **Done.** Built in
   `v0.1.55` and tuned by watching it since; what the watching taught is in the
   facts. The numbering below is the file's rather than a priority, so this
   entry stays as a marker instead of renumbering everything that points at it.

2. **P-core/E-core awareness is blocked, not pending.** Per-core utilisation
   needs root on a remote Mac — `powermetrics` refuses without it, and neither
   `top` nor `iostat` exposes per-core lines. It would work on this Mac and no
   other, which in an app about a herd is an inconsistency rather than a
   feature. Reopen only if a way to get it without root appears.
3. **Say once, at herd level, that names are not resolving — but not yet.**
   When a machine is unreachable the summary line says only `3 of 4 live`:
   `MenuBarStatusSelector.headline` returns `.unavailable(live:total:)`, and
   `MenuBarMachineSnapshot` carries no reason, so the rollup cannot tell "the
   box is down" from "this Mac cannot resolve anything". The per-machine
   tooltip already gets this right via `RemoteUnavailability.nameNotFound`.
   The change would be to thread the reason into the snapshot and, when *every*
   unavailable machine is `.nameNotFound`, say so once — because that is one
   local cause, not several machine outages.

   **Do not build it yet.** It only earns its keep over a set larger than one,
   and that set is one: when `*.ts.net` resolution died here on 18 August, only
   Linux went dark, because the mini and the Synology resolve on the LAN. The
   rule would collapse to "Linux failed to resolve", which is what the tooltip
   already says. Build it when a second machine becomes reachable only over the
   tailnet, and not before.

   **A first real case arrived on 1 September, and it argues for different
   wording rather than for building this.** The mini's Tailscale tunnel stopped
   while the machine stayed powered on, logged in, and answering ssh on the LAN.
   Little Herd reported it offline for a day and was right to: its probe genuinely
   could not reach it, because the app addressed the machine by a tailnet name and
   the laptop's ssh fallback to the LAN was guarded on whether that name
   *resolved* — and MagicDNS keeps serving the address of a node that has been
   offline for days. Fixed in `dotfiles`, not here.

   **What is ours is the sentence.** The classification was right — `.noAnswer`,
   since the name resolved and nothing replied — but its detail reads *"Likely
   asleep or off the network"*, and the machine was neither. It was awake, on the
   network, and reachable at a different address. That is a confident wrong
   diagnosis rather than an unhelpful one, and it sent the question to a person
   rather than answering it. Worth rewording to name what was observed instead of
   guessing at the cause; **do not add a reachability sweep to make the guess
   better**, because probing every other route to a machine is a fair amount of
   work to improve one tooltip, and this app already declines to enumerate
   volumes for a smaller reason.
6. **iOS has a working prototype in draft PR #36.** The branch handoff at
   `02d46f9` records Bonjour discovery on a physical iPhone and a signed move dry
   run from the simulator. The physical iPhone received both sandbox APNs
   alerts on 14 November. A real phone-initiated move remains unverified.
   The watcher enables writes when it starts and listens on all interfaces
   over plain HTTP. Since the 14 November merge it accepts the pairing code
   only over Tailscale or from itself, and a paired phone signs every read and
   write, so the code no longer crosses the home network. The snapshot itself
   still does, unencrypted. Use the vendors' remote
   clients for session steering. The phone's own job is to show herd health
   and what's waiting across machines.

   to the herd rather than to sessions, as decided: which machine is hot, what is
   waiting on you, whether the Linux box is up. Not session steering — Remote Control
   and the Claude app already do that. And **the phone does not sample.** It reads
   `HerdWire` JSON from whichever Mac is the watcher (item 18), which is the whole of
   why the target compiles one file from the Mac app and needs no IOKit, Sparkle,
   `ssh` or sampler.

    **What is there** (`LittleHerdMobile/`, XcodeGen target `LittleHerdMobile`, iOS 18):
    a herd list with the animals, state, CPU/memory/disk and "1 working · 4 waiting on
    you"; a machine page with sessions grouped waiting / working / stalled / finished,
    load, and volumes; a watcher picker that lists Macs announcing on this network and
    takes a typed address for one that is not (a Tailscale name is the intended use
    off-LAN). `GET` is spoken over an `NWConnection` so a Bonjour endpoint and a typed
    host go through one path. Judged by looking, in the simulator, against the mini's
    live herd — which is how the missing animals were found: the Herdware imagesets are
    `idiom: mac`, which iOS's asset compiler silently skips, so the phone catalog carries
    its own `universal` imagesets symlinked to the same PNGs.

    **Pairing exists, and it is a code, not a secret.** The watcher makes an eight
    character code (`HerdWire.Pairing`, no `0/O/1/I`), shows it in Settings as
    `XXXX-XXXX` with a "New code" button, and answers `/herd` only to a request
    carrying it; `/health` answers anyone, which is how the phone tells a wrong code
    from a wrong address. Comparison ignores case and punctuation because the code is
    read off one screen and typed on another. Kept in defaults, not the Keychain — a
    "were you told" check on a private network, and this app has been careful never to
    raise a Keychain prompt. Proven live: 401 without, 401 wrong, 200 lower-case with
    the dash; and the phone's 401 screen says where the code is rather than "error".
    The code gates reads only. It crosses the wire in the clear, so it is not enough to
    gate a seven-step transfer, and writes do not rely on it (below).

    **Writes are signed, and the code is not the key.** `POST /pair` (the code alone
    admits it) is a P-256 key agreement: each end sends only a public key and both
    derive the same HMAC key, salted with the code. Someone who can read the traffic
    sees two public keys and cannot compute it. Every later write (`/move`, `/push`) is
    an HMAC over method, path, time, a one-time nonce and the body; the watcher
    refuses an unknown device, a clock more than 120 s off, a spent nonce, and a bad
    MAC. "New code" forgets every paired phone. The watcher keeps only the derived key,
    in defaults beside the code (no Keychain prompt); the phone keeps its key in the
    iOS Keychain. `HerdWriteTests` pins replay, tampering, stale clocks, code-only
    forgery, and that an unsigned move never reaches the model. Proven live on 26
    September: the simulator paired with the mini's watcher and a signed dry run came
    back with the watcher's own refusal.

    **Moving from the phone is plan-then-confirm.** Drag a session in the AI tab onto a
    machine pen (green = ready, amber = needs setup, others fade), or long-press → Move
    to. Either opens a sheet that first sends `dryRun: true` and shows the watcher's
    plan or refusal, the command line's exit 2. Only the button sends the real move,
    which goes through the same `TransferAssembly` and `beginTransfer` as a dashboard
    drag. The phone decides nothing: each session carries a `move` verdict and the
    destinations `AgentDropEligibility` allows. A real phone-path move from the mini to linux
    landed on 27 September.

    **Alerts reach the phone two ways.** The snapshot now carries the watcher's active
    `MachineAlert`s, and every read, foreground or a `BGAppRefreshTask`, posts the new
    ones as time-sensitive notifications and withdraws them when the episode ends. It
    also says when a move lands or fails, and badges the app with the waiting count.
    For a phone that is asleep, `HerdPushRelay` sends APNs directly (token auth, ES256
    JWT, HTTP/2) the moment `MachineAlertCenter` raises an alert, with the episode id as
    `apns-collapse-id` so the phone's own copy replaces the push rather than doubling
    it. It needs an APNs key: Settings → the watcher section takes the `.p8` path and
    key ID. **Nothing has been pushed yet.** No APNs key exists, and the device build
    could not be provisioned for Push / Time Sensitive because Xcode lost its account
    again (below).

    **The wire grew, and stayed version 1.** Every addition is optional: history,
    processes, memory consumers, `move`, `transfers`, `alerts`, `acceptsWrites`. An
    older watcher and an older phone each read the other, and a test decodes a
    pre-change snapshot.

    **Discovery is proven on both sides, and the Mac's half was one plist line.**
    With no typed address the simulator found `Mac mini` by Bonjour, resolved it
    (29 ms), and read the herd. The Mac's own announcement was refused for hours
    with `-65555`/`-72008`, which this file first blamed on a Local Network privacy
    prompt; `log stream` on `mDNSResponder` said the real thing in one line — *App
    Info.plist(NSBonjourServices) does not allow '_littleherd._tcp.'* — and the
    fact below has the rest. A build under a throwaway bundle id announced at once
    and `dns-sd -B` listed it; the real id will once mDNSResponder restarts.

    **The phone answers the herd-level question now.** A "Waiting on you" section
    above the herd lists every waiting or stalled session across all machines,
    oldest first — the one you have kept waiting longest is the one to answer —
    each naming its machine and opening that machine's page. Per-machine counts
    said *where*; this says *what*, without opening four pages. And a phone that
    loses its watcher shows the last good reading washed out under a banner that
    says how old it is and why (*Nothing is listening there. Is Little Herd
    running…*), rather than a page that quietly stops changing. Both looked at:
    the stale state was produced by killing the watcher under a paired phone.

    **Looking at it has a harness.** `LITTLE_HERD_FIXTURE=1` in the launch environment
    reads `fixture-herd.json` — four machines: a hot Air, the mini under memory
    pressure with a waiting, a stalled and a finished session, Linux offline, a NAS at
    91% with a volume it calls `warning` — instead of a Mac, and
    `LITTLE_HERD_OPEN_FIRST_MACHINE=1` opens the first machine's page. Every state
    above was screenshotted through `simctl` and looked at; the "1 volumes" plural and
    the missing animals were found that way and by nothing else. Five iOS unit tests
    (`LittleHerdMobileTests`, run in the simulator) cover the address parser, the
    response parser, the 401, and that the fixture decodes.

    **On a real phone since 26 September**, over USB to the mini. Wireless CoreDevice
    never connected (the pairing port answered, the handshake did not); a cable did at
    once. Two walls on the way, both one-time: Xcode on the mini needed an Apple ID in
    Settings → Accounts before automatic signing would register the device (`No
    Accounts`), and `devicectl device install app` cannot read a `.app` under
    `/private/tmp` (CoreDevice error 1005, "unable to create bookmark data") — copy it
    to `~/Library/Caches/little-herd-ios/` first. On the device it found `Mac mini` by
    Bonjour with nothing typed, the first time discovery was proven off the simulator.

    **The phone uses the Mac's navigation.** Four lenses along the bottom — CPU,
    Memory, Disk, AI — that stay under every screen; each non-AI lens shows the herd
    as columns (figure, ten-block thermometer, animal, name), and a tap opens that
    machine through the same lens. Pressing a tab on a machine's page re-lenses the
    machine rather than returning to the herd, which is why the tabs sit outside the
    `NavigationStack` rather than being a `TabView`. The one deliberate difference:
    the AI tab carries a mark whenever a session is waiting on you, because that is
    the question the phone exists for. `LITTLE_HERD_LENS=cpu|memory|disk|ai` opens a
    lens for the harness, alongside the fixture and first-machine switches.

    **What is not.** *A push on a real phone:* needs (1) an APNs key created at
    developer.apple.com → Keys, (2) Xcode signed in again, as below, so automatic
    signing can add Push + Time Sensitive to the App ID, and (3) a device build.
    *Xcode's account does not stay:* signing into Xcode-27 on the mini worked for one
    build; later Xcode-beta (the `xcode-select`'d one) ran and the shared
    `com.apple.dt.Xcode` account list came back empty (`No Accounts`). Sign in from
    Xcode-beta, or point `xcode-select` at Xcode-27. *The phone's detail pages* still
    lack what the Mac draws beyond CPU/memory history, processes and consumers:
    drives, per-process history, AI usage limits. *The
    `alertsEnabled` gate:* the watcher switch only shows in Settings once alerts are
    on, so a person who wants the phone and not alerts has to turn alerts on first —
    wrong, and one line to fix once the Settings layout is judged. *One code for one
    watcher:* the phone stores a single code, so two watchers would need retyping on
    every switch; fine until there are two.

    **The mini as coordinator was the prerequisite, and it is now also the consumer's
    server.** The script that teaches the mini the whole herd is still held in dotfiles
    PR #5; nothing here changed that, and the herd the mini served on 26 September was
    the two machines its own configuration knew (itself, and the Air). Seeding it is the
    next thing that makes the phone useful rather than merely working.

    **The phone prototype consumes the mini's snapshots.** Its last live
    configuration held the mini and Air. Seed the full herd before judging
    the pilot, and close the Air lid after departure in a throwaway transfer
    before promising the coordinator survives it.
10. **Local models are blocked, not pending.** Considered and deferred
    18 August. No herd machine runs a model server; the linux box is an AMD
    APU with integrated graphics; the best local-model host owned is the M5
    Air — the machine transfers exist to unload. A briefing written for a
    frontier successor would swamp a small local model, and Claude cannot even
    reach one without `ANTHROPIC_BASE_URL`, which forfeits Remote Control.
    Reopen when a real runner exists on a herd machine *and* there is a
    concrete reason — offline or privacy, not symmetry. Frame it then as a
    degraded park, not a peer destination.

11. **The website is built and live** at <https://malpern.github.io/little-herd/>,
    served from `main` by GitHub Pages, with a wordmark, hero art, and a
    download. The README carries the same hero, baked into a single file by
    `scripts/make-readme-hero.swift` because a README has no CSS. **The one
    piece still stale is the dashboard screenshot in the README**, which
    predates the agent tokens; recapturing it needs the app running plus
    screen-capture access. What follows is the decision record behind the site,
    kept because the paid shape is still unbuilt.

    **Free for now, and the plan is settled.** Decided 26 August. The question the last
    handoff called the one a website cannot be written without — charge or
    not — is answered **free for now, paid later**. The page gets a download
    button and tells the truth today; it does not promise a purchase that
    nothing can yet fulfil. The paid shape recorded below survives unchanged
    and is what drops in when it is built, so the layout reserves a place for
    a price block rather than being redrawn around one.

    Two more decisions came with it. The site is **hand-written static HTML
    and CSS in `site/`, published to GitHub Pages by an Action** — no
    framework, because a one-page marketing site with a build step is a second
    thing to maintain and this repo already has `scripts/release` to keep
    honest. A custom domain is a DNS change later, not a rewrite. And the art
    direction is a **dark forest-green hero over a light body**: the splash
    art full-bleed on the evergreen ground, then the page turns to the app's
    own cream for the feature sections so the screenshots read cleanly.

    **The app already ships the site's palette, and it should be used rather
    than sampled from the art.** `LittleHerd/Assets.xcassets` holds the
    authority: `HerdBackground` `#FBF8F1` light and `#1D1C1A` dark,
    `HerdForest` `#134F3C`, `HerdLoadGreen` `#1F9E52`, `HerdLoadTeal`
    `#1A9C8A`, and the alert red at `#E84A29` in `DashboardView.swift:1706`.
    A site built from those tokens matches the screenshots exactly; one built
    by eyedropping the splash art will not, and the mismatch shows worst
    precisely where a screenshot meets the page.

    **What the material review found.** The assets are strong and the words
    are not. The splash art, the app icon, and the twelve-avatar Herdware set
    are finished, on-brand, and better than most indie Mac sites open with —
    the Herdware sheet in particular is a section of the site that already
    exists as an image. What is missing is everything verbal: there is no
    tagline, no wordmark, no favicon, no social preview image, and no line
    anywhere that says what this is to someone who has not read the source.
    `README.md` is the only prose and it is engineering prose — accurate,
    thorough, and organised around how the app works rather than what it is
    for. It opens with bundle identifiers and preference-key migration. None
    of it can be lifted onto a marketing page.

    **The positioning to write to.** Every other monitor watches one machine;
    this one watches the herd, and it is the only one that can say which AI
    agent is running where. That is the whole pitch and the order matters —
    the herd first, because it is the category, and the agents second, because
    it is the thing nothing else does. The audience owns a laptop, a mini, a
    Linux box, and a NAS, and has lately started running Claude and Codex
    across all of them. Say "no agent to install on the other machines" early;
    for this audience it is a feature and a relief, not a footnote.

    **The hero art exists.** `DesignAssets/little-herd-site-hero-source.png`
    is a wide 1536x1024 recomposition of the splash scene with a calm dark
    left third to set a headline and a button over, and
    `little-herd-social-card-source.png` is that same image centre-cropped to
    the 1.91:1 Open Graph wants, so the two cannot drift. Both were made with
    the OpenAI images API from the existing art as reference; the recipe, the
    working key, and a rejected variant that invented an Apple-like mark on a
    laptop screen are in `little-herd-site-hero-prompt.md`. Generated art gets
    looked at at full size before it goes near the page.

    **The wordmark is drawn** — "Little Herd" in Gabarito 600, outlined to SVG
    paths so no webfont ships, with the tittle of the *i* replaced by the app's
    green status dot. That is the one place the mark says what the product
    does, and the letter already had a dot. `scripts/make-wordmark.swift`
    reproduces it byte-for-byte; the reasoning, the five faces that were
    compared, and the generated alternative that lost are in
    `DesignAssets/little-herd-wordmark.md`. Still not drawn: a favicon, which
    is a reduction of the existing app icon rather than new art.

    **The copy is drafted and lives in `site/COPY.md`.** It is the source the
    page quotes rather than a suggestion — headline, six sections, both CTAs,
    and the reasoning for each, including which alternatives lost and why. The
    facts in it were checked against the app rather than against the README:
    macOS 15.0 and a universal binary come from `project.yml` and `lipo`. Its
    voice section is four rules, each one a thing the first draft got wrong;
    the load-bearing one is that the animals supply the warmth, so the prose
    can stay dry. Whimsical art plus whimsical writing is twee, and the
    audience that owns four computers leaves.

    **Two sections now run a live recreation of the window rather than a
    screenshot** (`site/demo.js`): the CPU overview, and the AI panel that had
    no picture at all. Hover puts a machine in the header, the tabs walk the
    four metrics, and sessions arrive and finish on their own. It is captioned
    as a recreation and the numbers are invented. **If the real panel changes
    shape, this is a second place that has to change with it.**

    **The site no longer shows the hovered header, because the app no longer
    has it.** The section built around it is gone, so is its screenshot, and
    the live panel now demonstrates the thing that replaced it: click a machine
    to open it, with the metric picker coming along so a lens change keeps you
    on that machine. A third instance opens on a machine's Disk page, volumes
    and all, including the shared-container row. **The README is still stale on
    this, in two places** — it says hovering a row replaces the stable header
    with that agent's machine and plan step, and it describes the per-provider
    budget gauges in the header, which `showsUsageMarksInHeader` turned off.
    Both are the same edit: the header says one thing now, and the four metric
    tabs are what changed underneath it.

    **The site is reframed around the herd, and there is a second page.**
    Decided 26 August. The word was decoration — used constantly, never taught —
    so the hero now sells the practice and the download is the second call to
    action. `site/herd.html` is a finite **ten**-step guide: Universal Control,
    Screen Sharing, Tailscale, **Sunshine and Moonlight**, SSH config, Homebrew
    and a Brewfile, tmux, **Herdr** (<https://github.com/herdrdev/herdr>, an
    agent multiplexer — it shows agents on one machine, which is the complement
    to seeing them across all of them), Time Machine to a NAS, and
    Healthchecks.io. Little Herd is the payoff and is not one of the ten, which
    is what makes the rest of it believable.

    **Chrome Remote Desktop is linked within the Screen Sharing step.** It is
    the browser/mobile and cross-platform alternative; Mac-to-Mac access over
    Tailscale still uses the built-in Screen Sharing app. The guide is generated
    from `site/_src/steps.py`, so edit that source and rebuild the pages.

    **Sunshine and Moonlight were added on 2 September, at 4.** Screen Sharing
    at 2 is the right answer for one button in one dialog and the wrong one for
    working on a Linux box: VNC sends pictures of a screen, and a desktop you
    cannot drag a window on is one nobody uses. Sunshine sends video encoded by
    the graphics chip already in the machine. It sits after Tailscale by the
    ordering rule — it needs software on both ends and a pairing step, so it
    comes after the two that install nothing — and that placement also puts its
    most important trap one step after the thing that makes the trap easy to
    obey. **Its traps are measured on a machine that has been running it**, not
    taken from documentation: a host with no monitor attached has no screen to
    send and streams a black rectangle while reporting itself healthy, and the
    settings page answers on every network the machine is on while being the
    page that controls its screen. The startup log's `[wlgrab] Could not
    initialize display` line is noise — it tries capture backends in order and
    narrates the ones it rejects — and is called out as such so nobody hunts a
    fault that is not there.

    **It is the only step with no screenshot, deliberately.** Both halves of the
    tool put a real machine name on screen, the lab that stages these shots runs
    macOS guests only, and a redacted shot would be the single one here that was
    — so it goes without rather than break the rule that every shot is staged.

    **What setting it up actually cost, recovered from a branch that never
    landed.** The paragraphs above say what Sunshine and Moonlight are for
    and why they sit where they do in the guide; this is the part that was
    learned the expensive way on 2 September and was sitting unmerged on
    `claude/session-7229dd` until 5 September. None of it is guessable and
    none of it is in the documentation either tool ships.

    **Streaming the Linux box's desktop to a Mac: Sunshine and Moonlight,
    and the four things that were not guessable.** Set up 2 September 2026
    so Omarchy could be used from the Air. Bare metal is not an option on
    that Mac — it is a Mac17,3 / M5, and Asahi is only now cutting an M3
    release with M4 and M5 still in bring-up — and Omarchy is x86_64
    upstream, so a VM means an unofficial ARM fork. Streaming the herd
    member that already runs Omarchy avoids both.

    Sunshine is in Omarchy's own repo, so it is a `pacman -S`, not an AUR
    build. It has to run as a *user* service, inside the Hyprland session; a
    system unit sees no `WAYLAND_DISPLAY` and captures nothing. It picked
    `wlgrab` over `zwlr_screencopy` with dmabuf, so frames reach the VAAPI
    encoder without a copy through system memory, and the 780M offers H.264,
    HEVC and AV1 in hardware. The GLKVM's HDMI cable is load-bearing: it
    keeps a 2560x1440 mode alive, which is what a dummy plug would otherwise
    be for.

    - **`hyprctl keyword` is refused on Hyprland 0.56.2** — "keyword can't
      work with non-legacy parsers. Use eval." That build uses the Lua
      config parser, and its `eval` takes Lua, not config lines. Every
      recipe online that reaches for `hyprctl keyword monitor` is therefore
      wrong here. `wlr-randr` is the working route (`zwlr_output_manager_v1`
      is compiled in), verified live switching 2560x1440@59.951 to
      1920x1080@60 and back with scale and position preserved.
    - **Sunshine's stock `apps.json` is written for X11 and is broken twice
      over.** Its "Low Res Desktop" prep command runs `xrandr`, inert under
      Wayland, and names connector `HDMI-1` when this box has `HDMI-A-1`.
      Its `undo` restores 1920x1200, a mode the display does not offer — so
      it was wrong even on X11. A failing prep command blocks the launch.
    - **Moonlight's tile labels are painted into the box art, not rendered
      from the app name.** Two entries sharing `image-path: desktop.png`
      render as two tiles both reading DESKTOP no matter what they are
      called. Renaming looked like it had failed; nothing was wrong. The
      tell was `Steam Big Picture` displaying as STEAM — neither the first
      word nor the last of anything being truncated. Any app added needs its
      own 600x800 image; the gradient corners are gray(33), gray(64),
      gray(86), gray(117).
    - **Moonlight must be launched as an app bundle.** Homebrew links
      `/opt/homebrew/bin/Moonlight` into `Contents/MacOS/`, and Qt resolves
      its plugin path relative to the executable, so through the symlink it
      never finds `qtquickcontrols2plugin` and the GUI fails to load. `open
      -a Moonlight`.

    The host is reached over Tailscale, and `ufw` on that box is active —
    inbound is allowed on `tailscale0` only, so nothing new faces the LAN or
    the internet. mDNS does not cross the tailnet, so away from home the
    host is added by IP.

    **The order is what it pays back, not what it depends on, and it was got
    wrong twice.** The first order was a build order wearing a reader's
    clothes — reach, connect, tools — which put SSH keys and file permissions
    at step three, the most technical thing on the page offered as the price of
    admission. Reordering by payback put Tailscale first, and that was still
    a build order: it opens by asking somebody to install a mesh VPN and make
    an account on every machine before they have seen any of this do anything
    for them. **It now widens instead** — Universal Control across a desk,
    screen sharing across a house, Tailscale across the world — so nothing is
    installed until step three, by which point there is a reason to want it.
    Universal Control is the least technical of the nine and the most niche
    (two Macs, one desk), which is why it opens rather than being buried.

    **Two lines were lies the moment the order changed, and both were caught by
    reading the rendered page rather than by moving the entries.** Tailscale
    opened with "this one is first because everything below it assumes you can
    reach the machine at all" — true when it was first — and Universal Control
    sent the reader to "the step above" for something that had moved below it.
    **A step that names its position is a step that will be wrong**; say what a
    thing adds, not where it sits.

    **The last two were added because the first six do not survive being left
    alone.** Backup and alerting are what decide whether a herd is still there
    in a month, and a guide that stops at "you can reach everything" teaches the
    half that is fun. Pi-hole was considered for a ninth and deliberately is
    not one: it is a job you give a machine rather than a thing that makes
    machines work together, so it sits in a closing aside with its own video and
    an explicit note saying why it is not a step.

    **Ten steps in one column read as ten identical blocks, so they are
    three acts** — Get to them (four), Work on them (four), Keep it alive (two)
    — declared once in `ACTS` in `build.py`, which fails the build if a step is
    missing from one. That grouping is load-bearing in three places: the
    contents list, the act headings, and the sticky bar.

    **The intro is prose and does not count the steps for itself, so it goes
    stale silently.** It read *"Eight things turn a pile of computers into a
    herd"* while there were nine, and said they go in that order *"because each
    one assumes the last"* — the build order the reordering deliberately
    replaced. Both were fixed on 2 September. The count also appears in the meta
    description and the Open Graph one, which is three places prose has to agree
    with `STEPS`; nothing checks it.

    Every step carries its trap, and the traps are the whole reason to read it
    rather than any other tutorial. **They are generalised, not copied:** the
    lessons come from a real setup, the hostnames, addresses, accounts and
    topology of that setup stay private, and nothing in the guide names a
    machine that exists. Keep it that way.

    Two pages meant the stylesheet had to leave `index.html` — it is
    `site/style.css` now, and the wordmark symbol is `site/wordmark.svg`
    referenced by `<use>`, with `build-preview.py` folding both back inline for
    the Artifact.

    **The pages are generated, and hand-editing one is a CI failure.**
    `site/_src/build.py` renders `index.html` and `herd.html` from partials plus
    `site/_src/steps.py`; both carry a do-not-edit banner and the Pages workflow
    runs `build.py --check` before it will publish. `steps.py` is the single
    source for the eight guide steps *and* the eight homepage cards, so the two
    pages cannot disagree about what a tool is called or where it links.

    **Social crawlers need the image URL in the generated head to be absolute.**
    X rendered its generic card when `og:image` was `images/social-card.jpg`,
    despite browsers resolving that path correctly. The head partial now uses
    the full Pages URL, declares the image dimensions, and mirrors the title,
    description and image into Twitter card tags. Keep those tags in the
    partial, never in one rendered page.

    Still no framework, and the decision was re-examined rather than assumed:
    Astro would be the answer at five pages or a blog, plain Vite would buy
    nothing here. That note lives in `site/_src/README.md`.

    **One trap in the builder, because it silently shipped a broken page.** The
    body slice runs `</header>` → `<footer>`, and `<script src="demo.js">` sits
    *after* `</footer>` — so the first build dropped it, killing all three live
    panels while every page still rendered perfectly and the source diff looked
    like an entity change. Anything after the footer has to be declared in the
    `scripts` slot. It was caught by diffing the *rendered* output — text
    length, link count, element ids — not the source.

    **The guide's screenshots come out of a disposable VM, and that route is
    the answer to the TCC problem below.** The repo is a `vm-lab` tenant
    (`.vm-lab.tsv`, `artifact_expect` "Little Herd.app"), so a macOS 27 guest
    with `--desktop` gives a clean machine with Peekaboo and TCC already
    granted, and nothing has to happen on the real screen. Four shots ship —
    ssh, brew, tmux, Finder's Connect to Server — every one **staged, not
    scrubbed**: invented hostnames in a machine that has nothing real in it.

    Two lessons cost an afternoon each. **`--macos 15` silently gets a stock
    Cirrus image** with no Peekaboo and no TCC; the desktop branch of
    `base_for()` is gated on 26 or 27, so the flag is the fix, not the lab.
    And **identity leaks three separate ways into a terminal screenshot**: the
    known-hosts warning printed the address, the prompt printed the lab account
    because the override only applied to the outer shell, and Terminal composed
    the account into its own title bar. Pre-seed the host key, set `PROMPT` in
    the guest's `.zshrc`, crop the chrome, and **OCR the result** — all four
    were checked that way rather than by eye.

    **Code on the page is highlighted at build time**, by a small shell and
    `ssh_config` tokeniser in `build.py` emitting six classes
    (`t-cmd`, `t-flag`, `t-path`, `t-key`, `t-val`, `t-cmt`). A runtime
    highlighter would be an external script, and the Artifact preview's CSP
    blocks those — so the choice was a build step or nothing.

    **Every step carries a video, and the count is the honest one.** Eleven
    links: BarTech TV on Universal Control, 9to5Mac on screen sharing,
    Tailscale's own introduction, gotbletu on Sunshine and Moonlight, Learn
    Linux TV on the ssh config, DevOps Toolbox on dotfiles, typecraft on tmux
    and on Herdr, SpaceRex backing a Mac up to a Synology, Techno Tim on Uptime
    Kuma, and Crosstalk Solutions on Pi-hole in the aside. **Restricting
    the search to two named creators was the wrong constraint** — it left five
    steps bare, including the one specifically asked for — so the rule is now
    whoever made the best one. Every id is verified against **YouTube's oembed**
    for its real channel and title rather than trusted from a search result, and
    two that looked perfect were dropped once their descriptions were read: "The
    Perfect Home DNS Flow" is DNSimple and auto-SSL rather than Pi-hole, and
    "Stop Using Tailscale" argues against the tool its step recommends. **A link
    that turns out to be neither is worse than no link.**

    Sunshine's choice went the same way and is worth recording because the
    obvious pick lost twice over. NetworkChuck's is by a wide margin the
    most-watched video on this subject and is out for the reason already
    standing against Tech Gear Talk — the card renders a title verbatim, and
    that one shouts. AgileDevArt's is the best match on substance (49K views,
    and a description that is specifically low-latency *desktop* streaming
    rather than gaming) and dates itself in its own title, which a page written
    two years later has to display. gotbletu's has 4.7K views and a description
    of two bare links, and is the only one of the four whose title names remote
    desktop — which is what the step is about. **Descriptions are not fetchable
    by tooling**: YouTube renders them in script, so `WebFetch` returns the
    footer and oembed carries only channel and title. They have to be read in a
    browser, and this is the step where that was worked out.

    Universal Control's is the third instance and the first where the *shipped*
    link was wrong: the step is headed "two Macs" and carried Apple's own video,
    which is titled "on Mac and iPad" and demonstrates exactly that — the one
    illustration on the step showed the pairing the step is not about. Two
    better-known candidates lost for recorded reasons. Stephen Robles' "My
    Ultimate Dual Mac Workflow" is the trap again — perfect title, and a
    description that is iCloud Drive and Final Cut sync with no mention of
    Universal Control. Tech Gear Talk's is the stronger video on the merits, and
    its title shouts in capitals; **the card renders a title verbatim**, so on a
    page that does not raise its voice that is a layout fact rather than a
    quibble.

    **Each step also offers a prefilled ChatGPT prompt** via `chatgpt.com/?q=`
    — undocumented but long-established — kept to a few hundred characters
    because a long query string risks being cut by a WAF on the way. The button
    carries OpenAI's mark, rebuilt from the Wikimedia SVG as one petal and five
    `<use>` rotations so it takes `currentColor` and themes with the page. Their
    guidelines permit referential use on two conditions this meets: it must not
    imply endorsement, and it must not be more prominent than our own mark.

    **A sticky bar names where you are in the guide**, revealed once the
    contents list scrolls away and hidden again past the last step — the page is
    13,000px and nothing answered "where am I" for any of it. It ships `hidden`
    and `site/guide.js` reveals it, which is deliberate: the contents list is
    the navigation that survives scripting being off.

    **It shows the eight numbers, and that was chosen over the alternative
    twice.** Sticky-in-flow was tried first because it needs no script to
    appear, and looked wrong at rest — directly under the contents it was a
    second, terser copy of the same eight items. Then the numbers were replaced
    with the three act names, on the argument that a number is a legend you
    decode against a contents list that has scrolled away; **that shipped and
    was reverted on sight** (PRs 30 and 31). Words read more easily and navigate
    more coarsely, and the coarser version was the one that felt wrong on the
    page. The argument is not gone, only outvoted by looking at it.

    **The highlight is measured, not observed.** An `IntersectionObserver` on
    the steps answers "is this on screen", which is the wrong question when
    every step is taller than the window — the answer is regularly "none" or
    "two". The observer is only a signal that the answer may have changed; the
    decision is the last step whose top has passed under the bar, which settles
    ties in reading order. **A background tab gets no animation frames**, so a
    scroll while hidden would leave the highlight unpainted until the reader
    scrolled again; `demo.js` learned that same lesson here first, and there is
    now a note in each pointing at the other.

    **The guide is one column, and was briefly two.** The sidebar used the width
    a 40rem measure leaves empty at desktop, which was optimising for wasted
    pixels rather than for reading. A guide is read rather than scanned, and the
    empty right-hand side is what a comfortable measure costs.

    **Measure narrow layouts with the rules forced on at a wide window.**
    Headless Chrome floors its layout viewport at 500px, so measuring at a
    phone-sized window returns numbers that mean nothing — it reported the same
    overflow before a change as after it, which is the only reason the numbers
    were not believed.

    **Open on the site: the homepage has two download buttons, ~7,500px apart,
    and nothing between them.** A reader convinced in the middle has nowhere to
    click.

    **Screenshots of the app are still not taken, and the obstacle is TCC —
    but the VM lab above is now a route around it.**
    `screencapture -l` (which `scripts/capture_app_window.swift` uses) and
    `screencapture -R` are both refused outright on this machine — "could not
    create image from window" and "could not create image from rect" — while a
    plain full-screen `screencapture` succeeds and returns real content. So
    the fallback is a full grab cropped to the window rect, and **that crop
    came back solid black with the diagnosis unfinished**: the full frame had
    content, so it is the crop that is wrong, most likely the scale factor,
    since `NSScreen.screens[0]` need not be the display that was captured and
    this Air runs a scaled resolution. Anyone picking this up should verify by
    looking at the cropped image, not at its dimensions — the first attempt
    reported a perfectly plausible 600x656 at 2x and was entirely black.

    **Item 8 (cloud) is the only Coming soon section left.** Item 4 graduated on
    29 August: moving work is claimed in the present tense, the pill and the
    tinted ground are gone, and the hero says it outright. **That is ahead of
    the app by one boolean** — `DashboardChrome.startsTransfers` is still
    `false`, held until the progress and cancel controls exist — so the page
    and the build have to be brought level, and the site is the side that
    cannot be quietly walked back.

    The wording is **"move work", never "move a session"**: a session is what
    the machinery moves, work is what the reader is afraid of losing.

    What survives from the original decision is the shape. A section sits on
    tinted ground behind a pill with every sentence future tense until it
    ships, and both sections carry their constraints rather than only the
    upside — "silicon, not tokens", the phone never being a destination, the
    vendors' own commands. Those limits are the most credible thing in the
    section; a roadmap that lists only upside reads as a wish, and losing the
    pill is not a licence to lose them. **If either item changes shape, the
    page is a second place that has to change with it.**

    When transfer ships, watching stays the headline and moving becomes a
    strong section rather than the thesis — watching is the everyday use and
    the reason it lives in the menu bar, and the product should not collapse if
    a transfer proves finicky in practice.

    **The app screenshots were refreshed on 27 August** — `dashboard`,
    `ai-panel` and `add-machines` in `Documentation/Screenshots`. For a menu-bar
    app the screenshots *are* the site, so when they next need retaking: render
    the panels with `PanelRenderHarness`, but check the hero shots in the
    running app, because the harness draws no `ScrollView`, no lazy stack, no
    `Form`, no hover state, and turns a `.borderless` button into a yellow
    placeholder.

    **Still owed: dark-mode versions.** `HerdBackground` has a dark variant, so
    the app can supply screenshots that sit on the evergreen hero without
    fighting it, which the cream ones do.

    **The paid shape, unchanged and not yet built.** Distribution is Developer
    ID and notarisation, because the store is closed to this app for good (see
    the facts above) and `scripts/release` already does the whole job. Payment
    goes through a **merchant of record** — Lemon Squeezy or Paddle — which
    takes a cut and absorbs VAT and sales-tax filing, the genuinely miserable
    half of selling software alone. The licence key lives in the **Keychain**,
    reusing `KeychainSecret` *including its lesson*: it deletes and re-adds
    rather than updating, because updating preserves the first build's access
    list, and for a licence key that means every paying customer locked out by
    a Sparkle update. Activation is two REST calls and no SDK; put the host in
    `NSExceptionDomains` so it keeps a real ATS floor while the NAS does not.

    **Trial: 14 days, calendar, from first launch, stated plainly.** Not 7 — a
    monitor's value is ambient and someone who installs on a Friday never
    really tries it. Not 30 — long enough to be forgotten, and the point of a
    first paid product is to learn whether anyone converts. The clever version,
    starting the clock on the second machine added, was considered and
    rejected: it is a rule nobody can reason about, and it leaves a permanent
    free tier for one-machine users by accident. Keep the start date in the
    Keychain beside the licence so it survives a reinstall, and stop there —
    the repo is public and anyone determined can compile the check out.

    **Enforcement: degrade, never disable.** After the trial Little Herd keeps
    monitoring *this* Mac and stops sampling remote machines. That line is the
    product's own argument stated as a paywall — local monitoring is a
    commodity, the herd is what nothing else does — and it leaves a working app
    in the menu bar, which is permanent quiet marketing. **An unlicensed remote
    machine must not read as `Unavailable` and must not take the red dot.**
    Showing a licensing state as an outage would send someone SSH-ing into a
    machine that is perfectly fine, which is the most expensive false signal
    this app could emit; it needs its own vocabulary, visibly not an error.
    Nagging is one quiet permanent signal — days remaining in Settings and the
    panel footer, colour only in the last three days — and never a modal.
    **Fail open**: activate once, cache, re-validate weekly, and never let a
    network failure downgrade anyone. A monitor that locks up when the network
    is flaky breaks exactly when you wanted to look at it. Licence per person
    with about three activations, not per monitored machine — charging per
    watched machine taxes the behaviour the product exists to encourage.

    The licence itself still needs explaining wherever it appears —
    `FSL-1.1-MIT`, source-available, MIT after two years — and a badge will
    not do it. One sentence in plain words, on the page and in the README.

16. **The readings recede while a fan is up, behind a flag, and it needs to be
    lived with before it ships on.** `LittleHerdPreferences.recedesBarsUnderFanKey`
    — off by default, on for this Mac. Pointing at a machine sends the whole
    band of thermometers back down a tunnel: one converging vanishing point for
    the herd rather than one per column, scaled to 0.62 and faded to **5%**,
    while the animals and their names stay exactly where they are.

    **Six rounds of correction, every one of them from looking.** It started as
    a 10% shrink that read as "the bars got smaller"; it became per-column and
    read as four separate rooms; a black veil made the tunnel dark and changed
    the window's own ground colour every time a pointer crossed a machine, so
    the readings recede into cream instead — which is what distance looks like
    in daylight anyway. The bars stay clickable until they go, and stop being
    clickable once they have: a faint, shrunken target that has moved is not a
    control. **A machine in the red never recedes at all** — a reading that says
    something is wrong is not backdrop.

    **The recede empties a band, and the band now names what a card is working
    on.** Hovering a card puts its name in the space the thermometers just
    left, anchored over the card and in the same type as a machine's own. The
    card is twenty points wide; before this, what an agent was doing lived only
    in a right-click menu and a tooltip. That the effect pays for the label is
    the argument for keeping it — an ornament that clears room for a fact is
    not only an ornament.

    **The label and the recede ride the same flag, which a render settled.**
    The name shipped ungated at first, so with the readings still forward it
    drew on top of a live chart. That is the *default* configuration, the one
    almost everybody has, and nothing but rendering it would have shown it: the
    flag was on for every look taken by the person who wrote it.

    **It named the project first, and the project was the wrong answer.**
    0.1.62 shipped that and 0.1.63 fixed it. `projectName` is the last
    component of a working directory, which is a good name only when
    somebody started the session inside a project. A third of this herd did
    not: a Claude session run from `~/local-code` was labelled *"local
    code"*, and every Codex session runs in a dated folder Codex slugs out
    of the opening message, so those read *"work in local code wa…"*. It
    draws `displayTitle` now — the session's own name, falling back to the
    project when there is none — so the project stays as the answer of last
    resort rather than the first one. Nothing but hovering the shipped build
    and disbelieving it would have caught this.

    **The harness can draw a hover state now** — `rendersFanFor`,
    `rendersNameFor` and `rendersOpen` hand in the state a pointer would
    produce, and `hover-0`…`hover-6` cover the cases worth seeing: the longest
    name on the card nearest an edge, a fan on the last column where the label
    is wider than its column and only the clamp keeps it in the window, and
    **the flag turned off**, which is the one that found a defect rather than
    confirming a success.

    **What is left is judgement, not code:** whether this is better than the
    plain herd after a week of use, and whether the flag comes out on or is
    deleted. No test decides that.

    **Seen working in the running app on 5 September**, on the shipped 0.1.62
    build — which had to be done by hand, because synthetic pointer events
    raised the deck twice and then stopped being delivered at all while clicks
    kept working. Worth knowing before anyone plans to QA a hover state by
    driving the mouse: it is not reliable here, and the render seam above is
    the repeatable path.

    **A card's tooltip is fixed, and the reason it broke is worth keeping.** It
    had shown nothing since its context menu was laid over it, though `.help`
    was on it the whole time. The reflex here — and this project had just spent
    an evening on exactly that — is to blame the overlay for swallowing the
    pointer. It does not: the label above the row is driven by `onHover` on the
    same icon and works. **A tooltip is not hover.** It belongs to whichever
    view is topmost under the pointer, and that is the menu's `NSView`, which
    had none to give. It is given one directly through AppKit's own `toolTip`
    rather than by hoping SwiftUI's `.help` routes through a representable, and
    it carries the full name when the label above has had to truncate it.

    Moving that menu to `.background` would also have "fixed" it and is the
    wrong answer: tried, and there a card's right-click menu **never opens at
    all**. The fix the columns needed does not generalise one level down.

## Keeping this file honest

It is the roadmap; there is no other tracker. Update it at the end of a session
rather than writing a fresh one by hand, and delete items that are done — a
handoff nobody trusts is worse than none.

**`CLAUDE.md` at the repo root is what makes this file get read.** Until 18
August 2026 nothing loaded it: an agent found this file only when a human
remembered to say "read the handoff first" in the opening message, which meant
every fact below was one forgotten sentence away from being rediscovered. The
root `CLAUDE.md` is loaded automatically into every session, and `AGENTS.md` is
a symlink to it so Codex reads the same text. Keep it short and keep it a
pointer — it costs context in every session, and a copy of this file there
would rot the moment the two disagree.

**The facts section is the decision log, and it is permanent.** `Next` gets
pruned as work lands; facts do not. That split is why this project needs no
separate ADRs — a second tracker is the thing this file exists to avoid. Where a
decision is about one function, the reason belongs in a comment above it, as it
does for `MetricsSampler.storageVolumes()`; you trip over it there at the moment
you are tempted, which no document achieves.
