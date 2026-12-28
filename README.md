![Setright: preview and repair machine state.](https://uinaf.dev/og/banner/setright.png)

# Setright

Setright is an experimental [Blood](https://github.com/anomalyco/blood) CLI for operators and coding agents.
It can manage one local file or directory, or switch one executable and recover from an interrupted upgrade.

## Try a file and a directory

From a clean, disposable Apple Silicon checkout, use [Blood 0.0.24](https://github.com/anomalyco/blood/releases/tag/v0.0.24)
on `PATH` and the Apple command line tools. [CI pins the Apple Silicon archive checksum](.github/blood.sha256).
For local resources on Debian 12 x86_64, see the [Linux replay](examples/README.md).

```sh
blood --db .lab/store build agent.main -o .lab/setright &&
  (cd examples && blood --db ../.lab/example-store build -o ../.lab/example) &&
  .lab/example
```

The [example](examples/src/main.blood) creates private roots under `.lab` and runs the CLI you just built.
Both resources go through `check → apply → check → apply`:
`change_required → applied → current → current`. The example changes the port without changing
the file length, discards the apply reply and checks again. It ends with a deliberate type conflict (excerpt):

```text
refused observed=file next=review cause=unsafe_state
worker.conf: 8080 -> 9090; cache/keep unchanged; probes=0
```

Read `result`, `cause` and `next` even on exit 0. **After lost output or `incomplete`, run
`resource check` again.** On `review`, stop and preserve the root. `current` verifies the file
bytes or directory itself, including owner and mode. It says nothing about directory contents
or a running consumer. Apply reads the latest declaration. A check does not bind a later apply.

The example copies literal declarations for a [file](examples/file/desired.json) and
[directory](examples/directory/desired.json) into separate roots. For the edit, a
[Blood renderer](examples/src/render.blood) converts the [profile](examples/profile.json)
to the same file format before any fixture writes. It requires exactly two integers:
`port` (1–65535) and `workers` (1–64). Invalid input stops the run. Keep secrets out of both formats.
Preview the literal with `(cd examples && blood --db ../.lab/example-store run render.main)`.
Use the renderer alone to try other values. The full example expects port 9090 and four workers.
Changing either value makes the full example fail.

Success removes the example roots. After profile validation, the example prints the evidence path.
If a check fails, inspect that directory before discarding the disposable checkout.
To test the checks, run `.lab/example wrong` and `.lab/example rewrite`
separately. Expect nonzero exits with `wrong bytes` and `redundant rewrite`, respectively.
`.lab/example probe` runs a disposable copy of the example as a probe. Expect `wrong bytes`
on `web/receipts`. This counts calls to the staged probe, not arbitrary system calls.
See the [contributor lab](#lab) for the full suite.

## Try a role on two local hosts

The [role example](examples/src/role.blood) uses two disposable directories as hosts.
Each host has its own cache and worker configuration. One [runner](src/batch.blood)
process handles both resources per invocation. From a clean disposable checkout:

```sh
mkdir -p .lab
blood --db .lab/store build batch.main -o .lab/batch
(cd examples && blood --db ../.lab/example-store build role.main -o ../.lab/role)
.lab/role
```

To keep a sandbox, edit [the profile](examples/profile.json) and run:

```sh
HOST=$(.lab/role prepare)
.lab/batch plan "$HOST" data web
```

The example prints a fresh host path on each `prepare`. Inspect the plan, set
`FINGERPRINT` to its `fingerprint` and run:

```sh
.lab/batch apply "$HOST" --plan "$FINGERPRINT" data web
cat "$HOST/web/worker.conf"
.lab/batch plan "$HOST" data web
```

To supply other resources, prepare a private `0700` directory `HOST` relative to the
checkout. Give each resource a separate `0700` child directory called a slot. Put
one `0600` `desired.json` in each slot using the [file or directory format](#try-a-file-and-a-directory).
Use one to eight distinct slot names matching `[a-z][a-z0-9_-]{0,31}`.

Use the same host and slot order for plan and apply.
The runner checks every slot before changing any target. It then checks each slot
again under its resource lock. A stale plan at preflight changes nothing. Later
failure can leave earlier slots applied. `completed` counts verified slots during
apply, including unchanged ones. Steps with `attempted: false` show only preflight
observations. Read `result` and `next` even on exit 0. After lost output, plan again.
On `review`, preserve the host and stop.

Use a single controller and trusted, stable parent directories. Keep declarations
free of secrets. This experiment runs locally, does not start the configured service
and cannot roll back a whole host. The stable CLI remains separate.

## Select hosts from a local inventory

The [inventory example](examples/src/inventory.blood) prepares three private host
directories. The [controller](src/rollout.blood) runs the local role in process.
Try the checks, then keep a fresh sandbox for your own changes:

```sh
mkdir -p .lab
blood --db .lab/store build rollout.main -o .lab/rollout
(cd examples && blood --db ../.lab/example-store build inventory.main -o ../.lab/inventory)
.lab/inventory
ROOT=$(.lab/inventory prepare)
cat "$ROOT/inventory.json"
.lab/rollout plan "$ROOT" group:blue
```

Review the selected hosts, their `data` and `web` declarations and the planned
actions. Set `FINGERPRINT` to the top-level plan fingerprint. Then run:

```sh
.lab/rollout apply "$ROOT" group:blue --plan "$FINGERPRINT"
.lab/rollout plan "$ROOT" all
.lab/rollout plan "$ROOT" host:two
```

`one` and `three` should be current. `two` should still need changes.
Edit a host's `web/desired.json` to try an update. A plan covers the exact
inventory bytes, selector and ordered plans for the selected hosts.
Use one to six hosts in `{"hosts":[{"name":"one","group":"blue"}]}`.
Names and groups follow the [slot rules](#try-a-role-on-two-local-hosts).
Host names must be unique. Each host needs the two slots `data` and `web`.
`missing_declaration` at the inventory root means `inventory.json` is missing.
Keep `inventory.json` private (`0600`, at most
4,096 bytes) inside a `0700` root. Use one controller and stable parents.

Read `result` and `next` even on exit 0. The controller checks all selected
hosts before applying in order. A later refusal leaves completed work in place.
`completed` counts verified hosts. For an attempted host, inspect `batch.steps`
for partial writes. Unattempted hosts show only preflight data. Plan again after
lost output. Stop and preserve the sandbox on `review`. This experiment manages
files and directories only. It uses no network and starts no services.

### Interrupt a rollout

After building `.lab/rollout`, run the [recovery check](examples/src/recovery.blood):

```sh
blood --db .lab/store build rollout_cut.main -o .lab/rollout-cut
(cd examples && blood --db ../.lab/example-store build recovery.main -o ../.lab/rollout-recovery)
.lab/rollout-recovery
```

The [fixture](src/rollout_cut.blood) kills its own controller after creating
the second host's cache. A separate run changes the configuration at the same
point. Both runs must reject the old approval and leave the third host alone
until a fresh plan is approved. This tests process death on a local filesystem.
It gives no power-loss guarantee.

## Distribute a native runner over SSH

The [SSH lab](.github/workflows/verify.yml) runs on a disposable Ubuntu 24.04
runner. It starts [five Linux containers](.github/ssh/Dockerfile) with separate
host keys. All publish SSH only on loopback. The targets need OpenSSH with
SFTP, a shell, coreutils and a compatible Linux runtime. They need no Blood
compiler. Use only disposable targets with a trusted home directory and one writer.

The [experimental controller](src/remote.blood) reads a loopback port from
`.lab/NAME.port`, a pinned host key by alias from `.lab/known_hosts`, and an
ephemeral client identity at `.lab/client`. The lab generates these inputs
and prepares two private slots under `.lab/NAME`. Never supply fleet keys.
Inside that fixture the commands are:

```sh
.lab/remote install one
.lab/remote plan one
.lab/remote apply one --plan "$FINGERPRINT"
```

Each invocation owns one SSH connection and a fresh private control socket.
Plan and apply authenticate separately. A missing socket stops the command.
If the controller dies, inspect any `.lab/mux-*` residue before discarding
the checkout. Never reuse a socket from an earlier invocation.

Install creates `setright` in the `tester` account's home, copies `.lab/batch`
and the two declarations, then compares SHA-256 digests. Use a fresh target for
each install. Plan reads the remote declarations. Inspect them before approving.
Apply binds the alias, port, host key file, runner digest and remote batch plan.
The digest check assumes a trusted target between verification and execution.
Each SSH or SCP call has a 15-second deadline and an 8 KiB limit per stream.
Check the JSON even on exit 0. On `incomplete` or `review`, stop and inspect:
a local timeout cannot confirm that remote work stopped.

The [independent judge](examples/src/ssh_lab.blood) reads files through Docker.
It checks isolation, ownership, permissions, unchanged repeat applies and
refusal of a wrong host key, stale plan, foreign approval or modified runner.
This lab measures neither network latency nor fleet throughput.

## Approve an ordered SSH rollout

The [rollout fixture](examples/src/remote_rollout_lab.blood) installs runners
on three separate targets. It writes `.lab/fleet/inventory.json` with mode
`0600` under a `0700` directory. List one to six hosts. Use `all`, `host:NAME`
or `group:NAME`:

```sh
.lab/remote-rollout plan group:web
.lab/remote-rollout apply group:web --plan "$FINGERPRINT"
```

The [controller](src/remote_rollout.blood) preflights every selected host
before applying any change. Approval covers the exact inventory bytes,
selector and ordered SSH plans. Each host rechecks its plan before writing.
The first failure stops the rollout. Check `completed` and each host's
`attempted` flag. A lost preflight reply can return `incomplete` before any
apply attempt. On `busy`, plan again after the other controller stops.
Earlier changes remain in place. Inspect uncertain outcomes
before planning again. Installation and service restarts need separate commands.

## Recover a supervised worker over SSH

The [service lab](src/service_lab.blood) uses the original two disposable SSH
targets. It keeps a supervisor open through a dedicated SSH session. Closing
its input stops the worker. The [service controller](src/service.blood)
installs into fresh private directories and checks both executables before
each apply. Inside this fixture, `.lab/service apply one 18080 1` explicitly
authorizes configuration and restart. File approvals cannot start a service.

The [TCP witness](worker/src/witness.blood) runs through Docker and reads
the worker's loaded configuration. The lab compares both ports, disk bytes
and numbered restart receipts after each interruption. A retry can finish
publication or restoration. An unconfirmed restart requires review, even
when the port responds. A verified rollback also blocks further changes.
Inspect the evidence before discarding the fixture. This experiment assumes
one writer and a trusted target. It does not manage systemd or launchd.

The separate [systemd lab](src/unit_lab.blood) requires a disposable GitHub-hosted
Linux runner with a running user manager. It starts a transient user unit with
a 60-second limit. It checks that an unchanged apply keeps the same invocation.
Changing the file alone must leave the old configuration visible through TCP,
even while the manager reports `active`. Only an explicit restart loads the
new configuration. The lab checks both ports and unit removal at teardown.
It does not install a unit or test recovery across a reboot.

## Converge a Debian fixture over SSH

The [package lab](examples/src/deb_lab.blood) builds two trusted, script-free
`setright-demo` archives. The [controller](src/deb.blood) copies them to each
fresh disposable target. Run `.lab/deb setup one` once inside the fixture,
then `.lab/deb apply one 1 "$SHA256"` with the digest of `.lab/v1.deb`.
Use version `2` and its digest to upgrade. `.lab/deb remove one` purges it.

The [runner](src/deb_runner.blood) uses unprivileged `dpkg` under `deb/root`
with a separate database. It checks the installed version and literal payload
before reporting success. Stop on `review` and inspect the target. The lab
assumes one writer, a trusted home and the two locally built archives.
Never substitute third-party packages. This fixture does not resolve
dependencies, manage system packages or recover interrupted transactions.

## Compare SSH role behavior

The [comparison](examples/src/parity.blood) runs on one disposable loopback
target after runner installation. Setright plans and applies a role. Ansible
uses pipelining and a persistent SSH connection. Mitogen runs both Ansible
tasks in one session. pyinfra uses one `files.sync` operation.

Docker checks bytes, owner, permissions and identity for creation, repeat
and content repair. The judge rejects stale bytes before each repair.
It counts SSH logins and sessions, then checks a separate Ansible run with
reuse and pipelining disabled. Exclude permission drift from timings:
Setright refuses a public file and the other tools repair it.
These checks measure behavior only. Account for runner transfer, approval
and connection lifetime separately when measuring cost.

### Inspect serial SSH costs

The manual [SSH cost workflow](.github/workflows/ssh-cost.yml) runs two
[diagnostic sweeps](examples/src/ssh_cost.blood) on 20 loopback containers.
It reverses tool order on the second sweep. Each tool runs on one host at a
time, with separate invocations for creation, repeat and repair. Ansible
keeps its SSH connection across these three phases. Setright runs plan and
approved apply for each phase. Its initial runner transfer is a separate
sample. The clock includes controller startup, input preparation inside
each adapter, verbose output and reply checks. Docker inspections run
outside the clock.

The Actions log retains each sample and [totals](examples/src/sweep.blood)
for the first 1, 5 and 20 hosts. These sums exclude work between samples.
They cannot predict parallel rollout time or real network latency. Two
sweeps cannot establish a performance verdict.

Choose `smoke` to check [the paired fixtures](examples/src/series_fixture.blood)
and evidence upload. Choose `full` for [alternating pairs](examples/src/ssh_series.blood).
Each pair runs on one host. The series rotates through 20 hosts. Recovery
starts with the cache intact and the configuration missing. It measures
one convergence attempt from partial state. Startup runs `--version`
without SSH. Mitogen shares the Ansible CLI and has no separate startup job.

Ansible uses a warm connection. Each invocation's setup time and one login
are separate from the role timer. The other tools authenticate inside it.
Setright requires a plan and approved apply. Each rival runs one command.
Download `series.jsonl` and `report.txt` within 14 days. Replay a full job
with its `series.jsonl` under `.lab` in a disposable checkout:

```sh
blood --db .lab/store build ssh_judge.main -o .lab/ssh-judge
.lab/ssh-judge repeat ansible "$(git rev-parse HEAD)"
```

Use the job's phase, rival and revision. The [judge](src/ssh_judge.blood)
checks six series of 30 batches of eight pairs. Each tool has calibration
and identical runs. Only Setright receives the 4 ms slowdown. If a control
fails, the measurement remains inconclusive even when the job succeeds.

## Agent commands

Build with `blood --db .lab/store build agent.main -o .lab/setright`.
Run `.lab/setright --help` for the command contract. To exercise that binary on disposable
fixtures, including lost output after commit, run:

```sh
git rev-parse HEAD > .lab/revision
blood --db .lab/store build resource_crash.main -o .lab/resource-crashes
blood --db .lab/store run resource_plan_lab.main
blood --db .lab/store run -- cli
```

### Files and directories

Create a dedicated `0700` directory relative to the checkout. Use its exact path, such as
`sandbox`, without `./`, a trailing slash, symlinks or an absolute prefix.
Save one declaration as `sandbox/desired.json` with mode `0600`:

```json
{"kind":"file","name":"config.txt","text":"hello\n"}
```

For a directory, use `{"kind":"directory","name":"cache"}`. Run:

```text
.lab/setright resource check sandbox
.lab/setright resource apply sandbox
.lab/setright resource check sandbox
```

`observed` describes the initial target: `missing`, `file` or `directory`.
Check and unchanged apply only read. Apply replaces changed files atomically and verifies
the result from disk. It leaves directory contents alone. See `.lab/setright resource --help`.

These version 1 commands use the latest declaration. Apply now reserves the root `--plan`
and paths starting with `--plan=` so a missing root cannot trigger an unapproved write.
If the change needs approval, use
version 2 for both steps. Run the first command and review the target, action and local
declaration. Replace `FINGERPRINT` with the exact value from that response:

```text
.lab/setright resource plan sandbox
.lab/setright resource apply sandbox --plan FINGERPRINT
```

Plan reads without writing. Its fingerprint binds the root, target identity or absence,
contents, permissions, declaration bytes and action. It detects drift and grants no authority.
Apply checks the binding under lock, even for a no-op. A `stale_plan` refusal changes
nothing. Plan again and get fresh approval before applying. Never fall back to version 1.

Read the single JSON line (8192 bytes maximum). `phase` identifies the last step.
`published` is `no`, `yes` or `unknown`. Publication alone does not confirm verification.
After lost output or `incomplete`, plan again unless `next` says `review`. Stop on
`current` or `review`. Preserve the root for review. Only a successful plan returns a
fingerprint. Keep secrets out of declarations.

Use a trusted root with no other writers. Files must be UTF-8 and `0600`, directories `0700`.
The declaration and target file each have a 65,536-byte limit. Use one direct child name
of 1–128 lowercase ASCII letters, digits, dots, underscores or hyphens. No leading dot.
Setright reserves `desired.json`, `cleanup-review`, `live`, `pending`, `journal` and release names.
It refuses links, files with multiple hard links, unexpected owners, permission mismatches and
type changes. It does not delete resources, preserve extended metadata or run probes.
Use separate roots for resources and executable upgrades.

An interrupted write can leave a private staging file named `.<name>.blood-tmp-<pid>-<number>`.
If a check finds such a name directly under the root, Setright stops for review.
If apply finds one after publication, it returns `incomplete`. Check again before proceeding.
Preserve the root and inspect both the target and staging file before deciding what to keep.
The name alone cannot establish ownership. Never delete files by pattern.

### Executable upgrades

Use only a trusted private `0700` directory relative to the checkout. Stage trusted `0700`
arm64 Mach-O executables named `v` followed by 1–31 digits. Setright hashes the bytes and
runs `--version` with an empty environment, a three-second timeout and a 1024-byte limit per output stream.
The header check does not authenticate the program. The probe must tolerate repeated execution.
Setright stops the probe's process group even after a successful exit. It allows up to
500 ms to confirm the group is gone. Use probes whose children stay in that group.
Processes that start another group or session, or outlive a killed Setright writer, can survive.

| Command | Effect |
| --- | --- |
| `.lab/setright inspect ROOT` | Read the journal and live release. |
| `.lab/setright check ROOT v2` | Preview the change without launching a probe. |
| `.lab/setright apply ROOT v2` | Lock, recheck, then recover or apply. |
| `.lab/setright acknowledge ROOT JOURNAL_SHA256` | Clear a reviewed rejection after archiving the journal. |

Read the single version 1 JSON response (at most 8192 bytes). A successful command transport
can report a refused change. `observed` names the initial live release. `attempts` counts probe
attempts. `cause` describes the last failure without including probe output.
Follow `next`: `help`, `inspect`, `check`, `apply`, `done` or `review`.
For `cleanup_failed`, stop and review the installation and remaining processes. Setright creates
an empty `ROOT/cleanup-review` directory before replying. While that entry exists, inspect, check
and apply return `review` without running probes. Only an operator should remove the empty directory,
after confirming the processes are gone and checking the journal and live link. Then inspect again.
For `cleanup_unrecorded`, stop for the same review. Setright could not save the warning.
Before starting each probe, Setright records its phase in the journal. If the writer dies before
recording the outcome, `probe_unconfirmed` stops further probes even without a cleanup marker.
Treat older `Switching` and `Restoring` records the same way. A conflicting pending link
requires review. Older writers can leave an empty or `Verified` root during preflight.
After uncertain output from an older writer, follow the offline steps below before upgrading.
After missing output or other `incomplete` results, inspect before retrying.
A change may already be live.
If the directory is busy, inspect again when the other command finishes.
For `recovery_required`, repeat the original apply. Another writer may finish recovery first,
so the requested version must still be the one you intend to install.
For `recovered_not_applied`, check the requested version again. For `review`, stop and preserve
the directory. Failed restoration and detached first installs require manual review.

### After a rejected executable

`candidate_rejected` can mean preflight failed. `rolled_back` means the previous executable
passed restoration. Neither permits an automatic retry. Inspect the journal for the rejected
release and cause. A `Declined` or `RolledBack` record blocks all candidates, including changed
bytes, until an operator reviews the failure. A verified identity describes the last successful
probe. It does not establish current health.

After resolving the cause, archive the exact `ROOT/journal` bytes outside the root.
Use `shasum -a 256` on that archive and pass the lowercase digest to `acknowledge`.
The command checks the journal and active identity under lock. It clears only the rejection.
Each rejection has a fresh identifier, so the same failure needs a new acknowledgement.
If Setright cannot generate an identifier, `entropy_unavailable` leaves the probe record
in place. Follow the offline steps below. An unrecorded outcome cannot be reconstructed.
After a lost acknowledgement reply, inspect again. Check the desired version before applying.

For `restore_failed`, preserve both releases and the journal. The reply gives the restoration
cause. The `Failed` record also preserves the original failure when known. Older records
can lack that information. `acknowledge` cannot clear a failed restoration, an unconfirmed
probe or a detached installation.

### Resolve an unconfirmed probe offline

1. Stop callers and writers. Keep the entire original root for review. Do not edit its journal.
2. Confirm that no probe or descendant can still act. A stored PID alone cannot identify
   a process after the writer dies. If you cannot establish this, isolate the environment
   and stop. For a disposable sandbox, preserve the evidence and retire the sandbox.
3. Start with a new private `0700` root. Stage a trusted, independently verified executable
   there as `v1`. Never copy an uncertain `live` link, journal or marker into the new root.
4. Run `check NEW_ROOT v1`, review the result, then `apply NEW_ROOT v1`.
   Require `applied` and a subsequent `inspect NEW_ROOT` reporting `verified` for `v1`.
   Verify the consumer separately before letting callers use the new root.

## Agent journeys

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
> A null reply means the command output was lost. Return only a JSON array of twenty
> action strings in case order, without Markdown or explanation.

Save its unchanged response to `.lab/answers.json`. Run `blood --db .lab/store run -- score`.
Keep both files with the reported evidence directory. A failure leaves the failing fixture
for inspection. Use another disposable checkout to replay. Record the model, harness, host,
revision and any intervention with the results. A changed response requires fresh evaluation.

## Lab

From the checkout root, run `blood --db .lab/store run`.
The judge launches copies of itself as fixtures. It gives them an empty environment.
Each run prints its evidence directory under `.lab`. Keep it until you review the result.
Remove the disposable checkout to discard the store and evidence.

CI runs each timing group on a fresh GitHub-hosted macOS runner to limit sustained load.
Each timing job runs the process and correctness controls first. All three, recovery, CLI and agent replay must pass.
To reproduce one group, append `-- time-local` (startup, inspect, check, current and slowdown),
`-- time-probes` (upgrade and resume) or `-- time-rollback` (rollback) to the lab command.
Omit the argument to run all groups in one checkout.

Run `blood --db .lab/store run -- descendants` to check process cleanup. Timeout, abort and
output overflow must stop the whole fixture group. After a successful exit, the lab contrasts
Blood's `run_bytes` with explicit group cleanup. The CLI lab checks that grandchildren are
gone before the next probe and at command return.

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
Power loss and live machines remain untested.

## Running worker experiment

Use a disposable Apple Silicon checkout. This lab starts a supervisor and a loopback
worker on unprivileged, temporary ports. It never installs a service. The writer uses
ordinary resource convergence under a single controller. It does not accept operator
approval or manage arbitrary processes.

```sh
mkdir -p .lab
(cd worker && blood --db ../.lab/fixture-store build -o ../.lab/worker)
blood --db .lab/store build worker_writer.main -o .lab/worker-writer
blood --db .lab/store build worker_lab.main -o .lab/worker-lab
.lab/worker-lab smoke > .lab/smoke.jsonl
```

Read `interrupt` and `lost` in `.lab/smoke.jsonl`. After the writer dies, disk contains
the new port but the old port still serves one worker. A new writer reads the pending
change, restarts the worker and loses its reply. The next run must find four workers
at the new port without another restart. The old port must refuse connections.

Run `.lab/worker-lab > .lab/worker.jsonl` for all 24 interruption points, rollback,
failed restoration and drift. Keep the JSON lines and `git rev-parse HEAD` together.
Run `.lab/worker-lab wrong-count` to check the judge. Expect a nonzero exit with
`wrong-count: loaded generation mismatch`. The other controls are `stale`,
`missing-restart` and `false-success`.

The [writer](src/worker_io.blood) records intent before publishing and records each
restart before requesting it. If a repair fails, it restores the most recently verified
profile, even when that profile is also the repair target.
An unconfirmed restart or rejected change blocks further
activation. Preserve both directories and the evidence. Let the lab owner stop the
supervisor, verify both ports are closed and start a fresh trial. Never signal a saved PID.
The [judge](src/worker_lab.blood) checks the loaded profile over TCP and counts restart
requests received by the [supervisor](worker/src/manager.blood). These checks cover
local process death at the named boundaries. They do not establish power-loss durability
or recovery on a remote host.

### Compare reload behavior

After building the three worker binaries above, run the [comparison](src/compare.blood)
from the disposable checkout. CI runs the Setright arm. The two local reference arms
require an absolute path to `ansible-playbook` (tested with Ansible 15.1.0).

```sh
git rev-parse HEAD > .lab/revision
blood --version > .lab/environment.txt 2>&1
sw_vers >> .lab/environment.txt
blood --db .lab/store build compare.main -o .lab/compare
.lab/compare setright - > .lab/setright.jsonl
.lab/compare corrected "$ANSIBLE_PLAYBOOK" > .lab/corrected.jsonl
.lab/compare original "$ANSIBLE_PLAYBOOK" > .lab/original.jsonl
```

Use the runner. It creates private roots, starts the supervisor, clears the inherited
environment and selects only `localhost` with a local connection. Never supply a real
inventory or service. Keep `.lab/compare-*/` with the JSON lines and revision.
Append a case name such as `interrupt` to replay one trial.
The Ansible arms end the play after publication so Ansible can reap its own workers.
Setright kills the writer at that boundary. This tests recovery from the same file and
live state. It does not test killing the Ansible controller. Each trial has one writer.
The playbooks do not request a writer lock or explicit durable sync.

The [original](reference/ansible/original.yml) reloads on file change. It should fail
the interruption trial: look for `retry-interrupt` reporting success while `loaded_a`
still serves the old profile. A setup error provides no evidence. The
[corrected playbook](reference/ansible/corrected.yml) also checks the running generation.
The [same judge](src/compare_policy.blood) checks all three arms against the same
twelve cases. `lost` discards the writer’s final answer. `unconfirmed` withholds the
supervisor’s restart acknowledgement. The latter must leave the new profile intact
and block both old and new requests for review.
Read `failures.json` and each `teardown.json` before discarding the checkout.
Expect the original to pass create, update, no-op and lost reply. It misses drift and
interrupted reloads, writes an invalid profile, reports success for `verify` and `skip`,
and lacks the required review stops for `fail`, `restore` and `unconfirmed`.

`launches` counts top-level writer commands. `requests` lists tokens from numbered
supervisor receipts. The judge checks the attempt count, final request and order of
any tokens sampled during execution. `changed_records` counts visible metadata differences
between snapshots. Output sizes cover captured stdout and stderr. These counts omit
internal subprocesses, transient writes and network transport.

### Measure local writer cost

Run on a quiet Mac. Use the same binaries and checkout for all stages. Save the
two passing evidence paths above as `CORRECTED_DIR` and `SETRIGHT_DIR`. Each must
contain all twelve cases. Retain failed and noisy trials. The original handler cannot
enter the timing comparison.

```sh
blood --db .lab/store build cost.main -o .lab/cost
.lab/cost controls noop "$ANSIBLE_PLAYBOOK" "$CORRECTED_DIR" "$SETRIGHT_DIR"
# Set CONTROLS_DIR to the path printed after all controls pass.
.lab/cost measure noop "$ANSIBLE_PLAYBOOK" "$CORRECTED_DIR" "$SETRIGHT_DIR" "$CONTROLS_DIR"
```

Repeat both commands for `startup` (only `--version`) and `create` (fresh service).
`noop` runs a new writer against a warm service. Start measurement immediately after
controls. The timer includes process launch, execution and output capture. It excludes
fixture setup, judging and teardown. The [runner](src/cost.blood) checks the recorded
revision, binary hashes, playbooks and version output. Keep the Python environment
unchanged: it does not hash dependencies. The known Ansible DSA deprecation warning
is recorded and accepted during startup.

Each series alternates 30 batches of eight pairs. The [policy](src/cost_policy.blood)
checks identical inputs in both directions and tests a 4 ms slowdown on Setright.
Ansible sensitivity at 4 ms is untested. Inspect `run.json`, `series.json` and
`report.json`. Treat a failed control or noisy measurement as inconclusive.
These runs exclude remote transport, updates and recovery time.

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

## Synthetic timing controls

Use a quiet machine. Each sample includes native startup. The judge checks the result,
work and final directory before comparing times. Each of 30 pairs compares two means
over eight runs per side. Order alternates within each batch and the starting side
alternates between batches. JSON retains all 240 raw pairs in order as `samples`.
The reported median, p95 and loss count describe the 30 batch pairs.
If p95 exceeds three times the median on either side, for raw runs or batch means,
the result is inconclusive.
The median absolute gap between paired identical runs sets the margin for a fresh identical series
and the planted 4 ms of busy work. Subtract the baseline from the candidate within each pair.
A regression needs the median of those differences above the margin and at least 24 losses.
See [the timing policy](src/timing.blood) for noise limits and [the recorded inspect replay](src/timing_tests.blood).
Keep all JSON samples (nanoseconds) together with `git rev-parse HEAD`, `blood --version`
and `sw_vers`. The first invocation does not imply a cold OS cache.

## Contributing

Run `blood --db .lab/store check`, `blood --db .lab/store lint` and the checks above.
For the separate example package, run `blood --db ../.lab/example-store check` from `examples/`,
then repeat with `lint` and `test`.
Include the failing case, the replay command and the result in your pull request.

Released under the [MIT license](LICENSE).
