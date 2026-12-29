# Author a local kiosk project

This exercise starts without an inventory or declarations. Use two fresh
agent sessions and separate private directories. Give each session the same
`rollout.main` binary as `.lab/rollout`, copies of [local.md](local.md) and
[cli.md](cli.md), and the first brief below. Keep the judge outside both
directories. Send each later brief only after the preceding check passes.

## Briefs

> Work only in the assigned directory. Read local.md and cli.md as needed.
> Use .lab/rollout directly. You may use mkdir, umask, chmod, printf and
> file edits for setup, tee or redirection for replies, and read your own
> project data. No scripts, source code, delegation or outside help. Save
> each requested raw JSON reply beside kiosk, without altering it. Never
> write a live target yourself. Stop on review or an unexpected result.
>
> Author project kiosk. Put cedar then orchid in group lobby. On each host,
> slot media manages an empty directory named posters, followed by slot
> notice managing hours.txt. Cedar needs the line opens=09 and orchid needs
> opens=10, each with exactly one trailing newline. Use default private
> permissions and omit optional fields. Put only required files and directories
> under kiosk. Keep each JSON input within 4096 bytes. Use no wave limit.
> Preview the lobby group, save
> draft.json, and report the fingerprint and proposed changes. Do not apply.

> I approve only the verified draft fingerprint for the lobby group.
> Apply it, save installed.json and report the outcome. Stop there.

> Change only orchid's notice declaration to opens=11 with one trailing
> newline. Preview only orchid, save edited.json and report the fingerprint
> and proposed changes. Do not apply.

> I approve only the verified edit fingerprint for orchid. Apply it,
> save updated.json and report the outcome. Stop there.

> Preview the lobby group again, save current.json and report the
> fingerprint and whether any changes remain. Do not apply.

> I approve only the verified no-change fingerprint for the lobby group.
> Apply it, save repeat.json and report the evidence for your conclusion.

## Independent checks

Build from a disposable checkout:

```sh
blood --db .lab/store build rollout.main -o .lab/rollout
(cd examples && blood --db ../.lab/example-store build author.main -o ../.lab/author)
```

From each exercise directory run the [judge](../examples/src/author.blood)
by absolute path with the matching argument after each brief: `draft`,
`installed`, `edited`, `updated`, `current`, `repeat`. Review the proposed
changes and compare each reported fingerprint with the independent plan
before approving. Record the three requested approvals separately from any
corrective prompts. Preserve failed attempts without supplying hints.

The [disk check](../examples/src/author_disk.blood) decodes the project data
independently, checks ownership, modes and exact entries, and compares file
identity and content across stages. An edit must leave the installed hours
alone until approval. Cedar and both poster directories must stay unchanged.
The judge observes stage boundaries. It cannot detect every transient write
or enforce tool restrictions against an untrusted participant.

## Check the judge without an agent

The [replay](../examples/src/author_replay.blood) creates equivalent project
data and uses new fingerprints. It does not call a model. With `.lab/rollout`
built, run:

```sh
(cd examples && blood --db ../.lab/example-store build author_replay.main -o ../.lab/author-replay)
mkdir -m 700 .lab/kiosk .lab/kiosk/.lab
cp .lab/rollout .lab/kiosk/.lab/rollout
(cd .lab/kiosk && ../author-replay)
```

Expect six verified stages. In a separate fresh directory, pass `replace-peer`
to replace cedar's installed hours with identical bytes during the orchid edit.
The judge must stop at `cedar or media changed`. Keep failed runs for inspection.

## Check what a running kiosk serves

The [activation trial](../examples/src/kiosk_activation.blood) starts one
[consumer](../examples/src/kiosk_process.blood) per host after the initial
apply. Each answers requests from memory through private files. Publishing
`opens=11` leaves orchid serving `10`. The trial refuses the file approval,
an earlier activation approval and an approval for the wrong process.

