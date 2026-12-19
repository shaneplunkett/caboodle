# The mini's Sunday syspolicyd hangs

- **Question:** Can you check if this is a known issue?
- **Researched:** 2026-12-20, normal

## Sub-questions

1. Has anyone else seen the same macOS hang? Yes, including the loader
   error from [the first incident](../mini/README.md#when-syspolicyd-gets-stuck).
2. Does Nix garbage collection or store optimisation trigger it? Both
   jobs walk the same directory. We haven't proved either causes the hang.
3. Is there a confirmed fix? We found a workaround from one user, but
   no published fix for this combination of symptoms.

## What happened on the mini

All times are Melbourne time. To compare the Sundays in Prometheus, graph
`sum(rate(node_cpu_seconds_total{host="mini",mode="system"}[3m]))`
from 01:45 to 05:15. This measures the whole machine, not an individual
process.

- On 6 December, neither maintenance window left two cores busy.
- On 13 December, CPU use fell back to idle after the 02:00 cleanup.
  It rose and stayed high at the [04:15 optimisation slot](https://github.com/nix-darwin/nix-darwin/blob/6aeca6d08f214472307be8f701f398307e2d0567/modules/services/nix-optimise/default.nix).
  The [last Mac build](https://github.com/shaneplunkett/caboodle/actions/runs/48992323142)
  had finished at 02:39.
- On 20 December, launchd started [garbage collection](../../modules/darwin/default.nix)
  at 02:00:04. It finished at 02:05:03 with exit code 0. System CPU use
  rose during that interval and stayed near two cores. The [first Mac build](https://github.com/shaneplunkett/caboodle/actions/runs/50506164110)
  started at 02:40.

On 20 December, `ps` showed `syspolicyd` using 214% CPU. The live log
repeated `failed to call driver: 0x3`. SSH worked but `sudo -n true` hung.
After a restart, [the mini's pre-deploy check](../mini/README.md#when-syspolicyd-gets-stuck)
passed on the same macOS version (27.0.1, build 26A434) with Nix 2.35.6.
The driver messages were absent when we queried the saved log after reboot.

## Claims

| Claim | Source | Date | Verdict |
| --- | --- | --- | --- |
| Freeze with .links open | [1](#source-1) | 2025-01-28 | Unconfirmed cause |
| Pausing both jobs | [2](#source-2) | Jan to Mar 2025 | Unconfirmed |
| Bash loader failure | [3](#source-3) | 2025-04-07 | Confirmed match |
| Both jobs scan .links | [4](#source-4) | 2026-11-09 | Confirmed |
| Firewall activity | [5](#source-5) | 2025-11-23 and 2026-08-29 | Different daemon |
| Other Nix errors | [6](#source-6) | 2020-07-07 and 2022-11-07 | Different symptoms |
| Driver error | [7](#source-7) | Jun to Aug 2026 | Confirmed match |
| Codex launch loops | [8](#source-8) | Apr to Jun 2026 | Unconfirmed |
| Other apps | [9](#source-9) | 2026-11-22 and 2026-03-27 | Different symptoms |
| macOS 27.3 | [10](#source-10) | 2026-12-14 | Confirmed release |

### Source 1

A Mac running nix-darwin froze with high `syspolicyd` CPU. The reporter saw the
daemon open `/nix/store/.links`. The issue is still open.

[nix-darwin #1307](https://github.com/nix-darwin/nix-darwin/issues/1307)

### Source 2

The reporter scheduled GC and optimisation on separate days, recalled freezes
on both days and reported no further freezes after disabling both. Changing
both jobs doesn't isolate either one.

[Schedule](https://github.com/nix-darwin/nix-darwin/issues/1307#issuecomment-2620731710),
[timing](https://github.com/nix-darwin/nix-darwin/issues/1307#issuecomment-2620976735),
[follow-up](https://github.com/nix-darwin/nix-darwin/issues/1307#issuecomment-2726764674)

### Source 3

A second user couldn't start apps. Nix Bash failed with the same error as
on the mini: `library load mig callout failed`. They had to reboot too.

[Second report](https://github.com/nix-darwin/nix-darwin/issues/1307#issuecomment-2783697695)

### Source 4

Nix 2.35.6 scans the hard-link index during optimisation and walks it again to
remove unused links during GC. GC doesn't need to run the optimiser to
touch the index.

[Optimiser](https://github.com/NixOS/nix/blob/2.35.6/src/libstore/optimise-store.cc#L298-L314),
[index scan](https://github.com/NixOS/nix/blob/2.35.6/src/libstore/optimise-store.cc#L50-L69),
[collector](https://github.com/NixOS/nix/blob/2.35.6/src/libstore/gc.cc#L841-L875)

### Source 5

A later commenter traced sustained metadata reads in `.links` to the macOS
application firewall. That was `socketfilterfw`, not `syspolicyd`.

[Follow-up](https://github.com/nix-darwin/nix-darwin/issues/1307#issuecomment-5460353565),
[Nix #14629](https://github.com/NixOS/nix/issues/14629)

### Source 6

Nix users have also reported slow first launches and a hard-link creation race.
Different symptoms. Neither report establishes a persistent hang.

[Nix #3789](https://github.com/NixOS/nix/issues/3789),
[Nix #7273](https://github.com/NixOS/nix/issues/7273)

### Source 7

Codex Desktop users reported sustained CPU use, the same driver error and
failed launches until reboot. A Cline user saw the same driver error.
The error alone doesn't identify the trigger.

[Codex #34768](https://github.com/openai/codex/issues/34768),
[#28071](https://github.com/openai/codex/issues/28071),
[Cline report](https://github.com/cline/kanban/issues/128#issuecomment-5224298460)

### Source 8

Some users suspected repeated launches, file descriptor exhaustion or signing
problems. Reports continued after a Codex update appeared to help one user.
The project closed #25882 as a duplicate, not as fixed.

[Codex #25882](https://github.com/openai/codex/issues/25882),
[#25243](https://github.com/openai/codex/issues/25243),
[#25719](https://github.com/openai/codex/issues/25719),
[#28807](https://github.com/openai/codex/issues/28807),
[#16767](https://github.com/openai/codex/issues/16767),
[#17225](https://github.com/openai/codex/issues/17225),
[#26117](https://github.com/openai/codex/issues/26117),
[#28180](https://github.com/openai/codex/issues/28180)

### Source 9

Other users describe a policy daemon crash loop and a CLI startup problem.
On the mini, the same daemon process stayed alive for hours.

[Hermes #158763](https://github.com/NousResearch/hermes-agent/issues/158763),
[OMX #1074](https://github.com/Yeachan-Heo/oh-my-codex/issues/1074)

### Source 10

Apple shipped macOS 27.3 on 14 December. The Gatekeeper fixes listed in
its security notes concern bypasses, not this hang.

[Release index](https://support.apple.com/en-us/100100),
[27.3 security notes](https://support.apple.com/en-us/150143)

## Gaps

We couldn't sample the root-owned daemon while `sudo` was stuck. We
haven't seen it open `.links` on the mini. The directory's modification
time matched the end of the 04:15 optimisation job on 20 December, when
the machine was already stuck. The live setting `auto-optimise-store`
was false. That setting is separate from the scheduled job.

We found no Codex Desktop installation in the usual locations and no
launch burst in the saved logs. Between 01:40 and 02:25 on 20 December
we saw four or five distinct `codex` process IDs per five minutes.
The logs don't cover every launch. No public Apple acknowledgement or
release note we found identifies a fix for this hang.
