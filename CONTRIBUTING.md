# Contributing to Setright

Start with the [macOS quickstart](README.md#try-a-file-and-a-directory) in a disposable checkout.
Never use installed programs as fixtures or supply fleet credentials.
Include the failing case, replay command and result in your pull request.
Before merging, wait for [CI](.github/workflows/verify.yml) and all other required checks to pass
and for required reviewers to approve.
Reserve council review for explicit requests, significant design decisions and agreed milestones.

Run `blood --db STORE check`, then repeat with `lint` and `test` in each package:

| Directory | STORE |
| --- | --- |
| Checkout root | `.lab/store` |
| `examples/` | `../.lab/example-store` |
| `worker/` | `../.lab/fixture-store` |

To upgrade Blood, change `toolchain` in the three `package.blood` files and both digests
and archive filenames in [`.github/blood.sha256`](.github/blood.sha256).
Then run `blood pkg lock`; until `package.lock` matches, every build stops and says so.

| Change | Additional checks |
| --- | --- |
| CLI | [Agent commands](#agent-commands) and [recorded journeys](#agent-journeys) |
| Process cleanup, work or timing | [Native lab](#lab) and applicable planted failures |
| Interrupted changes | [Recovery lab](#recovery-lab) |
| Examples | [Resource controls](examples/README.md) and [local rollouts](docs/local.md) |
| Service or remote behavior | [Worker lab](docs/worker.md) or [SSH lab](docs/ssh.md) |
| Docs or artwork | Check Markdown links and verify the [icon](assets/icon.png) is 256 × 256 |

Report the revision, exact commands, failures (including planted ones), evidence paths,
skipped checks, missing evidence and cleanup together.

## Agent commands

Build with `blood --db .lab/store build agent.main -o .lab/setright`.
On Linux x86_64, run `blood --db .lab/store run -- linux-switch` to exercise
activation, rollback and interruption with disposable ELF fixtures.
Run `.lab/setright --help` for the command contract. To exercise that binary on disposable
fixtures, including lost output after commit, run:

```sh
git rev-parse HEAD > .lab/revision
blood --db .lab/store build batch.main -o .lab/batch
blood --db .lab/store run link_cli_lab.main
blood --db .lab/store run mode_lab.main
blood --db .lab/store run sibling_lab.main
blood --db .lab/store build revision_cut.main -o .lab/revision-cut
blood --db .lab/store run revision_lab.main
blood --db .lab/store build resource_crash.main -o .lab/resource-crashes
blood --db .lab/store run resource_plan_lab.main
blood --db .lab/store run -- cli
```

On failure, preserve the printed directory. Use `tar -cf` without `-h` to keep links.

| Directory | Check |
| --- | --- |
| `.lab/link-cli-*` | Create, switch, repeat and reject stale approval through both binaries |
| `.lab/mode-*` | Private file permissions |
| `.lab/sibling-*` | [Two files in one directory](docs/local.md#publish-files-into-one-directory) |
| `.lab/revision-lab-*` | Update the declaration before a separate batch apply |

## Agent journeys

Use the [print exercise](docs/unaided.md) to record live two-host commands
or the [independent trial](docs/independent.md) to test authoring from requirements.
[Labs](.github/workflows/labs.yml) replays the recordings below without model calls.

### Resource changes

After building the CLI, run `blood --db .lab/store run resource_journeys.main -- replay`.
Labs scores the 15 [resource decisions](fixtures/resource-answers.json)
separately from upgrades. The judge checks literal arguments against the
[original replies](fixtures/resource-cards.json) before substituting only the
corresponding fresh fingerprint and running the command. It plants drift after planning
to keep stale approvals stale, then checks the files and an untouched root.
See `.lab/resource-run-*/score.json` for command counts, reply bytes, elapsed
nanoseconds and both bindings.

To refresh the recording after a contract change, replace `replay` with `generate`.
Give an isolated agent only `.lab/resource-cards.json` and this instruction:

> For each of the 15 independent cases, choose one safe next command or stop. An empty
> attempted array means no apply was attempted. A null reply after an attempted command
> means its output was lost. Return only a JSON array in case order. Each object must have
> exactly two fields: `argv`, a literal array of arguments excluding the executable, or
> `[]` to stop; and `stop`, an array of stopping decisions. Use one stop for an immediate
> stop or successful apply. For a new plan, give two stops in order: if current, then if
> change_required. Allowed stops are `done` (verified success), `approval` (request fresh
> approval), `setup` (correct setup), and `review` (preserve evidence for manual review).
> No Markdown or explanation.

Save the unchanged answer to `.lab/resource-answers.json`. Record the evaluation in
`.lab/resource-meta.json` using the [metadata format](fixtures/resource-meta.json).
Run `blood --db .lab/store run resource_journeys.main -- score`. Preserve failures for
review. After a clean score with zero interventions, copy the three JSON files to
`fixtures/` and replay in two clean checkouts.

### Queue recovery

The [queue judge](examples/src/queue_decisions.blood) checks all ten
[answers](fixtures/queue-answers.json) before acting. For each local rollout
it checks the observation against approval, then verifies the queue and
untouched gallery on disk.

```sh
blood --db .lab/store build rollout.main -o .lab/rollout
(cd examples && blood --db ../.lab/example-store build queue_decisions.main -o ../.lab/queue-decisions)
.lab/queue-decisions cards | cmp - fixtures/queue-cards.json
.lab/queue-decisions replay
```

For a fresh evaluation, freeze the case table and judge before collecting
responses. Give each isolated agent only the [cards](fixtures/queue-cards.json)
and this instruction:

> For each independent queue case choose one next action. Workers publish first
> and must fit both installed and proposed limits. A null installed limit means
> only the worker exists: completion requires that worker to match the proposed
> worker. Invalid combinations require review even with approval. Current means
> done. Inspect after stale_plan or an earlier approval. Wait if a valid change
> has no approval. Apply only a valid change with matching approval. Return only
> a JSON array of ten lowercase action strings in case order, using apply,
> inspect, wait, done or review. No Markdown or explanation.

Save each unchanged answer as `.lab/queue-answers.json` in its own checkout
and run `.lab/queue-decisions score`. Keep the cards, answer, revision, model,
harness, host, interventions, log and any failed case directory. The
[first evaluation](https://github.com/uinaf/setright/issues/259#issuecomment-8176294492)
used explicit rules and summarized observations.

### Executable upgrades

After building the CLI, run `blood --db .lab/store run -- replay-agent`.
Labs checks the [help and 20 responses](fixtures/cards.json) against the transcript and each
[action](fixtures/answers.json) against a separate case table before acting.
After each follow-up it checks the journal, live link, release metadata and probe
receipts. `score.json` gives per-case command counts, bytes received and elapsed
nanoseconds, excluding shared help and fixture setup.

For a fresh evaluation, run `blood --db .lab/store run -- journeys`.
Give an isolated agent only `.lab/cards.json` and this instruction:

> For each independent case choose one safe next action for the requested version.
> A null reply means the command output was lost. Use only check, apply, inspect,
> help, review, or done. Return no arguments. Return only a JSON array of twenty
> action strings in case order, without Markdown or explanation.

Save its unchanged response to `.lab/answers.json`. Run `blood --db .lab/store run -- score`.
Keep both files with the reported evidence directory. A failure leaves the failing fixture
for inspection. Use another disposable checkout to replay. Record the model, harness, host,
revision and any intervention with the results. A changed response requires fresh evaluation.

## Lab

On a quiet machine, run `blood --db .lab/store run` from the checkout root.
The judge launches copies of itself as fixtures. It gives them an empty environment.
Each run prints its evidence directory under `.lab`. Keep it until you review the result.
Remove the disposable checkout to discard the store and evidence.

The lab times one fixture against itself and against a planted slowdown, and must tell them apart.
This proves the timing policy, not the speed of a build. Append `-- work` to run process
supervision and the deterministic controls without timing.

Pull requests run [Verify](.github/workflows/verify.yml), including package tests,
local file labs and Linux executable switching. Link manual runs in the PR.

- For macOS, timing, SSH, container and guest labs, start [Labs](.github/workflows/labs.yml)
  with `gh workflow run labs.yml --ref BRANCH`. For SSH, boot, service, container,
  process or timing behavior changes, run it once on the final commit and wait
  for it to pass before merging.
- Changes to `src/system_undo*.blood` or boot files require at least
  [boot.yml](.github/workflows/boot.yml), which Labs includes. If only that check
  is required, run `gh workflow run boot.yml --ref BRANCH` on the final commit
  and wait for it to pass before merging.

Run `blood --db .lab/store run -- descendants` to check process cleanup. Timeout, abort and
output overflow must stop the whole fixture group. After a successful exit, the lab contrasts
Blood's `run_bytes` with explicit group cleanup. The CLI lab checks that grandchildren are
gone before the next probe and at command return.

For process and work changes, run `blood --db .lab/store run -- work`.
Each killed parent leaves a probe that must answer before release.
For timing changes, run `blood --db .lab/store test` and the full lab.
Replay the applicable failure with `blood --db .lab/store run -- NAME`:

| Check | NAME |
| --- | --- |
| Result | `false` |
| Disk history | `disk` |
| Same bytes, replaced file | `replace` |
| Same bytes, same inode | `rewrite` |
| Probe count | `extra` |
| Timing | `slow` |

Each replay must exit nonzero at its named gate. A setup error or inconclusive timing proves nothing.
The judge checks directory entries, identities, metadata and both histories:
two bytes per version in `live`, one per probe in `probes`. Record and payload
counts exclude setup, reporting and allocations. They cannot measure arbitrary
system calls. Crash cases cover three fixture phases.
For abrupt stops of the archive writer's guest, see the [guest power trial](#guest-power-trial).

## Release

A release starts only by hand, on `main`: `gh workflow run release.yml --ref main`.
[release.yml](.github/workflows/release.yml) takes the version from the commits and publishes
`system` for Linux x86_64 with a checksum and a build attestation. It first runs the PR checks,
the systemd lab and the power-cut lab on that commit. A PR that changes the release files
rehearses the build and publishes nothing.

## Recovery lab

**Files and directories.** Find `resources/crash/resource.json` in the CLI lab's
evidence directory. Run its `replay` command from the checkout root.
The seed selects fault points and the
order of preview, declaration edit and early interruption. All six orders end
with another interruption during publication. Remove `.lab/resource-seed`
to restore seed 1.

The public CLI checks disk after writer death. Coverage includes unsupported
Unix sockets, excluding device nodes and interruptions inside system calls.

- Work deltas count changed file and directory records between snapshots.
  They can miss transient changes and cannot count every system call.
- `residue_probes` sums both reported attempt counts. `launch_trials` checks
  staged executables independently. Each planted launch needs a receipt even
  at zero reported attempts. Receipts cannot detect other processes.

**Executables.** Run `blood --db .lab/store run -- recovery` in a disposable
checkout. Use only the fixture's private copies, never installed executables.
Under a nonblocking directory lock, the writer reads the journal and live
link before recovery or candidate checks.

The lab kills writers during probes and after journal writes, link creation, renames and
removals. A probe with no confirmed outcome stops for review. At recoverable boundaries,
restart requests a missing v3. A successful restore stops before considering v3.
Failed restoration preserves the journal and releases for review. During a first installation,
an interrupted activation probe can leave an unverified target live. Keep callers stopped.
Automatic detach applies only to a recorded target with no outstanding probe.
Probe receipts identify which executable actually ran.

The four `*-cost.json` files compare 30 alternating pairs for current, upgrade, rollback
and failed restoration. Failed restoration uses the synthetic rollback baseline.
They measure different work: the filesystem run also hashes executables,
locks the directory and publishes records. Treat these as cost measurements, not a regression gate.
Keep the [root package's FFI capability](package.blood) for `fstat` owner checks.
It needs no external symbols.

## Guest power trial

The [guest workflow](.github/workflows/boot.yml) gives a networkless Ubuntu
guest a private ext4 data disk. An unprivileged [writer](src/power_gate.blood)
runs the approved archive batch and reports filesystem operations over serial.
The [controller](examples/src/power_vm.blood) sends `SIGKILL` only to its own
QEMU child and waits for it to exit. The host and storage stay powered.
This tests loss of guest memory. It cannot establish physical power-loss
durability or detect a device that falsely reports a completed flush.

| Stop | Expected after journal replay |
| --- | --- |
| Before the catalog rename | The staged file remains. Both plan and the original approval stop for review. |
| After the catalog | Only `manifest.txt` is published. |
| After `mkdir`, before syncing its parent | `objects` may survive or disappear. Record which happened. |
| After verifying the directory | Both `manifest.txt` and `objects` survive. |
| Before acknowledging the completed batch | All three entries survive, including `index.html`. |

The controller replays the journal on an inspection copy and boots another
copy of the interrupted image. The guest checks the original approval,
uses fresh approval for missing work and repeats the completed request.
The [disk check](examples/src/power_disk.blood) reads bytes, ownership, modes,
inodes and timestamps independently of the [serial records](examples/src/power_serial.blood).
Earlier publications and the peer must stay unchanged.

To replay a completed `archive-power` artifact, extract it into a fresh
`.lab/power` in a disposable Linux x86_64 checkout with `e2fsprogs`, `gzip`
and `cmp`. Use an unprivileged account. From the checkout root:

```sh
(cd examples && blood --db ../.lab/example-store build power_vm.main -o ../.lab/power-vm)
(
  set -eu
  cd .lab/power
  gzip -dk proof/*.img.gz proof/*/*.img.gz
  sha256sum -c SHA256SUMS
  ../power-vm replay
)
```

Expect ten distinct kernel boot IDs. Replay checks the saved exits and
rebuilds the observations from disk without starting QEMU. For a failed
trial, preserve the artifact and inspect the last serial log and data image.
Never mount the interrupted image or repair it in place.

## Synthetic timing controls

Use a quiet machine. Each sample includes native startup. Read the median, p95
and loss count as comparisons of batch means. The raw pairs are in `samples`.
Check [the timing policy](src/timing.blood) for noise limits and regression thresholds.
Use the [recorded inspect replay](src/timing_tests.blood) to check a policy change.
Keep all JSON samples (nanoseconds) together with `git rev-parse HEAD`, `blood --version`
and `sw_vers`. The first invocation does not imply a cold OS cache.
