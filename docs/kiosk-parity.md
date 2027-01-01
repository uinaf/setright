# Compare two local kiosk rollouts

The [judge](../examples/src/kiosk_parity.blood) gives Setright and Ansible
separate copies of the [same project](author.md). Cedar and orchid are
two directories on one machine. Ansible uses two local inventory aliases
and one fork. This checks file outcomes only. It measures neither network
behavior nor speed.

| Request | Expected outcome |
| --- | --- |
| Install both with `0644` in orchid's notice declaration | Refuse before creating anything on cedar or orchid |
| Remove the invalid mode and install both | Two empty `posters` directories and private notices reading `opens=09` and `opens=10` |
| Update only orchid | Orchid reads `opens=11`. Cedar and both poster directories retain their identity and metadata |
| Apply the group again | No changes or publications. The entire project snapshot matches |

Setright refuses the first plan with `invalid_declaration` and no approval.
For each valid request the judge checks the plan and passes its fingerprint
to apply. The [Ansible play](../examples/src/kiosk_ansible.blood) uses fixed
inventory and directory tasks and reads each notice from JSON. It explicitly
requires the default mode for this exercise. A failed assertion exits with
status 2. `any_errors_fatal` stops the whole group before the first write.
Ansible has no fingerprint exchange in this play. The judge checks both the
task recap and [disk state](../examples/src/author_disk.blood).

## Replay

From a disposable checkout with Blood and a Python 3 supported by the
[pinned Ansible](../reference/ansible/requirements.txt):

```sh
set -e
blood --db .lab/store build rollout.main -o .lab/rollout
(cd examples && blood --db ../.lab/example-store build kiosk_parity.main -o ../.lab/kiosk-parity)
python3 -m venv .lab/tools
.lab/tools/bin/pip install -r reference/ansible/requirements.txt
tools="$PWD/.lab/tools"
mkdir -m 700 .lab/sr .lab/sr/.lab .lab/ref .lab/ref/.lab
cp .lab/rollout .lab/sr/.lab/
(cd .lab/sr && ../kiosk-parity setright)
(cd .lab/ref && ../kiosk-parity ansible "$tools")
diff -r .lab/sr/kiosk .lab/ref/kiosk
```

Expect both arms to report `repeat unchanged` and an empty diff. Keep
failed roots with their `.lab` replies. To check the refusal judge, set
`any_errors_fatal` to `false` in the play generator and rebuild in a fresh
checkout. Cedar then publishes both resources despite orchid's failure.
The judge must reject the recap.

## Resume a partial rollout

The [recovery trial](../examples/src/kiosk_resume.blood) starts with valid
declarations. Setright pauses at `--limit 1` and refuses the original
approval on retry. Ansible uses `serial: 1` and a deliberate failure before
orchid's first write. This changes preflight to one host at a time for that
play only. Neither exercise simulates process death or a network outage.

At the pause, cedar must have both resources and orchid must still have
only its declarations. Both tools then reconsider the whole group.
Setright takes a fresh plan and Ansible runs the ordinary play. Only
orchid may publish. Cedar must retain its file and directory identities
and metadata. A final group apply must leave both hosts unchanged.

With the same binaries and `tools` as above, use fresh directories:

```sh
set -e
mkdir -m 700 .lab/wave .lab/wave/.lab .lab/serial .lab/serial/.lab
cp .lab/rollout .lab/wave/.lab/
(cd .lab/wave && ../kiosk-parity recover setright)
(cd .lab/serial && ../kiosk-parity recover ansible "$tools")
diff -r .lab/wave/kiosk .lab/serial/kiosk
```

## Time the three successful operations

Use one quiet machine and a fresh checkout. Build `.lab/rollout`,
`.lab/kiosk-parity` and the pinned `.lab/tools` environment as above.
Record the checkout revision, OS, architecture, Blood and Python versions,
installed packages and binary hashes with the results.

```sh
set -e
(cd examples && blood --db ../.lab/example-store build kiosk_sample.main -o ../.lab/kiosk-sample)
blood --db .lab/store build kiosk_study.main -o .lab/kiosk-study-runner
blood --db .lab/store build kiosk_judge.main -o .lab/kiosk-judge
revision=$(git rev-parse HEAD)
.lab/kiosk-study-runner full "$revision"
.lab/kiosk-judge "$revision" > .lab/kiosk-report.jsonl
```

The [runner](../src/kiosk_study.blood) checks both parity scenarios before
collecting any pairs. Each side starts in a new directory, installs both
kiosks, revises orchid and repeats the group. The two sides run serially.
The opening side alternates within each eight-pair batch and reverses in
the next batch. `smoke` runs two pairs per series in `.lab/kiosk-smoke.jsonl`
to check setup. It cannot produce a verdict.

The [clock](../examples/src/kiosk_sample.blood) covers controller startup,
execution, response checks and local reply logs. Setright runs plan and apply
with an automatic approval between them. Ansible runs one playbook with
its preflight assertions. Neither clock includes human review, fixture and
playbook creation, editing the inputs, independent disk checks or cleanup.
OS caches carry over between runs.

Keep `.lab/kiosk.jsonl` for [replay](../src/kiosk_judge.blood) at the
recorded revision. Each of the 1,440 pairs contains three durations per
side. Each operation has its own calibration and identical controls for
both tools, a 4 ms delay control on Setright and a comparison series.
Each series contains 30 batches of eight pairs. A failed control makes
that operation inconclusive. A failed command or disk check stops collection.
Smoke and full runs hold the same checkout lock from preflight through
the final pair. The runner creates the results file on the first pair.
Before retrying, move the failed `.lab/kiosk-study` directory and any
partial results file aside for inspection. Existing results block a new run.
