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
| Result | Same run | `blood --db .lab/store run -- false` |
| Disk history | Same run | `blood --db .lab/store run -- disk` |
| Same bytes, replaced file | Same run | `blood --db .lab/store run -- replace` |
| Same bytes, same inode | Same run | `blood --db .lab/store run -- rewrite` |
| Probe count | Same run | `blood --db .lab/store run -- extra` |
| Timing | `blood --db .lab/store test` and the full run | `blood --db .lab/store run -- slow` |

Each replay must exit nonzero at its named gate. A setup error or inconclusive timing proves nothing.
The fixture appends two-byte versions to `live`. Each probe appends one byte to `probes`.
The judge reads both histories, checks the directory, and compares file identities and metadata.
It counts version records, probe markers and their payload bytes. These counts exclude judge setup,
reporting and allocations. They cannot count arbitrary system calls. Crash cases exercise supervision at three fixture phases.
Product recovery, power loss and live machines remain untested.

Use a quiet machine. Each sample includes native startup. The judge checks the result,
work and final directory before comparing times. It alternates order for 30 pairs.
The median absolute gap between paired identical runs sets the margin for a fresh identical series
and the planted 4 ms of busy work. Subtract the baseline from the candidate within each pair.
A regression needs the median of those differences above the margin and at least 24 losses.
See [the timing policy](src/timing.blood) for noise limits and [the recorded inspect replay](src/timing_tests.blood).
Keep all JSON samples (nanoseconds) together with `git rev-parse HEAD`, `blood --version`
and `sw_vers`. The first invocation does not imply a cold OS cache.
