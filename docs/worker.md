# Recover a running worker

Use the [macOS setup](../README.md#try-a-file-and-a-directory). This lab starts a supervisor and a loopback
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

The [recovery policy](../src/service_recovery.blood) also drives a
[catalog reload](../src/catalog_lab.blood). The catalog keeps its region in
memory and answers a separate read request. The lab compares that answer
with the file, saved progress and reload count. It checks a stale response,
failed restoration and an acknowledgement discarded after reload.

```sh
blood --db .lab/store build catalog_process.main -o .lab/catalog-process
blood --db .lab/store run catalog_lab.main
```

On failure, preserve the printed `.lab/catalog-*` directory. A `Starting` or
`Returning` record blocks both generations until an operator reviews it.

Read `interrupt` and `lost` in `.lab/smoke.jsonl`. After the writer dies, disk contains
the new port but the worker still reports `workers=1` on the old port. A new writer
reads the pending change, restarts the worker and loses its reply. The next run must
read `workers=4` on the new port without another restart. The old port must refuse connections.

Run `.lab/worker-lab > .lab/worker.jsonl` for the full set of interruptions, rollback,
failed restoration and drift. Keep the JSON lines and `git rev-parse HEAD` together.
Run `.lab/worker-lab wrong-count` to check the judge. Expect a nonzero exit with
`wrong-count: loaded generation mismatch`. The other controls are `stale`,
`missing-restart` and `false-success`.

The [writer](../src/worker_io.blood) records intent before publishing and records each
restart before requesting it. If a repair fails, it restores the most recently verified
profile, even when that profile is also the repair target.
An unconfirmed restart or rejected change blocks further
activation. Preserve both directories and the evidence. Let the lab owner stop the
supervisor, verify both ports are closed and start a fresh trial. Never signal a saved PID.
The [judge](../src/worker_lab.blood) checks the loaded profile over TCP and counts restart
requests received by the [supervisor](../worker/src/manager.blood). These checks cover
local process death at the named boundaries. They do not establish power-loss durability
or recovery on a remote host.

## Compare reload behavior

After building the three worker binaries above, run the [comparison](../src/compare.blood)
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

The [original](../reference/ansible/original.yml) reloads on file change. It should fail
the interruption trial: look for `retry-interrupt` reporting success while `loaded_a`
still serves the old profile. A setup error provides no evidence. The
[corrected playbook](../reference/ansible/corrected.yml) also checks the running generation.
The [same judge](../src/compare_policy.blood) checks all three arms against the same
twelve cases. `lost` discards the writer’s final answer. `unconfirmed` withholds the
supervisor’s restart acknowledgement. The latter must leave the new profile intact
and block both old and new requests for review.
Read `failures.json` and each `teardown.json` before discarding the checkout.
Expect the original to pass create, update, no-op and lost reply. It misses drift and
interrupted reloads, writes an invalid profile, reports success for `verify` and `skip`,
and lacks the required review stops for `fail`, `restore` and `unconfirmed`.

`launches` counts top-level Setright or Ansible commands. `requests` lists tokens from numbered
supervisor receipts. The judge checks the attempt count, final request and order of
any tokens sampled during execution. `changed_records` counts visible metadata differences
between snapshots. Output sizes cover captured stdout and stderr. These counts omit
internal subprocesses, transient writes and network transport.

## Measure local writer cost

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
fixture setup, judging and teardown. The [runner](../src/cost.blood) checks the recorded
revision, binary hashes, playbooks and version output. Keep the Python environment
unchanged: it does not hash dependencies. The known Ansible DSA deprecation warning
is recorded and accepted during startup.

Each series alternates 30 batches of eight pairs. The [policy](../src/cost_policy.blood)
checks identical inputs in both directions and tests a 4 ms slowdown on Setright.
Ansible sensitivity at 4 ms is untested. Inspect `run.json`, `series.json` and
`report.json`. Treat a failed control or noisy measurement as inconclusive.
These runs exclude remote transport, updates and recovery time.

## Run a published exporter unit

The [runtime trial](../examples/src/exporter_unit.blood) publishes a user
service file with the resource CLI. On disposable hosted Linux it links
the file with `systemctl --user --runtime link`, checks the loaded fragment
and explicitly starts the pinned exporter on loopback. Publishing a new
metric changes the sample from 17 to 23 without replacing the invocation.

The trial checks the link and fragment before stopping the service. It
removes the runtime link, reloads the user manager and checks the port is
closed. A separate run discards the start confirmation to exercise cleanup.
Neither run enables the unit at login. To check file publication only,
build `.lab/setright` and run:

```sh
(cd examples && blood --db ../.lab/example-store build exporter_unit.main -o ../.lab/exporter-unit)
.lab/exporter-unit offline
```

### Roll out the selected binary and repair a live metric

The [rollout trial](../examples/src/exporter_rollout.blood) runs three
commands on disposable hosted Linux. Set `EXPORTER` for all three to the
node_exporter version in the [workflow](../.github/workflows/verify.yml). `select` stages the pinned
exporter and switches `releases/live`. `publish UNIT` writes the metric
and unit file without starting the service. `activate UNIT APPROVAL`
checks the selected bytes, unit, metric and runtime directory before
starting the exporter. The trusted workflow supplies all three approvals
and keeps the staged input stable.

The trial checks the running process against the selected executable and
scrapes `setright_jobs`. It changes the sample from 17 to 31 on disk.
The old file approval must leave 31 intact. A fresh plan restores 17 on
the same invocation. Cleanup stops the unit, removes the runtime link,
checks the listener is closed and removes the fixture.

For just the file and approval checks, build `.lab/setright` and run:

```sh
(cd examples && blood --db ../.lab/example-store build exporter_rollout.main -o ../.lab/exporter-rollout)
.lab/exporter-rollout offline
```

## Schedule a disposable job

The [timer planner](../examples/src/timer_policy.blood) accepts a logical job
and a delay of 1–60 seconds, for example `{"job":"inventory","delay_seconds":1}`.
Only the operator supplies the program name. The [trial](../examples/src/timer_lab.blood)
maps `inventory` to a byte counter and `archive` to a file copier.
The request `{"job":"cycle","delay_seconds":1,"interval_seconds":2}`
asks for a first run after one second and another two seconds after each
completion. The matching operator grant must allow recurrence. The lab
accepts intervals of 2–60 seconds. Omit the interval for a single run.

From a disposable checkout with `.lab/setright` built, verify publication
without contacting a service manager:

```sh
(cd examples && blood --db ../.lab/example-store build count_job.main -o ../.lab/count-job)
(cd examples && blood --db ../.lab/example-store build copy_job.main -o ../.lab/copy-job)
(cd examples && blood --db ../.lab/example-store build cycle_job.main -o ../.lab/cycle-job)
(cd examples && blood --db ../.lab/example-store build timer_lab.main -o ../.lab/timer-lab)
chmod 700 .lab/count-job .lab/copy-job .lab/cycle-job
.lab/timer-lab offline
```

The resource CLI plans and applies each unit file, then repeats the operation.
On hosted Linux, `publish JOB` returns a unit name stem and fingerprint.
The trusted workflow passes that result to `activate JOB APPROVAL` in a
separate process. The fingerprint binds both unit files, their paths, the
program digest, runtime directory and job input. The lab automates approval.
It assumes a trusted checkout, user manager and one writer through job exit.

The trial refuses a previous program fingerprint and changes to either
unit file or input. It checks the timer trigger, manager result and job
receipt. Separate controls change the input after linking, discard start
confirmation before a 30-second timer fires and supply empty input to the
counter to trigger a failure. Cleanup unloads the units and removes their
runtime links.

For `cycle`, the trial checks two manager trigger times and two distinct
receipts. It stops the timer while leaving the job available, waits past
the next interval and checks both receipts again. If the stop confirmation
misses the third deadline, the trial fails as inconclusive. A third receipt
after a confirmed stop fails the cancellation check.

For `survive`, the controller kills itself with `SIGKILL` after starting a
five-second timer. The parent must observe a waiting timer and no receipt
after the child dies. It checks the trigger time and receipt, then tries a
cleanup approval for a different invocation. Both units must remain active
until the parent supplies approval for the observed invocation. The parent
checks that cleanup preserves the receipt. This covers a disposable user
manager in one login session. Login enablement and reboot remain untested.

## Check a transient systemd service

The [systemd lab](../src/unit_lab.blood) requires a disposable GitHub-hosted
Linux runner with a running user manager. It starts a transient user unit with
a 60-second limit. It checks that an unchanged apply keeps the same invocation.
Changing the file alone must leave the old configuration visible through TCP,
even while the manager reports `active`. Only an explicit restart loads the
new configuration. The lab checks both ports and unit removal at teardown.
It does not install a unit or test recovery across a reboot.

The [recovery checks](../src/unit_judge.blood) kill the writer while the
service keeps running. A retry can finish a published change. After durable
verification, it checks the running worker without restarting it. If the
restart has no durable confirmation, both profiles return `unconfirmed`.
Stop for review even when the new worker answers.

In a separate trial, the worker reports the wrong worker count. The writer
dies after recording the failed check. A request for the previous profile
finishes rollback. The record keeps the original failure and both profiles
then return `review`. The trial requires a running unit throughout recovery.

If the restored worker also reports the wrong count, the files can match the
previous profile while the service remains unhealthy. `restore_failed` keeps
the original verification failure and the failed restoration together. Both
profiles stop for review.

If the worker exits before it listens, the restart stays unconfirmed.
Preserve the `Starting` record even if the unit has disappeared.
The lab exercises both a clean exit and a failure. In the failure trial,
`ExecStopPost` checks the manager's exit status for the same invocation.
Neither profile may restart the worker or overwrite the evidence.