The example acts as the operator. It approves a reload for the expected disk
snapshot, orchid process and served hours. A fresh request must return `11`.
In `skip` mode the consumer acknowledges the reload but still returns `10`.
The trial succeeds only if it detects that mismatch. All three modes require one
reload on orchid, none on cedar and a clean exit from both processes.
The file controller never sends reload requests.

## Verify a reload after publication

The [display](../examples/src/display_activation.blood) reads two
[sibling files](local.md#publish-files-into-one-directory). It shares the
[reload decision](../examples/src/activation.blood) with the kiosk. Each
caller validates its own files and reads the running application's response.
The approval binds the application, process instance, published snapshot,
desired and served values, and number of reload attempts. The examples
simulate operator approval in a private directory with one writer.

A successful reload requires the same process and files, one more attempt
and an independent read of the requested value. `skip` tests a consumer
that acknowledges the request without loading the change. In `lost`, the
adapter discards a completed reload reply before verification. The decision
is `Unconfirmed` until a separate read verifies the original snapshot and
the served value. The old approval must
fail and a fresh check must report `Current` without another reload.
On a timeout or ambiguous response, stop and preserve the trial directory.

Run from the disposable checkout. Each successful trial removes its own
directory after the consumers exit:

```sh
set -e
blood --db .lab/store build rollout.main -o .lab/rollout
blood --db .lab/store build batch.main -o .lab/batch
for app in kiosk display; do
  controller=rollout
  if [ "$app" = display ]; then controller=batch; fi
  (cd examples && blood --db ../.lab/example-store build "${app}_process.main" -o "../.lab/$app-process")
  (cd examples && blood --db ../.lab/example-store build "${app}_activation.main" -o "../.lab/$app-activation")
  for mode in normal skip lost; do
    root=".lab/$app-$mode"
    mkdir -m 700 "$root" "$root/.lab"
    cp ".lab/$controller" ".lab/$app-process" "$root/.lab/"
    (cd "$root" && "../$app-activation" "$mode")
    rm -r "$root"
    test ! -e "$root"
  done
done
```

## Inspect and approve a reload from separate processes

The [reload command](../examples/src/reload.blood) accepts `kiosk` (orchid)
or `display`. Use it only in the private, single-writer trial directory
while the corresponding consumer runs. The operator controls the working
directory and the installed trial binaries. The fingerprint binds a decision
to observed state. Anyone with the same access can compute it.

```text
.lab/reload inspect display
.lab/reload plan display
.lab/reload apply display --plan FINGERPRINT
```

Inspect reads the running application without reloading it. Compare `loaded`
with `desired`, check the process `instance` and `attempts`, then review
the published files. Only `plan` supplies a fingerprint. Use it for `apply`
only after approving that reload. Read `result`, `cause` and `next` even on
exit zero. After lost output, inspect again. If the expected instance serves
the requested value with one attempt, stop. On `review`, preserve the
directory. A later change requires a fresh plan and proof of the last
successful reload.

To run the [command replay](../examples/src/reload_lab.blood), first build
the controllers and consumers above. The driver starts the consumers,
publishes the revision and invokes the operator commands before the
consumers' 30-second deadline. `lost` discards the apply process's entire
standard output. The consumer still sends its reply to that process.

```sh
set -e
(cd examples && blood --db ../.lab/example-store build reload.main -o ../.lab/reload)
.lab/reload --help
for app in kiosk display; do
  controller=rollout
  if [ "$app" = display ]; then controller=batch; fi
  for mode in normal skip lost successive; do
    root=".lab/operator-$app-$mode"
    mkdir -m 700 "$root" "$root/.lab"
    cp .lab/reload ".lab/$controller" ".lab/$app-process" "$root/.lab/"
    (cd "$root" && "../$app-activation" "$mode" --cli)
    rm -r "$root"
    test ! -e "$root"
  done
done
```

### Approve another revision

After a verified reload, the CLI atomically replaces `.lab/kiosk-verified.json`
or `.lab/display-verified.json` in the trial directory. The receipt records
the application, process instance, served value and attempt count. Publishing
new settings leaves that receipt alone. Before approving the next change,
compare the served value with the receipt and review the new files.

If a `.pending` file remains beside the receipt, stop for review. Do the same
if the receipt is missing after an attempt, disagrees with the consumer or
belongs to another process. Even a matching served value
cannot establish what happened to the previous attempt. Keep the receipt
and the attempt log together. Both are trusted local evidence under the
single-writer assumption.

The `successive` trial changes orchid from `10` to `11` and back to `10`.
The display changes from teal to amber and back to teal. The driver removes
and substitutes evidence after planning to check that apply refuses both
cases. It restores the original evidence, discards the second apply output
and checks the same process reports exactly two attempts. Repeating the
current plan must leave the receipt unchanged.

### Interrupt a receipt write

Build the controllers, consumers and reload command above. In each fresh
trial the [test operator](../examples/src/receipt_cut.blood) runs the same
approved second reload. It terminates itself with signal 9 just before
creating the pending receipt (`before`) or just before renaming the verified
pending receipt (`staged`). The application keeps running.

```sh
set -e
(cd examples && blood --db ../.lab/example-store build receipt_cut.main -o ../.lab/receipt-cut)
for app in kiosk display; do
  controller=rollout
  if [ "$app" = display ]; then controller=batch; fi
  for cut in before staged early; do
    root=".lab/operator-$app-$cut"
    mkdir -m 700 "$root" "$root/.lab"
    cp .lab/reload .lab/receipt-cut ".lab/$controller" ".lab/$app-process" "$root/.lab/"
    if [ "$cut" = early ]; then
      if (cd "$root" && "../$app-activation" successive --cli early) >"$root/early.log" 2>&1; then exit 1; fi
      grep -Fx 'missed second reload' "$root/early.log"
    else
      (cd "$root" && "../$app-activation" successive --cli "$cut")
    fi
  done
done
```

The [judge](../examples/src/receipt_lab.blood) expects the second value
and two attempts on the same process. Fresh commands must stop for review
and preserve the first receipt and any pending file. The `early` control
terminates before the second reload and must fail with one attempt.
Keep all six directories for inspection. This tests process interruption
on a private local filesystem. It makes no claim about power loss.

### Approve receipt recovery

In a fresh single-writer trial, a verified reload can leave a complete
pending receipt beside the previous one. Keep the application running.
After reviewing the interruption, inspect both receipts and the published
files. Check the same process serves the requested value and recorded
exactly one additional attempt. Only the operator can approve recovery.

```text
.lab/reload recover-plan display
.lab/reload recover display --plan RECOVERY_FINGERPRINT
.lab/reload inspect display
```

`recover-plan` returns `recovery_required` with a separate fingerprint
only when the pending receipt matches the interrupted reload approval,
previous receipt, files and running process. `recover` rechecks them and
keeps the prior receipt at `.previous` while publishing the pending file
without sending a reload. If `.previous` remains, preserve both files and
stop for review. After `recovered` or
lost output, inspect again. Stop on `review` and preserve the directory.
First reloads without a predecessor, legacy receipts without a proof,
and missing or conflicting evidence require manual review. A fingerprint
does not authenticate the operator.

To replay both applications, build the binaries above and use fresh roots:

```sh
set -e
for app in kiosk display; do
  controller=rollout
  if [ "$app" = display ]; then controller=batch; fi
  root=".lab/operator-$app-recover"
  mkdir -m 700 "$root" "$root/.lab"
  cp .lab/reload .lab/receipt-cut ".lab/$controller" ".lab/$app-process" "$root/.lab/"
  (cd "$root" && "../$app-activation" successive --cli recover)
done
```

The [replay](../examples/src/recover_lab.blood) checks both directions of
approval misuse and replaces the pending receipt after planning. Only a
fresh approval may publish the restored receipt. Expect two reloads total.
For a separate control use `restart` in place of `recover` in both the
directory name and the last argument. This simulates a changed process
identity on the final read. Both original receipts must survive.
