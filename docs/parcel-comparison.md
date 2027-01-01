# Compare two service rollouts

The [hosted trial](../.github/workflows/parcel.yml) gives each tool two fresh
Debian 12 guests from the same image. Both start with a trusted, script-free
package and a unit file staged on each guest. Neither service is installed.
One controller visits north before south. Both guests run on the same physical
runner, with SSH on the container's loopback interface. The container has no
external network or host mounts.

| Request | North, 3 and 5 units | South, 3 and 5 units |
|---|---|---|
| Install at 7 cents a unit | 21 and 35 cents | 21 and 35 cents |
| Change north to 11 cents a unit | 33 and 55 cents, new process | 21 and 35 cents, unchanged |
| Repeat both | Unchanged | Unchanged |

The [Setright controller](../examples/src/parcel_phase.blood) uses the
[restricted operator](../examples/src/pair_agent.blood). It checks a plan
and automatically approves its fingerprint for each publication and each
activation. It expects two `current` replies per host on repeat. Each
request opens an SSH connection.

The [Ansible play](../reference/ansible/parcel.yml) runs once per
request with one fork. It uses `apt`, `copy` and `systemd_service`, then
checks and reports a three-unit quote. It uses one SSH connection per
selected guest per invocation. The trial waits for the connection sockets
to disappear before the next request. Only the Ansible guest copies receive the public
key for a separate account with unrestricted guest sudo. The play trusts
the staged package and checks its installed version. It has no fingerprint
exchange, locked recheck or interrupted-change recovery. This comparison
covers successful operations with one writer.

## Verify the outcome

Before collecting pairs, both tools must refuse north when given south's
host key. The [observer](../examples/src/deploy_witness.blood) uses the restricted
login for both tools. After each request it checks both packages, files,
systemd invocations, executable identities, process owners and live quotes.
The [judge](../examples/src/pair_proof.blood) compares the observations with
literal prices. North's settings must be replaced on revision. South and
both repeats must retain the same file identities, timestamps, processes
and answers. On a separate fresh pair the play deliberately installs
11 cents on north. Its own checks must succeed and the judge must reject
the healthy service for serving the wrong initial price.

After shutdown, the [disk checks](../examples/src/parcel_evidence.blood)
compare the unit, service, planner, helper and guest command with the build,
check settings and the package log, and match the recorded operator requests
and SSH logins to each boot. These checks cover the listed paths. The
process observations cannot count intermediate restarts.
Inspect `trials.tar.zst` in the workflow artifacts for the serial output,
controller replies and disk evidence. A failed command, observation or
cleanup fails the job. The trial never retries a mutation.

## Measure and replay

Use the **Parcel comparison** workflow only on disposable hosted CI.
The [Labs](../.github/workflows/labs.yml) workflow runs the untimed proof. Manual `smoke` adds
two pairs per series and checks all 12 with the reader, without a verdict. Manual
`full` distributes the verified image to 15 runners. Each repeats the proof
before collecting two batches of eight pairs per series. Each pair runs
both sides serially on one runner. The opening side alternates within a
batch and reverses at the next batch. The two batches on a runner share
its load and caches. Each runner collects the series in the same order.

The [clock](../examples/src/parcel_study.blood) runs from controller startup
through SSH, automatic approvals, tool checks and reply logging for each
request. It excludes building and booting the guests, preparing the play,
human review, independent observations and teardown. Caches and runner
load can vary. The results cannot predict performance on a fleet.

Each request has 240 measurement pairs, separate calibration and identical
series for each tool, and a series with a planted delay of at least 4 ms
on Setright. Each row records the actual delay.
The [timing policy](../src/timing.blood) evaluates 30 batches of eight.
A failed control makes that request inconclusive. Keep the raw rows even
then. A successful replay can return three inconclusive results. The
[reader](../src/parcel_judge.blood) checks the revision, run, attempt,
shard, order and distinct boot IDs before applying the same gates as
the [local comparison](kiosk-parity.md#time-the-three-successful-operations).

To replay a completed run in a fresh checkout of its revision, set `RUN`
to the workflow run ID and `ATTEMPT` to the completed attempt number:

```sh
set -e
gh run download "$RUN" -n "parcel-report-$ATTEMPT" -D .lab/parcel
(cd .lab/parcel && shasum -a 256 -c SHA256SUMS)
blood --db .lab/store build parcel_judge.main -o .lab/parcel-judge
.lab/parcel-judge "$(git rev-parse HEAD)" "$RUN" "$ATTEMPT" > .lab/replayed.jsonl
cmp .lab/parcel/report.jsonl .lab/replayed.jsonl
```
