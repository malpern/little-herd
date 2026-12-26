# Little Herd — working notes for agents

A macOS menu-bar app that watches a small herd of machines: this MacBook Air, a
Mac mini, a Linux box, and a Synology NAS. Swift/SwiftUI, XcodeGen, Swift Testing.

## Read this first

**Two files, two jobs. There is no other tracker.**

- **`Documentation/ROADMAP.md` is the plan:** what is being built, in what
  order, each item with a status and a "done when", plus the transfer matrix
  and the first-party watch list. Change an item's status in the same commit as
  the work, and check the watch list at the start of any session that touches
  moves, transport or sessions.
- **`Documentation/HANDOFF.md` is the history and the authority on facts:** the
  current state, the facts that cost hours to learn, and the reasoning behind
  each item. Read it before starting work and update it at the end of a
  session. Its **Hard-won facts** section is the decision log and is permanent;
  **Next** keeps the detail behind roadmap items and gets pruned when they land.

The roadmap deck on claude.ai is a view of `ROADMAP.md`, rebuilt from it on
request; never track work in the deck. Do not start a third tracker.

## How to work on this, learned expensively

**Verify by running, not by reasoning.** Repeatedly here something obviously
correct on paper was wrong when measured — `raidType: single` does not mean "no
redundancy", DSM's `up_time` is hours not days, `du` full-buffers to a pipe, and
`AsyncStream.onTermination` does not fire when a consumer breaks out of a loop.
Each was caught by running it, and none by thinking harder.

**Break the test before trusting it.** One cancellation test took four attempts;
three passed while proving nothing. Reintroduce the bug and watch the suite fail,
or you do not know what the test covers.

**Look at the UI.** Every visual defect in this project — a folder rendered as
"L", a missing disclosure triangle, a spinner that never moved — was invisible to
a fully green suite. Kill stray instances first; two running at once mislead.

**Ask before anything that touches permissions.** A folder scanner once triggered
a cascade of TCC prompts because a spawned command inherits the app's identity.
Do not add work that walks the filesystem, enumerates volumes, or reads the
keychain without thinking about what macOS will ask the user.

**Look at a build made by `scripts/debug-app`, and never invent a bundle
identifier for a test copy.** To macOS each new identifier is a new app that asks
for its permissions again, and a build without a real signature is a new app
every time it is built. The script keeps one signed identity,
`com.malpern.LittleHerd.dev`, shown as Little Herd Dev. If the installed app keeps asking about the local
network, run `scripts/unregister-stray-copies`.

**Commit early and push.** A worktree was once deleted mid-session with
uncommitted work in it.

**Commit messages are prose explaining why, in the codebase's own voice.** Read a
few with `git log` before writing one.

## Do not "fix" these

- **This Mac reports only its startup volume.** Deliberate: enumerating volumes
  can raise the network-volume privacy prompt. The reason is commented above
  `MetricsSampler.storageVolumes()`.
- **`used = total − available` for volume capacity.** The obvious correction
  breaks the common case; the reason is in `StorageVolume.swift`.

## Commands

```sh
xcodegen generate                                                   # after editing project.yml
xcodebuild test -scheme LittleHerd -destination 'platform=macOS'   # 1,078 tests
xcodebuild test -scheme LittleHerdMobile \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro'         # the phone, 15 tests
scripts/check --merge <PR>                                         # test this commit, then merge it
scripts/debug-app                                                  # signed build to look at; prints its path
scripts/release <version> --notes-file <path>                      # from clean main
```

The phone target (`LittleHerdMobile/`) compiles one file from the Mac app,
`HerdWire.swift`, and reads everything else from a watcher Mac over HTTP — see
`HerdServer.swift`. Do not give it a sampler. To look at it: install the
simulator build with `xcrun simctl install booted`, set the watcher with
`xcrun simctl spawn booted defaults write com.malpern.LittleHerdMobile
watcherAddress -string 127.0.0.1`, and screenshot with `simctl io booted
screenshot`; `LITTLE_HERD_OPEN_FIRST_MACHINE=1` in the launch environment opens
the first machine's page and `LITTLE_HERD_FIXTURE=1` shows a four-machine herd
from `fixture-herd.json` instead of a Mac. The watcher's pairing code is
`defaults read com.malpern.LittleHerd herdPairingCode`; give it to the phone
with `defaults write com.malpern.LittleHerdMobile watcherPairingCode`.

## Checking and merging

`scripts/check` is the gate. It runs both app suites and the script tests on this
Mac and records the result on the commit as `mac/check`. Only the script tests also
run on GitHub, on Linux. **Do not add a self-hosted runner**: the repository is
public, so a stranger's pull request would run on the Mini.

**Merging has a standing yes** (Micah, 26 December 2026): merge with
`scripts/check --merge <PR>` once it passes, whether or not GitHub's own machines
took the job. Never past a real failure. Installing a build on Micah's Macs still
needs asking each time.

`scripts/release` tests unless `main` already has a recorded pass, notarizes, signs the appcast, publishes, and
verifies the live feed. It takes several minutes — run it in the background.

Note: a bare `ls` returns nothing in non-interactive shells on this machine;
use `/bin/ls`.
