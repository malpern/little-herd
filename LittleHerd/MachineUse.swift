import Foundation

/// One thing using a machine: an agent with everything it started, a virtual
/// machine, a CI job, or an app.
///
/// Every process belongs to exactly one of these, so the rows of one reading
/// add up to what was measured and nothing is counted twice.
nonisolated struct MachineUse: Equatable, Identifiable, Sendable {
    enum Kind: String, Sendable { case claude, codex, vm, ci, app, rest, system }

    let kind: Kind
    /// The process that owns the tree. Nil for a row made of several trees.
    let pid: Int?
    /// The agent or job whose tree this one was started from.
    let startedBy: Int?
    /// Percent of one core.
    var cpuPercent: Double
    /// Memory footprint, which unlike resident size does not count a page
    /// shared by forty helpers forty times.
    var bytes: Double
    /// The busiest program underneath the owner, and its share of one core.
    let busiest: String?
    let busiestPercent: Double
    /// The repository a CI job builds, or whose disk a virtual machine runs.
    let detail: String?
    let name: String
    var sessionID: String?
    var directory: String?

    var id: String { "\(kind.rawValue):\(sessionID ?? pid.map(String.init) ?? name)" }

    /// Worth naming only when it explains most of the figure.
    var mostly: String? {
        guard let busiest, busiestPercent > cpuPercent / 2, busiest != name else { return nil }
        return busiest
    }
}

nonisolated struct MachineUsage: Equatable, Sendable {
    let uses: [MachineUse]
    let measuredAt: Date

    /// One conversation open in two windows is one thing to a person.
    var byConversation: [MachineUse] {
        var merged: [MachineUse] = []
        for use in uses {
            if use.sessionID != nil, let index = merged.firstIndex(where: { $0.id == use.id }) {
                merged[index].cpuPercent += use.cpuPercent
                merged[index].bytes += use.bytes
            } else { merged.append(use) }
        }
        return merged
    }
}

