# Contributing to Setright

Start with the [macOS quickstart](README.md#try-a-file-and-a-directory) in a disposable checkout.
Never use installed programs as fixtures or supply fleet credentials.
Include the failing case, replay command and result in your pull request.
Before merging, wait for [CI](.github/workflows/verify.yml) and all other required checks to pass
and for required reviewers to approve.
Reserve council review for explicit requests, significant design decisions and agreed milestones.

Run `blood --db .lab/store check`, `blood --db .lab/store lint` and `blood --db .lab/store test`.
For `examples/`, run `blood --db ../.lab/example-store check` from that directory,
then repeat with `lint` and `test`. For `worker/`, use `../.lab/fixture-store` instead.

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

Keep the revision, commands, failures and evidence paths together. Report skipped checks and cleanup.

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

The link judge checks creation, switching, repeated apply and stale approval through
both binaries. The mode judge checks private file permissions. The sibling judge
checks [two files in one directory](docs/local.md#publish-files-into-one-directory).
On failure, preserve the printed `.lab/link-cli-*`, `.lab/mode-*`,
`.lab/sibling-*` or `.lab/revision-lab-*` directory. The revision judge
updates the declaration before a separate batch apply.
Use `tar -cf` without `-h` to keep the links themselves.

## Agent journeys

For a live two-host task, follow the [print project exercise](docs/unaided.md).
It records commands as the agent works through real plan and apply replies.
To test project authoring from application requirements, follow the
[independent deployment trial](docs/independent.md).

### Resource changes

After building the CLI, run `blood --db .lab/store run resource_journeys.main -- replay`.
CI scores the 15 [resource decisions](fixtures/resource-answers.json) separately from
executable upgrades. The judge checks literal arguments against the [original replies](fixtures/resource-cards.json)
before it runs a command. Each checkout has different filesystem identities. The judge
substitutes only the corresponding fresh plan fingerprint after checking the original.
It plants drift after planning, so stale approvals remain stale. It checks the resulting
files and a separate untouched root. See `.lab/resource-run-*/score.json` for command
counts, reply bytes, elapsed nanoseconds and both bindings.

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

The [queue judge](examples/src/queue_decisions.blood) checks all ten decisions
before executing any. It recreates each case with the local rollout binary,
checks the observation and approval relationship, then verifies the queue
and untouched gallery on disk. CI replays the [recorded answers](fixtures/queue-answers.json)
without calling a model.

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
CI replays [one recorded set of answers](fixtures/answers.json) against
[the help and 20 command responses](fixtures/cards.json). It makes no model calls.
The judge compares each response with the transcript before acting. It checks the selected
action against a separate case table, runs the follow-up and checks the journal, live link,
release metadata and probe receipts. `score.json` records command count, bytes received and
elapsed nanoseconds per case. The shared help call and fixture setup are excluded.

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

To reproduce one timing group, append `-- time-local` (startup, inspect, check, current and slowdown),
`-- time-probes` (upgrade and resume) or `-- time-rollback` (rollback) to the lab command.
Omit the argument to run all groups in one checkout. Append `-- work` to run process supervision and
the deterministic controls without paired timing measurements.

Pull requests run the package tests and the local file labs. Start the
[Labs](.github/workflows/labs.yml) workflow by hand for every macOS, timing, SSH, container
and guest lab: `gh workflow run labs.yml --ref BRANCH`.
Nothing else runs them. Before merging a change to SSH, boot, service, container, process or
timing behavior, start it once on the final commit and wait for it to pass.
A change to `src/system_undo*.blood` or the boot files needs at least
[boot.yml](.github/workflows/boot.yml), which Labs includes:
`gh workflow run boot.yml --ref BRANCH`. Link the run in the PR.

Run `blood --db .lab/store run -- descendants` to check process cleanup. Timeout, abort and
output overflow must stop the whole fixture group. After a successful exit, the lab contrasts
Blood's `run_bytes` with explicit group cleanup. The CLI lab checks that grandchildren are
gone before the next probe and at command return.

| Change | Check | Expected failure replay |
| --- | --- | --- |
| Process ownership | `blood --db .lab/store run -- work` | Each killed parent leaves a probe that must answer before release |
| Result | `blood --db .lab/store run -- work` | `blood --db .lab/store run -- false` |
| Disk history | `blood --db .lab/store run -- work` | `blood --db .lab/store run -- disk` |
| Same bytes, replaced file | `blood --db .lab/store run -- work` | `blood --db .lab/store run -- replace` |
| Same bytes, same inode | `blood --db .lab/store run -- work` | `blood --db .lab/store run -- rewrite` |
| Probe count | `blood --db .lab/store run -- work` | `blood --db .lab/store run -- extra` |
| Timing | `blood --db .lab/store test` and the full run | `blood --db .lab/store run -- slow` |

Each replay must exit nonzero at its named gate. A setup error or inconclusive timing proves nothing.
The fixture appends two-byte versions to `live`. Each probe appends one byte to `probes`.
The judge reads both histories, checks the directory, and compares file identities and metadata.
It counts version records, probe markers and their payload bytes. These counts exclude judge setup,
reporting and allocations. They cannot count arbitrary system calls. Crash cases exercise supervision at three fixture phases.
For abrupt stops of the archive writer's guest, see the [guest power trial](#guest-power-trial).

## Release

A release starts only by hand, on `main`: `gh workflow run release.yml --ref main`.
[release.yml](.github/workflows/release.yml) takes the version from the commits and publishes
`system` for Linux x86_64 with a checksum and a build attestation. It first runs the PR checks,
the systemd lab and the power-cut lab on that commit. A PR that changes the release files
rehearses the build and publishes nothing.

## Recovery lab

The CLI lab records file and directory interruptions in `resources/crash/resource.json`
under the reported evidence directory. A separate child calls the production resource command
with a filesystem layer that kills the writer at selected operations. The public CLI checks the
result. Work deltas count changed directory and file records between snapshots. They cannot
count every system call or detect all transient changes. `residue_probes` sums the two
reported attempt counts. `launch_trials` checks receipts from staged executables separately.
Each planted launch must produce a receipt even when the command reported zero attempts.
These receipts cannot detect other processes.

The CLI lab covers all six orders of preview, declaration edit and an early interruption.
Each ends with another interruption during publication. The seed selects the order and
fault points. To replay, use the `replay` command in the evidence file. Remove
`.lab/resource-seed` to restore the default seed of 1. The lab covers Unix sockets as
unsupported entries. It does not test device nodes or interruptions inside a system call.

Run `blood --db .lab/store run -- recovery` in a disposable checkout. It stages copies of the
native lab binary in private directories. The writer takes a nonblocking directory lock,
reads the journal and live symlink, then either repairs the interrupted switch or checks
the candidate. Only the fixture runs these commands. Never use an installed executable.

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
The standard Blood `fstat` binding needs the package FFI capability for owner checks.
The package declares no external symbols.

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
