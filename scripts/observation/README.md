# Little Herd observation CLI

This optional Python 3.9+ component is separate from the signed Mac app and
its session transfer commands. It does not dispatch work. The
[implementation plan](../../Documentation/HANDOFF.md#development-work-placement)
describes all four phases.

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
Simulator SDK. Version constraints use exact matches. An unconstrained full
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
a simulator. Discovery runs about daily when pressure and load permit and backs
off for an hour after a failed attempt. Tool data expires after seven days.
No project-specific overrides, license acceptance, signing readiness, remote
origin trust or checkout checks are implied.

## Operation and limits

The Mini runs `herd collect` at login and approximately every 30 seconds while
logged in. A local lock excludes overlapping collectors. Each peer runs
`herd sample` over SSH and `herd receive` to store the aggregate mirror. The Mini
uses a three-second connection timeout and six-second SSH deadline per routine
call. Parallel probes bound delays. Slower daily discovery runs separately after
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
Git content or secret stores. It keeps no process names, IDs or paths in the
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
