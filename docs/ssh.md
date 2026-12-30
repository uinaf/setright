# SSH experiments

## Roll out a service to two Debian guests

The [Debian workspace](../.github/workflows/workspace.yml) runs a separate
two-guest trial after the [four-service trial](local.md#deploy-four-services-inside-a-fresh-debian-guest).
Run it only in disposable hosted CI. The [controller](../examples/src/pair_lab.blood)
shares an isolated container with two QEMU processes. Each guest boots its
own disk. The workflow provisions disposable host keys and pins before
boot. The two SSH endpoints listen on the container's loopback interface.
Neither guest needs a compiler, a host mount or external network access.

The operator selects `north` and `south`. The [guest command](../examples/src/pair_agent.blood)
checks its own label before accepting a request. The controller requires
different kernel boot IDs and checks that each guest refuses the other's
install approval before either installation. The trial supplies one approval
per change per guest, including separate decisions to start and restart.

| Checkpoint | North quotes (3 and 5 units) | South quotes |
|---|---|---|
| Both started at rate 7 | 21 and 35 cents | 21 and 35 cents |
| North published rate 11 | 21 and 35 cents | 21 and 35 cents |
| North restarted, reply discarded | 33 and 55 cents | 21 and 35 cents |
| South published rate 11 | 33 and 55 cents | 21 and 35 cents |
| South restarted | 33 and 55 cents | 33 and 55 cents |

The controller discards the completed north restart reply before decoding
it. It checks the live process and asks for fresh plans. North must report
`current` for both phases and keep its new invocation. South must still
have the original files and process before its own revision. A failed SSH
command stops the trial. It never automatically retries a mutation.

Inspect `controller.log` and the two guest logs in the `pair-debian12`
artifact. After shutdown the workflow checks each disk against the build
and the observations. This exercises one writer on two virtual machines
on the same runner. It permits mixed prices between waves. It does not
simulate a network partition, controller death or independent physical hosts.

## Compare the same deployment with Ansible

The [parcel comparison](parcel-comparison.md) installs both guests, revises
north alone and repeats the group. It checks an independent Ansible playbook
and the Setright controller against the same prices, processes and files.

## Container fixtures

Run these commands only inside the disposable CI fixture. Never supply fleet credentials.
Run `.lab/remote --help`, `.lab/remote-rollout --help`, `.lab/service --help`
or `.lab/deb --help` for the JSON command reference. All four work offline
before you prepare the fixture. Malformed arguments also return usage.

## Request a target-local input over SSH

The [reference trial](../src/reference_ssh_lab.blood) runs the same
[queue and report programs](local.md#request-a-target-local-input) on
`atlas` and `shoal`. The workflow copies one trusted program into each
container before the controller sends a request. The project cannot choose
the executable. Both programs run as `tester`.

Each host first receives a request naming the other service. The program
must refuse it. A matching request then exercises slot remapping and value
rotation on the target. Only the public request crosses SSH as a file.
The controller expects a fixed reply and checks the request and directory
contents through Docker before and after each run. The programs generate
and remove synthetic values locally. This checks the data exchanged with
trusted programs. It gives no isolation from the container administrator.

## Distribute a native runner over SSH

The [SSH lab](../.github/workflows/verify.yml) runs on a disposable Ubuntu 24.04
runner. It starts [Linux containers](../.github/ssh/Dockerfile) with separate
host keys. All publish SSH only on loopback. The targets need OpenSSH with
SFTP, a shell, coreutils and a compatible Linux runtime. They need no Blood
compiler. Use only disposable targets with a trusted home directory and one writer.

Run from a trusted working directory. The operator creates `.operator` with
mode `0700` alongside `.lab`. The [resolver](../src/operator.blood) looks up
each selected alias in `.operator/NAME.port` and reads the host pins from
`.operator/known_hosts`. Both files require mode `0600`. The lab uses only
`tester@127.0.0.1` and a disposable identity at `/dev/shm/setright/client`.
Never supply fleet keys.

The project supplies logical names and resource declarations under `.lab`.
Files there cannot add an endpoint. Only the operator may change the mapping
or identity. This assumes a trusted controller and working directory; it
does not isolate processes running as the same user.

Before connecting, the controllers check the local port file (up to 64 bytes),
pin file (64 KiB) and required programs (16 MiB each). Each must be a nonempty
regular file owned by the current user with one link. Keep them stable until
the command finishes. OpenSSH reads the client identity. Service installation
checks both programs before creating directories on the target.

Inside that fixture the commands are:

```sh
.lab/remote facts one
.lab/remote install one data web
.lab/remote plan one data web
.lab/remote apply one --plan "$FINGERPRINT" data web
```

`facts` reads `uname -sm` over the pinned connection. It needs no installed
runner. [The platform check](../src/platform.blood) recognizes Linux on
`x86_64` or `aarch64` and Darwin on `x86_64` or `arm64`. Install repeats the
check before creating any directories. Only Linux `x86_64` passes for the
lab runner. A match does not establish runtime library compatibility.
Other recognized pairs return `unsupported_platform` during install.
Unrecognized output, including other real platforms, returns `invalid_facts`
with `next: review`.

Each invocation owns one SSH connection and a fresh private control socket.
Plan and apply authenticate separately. A missing socket stops the command.
If the controller dies, inspect any `.lab/mux-*` residue before discarding
the checkout. Never reuse a socket from an earlier invocation.

Choose one to eight distinct slots. The runner reserves `batch`. Supply the
ordered list to install, plan and apply. The [archive example](../examples/src/ssh_archive.blood)
uses `catalog blobs pages` with the same binaries.
Its interruption trial kills the controller after the remote runner confirms
publication but before the caller receives a reply. The lab audits the result
and checks that a fresh plan leaves disk unchanged. This cut happens after the
SSH session closes. It does not simulate a network partition.

The [active command trial](../examples/src/active_archive.blood) holds the
[runner on beacon](../src/archive_gate.blood) after publishing the catalog
and before creating the objects directory. The lab checks that the SSH
clients and socket are present, kills its own controller and waits for the
runner to answer a new challenge through Docker. The lab then releases
the runner with a simulated write failure. It confirms the processes and
socket are gone and compares the interrupted tree before planning again.
Only a fresh approval may create the missing directory and page. The
catalog and `atlas` must stay unchanged. This exercise shows that work can
outlive the controller. It cannot establish how long a remote command
would continue during a network partition.

A [separate trial](../examples/src/ssh_runner_lab.blood) kills the runner
inside an active SSH command, just after the first file rename. Only `shoal`
gets the [test runner](../src/ssh_runner_cut.blood). The controller reports
`incomplete` and asks for review. The lab checks the partial result through
Docker, rejects the stale approval and creates only the missing directory
with fresh approval. This checks process death, not power loss.

Install creates `setright` in the `tester` account's home, copies `.lab/batch`
and each slot's declaration, then compares SHA-256 digests. Use a fresh target for
each install. Plan reads the remote declarations. Inspect them before approving.
Apply binds the alias, port, host key file, runner digest and remote batch plan.
The digest check assumes a trusted target between verification and execution.
Individual transfer and command calls have a 15-second deadline and an 8 KiB limit
per stream. The SSH master connection has separate startup and shutdown deadlines.
Check the JSON even on exit 0. On `incomplete` or `review`, stop and inspect:
a local timeout cannot confirm that remote work stopped.

The [independent judge](../examples/src/ssh_lab.blood) reads files through Docker.
It checks isolation, ownership, permissions, unchanged repeat applies and
refusal of a wrong host key, stale plan, foreign approval or modified runner.
This lab measures neither network latency nor fleet throughput.

## Recover after SSH connectivity drops

If an approved apply returns `incomplete` with `cause: transport` and
`next: review`, preserve the evidence. A host can finish its work even when
the controller reports zero confirmed hosts. Check the original writer
and the target before requesting another plan.

The [network trial](../examples/src/partition_lab.blood) runs three cases in
parallel. Each has its own server pinned as `beacon`. The [test runner](../src/partition_gate.blood)
holds the batch lock after publishing `manifest.txt`. With both processes
alive, a short-lived helper brings down `eth0` in the server's network
namespace. The port mapping stays in place. The lab checks that the SSH
greeting disappears, both SSH clients stay alive and the writer answers
a new challenge through Docker. The controller must stop for review within
30 seconds, return no approval and remove its SSH clients and socket.

| What happened while disconnected | What the lab checks after reconnecting |
| --- | --- |
| The writer finished | A fresh plan reports `current`. No file is published again. |
| A simulated write error stopped the writer after the catalog | The old approval fails. A fresh approval adds only `objects` and `index.html`. |
| The writer still holds the lock | A plan and an apply both stop at `busy`. Once the original writer finishes, a fresh plan reports `current`. |

Inspect `trial.log` and `proof/` for each case in the `archive-partitions`
artifact. Compare the controller's `interrupted.json` with the writer's
`outcome.json`, publication records and disk snapshots. The repeated apply
and the peer `atlas` must leave their trees unchanged. All containers share
one physical runner. The [guest power trial](../CONTRIBUTING.md#guest-power-trial)
checks the same archive after an abrupt guest stop.

## Check drift without requesting approval

Run `.lab/remote audit one web data web` inside the fixture. The first `web`
selects the file declaration to compare. The remaining arguments list the
resource slots in order and must include that file slot. If `audit` is absent, neither
check was confirmed. Otherwise read both fields:

| Field | What `change_required` means | Next command |
| --- | --- | --- |
| `declaration` | The installed worker declaration differs from the controller file. | `.lab/remote revision-plan one web` |
| `resources` | The live files or directories differ from the installed declarations. | `.lab/remote plan one data web` |

If both differ, review the declaration first. Audit again after updating it.
The checks run in order over one connection and assume a single writer.
They issue no approval. The controller compares its `web` declaration only.
The resource check uses the installed `web` and `data` declarations.
`current` says nothing about a running service.
On `review`, stop even if one check succeeded. `unknown` means the controller
could not confirm that observation.

## Update an installed worker declaration

After installation, edit `.lab/one/web/desired.json` in the disposable
fixture. Keep the same file name. Review its contents and run:

```sh
.lab/remote revision-plan one web
```

For `change_required`, set `REVISION` to the returned fingerprint. The
[controller](../src/remote_revision.blood) sends the declaration on stdin.
It checks the installed runner and the remote declaration before writing.

```sh
.lab/remote revision-apply one web --plan "$REVISION"
.lab/remote plan one data web
```

The revision replaces only `setright/web/desired.json`. The live configuration
still needs a separately approved resource apply. A revision fingerprint cannot
approve that operation. On lost output, inspect the target and repeat the
revision plan. On `review`, preserve the evidence and stop.

## Check selected platforms

Before installing runners, use `.lab/remote-rollout facts group:web`. It needs
the inventory, ports and pinned SSH keys. It can run without `.lab/batch`.
`observed` with `next: done` means all selected hosts reported Linux x86_64.
This checks the kernel and architecture only. Installation checks again.

If a host reports another recognized platform, the command finishes the
selection and returns `refused` with `unsupported_platform`. Inspect each
host's `facts`. On an uncertain reply or inventory change, it stops early.
`completed` counts confirmed observations, including a successful probe
followed by a connection cleanup failure. On `review`, stop. Facts accept
neither `--limit` nor `--plan` and never grant approval.

[`eligible_workers`](../examples/src/condition.blood) takes a typed worker
inventory, an exact selector and the original `remote-rollout facts` output
(up to 4096 bytes, including the final newline). It validates every worker,
then returns roles only if every selected name appears in order with a
successful Linux x86_64 observation. One incompatible or missing host stops
the entire selection. This condition grants no approval. It cannot establish
that a saved report is fresh, came from the intended machines or proves ABI
compatibility.

## Approve an ordered SSH rollout

The [rollout fixture](../examples/src/remote_rollout_lab.blood) renders group
membership and worker declarations from [one inventory](../examples/src/ssh_inventory.blood)
before installing any runners. It writes `.lab/fleet/inventory.json` with mode
`0600` under a `0700` directory and prepares each host under `.lab/NAME`.
SSH ports and host keys stay separate. The fixture reserves `fleet` for the
inventory directory. Before writing, it checks that `fleet` and every proposed
host path are vacant. Even a dangling symlink blocks preparation. Use one writer
and preserve the root if a later write fails.

Use the [local inventory format](local.md#select-hosts-from-a-local-inventory)
for every SSH fleet command, including facts. Add `slots` to old inventories,
recreate disposable targets with the current runner and obtain fresh approvals.
The worker example uses `"slots":["data","web"]`. Fleet audit and revision
commands take one file slot from that list after the selector.

List one to six hosts. Use `all`, `host:NAME` or `group:NAME`:

```sh
.lab/remote-rollout plan group:web
.lab/remote-rollout apply group:web --plan "$FINGERPRINT"
```

Moving `node2` from `web` to `db` changes its worker count from two to three.
Its port override keeps it on `8080`. The fixture approves the declaration,
checks that the live file still has two workers, then approves the live change.
It moves `node2` back and checks both peers after each step.

Use `.lab/remote-rollout audit group:web web` to check both kinds of drift in
inventory order. Each selected host gets one login. The audit accepts neither
`--limit` nor `--plan` and returns no approval. `completed` counts hosts
with both observations confirmed, including hosts with drift. If SSH cleanup
fails after both checks, the host still counts and the audit stops for review.
A refusal, lost confirmation or inventory change stops the audit. `stale_plan` means
the inventory changed during the audit. Inspect the reported
hosts before planning again. Stop on `review`.

To change at most one host per approval, review the result of the first
command and set `FINGERPRINT` before the second:

```sh
.lab/remote-rollout plan all --limit 1
.lab/remote-rollout apply all --limit 1 --plan "$FINGERPRINT"
```

Use the same limit from 1 to 6 for plan and apply. Both commands contact all
selected hosts during preflight. A matching host counts toward `completed`
without using the limit. `applied` with `next: plan` means changes remain.
Inspect the result and get a fresh approval for the next wave. Stop on
`review` even when earlier hosts succeeded.

The lab discards the second apply reply in a wave with `--limit 2`.
Only the first host counts toward `completed`, although two hosts changed
on disk. The lab inspects all three before retrying the stale approval.
Only a fresh plan can change the third host.

The [controller](../src/remote_rollout.blood) preflights every selected host
before applying any change. Approval covers the exact inventory bytes,
selector and ordered SSH plans. Each host rechecks its plan before writing.
The first failure stops the rollout. Check `completed` and each host's
`attempted` flag. A lost preflight reply can return `incomplete` before any
apply attempt. On `busy`, plan again after the other controller stops.
Earlier changes remain in place. Inspect uncertain outcomes
before planning again. Installation and service restarts need separate commands.

To deliver edited declarations, use the same selector and limit with
`revision-plan` and `revision-apply`. Each selected host needs its own
`.lab/NAME/web/desired.json`. For example:

```sh
.lab/remote-rollout revision-plan all web --limit 1
.lab/remote-rollout revision-apply all web --limit 1 --plan "$REVISION"
```

Review each plan before setting `REVISION`. Repeat until the declaration plan
returns `current`. Even the last change returns `next: plan`. The live files
stay unchanged until you separately approve an ordinary rollout.

## Recover a supervised worker over SSH

The [service lab](../src/service_lab.blood) uses two disposable SSH
targets. It keeps a supervisor open through a dedicated SSH session. Closing
its input stops the worker. The [service controller](../src/service.blood)
installs into fresh private directories and checks both executables before
each apply. Run `.lab/service install one` first. Then `.lab/service apply one 18080 1` explicitly
authorizes configuration and restart. File approvals cannot start a service.

After a lost reply, run `.lab/service check one 18080 1`. It takes the
control lock and never publishes, restarts or restores a worker. `current`
requires a verified record for the requested profile, matching files, the
expected response on the active port and a refused connection on any retired
port. A different request returns `change_required` without probing its port.
Confirmed drift also returns `change_required`. Both require review. Missing
or interrupted state and uncertain observations also stop for review.
An `incomplete` reply can mean the control lock was busy, a record was
damaged or the SSH command failed. Inspect the fixture before retrying.

The [TCP witness](../worker/src/witness.blood) runs through Docker and reads
the worker's loaded configuration. The lab compares both ports, disk bytes
and numbered restart receipts after each interruption. A retry can finish
publication or restoration. An unconfirmed restart requires review, even
when the port responds. A verified rollback also blocks further changes.
Inspect the evidence before discarding the fixture. This experiment assumes
one writer and a trusted target. It does not manage systemd or launchd.

### Require a known starting profile

`.lab/service transition one 18080 1 19090 4` explicitly requests a restart
from port 18080 with one worker to port 19090 with four. The runner holds the
control lock while checking the saved profile, declaration, disk, live response
and any retired port. It starts the change only from the verified old profile.
If the new profile is already verified and current, repeating the command
returns `current` without another restart.

After a lost reply, inspect the new profile with `service check` first.
Drift, an interrupted change or an uncertain observation requires review.
The transition command does not resume an interrupted change. It grants no
fleet approval and uses no plan fingerprint. Keep the fixture single-writer.

## Check a group of supervised workers

Use a private `0700` directory `.lab/services` with a `0600` `inventory.json`
in the [rollout format](#approve-an-ordered-ssh-rollout). For example:

```sh
.lab/service-fleet check group:canary 18080 1 --max-drift 1
```

This checks each selected worker in inventory order without applying changes.
Set `--max-drift` to a number from zero through the selected host count.
The first mismatch above that number stops the check with `budget_exceeded`.
`completed` includes that host and every earlier confirmed observation.
`drifted` counts confirmed mismatches. A missing record, failed observation
or inventory change stops the check regardless of budget. Inspect `hosts`
for the ordered evidence. Even one mismatch requires review. Only a fully
current selection returns `current` and `next: done`.

## Converge a Debian fixture over SSH

Before setup, write `.lab/NAME.packages.json` as a private `0600` file.
Setup binds the exact manifest bytes to a fresh root. Keep the file unchanged
through purge. Use a new disposable target to change the manifest or upgrade
from the old runner. The same binaries run the [map project](../examples/src/deb_project_lab.blood)
and the examples below.

The controller must own the local runner and archives even when they are
readable by everyone. The [ownership trial](../src/owner_lab.blood) changes
one owner at a time in a disposable Linux container. With matching owners,
the controller reaches a deliberately invalid port. With a foreign owner,
it returns `unsafe_state` before transport. The trial compares file bytes
and metadata after each command.

```json
{"packages":[
  {"name":"atlas-base","version":"7.3","architecture":"all","archive":"atlas-base.deb",
   "path":"usr/share/atlas-base/region","text":"north\n","depends":""},
  {"name":"tide-map","version":"4","architecture":"all","archive":"tide-map.deb",
   "path":"usr/share/tide-map/title","text":"deep bay\n","depends":"atlas-base (= 7.3)"}
]}
```

The [manifest](../src/deb_manifest.blood) allows exactly two entries in 16 KiB.
For `pair-setup`, list the dependency first and use separate payload paths.
For `setup`, give two versions of one package with the same path, different
contents and empty dependencies. Use decimal version components, `all` or
`amd64`, distinct `.deb` basenames in `.lab` and literal payloads of 1–4096
bytes under `usr/share/`. Supply trusted SHA-256 digests separately. Apply
checks archive metadata before installation and payload bytes afterwards.
Purge needs the manifest but can run without the archives.

The [native upgrade trial](../examples/src/deb_upgrade_lab.blood) requires
`linux/amd64` containers. It checks the architecture on both targets before
setup. It also tests an archive whose metadata and digest match but whose
installed bytes differ from the declaration. Preserve that root for review.

The [package lab](../examples/src/deb_lab.blood) builds two trusted, script-free
`setright-demo` archives. The [controller](../src/deb.blood) copies them to each
fresh disposable target. Run `.lab/deb setup one` once inside the fixture,
then `.lab/deb apply one 1 "$SHA256"` with the digest of `.lab/v1.deb`.
Use version `2` and its digest to upgrade. `.lab/deb remove one` purges it.

Before contacting a host, the controller checks the local runner and any
archives the command needs. Each must be a regular file you own with one
link and 1–16,777,216 bytes. It refuses symlinks and checks for changes
during the read. Keep these files private and stable through upload.
On `unsafe_state`, `io_error` or `metadata_error`, inspect the fixture
before trying again.

The [runner](../src/deb_runner.blood) uses unprivileged `dpkg` under `deb/root`
with a separate database. It checks the installed version and literal payload
before reporting success. If the package is unpacked but unconfigured, both
apply and remove return `incomplete` with `next: review` even when the
payload matches. The same stop applies to partial installation or configuration,
outstanding triggers and packages marked for reinstallation.
Any entry in the private `var/lib/dpkg/updates` directory also stops work.
On `shoal` the lab copies the installed status into `updates/0000`.
The version and payload still match, but applying that version, upgrading
and removing all require review. The journal stays until container teardown.
Leave the private root intact for inspection. The lab
assumes one writer, a trusted home and locally built archives.
Never substitute third-party packages. This fixture does not resolve
dependencies or manage system packages.

The offline [interruption trial](../examples/src/deb_interrupt.blood) limits
the file size of a single unprivileged `dpkg --unpack` child on Debian 12.
It requires `SIGXFSZ`, a half-installed update and the first 65,536 bytes of
an unpublished 131,072-byte file. A separate control installs the same
archive without the limit. Applying either version, removing the package,
planning configuration or trying to configure must return `incomplete` and
preserve the interrupted tree, a separately installed peer and the system
status file. The partial file has mode `000`. The trial checks its identity,
size and timestamps on every refusal, then verifies its bytes in a copy from
the stopped container. Inspect the `unpack-debian12` artifact for the private
roots and process result. The trial stops for review without attempting repair.

For a single-package installation, the runner writes the approved archive
bytes to `deb/.install.deb` under the private lock. It verifies the copy and
checks the source digest again before handing the copy to `dpkg`. A changed
source returns `digest_mismatch`; a missing source returns `incomplete`.
Both discard the unused copy. A leftover copy blocks further changes.
Apply and removal still report `drift` when the installed files disagree
with the database. Otherwise the runner returns `incomplete`. Preserve
the copy with the private database and payload for review.

The [offline staging trial](../examples/src/deb_stage_trial.blood) hands off
version 2 while the runner stages version 1. It checks that the database,
payload and system status remain unchanged. Restoring the approved input
must allow installation and a repeat without rewrites. A planted leftover
copy must survive refused apply and removal. This controlled handoff assumes
one writer. It does not exercise interrupted `dpkg` or dependency pairs.

### Finish configuration after inspection

Only the single-package fixture supports this step. Confirm that the
previous runner has exited. Inspect the private database, package files
and payload. For exactly one trusted, script-free package in
`install ok unpacked`, request a separate plan:

```sh
.lab/deb configure-plan one 1 "$SHA256"
```

Look for `change_required` with `next: configure`. Review the result
before passing its fingerprint as `KEY`:

```sh
.lab/deb configure one 1 "$SHA256" "$KEY"
```

The [runner](../src/deb_configure.blood) rechecks the target binding,
root identity, manifest, archive, status, control files and payload under
the fixture lock. It runs `dpkg --no-triggers --configure` for that package
alone and verifies installed status and unchanged payload. Ordinary apply
and remove still stop on unpacked state. `stale_plan` returns `next: review`.
Inspect the state again before requesting a new configuration plan.
Unexpected scripts, pending updates and other partial states
require review. The trial uses a completed `dpkg --unpack`; recovery from
a killed `dpkg` process remains unproven.

The [pair trial](../examples/src/deb_pair_lab.blood) uses a fresh `node3`.
`setright-addon` requires exactly version 1 of `setright-demo`.

```sh
.lab/deb pair-setup node3
.lab/deb pair-apply node3 "$DEMO_SHA256" "$ADDON_SHA256"
.lab/deb pair-remove node3
```

Use the digests of `.lab/v1.deb` and `.lab/addon.deb` in that order.
Apply stages both archives before installing the demo, then the add-on.
It checks `deb/.install.deb` and `deb/.dependent.deb` against the approved
digests and rechecks both sources after writing the second copy. A changed
source stops installation and discards the unused copies. An unconfirmed
installation retains both copies for review. The [offline pair trial](../examples/src/deb_pair_stage_trial.blood)
changes each input in turn, starting with an empty database and again
with only the demo installed. Both cases must preserve the starting state.
Removal purges the add-on first. Each step checks the entire private package
list and both payloads. A verified demo alone lets either command finish
its remaining step. Keep unfinished installations for review. Setup marks
the root for one command family. Use a fresh fixture for older unmarked roots.
SSH stops waiting after 15 seconds. A runner may still hold the lock and
change packages after `incomplete`. Confirm it has stopped and inspect the
private database and payloads before retrying.

## Compare SSH role behavior

The [comparison](../examples/src/parity.blood) runs on one disposable loopback
target after runner installation. Setright plans and applies a role. Ansible
uses pipelining and a persistent SSH connection. Mitogen runs both Ansible
tasks in one session. pyinfra uses one `files.sync` operation.

Docker checks bytes, owner, permissions and identity for creation, repeat
and content repair. After the mode check, the judge removes `data/cache`
and `web/worker.conf` and discards the reply to their recreation. Setright runs
`remote plan` and `remote apply --plan` with the new fingerprint. Each
other caller runs one command without Setright's approval step.

Docker checks the recreated file and empty cache before the caller
inspects the role. Setright runs a fresh `remote plan` and must report
`current`. Ansible and Mitogen use `--check`, and pyinfra uses `--dry`.
Each caller gets one inspection command. The judge reports
command counts, SSH authentications and sessions separately for creation
and inspection. It requires unchanged file and cache records across
inspection, then replaces the file with identical bytes and permissions
to check that a changed identity is detected. This simulates lost output
after command completion. It does not interrupt SSH.

The judge rejects stale bytes before each repair. A separate pyinfra dry run
must flag the stale file on the expected host and leave it untouched.
It counts SSH logins and sessions, then checks a separate Ansible run with
reuse and pipelining disabled. Exclude permission drift from cost comparisons:
Setright refuses a public file and the other tools repair it.
These checks measure behavior only. Account for runner transfer, approval
and connection lifetime separately when measuring cost.

### Inspect serial SSH costs

The manual [SSH cost workflow](../.github/workflows/ssh-cost.yml) defaults to `diagnostic` mode. It runs two
[diagnostic sweeps](../examples/src/ssh_cost.blood) on 20 loopback containers.
It reverses tool order on the second sweep. Each tool runs on one host at a
time, with separate invocations for creation, repeat and repair. Ansible
keeps its SSH connection across these three phases. Setright runs plan and
approved apply for each phase. Its initial runner transfer is a separate
sample. The clock includes controller startup, input preparation inside
each adapter, verbose output and reply checks. Docker inspections run
outside the clock.

The Actions log retains each sample and [totals](../examples/src/sweep.blood)
for the first 1, 5 and 20 hosts. These sums exclude work between samples.
They cannot predict parallel rollout time or real network latency. Two
sweeps cannot establish a performance verdict.

Choose `smoke` to check [the paired fixtures](../examples/src/series_fixture.blood)
and evidence upload. Choose `full` for [alternating pairs](../examples/src/ssh_series.blood).
Each pair runs on one host. The series rotates through 20 hosts. Recovery
starts with the cache intact and the configuration missing. It measures
one convergence attempt from partial state. Startup runs `--version`
without SSH. Mitogen shares the Ansible CLI and has no separate startup job.

Ansible uses a warm connection. Each invocation's setup time and one login
are separate from the role timer. The other tools authenticate inside it.
For convergence, Setright requires a plan and approved apply. Each rival runs one command.

Choose `inspect` for three separate comparisons after a discarded creation
reply. Before each sample the fixture removes both resources, recreates
them and checks disk independently. The timer covers one read-only command
and its reply check: Setright `remote plan`, Ansible or Mitogen `--check`,
or pyinfra `--dry`. Approval, creation and both disk checks stay outside
the timer. The file and cache must retain their contents, permissions,
owner, identity, modification time and change time.

The judge requires these authentication/session counts during inspection:
Setright 1/3, Ansible 0/6, Mitogen 1/1 and pyinfra 1/7. Ansible reuses the
connection opened before creation. This measures loopback inspection after
successful creation. It cannot establish recovery from a network failure.

For `full` or `inspect`, download `series.jsonl` and `report.txt` within 14 days. Replay a job
with its `series.jsonl` under `.lab` in a disposable checkout:

```sh
blood --db .lab/store build ssh_judge.main -o .lab/ssh-judge
.lab/ssh-judge repeat ansible "$(git rev-parse HEAD)"
```

Use the job's phase, rival and revision. The [judge](../src/ssh_judge.blood)
checks six series of 30 batches of eight pairs. Each tool has calibration
and identical runs. Only Setright receives the 4 ms slowdown. If a control
fails, the measurement remains inconclusive even when the job succeeds.
