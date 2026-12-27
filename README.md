<img src="assets/icon.png" width="96" alt="A hand straightens a stack of blocks">

# Setright

Setright is an experiment in safe machine changes for operators and coding agents.
The first milestone covers one pre-staged executable in a disposable directory on macOS.

Start with the [project specification](https://app.notion.com/p/443e75710b52810fb76dd2fdfd50a2ec).
The lab must detect a wrong decision, extra work and a slowdown before feature work starts.
Keep Ansible responsible for live machines.

## Lab

Use a disposable macOS arm64 checkout with [Blood 0.0.24](https://github.com/anomalyco/blood/releases/tag/v0.0.24)
and the Apple command line tools. From its root, run `blood --db .lab/store run`.
The judge launches copies of itself as fixtures. It gives them an empty environment.
Each run prints its evidence directory under `.lab`. Keep it until you review the result.
Remove the disposable checkout to discard the store and evidence.

| Change | Check | Expected failure replay |
| --- | --- | --- |
| Process ownership | `blood --db .lab/store run` | Each killed parent leaves a probe that must answer before release |
| Result and disk | Same run | `blood --db .lab/store run -- false` |
| Probe count | Same run | `blood --db .lab/store run -- extra` |
| Timing | `blood --db .lab/store test` and the full run | `blood --db .lab/store run -- slow` |

The three replay commands must exit nonzero at their named gate. A setup error proves nothing.
The fixed fixtures use one file and a one-byte probe reply. Work counts cover successful probe
launches, file writes and payload bytes written or returned by probes. They exclude judge setup,
reporting and allocations. Crash cases exercise supervision at three fixture phases.
Product recovery, power loss and live machines remain untested.

Use a quiet machine. Each sample includes native startup. The judge checks the result,
work and final directory before comparing times. It alternates order for 30 pairs.
The p95 absolute gap between identical runs sets the margin for a fresh identical series
and the planted 30 ms delay. A regression needs a median increase above that margin
and at least 24 losses. See [the timing policy](src/timing.blood) for noise limits.
Keep all JSON samples (nanoseconds) together with `git rev-parse HEAD`, `blood --version`
and `sw_vers`. The first invocation does not imply a cold OS cache.
