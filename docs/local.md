# Local rollout experiments

Use the [macOS setup](../README.md#try-a-file-and-a-directory). Run commands from
the checkout root. Each simulated host is a private directory.

The [renderer](../examples/src/render.blood) reads a [profile](../examples/profile.json)
with two integers: `port` (1–65535) and `workers` (1–64). Use a regular UTF-8
file of at most 4096 bytes, including whitespace. The renderer rejects symlinks,
hard links and files that change during the read. Preview the file declaration
with `(cd examples && blood --db ../.lab/example-store run render.main)`.
The quickstart expects port 9090 and four workers. Use the sandbox below to try other values.

## Render monitoring targets

The [monitoring template](../examples/src/monitoring.blood) turns one to six
`MonitorHost` values into a declaration for `targets.json`. Each enabled host
contributes one Prometheus file discovery group, in input order:

```json
[{"targets":["127.0.0.1:9100"],"labels":{"instance":"one","group":"web"}}]
```

Host and group names follow the [slot rules](#try-a-role-on-two-local-hosts).
Give each host a unique name and loopback port (1–65535). Disabled hosts still
reserve their names and ports. Disable all hosts to publish `[]`. Empty input
is an error. The worker and monitoring templates both check the 65,536-byte
declaration limit after JSON escaping.

If you already have a `WorkerInventory`, use
[`render_discovery`](../examples/src/discovery.blood) to produce the worker
roles, selection and monitoring declaration from the same membership.
Pass `MonitorDefaults { port: 9100, enabled: true }` and set `monitor` on
groups or hosts. A host can override the exporter port and still inherit
its group's enabled flag. Each loopback exporter reserves a unique port
outside the inventory's worker ports, even when disabled. Ordinary worker
rendering ignores monitoring settings. `prepare_discovery` writes only
the discovery declaration and returns the worker roles in memory.

Run the [file check](../examples/src/monitoring_lab.blood) in a disposable checkout:

```sh
blood --db .lab/store build agent.main -o .lab/setright
(cd examples && blood --db ../.lab/example-store build monitoring_lab.main -o ../.lab/monitoring-lab)
.lab/monitoring-lab
```

The check discards an apply reply and verifies the targets on disk. It runs
without a monitoring service, network scrape or reload.

To check which endpoints receive requests, keep `.lab/setright` and run:

```sh
(cd worker && blood --db ../.lab/fixture-store build metrics.main -o ../.lab/metrics)
(cd examples && blood --db ../.lab/example-store build scrape_lab.main -o ../.lab/scrape-lab)
.lab/scrape-lab
```

The [scrape check](../examples/src/scrape_lab.blood) starts two loopback HTTP
fixtures. It verifies the complete `targets.json` before each round and checks
each sample against the expected host. After a group move and a lost apply
reply, only `one` receives another request. Disabling both leaves the counts
at two and one. This exercise uses no Prometheus or node_exporter installation.

The [Linux textfile trial](../examples/src/textfile_lab.blood) runs a pinned
copy of node_exporter from the disposable checkout. Only the textfile collector
is enabled. The CLI publishes `jobs.prom` and the lab reads the sample from
the loopback HTTP endpoint. After a discarded reply it checks disk and HTTP
separately. A malformed file can pass file verification while the collector
reports `node_textfile_scrape_error 1`. The trial repairs the file, checks
the new sample and confirms the listener closed.

The [switch trial](../examples/src/exporter_switch.blood) stages two pinned
node_exporter releases in a separate private root. It activates the older
one, discards the apply reply for the newer one, inspects the result and
switches back. Each time, the lab checks the link, binary bytes and version,
then starts a fresh process through `live` and scrapes the sample.
Switching the link leaves any already running process alone.

## Try a role on two local hosts

The [role example](../examples/src/role.blood) uses two disposable directories as hosts.
Each host has its own cache and worker configuration. One [runner](../src/batch.blood)
process handles both resources per invocation. From a clean disposable checkout:

```sh
mkdir -p .lab
blood --db .lab/store build batch.main -o .lab/batch
(cd examples && blood --db ../.lab/example-store build role.main -o ../.lab/role)
.lab/role
```

To keep a sandbox, edit [the profile](../examples/profile.json) and run:

```sh
SANDBOX=$(.lab/role prepare)
.lab/batch plan "$SANDBOX" data web
```

The example prints a fresh host path on each `prepare`. Inspect the plan, set
`FINGERPRINT` to its `fingerprint` and run:

```sh
.lab/batch apply "$SANDBOX" --plan "$FINGERPRINT" data web
cat "$SANDBOX/web/worker.conf"
.lab/batch plan "$SANDBOX" data web
```

To supply other resources, prepare a private `0700` directory relative to the
checkout. Give each resource a separate `0700` child directory called a slot. Put
one `0600` `desired.json` in each slot using the [file or directory format](cli.md#files-and-directories).
Use one to eight distinct slot names matching `[a-z][a-z0-9_-]{0,31}`.

Use the same host and slot order for plan and apply.
The runner checks every slot before changing any target. It then checks each slot
again under its resource lock. A stale plan at preflight changes nothing. Later
failure can leave earlier slots applied. `completed` counts verified slots during
apply, including unchanged ones. Steps with `attempted: false` show only preflight
observations. Read `result` and `next` even on exit 0. After lost output, plan again.
On `review`, preserve the host and stop.

If a [directory sync](cli.md#confirm-a-directory-after-interruption) fails, the
batch stops before counting that slot. A fresh plan can see the directory.
With fresh approval, apply syncs its parent again before continuing to later slots.

Use a single controller and trusted, stable parent directories. Keep declarations
free of secrets. This experiment runs locally, does not start the configured service
and cannot roll back a whole host.

## Publish files into one directory

Use `batch --into` when an application reads several files from the same
directory. The operator selects an existing `0700` directory outside the
declaration tree. Use separate, checkout-relative paths with trusted parents
and one writer. Try it with fresh directories in a disposable checkout:

```sh
blood --db .lab/store build batch.main -o .lab/batch
mkdir -m 700 settings settings/ui settings/output application
(umask 077
 printf '%s\n' '{"kind":"file","name":"ui.ini","text":"theme=dark\n"}' > settings/ui/desired.json
 printf '%s\n' '{"kind":"file","name":"print.ini","text":"paper=a4\n","mode":"0400"}' > settings/output/desired.json)
.lab/batch plan settings --into application ui output
```

Review the destination, both declarations and the ordered `steps`. If the
plan says `change_required` and you approve it, set `FINGERPRINT` to the
returned fingerprint and run:

```sh
.lab/batch apply settings --plan "$FINGERPRINT" --into application ui output
.lab/batch plan settings --into application ui output
```

Expect `application/ui.ini` and `application/print.ini` alongside any
unmanaged files. The declarations stay in `settings`. Use distinct direct
filenames and [private modes](cli.md#private-file-modes). The same
[resource limits](cli.md#resource-limits) apply. Existing subdirectories
named `pending`, `live` or `journal` can stay. Files or links at those names,
any `cleanup-review` entry and temporary publication residue block the batch
for review. Preserve them for inspection.

After a lost reply, run the plan again. `current` means the files match.
If only one file changed, review a fresh plan before publishing it. The
batch preflights every slot, then verifies each file separately. A failure
after the first publication may leave that file in place. Stop on `review`.
This local command does not reload an application.
To publish to several hosts, use [`rollout --into`](#publish-several-files-into-each-hosts-application-directory).

## Order a worker and its monitoring file

The [combined example](../examples/src/monitored.blood) declares discovery
first. It depends on the worker configuration, which depends on the cache.
`prepare_monitored` renders both roles before creating the host and returns
`data`, `web`, `discovery` in that order. Pass those slots to both `batch plan`
and `batch apply`. Changing their order invalidates approval.

The [scheduler](../examples/src/order.blood) takes one to eight distinct slots.
Each step picks the first declared slot whose prerequisites have all been
scheduled. Duplicate, missing or cyclic dependencies fail before preparation.
The batch checks all slots before applying any and stops on the first failure.
It leaves earlier changes in place. These dependencies order file operations
only. They don't start a worker or verify a scrape.

With `.lab/batch` built, run the [combined check](../examples/src/dependency_lab.blood):

```sh
(cd examples && blood --db ../.lab/example-store build dependency_lab.main -o ../.lab/dependency-lab)
.lab/dependency-lab
```

## Build in a disposable developer workspace

The [workspace trial](../examples/src/workspace_lab.blood) uses the same
scheduler and `.lab/batch` to create a private compiler store, output directory
and read-only source file. The project supplies its own package manifest.
CI stages the [pinned Blood release](../.github/blood.sha256) under `.lab/compiler` on macOS arm64
and Linux x86_64. With that compiler and `.lab/batch` in place, run:

```sh
(cd examples && blood --db ../.lab/example-store build workspace_lab.main -o ../.lab/workspace-lab)
.lab/workspace-lab
```

The trial runs the compiled program, repeats the batch with populated
directories, then builds a program that prints the wrong answer. Repairing
the source leaves the existing executable alone. A separate rebuild restores
the expected output. The [Debian 12 image](../.github/workspace/Dockerfile)
provides Clang and LLD 16. CI runs the same trial as an unprivileged user
with networking disabled and only `.lab` writable in the checkout.
This covers project setup with a staged compiler.
The separate account trial below starts without those tools installed.

### Provision a compiler per project

The [toolchain trial](../examples/src/toolchain_lab.blood) uses the same
disposable checkout and `.lab/batch`. Keep the [pinned Blood archive](../.github/blood.sha256)
at `.lab/compiler.tar.gz`. Only use the official macOS arm64 or Linux
x86_64 archive. The lab reads its digest from that checksum file once at startup. Build the trial:

```sh
(cd examples && blood --db ../.lab/example-store build toolchain_lab.main -o ../.lab/toolchain-lab)
```

On macOS, run `.lab/toolchain-lab`. On Debian, the operator supplies a
trusted absolute LLVM binary directory and the expected Clang and LLD
major versions. For the [offline Debian trial](../.github/workflows/workspace.yml):

```sh
.lab/toolchain-lab /usr/lib/llvm-16/bin 16 16
```

The lab runs `clang --version` and `ld.lld --version` from that directory
before creating either project. It checks the first line of each Debian
banner. It also tries a missing tool and a wrong major for each prerequisite
and checks that the project directory stays empty. Keep the tools and
directory stable throughout the run. The operator is responsible for the
origin of those binaries.

Each Debian build (north, south and the cold north rebuild) gets a fresh
directory of [Blood forwarders](../examples/src/toolchain_probe.blood) ahead
of `/usr/bin:/bin` on `PATH`. The build sets `BLOOD_CC` to the absolute
Clang forwarder so a newer system Clang cannot take precedence.
The forwarders pass the original arguments to the
operator's `clang` and `ld.lld`. Each build must leave a separate receipt
for each tool after a successful call with a nonempty regular output file.
Version queries and dry runs don't count. The staged workspace trial keeps
its original search path.

Each project gets `tools/blood`, a workspace and a private build
home. The lab checks the archive digest before extraction and binds approval
to the project, tools directory, release and observed compiler bytes.
It builds distinct programs, replaces one compiler with incorrect bytes
and refuses the old approval. Fresh approval repairs that executable.
Changes to supporting files require review. Keep the archive stable and
use one writer. This trial leaves the system compiler and login account
alone.

### Approve the Debian prerequisites

The [workspace workflow](../.github/workflows/workspace.yml) downloads
`clang-16`, `lld-16`, `libc6-dev` and their dependencies from Debian's
configured repositories. Only image preparation needs the network. The
builder image installs the cached packages to compile the lab binaries.
The target starts from the earlier `staged` image with the packages still
in the APT cache. It has no network or host mounts.

The [operator fixture](../examples/src/devbox_lab.blood) runs inside that
disposable target. The trusted workflow passes the full Docker ID returned
by `docker run` to each invocation on that container. `plan` binds that ID,
the package database, simulated transaction and cached archives to a
fingerprint. The workflow first presents the fingerprint of another container
with the same hostname and requires refusal and an unchanged plan. It then supplies
the target's own fingerprint to `install`. A separate `verify` checks
the installed packages, header and both tool banners before user setup.

This trial trusts the distribution packages and their maintainer scripts.
The workflow supplies approval for one fixed transaction with one writer.
It does not grant the project users permission to install packages.
On interruption, inspect the saved package logs and database evidence.
Discard the container instead of retrying an uncertain installation.

### Two Linux accounts

The [account trial](../examples/src/account_lab.blood) runs in a separate
Debian container with networking disabled. The workflow creates two users
with private homes. Each user extracts the pinned compiler, builds a different
program and checks that it can read its source and create a file in its output
directory. The same operations on the other project must return permission
denied. A missing path fails the trial.

For each project in turn, the lab replaces the program with a copy of the
batch CLI. It removes that copy before rebuilding from a cold store and
checking the new program's output. The other user checks its own workspace
before and after each repair. The workflow removes both users and homes
before discarding the container. The operating system enforces the boundary.

## Deploy four services inside a fresh Debian guest

Run this trial only through [Debian workspace](../.github/workflows/workspace.yml)
on a GitHub-hosted KVM runner. Never run the helper on your workstation.
The [image](../.github/deploy/Dockerfile) stages four locally built, script-free
archives and their digests. The guest boots without a network adapter or host
mounts. It has its own package database and system manager.

The [coordinator](../examples/src/deploy_lab.blood) runs the same `deploy-plan`
as `srguest` for the [color service](../.github/deploy/demo.json),
`srqueue` for the [queue](../.github/deploy/queue.json), `srstatus` for
the [status service](../.github/deploy/status.json) and `srparcel` for
the [parcel service](../.github/deploy/parcel.json). Each operator grant
maps a logical slot to a package, account and allowed configuration lines.
Each line must have a distinct expected live response. The queue answers a
four-job admission request using its loaded worker count.

The status service reads `/etc/sr-status/settings.ini` only at startup.
The operator prepares its root-owned directory. A separate [probe](../examples/src/deploy_probe.blood)
reads a bounded reply on guest loopback port 18731 and checks the reported
PID against systemd. The service takes no arguments. Its grant requires
a restart when the loaded mode changes. Review that interruption before
approving activation. The color and queue services use `read` and reload in place.

The [parcel service](../examples/src/deploy_parcel.blood) reads
`/etc/sr-parcel/settings.ini` at startup. Like the status service, it needs
a restart to pick up a new value. Its built-in `read` asks the running
process for the price of three units. The witness also requests a five-unit
quote that isn't listed in the grant. Both prices must reflect the loaded
rate even when the file already contains the next rate.

Only the coordinator invokes `deploy-helper` as root. It approves
`publish` and `activate` separately. The helper locks the operator directory,
rechecks the plan and records intent before writing. A leftover `pending`
file means stop for review on that slot. Never retry an uncertain operation blindly.

| Request | Independent observation |
| --- | --- |
| Swap the color and queue installation approvals | Neither package, unit nor configuration appears |
| Publish blue, then activate | Package version 1, root-owned `0644` configuration and unit, service running as UID 1500 and serving blue |
| Deploy the queue with two workers | UID 1501 admits two jobs and leaves two waiting. The color service stays unchanged |
| Publish green | File reads green, process still serves blue, stale approval refused |
| Activate green and lose the reply | Fresh plans report current. Files, PID and invocation stay unchanged during inspection |
| Apply the earlier queue plan for five workers and approve reload | All four jobs fit. The color service stays unchanged |
| Publish maintenance mode, then approve restart | Status stays ready until restart. A new PID serves `draining`. The probe rejects the old PID. Both peers stay unchanged |
| Publish red and approve reload | The service acknowledges reload but still serves green. Recovery stops for review. The queue remains current |
| Review the failure and approve `repair demo green` | The helper restores green on disk. The same process still serves green, the reload count stays at two and both peers stay unchanged |
| Publish blue and approve reload, then publish red and approve reload | The same process now serves blue. It acknowledges red again but keeps serving blue |
| Approve `repair demo blue` | The green approval is stale. The trial kills the helper after it records the blue repair intent. The file is still red |
| Plan `repair demo blue` again and approve `resume` | The trial kills the helper just after replacing red with blue. The original approval cannot resume the repair |
| Plan `repair demo blue` again and approve `finalize` | The helper archives the pending record without rewriting blue. Both histories survive, with four reloads in total |
| Install the parcel service, then approve start | The installation approval cannot start the service. After start, UID 1503 quotes 21 and 35 cents at rate 7 |
| Publish `rate=11` | The old process still quotes 21 and 35. Neither the status restart approval nor the parcel publication approval can restart it |
| Approve the parcel restart | A new PID and invocation quote 33 and 55 cents. Replaying the restart approval is stale. Fresh plans report current and the three peers stay unchanged |

Only the color grant permits repair. After a completed reload the helper
records `failed-reload` only if the full observation stayed unchanged.
The planner checks that record, the pending reload approval and the current
process before offering `restore`. Approve its own fingerprint separately.
The helper records `repair-intent`, replaces the configuration and checks
the files and live service before archiving `pending` as `repaired-reload`.
It sends no service command. Each of the three record names ends with the
failed reload's fingerprint. The planner reads that key from `pending` and
checks the original approval against the recorded failure.

After an interruption, request the same `repair` plan again. An intact
intent must match the original repair plan. If the failed configuration
and process still match, `resume` authorizes the file replacement. If the
file already matches the served value and the same process is running,
`finalize` authorizes only the archive step. Each requires its own fresh
approval. A partial staging file, missing failure record, malformed intent
or conflicting archive requires review. Preserve the evidence. The
[interruption trial](../examples/src/deploy_repair_cut.blood) covers helper
death while the guest stays up. It does not test power loss.

An existing record for that key blocks another reload. Older records
without a fingerprint still require review before any new change.

Inspect the `deploy-debian12` artifact for the coordinator transcript
(`guest.log`), separate boot console (`serial.log`), package log,
configurations, units and both sets of repair records. After shutdown the
workflow compares the planner and helper on disk with the original builds.
The [witness](../examples/src/deploy_witness.blood)
checks the process executable and requests its in-memory value. The guest
disk is discarded after evidence collection. This one-writer example
assumes stable, disjoint operator inputs. All packages follow the same
version and executable naming conventions. The helper does not resolve dependencies, run package
scripts or recover interrupted system package operations.

## Request a target-local input

The [reference lab](../src/reference_lab.blood) uses synthetic values only.
The project supplies `project/request.json`:

```json
{"service":"queue","reference":"primary"}
```

Each trusted target program supplies its own service name to `service_input`.
Never derive that argument from the project request. The target operator
maps each pair to a local slot in `.operator/grants.json`:

```json
{"grants":[
  {"service":"queue","reference":"primary","slot":"dispatch"},
  {"service":"report","reference":"primary","slot":"ledger"}
]}
```

The [policy](../src/reference_policy.blood) rejects the entire mapping if a
pair repeats or any entry is invalid. Use 1–16 grants. Multiple pairs may
share a slot only through explicit grants. Names are 1–32 ASCII characters.
Start with a lowercase letter and use lowercase letters, digits or hyphens.
The target reads only the granted `.operator/values/SLOT`.
Use owner-only directories (`0700`) and single-link files (`0600`). Limits
are 1,024 bytes for the request, 8,192 for the mapping and 4,096 for the value.

```sh
blood --db .lab/store build queue_target.main -o .lab/queue-target
blood --db .lab/store build report_target.main -o .lab/report-target
blood --db .lab/store run reference_lab.main
```

The [target fixtures](../src/reference_target.blood) generate and rotate
their own inputs. The queue checks opaque bytes. The report service reads a
structured profile. The controller checks a fixed result and an unchanged
request. Both programs reject requests naming the other service. The queue
also requests `backup` in a separate trial. Remapping `primary` changes the
consumed value while both files remain available. The trial has no approval
step. It deletes synthetic values even on failure and never archives them.

Use a disposable checkout with a trusted working directory and one writer.
The processes share a user ID. This tests the data passed between them;
it provides no isolation from another process with that user's permissions.
Never stage real credentials here.

## Test an operator-owned file in a disposable container

The [helper trial](../src/helper_lab.blood) uses a disposable Linux container
with networking disabled, a read-only image and a private `/trial` tmpfs.
Only the trusted lab driver has Docker access. It reads a public request as
`tester`, then separately invokes the [helper](../src/helper.blood) as the
container's root user. The helper has no Linux capabilities and runs only
for the duration of a plan or an approved apply. Never install it on a host.

The [display fixture](../.github/helper/theme.json) requests `theme`.
An [archive program](../src/retention_request.blood) requests
[`retention`](../.github/helper/retention.json) for a nonempty list of
record ages. Empty and malformed lists produce no request.
Neither supplies paths, contents or commands. The operator owns `grants.json`
and a private directory per slot. Each grant fixes the slot, filename and
SHA-256 of the allowed file contents. The helper accepts only a regular
file declaration with the default private mode.

The operator's approval binds the logical destination and grant table to
the resource plan. The resource engine rechecks the declaration and prior
state under the slot lock. Keep operator files stable and use one writer.
The fingerprint detects drift. Authority comes from separate operator
invocation and filesystem permissions. The lab automates this decision for
synthetic inputs and checks the files independently through Docker.

The [operator report](../src/retention_report.blood) reads the published
interval and lists the zero-based positions of records at least that old.
For ages `[13,14,29,30,0,31]`, a 14-day interval selects `[1,2,3,5]`.
Changing the grant and declaration leaves that result intact until the
operator approves and applies a new plan. At 30 days the same report
selects `[3,5]`. The project request stays the same. The trial deletes
no records.

## Change the worker declaration

Both revision commands require a slot after the host directory. The worker
example uses `web`. Supply your own slot name for a different project.
Discard earlier revision approvals and plan again. Approval binds the slot
name and directory identity as well as the original and requested bytes.

Keep the sandbox above. Edit [the profile](../examples/profile.json), then
render and inspect the replacement:

```sh
(cd examples && blood --db ../.lab/example-store run render.main) > .lab/next.json
cat .lab/next.json
.lab/batch revision-plan "$SANDBOX" web < .lab/next.json
```

Review the result and set `REVISION` to its fingerprint. Supply the same bytes
to replace only `web/desired.json`:

```sh
.lab/batch revision-apply "$SANDBOX" web --plan "$REVISION" < .lab/next.json
.lab/batch plan "$SANDBOX" data web
```

The [revision command](../src/revision.blood) accepts one UTF-8 file declaration
up to 65,536 bytes. The file name must match the existing declaration. It keeps
the live file unchanged. Applying the new configuration needs separate approval
of the batch plan. After lost output, repeat `revision-plan`. On `review`, stop
and preserve the sandbox.

## Select hosts from a local inventory

The project supplies `inventory.json`. List the hosts in rollout order and
the resource slots in the order each selected host should apply them:

```json
{"hosts":[{"name":"east","group":"archive"}],"slots":["spool","retention","index"]}
```

Each slot reads `ROOT/HOST/SLOT/desired.json`. Use one to eight distinct
slot names and one to six hosts. Select at most 18 host-slot pairs per
request so the full progress report fits in 8192 bytes. Use a narrower
selector for larger inventories. `--limit` controls changes after preflight.

**Migration:** local inventories that contain only `hosts` now fail before
any host is opened. For the worker example, add `"slots":["data","web"]`
beside `hosts` and plan again. Changing slot order invalidates approval.
SSH resource rollouts use this same shape. Service inventories remain host-only.

The [inventory example](../examples/src/inventory.blood) prepares three private host
directories. The [controller](../src/rollout.blood) runs the local role in process.
The example resolves each field in [Blood](../examples/src/render.blood) before
writing any declarations. Host settings override group settings. Unset fields
inherit the group value or the default. Invalid values stop preparation even
when an override would hide them.

The defaults are port `8080` and two workers. Group `blue` sets four workers.
Host `one` overrides that count with two. Host `three` overrides the port with
`9090` and inherits four workers. Host `two` uses the defaults in group `green`.
Edit `inventory_spec` in the [inventory example](../examples/src/inventory.blood).
For example, change the group on `three` to `green`. Rebuild and prepare a new
sandbox. `three` now belongs to `green` and inherits two workers at port `9090`.
Editing the inventory changes selection or execution order without regenerating declarations.
The automated checks expect the original values.

To reuse the [worker renderer](../examples/src/worker_inventory.blood), pass a
`WorkerInventory` to `render_inventory` for an in-memory preview or to
`prepare_workers` with a fresh disposable root. Supply one to six named groups
and one to six hosts. Each host names one group. Names start with a lowercase
ASCII letter and allow lowercase letters, digits, `-` and `_` up to 32 bytes.
The renderer checks every group, even unused ones, before creating any files.
The selection and declarations follow host order.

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
Names and groups follow the [slot rules](#try-a-role-on-two-local-hosts).
Host names must be unique. Each selected host needs all the declared slots.
`missing_declaration` at the inventory root means `inventory.json` is missing.
Keep `inventory.json` private (`0600`, at most
4,096 bytes) inside a `0700` root. Use one controller and stable parents.
Before returning a plan and before each host in an apply, the controller
checks that the root still matches the locked directory and the inventory
bytes still match the preview. An inventory edit requires a fresh plan.
If the root was replaced, stop for review.

Read `result` and `next` even on exit 0. The controller checks all selected
hosts before applying in order. A later refusal leaves completed work in place.
`completed` counts verified hosts. For an attempted host, inspect `batch.steps`
for partial writes. Unattempted hosts show only preflight data. Plan again after
lost output. Stop and preserve the sandbox on `review`. This experiment manages
files, directories and [relative symlinks](cli.md#relative-links). It uses no
network and starts no services.

### Run two projects with the same controller

The [gallery and queue](../examples/src/project_inputs.blood) each call
their host `one`. The gallery manages a thumbnail directory and display
settings. The queue manages worker settings and a JSON limit. Each has
its own inventory root and ordered slots.

```sh
blood --db .lab/store build rollout.main -o .lab/rollout
(cd examples && blood --db ../.lab/example-store build project_rollout.main -o ../.lab/project-rollout)
.lab/project-rollout
```

The [trial](../examples/src/project_rollout.blood) swaps approvals before
deployment. Both attempts must stop without writing. After deployment it
changes the gallery column count, checks that the old approval fails and
repairs the file with a fresh plan. The queue's approval must still work.
The [disk check](../examples/src/project_disk.blood) compares file identities,
metadata and content hashes. Replacing a queue file with identical bytes
must change the snapshot. Failed trials keep their printed evidence directory.

The [project settings](../examples/src/project_settings.blood) validate
proposals before writing `desired.json`. The gallery accepts 1–8 columns.
The queue reads its installed `limits.json` and accepts a worker count
between 1 and `max`, where `max` must be an integer from 1 to 64. The
initial limit is 12. These rules belong to the callers. The
rollout binary only sees the resulting declarations.

The trial rejects 9 columns and 13 workers, checking both projects for
writes after each refusal. It then checks each correction separately:
5 columns and 6 workers. The previous approval must fail while the live
file still has its original contents. Only a fresh plan can publish the
correction. Both projects must remain unchanged on repeat.

The queue then proposes 10 workers and lowers the proposed limit to 8.
The file controller can plan those changes together. Before calling
`apply`, the [queue caller](../examples/src/project_inputs.blood) reads
both declarations again and checks the worker count against the proposed
limit and the installed limit, if present. The worker file publishes first,
so it must work with either limit. Both the old and fresh plans leave the
live files at 6 workers and a limit of 12. Correcting the proposal to
7 workers requires a new approval to publish both files.

The trial also removes the limit file to simulate a partial first apply.
If the installed worker matches the validated declaration, a fresh plan
can publish just the missing limit. A mismatched worker stops the retry
for review. This case plants the partial state without interrupting a process.

To [raise capacity](../examples/src/queue_capacity.blood) from 7 workers
to 10, first raise the limit from 8 to 12. A single plan for both changes
would publish 10 workers while the limit is still 8. The caller refuses it.

1. Keep 7 workers. Plan and approve only the new limit. Verify 7 workers
   and a limit of 12 on disk before continuing.
2. Set the worker count to 10. The combined plan and the earlier limit
   approval are stale. Obtain a new approval and publish only the worker
   file. Verify that the limit file and the gallery remain unchanged.

This example assumes one controller and stable inputs during validation
and apply. Invoking the generic file controller directly skips the caller's
settings checks.

### Change one host at a time

Use `--limit` with a value from `1` to `6` on both commands. Start with a
fresh sandbox and review the plan before setting `FINGERPRINT`:

```sh
ROOT=$(.lab/inventory prepare)
.lab/rollout plan "$ROOT" all --limit 1
.lab/rollout apply "$ROOT" all --limit 1 --plan "$FINGERPRINT"
```

The controller checks all selected hosts before writing. It changes at most
one host in this example. It also verifies hosts that already match, so
`completed` can exceed the limit. Only attempted hosts with `batch.result`
equal to `applied` count against the limit.

`applied` with `next: plan` means another host still needs a change. Inspect
the result, plan again and approve the new fingerprint before continuing.
Changing or omitting the limit invalidates approval. A failure still stops
the rollout immediately. [SSH rollouts](ssh.md#approve-an-ordered-ssh-rollout)
accept the same limit.

To run the [three-host check](../examples/src/waves.blood) after building
`.lab/rollout`:

```sh
(cd examples && blood --db ../.lab/example-store build waves.main -o ../.lab/waves)
.lab/waves
```

### Publish several files into each host's application directory

Use `--into APPS` when the application on each host reads its files from one
directory. The controller publishes to `APPS/HOST/FILENAME` and leaves the
declarations in `ROOT/HOST/SLOT/desired.json`. This walkthrough configures two
weather stations. For another project, choose your own hosts, slots and filenames.

From the root of a disposable checkout, build the controller. Then create the
declarations and an empty application directory for each host:

```sh
blood --db .lab/store build rollout.main -o .lab/rollout
mkdir -m 700 weather installed installed/fern installed/moss \
  weather/fern weather/fern/station weather/fern/alerts \
  weather/moss weather/moss/station weather/moss/alerts
(umask 077
 printf '%s\n' '{"hosts":[{"name":"fern","group":"coast"},{"name":"moss","group":"hill"}],"slots":["station","alerts"]}' > weather/inventory.json
 printf '%s\n' '{"kind":"file","name":"station.conf","text":"interval=60\n"}' > weather/fern/station/desired.json
 printf '%s\n' '{"kind":"file","name":"alerts.conf","text":"wind=50\n"}' > weather/fern/alerts/desired.json
 printf '%s\n' '{"kind":"file","name":"station.conf","text":"interval=300\n"}' > weather/moss/station/desired.json
 printf '%s\n' '{"kind":"file","name":"alerts.conf","text":"wind=80\n"}' > weather/moss/alerts/desired.json)
```

**Install the first host.** Plan with a limit of one changed host:

```sh
.lab/rollout plan weather all --into installed --limit 1
```

Expect `change_required`, `"into":"installed"` and four `create_file` steps.
Review them against the declarations. If you approve, set `FINGERPRINT` to the
top-level `fingerprint`, apply and inspect the disk:

```sh
.lab/rollout apply weather all --into installed --limit 1 --plan "$FINGERPRINT"
ls -li installed/fern installed/moss
cat installed/fern/station.conf installed/fern/alerts.conf
ls -li installed/fern > .lab/fern.before
```

Expect `applied`, `next: plan` and `completed: 1`. `fern` has both files and
`moss` is still empty.

**Finish the rollout.** The first fingerprint is now stale. Run the same plan
command again. `fern` should be `current`, with two `create_file` steps left on
`moss`. Set `FINGERPRINT` to the new value and repeat the apply command. Expect
`applied`, `next: done` and `completed: 2`. Then check that `fern` was left alone:

```sh
ls -li installed/fern | diff .lab/fern.before -
```

No output means the listing is unchanged. A different inode number (first
column) means a file was replaced, even if its text is the same.

**Repeat.** Plan once more. `current` with `next: done` means every file matches.
Applying that plan's fingerprint also returns `current` and replaces nothing.

**Revise one host.** Edit one declaration and select only its host:

```sh
ls -li installed/moss > .lab/moss.before
printf '%s\n' '{"kind":"file","name":"alerts.conf","text":"wind=70\n"}' > weather/moss/alerts/desired.json
.lab/rollout plan weather host:moss --into installed
```

Expect one `replace_file` for `alerts.conf` and `current` for `station.conf`.
Approve the new fingerprint, then check both hosts:

```sh
.lab/rollout apply weather host:moss --into installed --plan "$FINGERPRINT"
.lab/rollout plan weather all --into installed
cat installed/moss/alerts.conf
ls -li installed/fern | diff .lab/fern.before -
ls -li installed/moss | diff .lab/moss.before -
```

The plan should report `current`. The first `diff` prints nothing. The second
shows a change to `alerts.conf` only.

Before adapting this to another project:

- `ROOT` and `APPS` are separate paths relative to the checkout, without `./`,
  a trailing slash or symlinks. Neither can contain the other. `APPS` can use
  up to 256 bytes after JSON escaping, excluding the surrounding quotes.
  `APPS` and every selected `APPS/HOST` must already exist with mode `0700`.
- Every selected host needs every slot in the inventory. Each slot declares one
  file, and filenames must be distinct within a host. Directories and links are
  refused. The [resource limits](cli.md#resource-limits) and
  [private modes](cli.md#private-file-modes) apply.
- Put `--into` before `--limit` and use the same selector and options for plan
  and apply. Changing or omitting any of them needs a new plan. Without
  `--into`, the controller targets the slot directories instead.
- The controller checks all selected hosts and destinations before writing. A
  later failure can still leave earlier files in place. After a lost reply, plan
  again. On `review`, stop and preserve both directories.
- Undeclared files stay in place, including files whose slot you removed from the
  inventory. [Reserved names and leftover staging files](#publish-files-into-one-directory)
  can block a host for review.
- Use one writer, keep parent directories stable and keep secrets out of
  declarations. The controller doesn't
  roll back or reload applications. SSH rollouts don't accept `--into`.

### Interrupt a rollout

After building `.lab/rollout`, run the [recovery check](../examples/src/recovery.blood):

```sh
blood --db .lab/store build rollout_cut.main -o .lab/rollout-cut
(cd examples && blood --db ../.lab/example-store build recovery.main -o ../.lab/rollout-recovery)
.lab/rollout-recovery
```

The [fixture](../src/rollout_cut.blood) kills its own controller after creating
the second host's cache. A separate run changes the configuration at the same
point. The lab repeats both trials with `--limit 2`. The first host has
already changed when the second host stops. Each trial must reject the old
approval and leave the third host alone until a fresh plan is approved.
Recovery preserves the first host and the second host's cache.
The archive trial kills the same controller after `beacon` creates `blobs/objects`.
It checks that fresh approval publishes only `pages/index.html` and leaves
the excluded host untouched.
This tests process death on a local filesystem.
The [guest power trial](../CONTRIBUTING.md#guest-power-trial) interrupts the
same archive while the whole guest loses memory.