nonisolated enum MachineUseProbe {
    /// Reads tagged lines and gives every process to its nearest owner.
    ///
    ///     W seconds                      between the two readings
    ///     T percent cores                how busy the whole machine was between them
    ///     B pid cputime                  the first reading
    ///     A pid ppid rss cputime args    the second
    ///     C pid cputime                  a finer second reading, where there is one
    ///     N pid name                     M pid footprint        V pid image
    ///
    /// Differenced process by process rather than tree by tree. A child that
    /// finishes between the readings then costs its own two seconds and not the
    /// whole measurement, which is what a tree total going backwards used to do.
    ///
    /// Only names leave the machine. Arguments are read here to tell one program
    /// from another and are never printed.
    static let awk = #"""
    function secs(t, n, p, i, s) {
      n = split(t, p, ":"); s = 0
      for (i = 1; i <= n; i++) s = s * 60 + p[i]
      return s
    }
    function bytes(t, u) {
      gsub(/[^0-9.BKMGT]/, "", t); u = substr(t, length(t)); t += 0
      if (u == "T") return t * 1099511627776
      if (u == "G") return t * 1073741824
      if (u == "M") return t * 1048576
      if (u == "K") return t * 1024
      return t
    }
    function rest(n, i) { for (i = 1; i <= n; i++) $i = ""; sub(/^ +/, ""); gsub(/[\t\r]/, " "); return $0 }
    function kind(p, c) {
      c = name[p]
      if (c == "claude" || args[p] ~ /^[^ ]*\/claude( |$)/) return args[p] ~ / agents --json/ ? "" : "claude"
      if (c == "codex") return "codex"
      if (c ~ /^(prl_vm_app|qemu-system|com\.apple\.Virtua)/) return "vm"
      if (c == "Runner.Worker") return "ci"
      return ""
    }
    function app(p, i, s) {
      s = args[p]; i = index(s, ".app/")
      if (substr(s, 1, 1) != "/" || !i) return ""
      s = substr(s, 1, i - 1)
      if (index(s, " /")) return ""
      sub(/^.*\//, "", s)
      return s
    }
    $1 == "W" { window = $2; next }
    $1 == "T" { whole = $2 * $3; next }
    $1 == "B" { before[$2] = secs($3); next }
    $1 == "C" { finer[$2] = secs($3); next }
    $1 == "M" { footprint[$2] = bytes($3); next }
    $1 == "V" { image[$2] = $3; next }
    $1 == "N" { p = $2; name[p] = rest(2); next }
    $1 == "A" {
      p = $2; parent[p] = $3; resident[p] = $4; cpu[p] = secs($5)
      args[p] = substr(rest(5), 1, 600); order[++seen] = p; next
    }
    END {
      if (window <= 0) window = 2
      for (i = 1; i <= seen; i++) {
        p = order[i]
        if (p in finer) cpu[p] = finer[p]
        owns[p] = kind(p)
      }
      for (i = 1; i <= seen; i++) {
        p = order[i]; owner = ""; up = ""; top = p
        for (q = p; q > 1 && (q in parent) && hops < 64; q = parent[q]) {
          hops++; top = q
          if (owns[q] == "") continue
          if (owner == "") owner = q
          else { up = q; break }
        }
        hops = 0
        used = (p in before) ? cpu[p] - before[p] : cpu[p]
        if (used < 0) used = 0
        if (owner != "") {
          k = owns[owner]; g = (k == "codex") ? "codex" : k ":" owner
          label[g] = (k == "codex") ? "Codex" : name[owner]
          who[g] = (k == "codex") ? "" : owner; from[g] = (k == "codex") ? "" : up
          if (k == "claude") lifetime[owner] += cpu[p]
          if (k == "ci" && match(args[p], /\/_work\/[^_\/ ][^\/ ]*\//))
            detail[g] = substr(args[p], RSTART + 7, RLENGTH - 8)
          if (k == "vm") detail[g] = (owner in image) ? image[owner] : (name[owner] ~ /^prl/ ? "parallels" : "")
        } else {
          k = "app"
          n = app(top); if (n == "") n = app(p); if (n == "") n = name[p]
          # Names are read a moment after the figures, so a program with none
          # has already finished. It is short-lived, not a thing called unknown.
          if (n == "") { accounted += used; brief += used; continue }
          g = "app:" n; label[g] = n
        }
        type[g] = k
        load[g] += used; accounted += used
        size[g] += (p in footprint) ? footprint[p] : resident[p] * 1024
        if (p != owner && name[p] != "") {
          part[g, name[p]] += used
          if (part[g, name[p]] > most[g]) { most[g] = part[g, name[p]]; busy[g] = name[p] }
        }
      }
      # The process list takes a moment to read, longer on a busy machine, so
      # the rows can overshoot what the machine did. Its own figure wins.
      scale = 100 / window
      if (whole > 0 && accounted * scale > whole) scale = whole / accounted
      for (g in type) {
        percent = load[g] * scale
        if (type[g] == "app" && percent < 5 && size[g] < 268435456) { small += percent; smallsize += size[g]; continue }
        printf "machine_use=%s\t%s\t%s\t%.1f\t%.0f\t%s\t%.1f\t%s\t%s\n", type[g], who[g], from[g], percent, size[g], \
          busy[g], most[g] * scale, detail[g], label[g]
        if (type[g] == "claude") {
          p = who[g]
          printf "agent_tree=%s\t%s\t%.2f\t%s\n", p, resident[p], lifetime[p], (p in before) ? sprintf("%.2f", percent) : ""
        }
      }
      printf "machine_use=rest\t\t\t%.1f\t%.0f\t\t0\t\tSmall processes\n", small, smallsize
      # The kernel is in no process list, and neither is a program that came and
      # went between the readings. Together they are often a fifth of a busy Mac.
      unseen = (whole > 0 ? whole - accounted * scale : 0) + brief * scale
      if (unseen > 0.05) printf "machine_use=system\t\t\t%.1f\t\t\t0\t\tSystem and short-lived processes\n", unseen
    }
    """#

    /// Leaves the answer in `little_herd_use`.
    static let shell = """
    little_herd_clock() { perl -MTime::HiRes=time -e 'printf "%.3f", time' 2>/dev/null || date +%s; }
    # `ps` counts CPU in hundredths of a second on a Mac and in whole seconds on
    # Linux, where two seconds of watching would see nothing. The kernel's own
    # ticks are finer.
    little_herd_cpu() {
      if [ -r /proc/self/stat ]; then
        cat /proc/[0-9]*/stat 2>/dev/null \\
          | awk -v tag="$1" '{ pid = $1; sub(/^.*\\) /, ""); printf "%s %s %.2f\\n", tag, pid, ($12 + $13) / 100 }'
      elif [ "$1" = B ]; then
        ps -Ao pid=,time= 2>/dev/null | sed 's/^/B /'
      fi
    }
    # Waits two seconds and says how busy the whole machine was meanwhile.
    little_herd_watch() {
      if [ -r /proc/stat ]; then
        little_herd_s0=$(head -n 1 /proc/stat); sleep 2
        printf '%s\\n%s\\n' "$little_herd_s0" "$(head -n 1 /proc/stat)" | awk -v cores="$(getconf _NPROCESSORS_ONLN)" '
          { t = 0; for (i = 2; i <= 9; i++) t += $i; d = $5 + $6
            if (NR == 2 && t > t0) printf "T %.2f %s\\n", 100 * (1 - (d - d0) / (t - t0)), cores
            t0 = t; d0 = d }'
      else
        /usr/sbin/iostat -n 0 -w 2 -c 2 | awk -v cores="$(sysctl -n hw.ncpu)" 'END { if ($3 != "") print "T", 100 - $3, cores }'
      fi
    }
    # Asked after the second reading, so that looking is not part of what is seen.
    little_herd_footprints() {
      if [ -r /proc/self/status ]; then
        cat /proc/[0-9]*/status 2>/dev/null | awk '/^Pid:/ { pid = $2 } /^RssAnon:/ { print "M", pid, $2 "K" }'
      else
        /usr/bin/top -l 1 -stats pid,mem 2>/dev/null | awk '$1 ~ /^[0-9]+[*]?$/ { sub(/[*]/, "", $1); print "M", $1, $2 }'
      fi
    }
    # Which product a Mac's virtual machine belongs to, from the disk it holds
    # open. The process is Apple's and is called the same whoever asked for it.
    little_herd_images() {
      command -v lsof >/dev/null 2>&1 || return 0
      for little_herd_vm in $(ps -Ao pid=,ucomm= 2>/dev/null | awk '$2 ~ /^com.apple.Virtua/ { print $1 }'); do
        lsof -p "$little_herd_vm" -Fn 2>/dev/null | awk -v pid="$little_herd_vm" '
          /claudevm[.]bundle/ { print "V", pid, "claude"; exit }
          /\\/[.]tart\\// { print "V", pid, "tart"; exit }
          /colima|[.]lima|docker|orbstack/ { print "V", pid, "containers"; exit }'
      done
    }
    little_herd_t0=$(little_herd_clock)
    little_herd_before=$(little_herd_cpu B)
    little_herd_whole=$(little_herd_watch)
    little_herd_t1=$(little_herd_clock)
    little_herd_after=$(ps -Ao pid=,ppid=,rss=,time=,args= 2>/dev/null | sed 's/^/A /'; little_herd_cpu C)
    little_herd_use=$({
      awk -v a="$little_herd_t0" -v b="$little_herd_t1" 'BEGIN { print "W", b - a }'
      printf '%s\\n' "$little_herd_whole" "$little_herd_before" "$little_herd_after"
      ps -Ao pid=,ucomm= 2>/dev/null | sed 's/^/N /'
      little_herd_footprints
      little_herd_images
    } | LC_ALL=C awk '\(awk)')
    printf '%s\\n' "$little_herd_use" | grep '^machine_use='
    """
}

nonisolated enum MachineUseOutputParser {
    /// Nil when the machine did not answer, which is not an idle machine.
    static func parse(_ output: String, at date: Date) -> MachineUsage? {
        let lines = output.split(whereSeparator: \.isNewline)
        var sessions: [Int: String] = [:]
        for line in lines where line.hasPrefix("agent_pid=") {
            let fields = line.dropFirst("agent_pid=".count).split(separator: "\t")
            if fields.count == 2, let pid = Int(fields[0]) { sessions[pid] = String(fields[1]) }
        }
        let directories = Dictionary(
            AgentProcessOutputParser.parse(output).map { ($0.pid, $0.workingDirectory) },
            uniquingKeysWith: { first, _ in first }
        )
        let uses = lines.compactMap { line -> MachineUse? in
            guard line.hasPrefix("machine_use=") else { return nil }
            let fields = line.dropFirst("machine_use=".count)
                .split(separator: "\t", maxSplits: 8, omittingEmptySubsequences: false).map(String.init)
            guard fields.count == 9, let kind = MachineUse.Kind(rawValue: fields[0]),
                  let cpu = Double(fields[3]), let bytes = Double(fields[4].isEmpty ? "0" : fields[4])
            else { return nil }
            let pid = Int(fields[1])
            return MachineUse(
                kind: kind, pid: pid, startedBy: Int(fields[2]), cpuPercent: cpu, bytes: bytes,
                busiest: fields[5].isEmpty ? nil : fields[5], busiestPercent: Double(fields[6]) ?? 0,
                detail: fields[7].isEmpty ? nil : fields[7], name: fields[8],
                sessionID: kind == .claude ? pid.flatMap { sessions[$0] } : nil,
                directory: kind == .claude ? pid.flatMap { directories[$0] } : nil
            )
        }
        return uses.isEmpty ? nil : MachineUsage(uses: uses, measuredAt: date)
    }
}
