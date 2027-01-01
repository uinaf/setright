# Setright CLI

Build `.lab/setright` with the [quickstart](../README.md#try-a-file-and-a-directory).
Run commands from the checkout root. Exit 0 can mean refusal. Read the single
JSON line (8192 bytes maximum). **If `next` says `review`, stop and preserve
the root**, even on `incomplete`.

## Files and directories

Use a fresh directory with one writer. Keep secrets out of `desired.json`.
This creates a `0700` root and a `0600` declaration:

```sh
mkdir -m 700 sandbox &&
  (umask 077 && printf '%s\n' '{"kind":"file","name":"config.txt","text":"hello\n"}' > sandbox/desired.json)
```

Use a relative root path without `./`, a trailing slash or symlinks.
For a directory, use `{"kind":"directory","name":"cache"}`.
For a symlink, see [Relative links](#relative-links).
If you need approval, skip to [Plan a change](#plan-a-change).

### Apply the latest declaration

Version 1 reads the latest declaration on each invocation. A check does not bind a later apply.

```text
.lab/setright resource check sandbox
.lab/setright resource apply sandbox
.lab/setright resource check sandbox
```

`observed` describes the initial target: `missing`, `file`, `directory` or `symlink`.
Check only reads. Apply replaces changed files atomically and verifies the result
from disk. It leaves matching entries and directory contents alone. For a directory,
apply also asks the filesystem to sync its parent. See `.lab/setright resource --help`.

After lost output or `incomplete`, run `resource check` again unless `next` says `review`.
If you need to confirm a directory sync, inspect the latest declaration before
running `resource apply` again. A check can only tell you what is visible.
Apply reserves `--plan` and paths starting with `--plan=` to prevent an unapproved write.

### Private file modes

To make a file read-only for its owner, include `mode` in the declaration:

```json
{"kind":"file","name":"config.txt","text":"hello\n","mode":"0400"}
```

Use `"0600"` to restore owner write access. With either value, Setright
accepts an existing file only at `0400` or `0600`. A mode change alone
plans `replace_file`. Apply replaces the file atomically and checks its
contents and permissions. Open descriptors still refer to the old file.

Omit `mode` to require `0600` and refuse permission drift. Keep `desired.json`
at `0600` in all cases. Directories and symlinks reject `mode`.

### Relative links

To make `current` point to `release` in the same root, put this in `desired.json`:

```json
{"kind":"symlink","name":"current","target":"release"}
```

Create `release` first. Both the existing and requested destinations must be
regular files you own, each with mode `0600`, one hard link and at most 65,536
bytes. Use a single filename for each. A missing destination, another symlink
or a path outside the root stops the change. File and directory declarations
still refuse to replace a symlink.

Use the same commands as for files. A plan binds both destinations and their
contents. A change to the modification time or status change time of either
file or the link invalidates approval. Access time is excluded.
`create_symlink` creates the link. `replace_symlink` stages a link
named `pending` and renames it over the old link. If `pending` remains, stop
and preserve the root for review. After a lost reply, check again or obtain a
fresh plan if you used approval. `current` verifies the link and its destination
on disk. Check running consumers separately.

### Plan a change

Use version 2 for both steps. Run the first command and review the target, action and local
declaration. Replace `FINGERPRINT` with the exact value from that response:

```text
.lab/setright resource plan sandbox
.lab/setright resource apply sandbox --plan FINGERPRINT
```

Resource plan reads without writing. Its fingerprint binds the root, target identity or absence,
contents, permissions, declaration bytes and action. It detects drift and grants no authority.
Apply checks the binding under lock, even for a no-op. A `stale_plan` refusal changes
nothing. Plan again and get fresh approval before applying. Never fall back to version 1.

`phase` identifies the last step.
`published` is `no`, `yes` or `unknown`. Publication alone does not confirm verification.
After lost output or `incomplete`, plan again unless `next` says `review`.
`current` means the target matches now. To confirm a directory sync, see below.
Only a successful plan returns a fingerprint.

### Confirm a directory after interruption

If `mkdir` succeeds but syncing the parent fails, apply reports `incomplete`
with `published: yes`. The directory became visible and may disappear on restart.
If `mkdir` itself returned an error, `published` is `unknown`.

`current` from a plan means the directory matches now. The plan cannot confirm
an earlier sync. To confirm it, get fresh approval for that plan, even when the
action is `none`. Apply syncs the parent under lock and checks the directory
identity again. If the sync still fails, the reply says `incomplete` with
`phase: verify` and `published: no`. This attempt created nothing.

### Resource limits

Use a trusted root with no other writers. Use `0700` for directories and `0600`
for files unless you declare a [private file mode](#private-file-modes).
Use UTF-8 for `desired.json` and managed text files. Link destinations can contain binary data.
The declaration and target file each have a 65,536-byte limit. Use one direct child name
of 1–128 lowercase ASCII letters, digits, dots, underscores or hyphens. No leading dot.
Setright reserves `desired.json`, `cleanup-review`, `live`, `pending` and `journal`.
Names such as `v1` and `v2` can identify data files, directories or links.
Resource commands refuse executable files, including executable link targets.
Only a symlink declaration can manage a link. Setright refuses multiple hard links, unexpected owners, permission mismatches and
type changes. It does not delete resources, preserve extended metadata or run probes.
Use separate roots for resources and executable upgrades.

### Interrupted writes

An interrupted write can leave a private staging file named `.<name>.blood-tmp-<pid>-<number>`.
If a check finds such a name directly under the root, Setright stops for review.
If apply finds one after publication, it returns `incomplete`. Stop on `review` even then.
Preserve the root and inspect both the target and staging file before deciding what to keep.
The name alone cannot establish ownership. Never delete files by pattern.

## Executable upgrades

Never use an installed program as a fixture. Executable commands refuse any root
containing `desired.json`, even a dangling link. Preserve mixed roots for review.
Use a separate private `0700` directory
relative to the checkout. Stage trusted `0700` executables no larger than
64 MiB. Use arm64 Mach-O on Apple silicon Macs and x86_64 ELF on Linux x86_64.
Verify the source and digest yourself before staging. The header check tests
compatibility and cannot authenticate the program. Name each release `v` followed by 1–31 digits.

Setright hashes the bytes and runs `--version` with an empty environment,
a three-second timeout and a 1024-byte limit per output stream.
The probe must tolerate repeated execution.
Setright stops the probe's process group even after a successful exit. It allows up to
500 ms to confirm the group is gone. Use probes whose children stay in that group.
Processes that start another group or session, or outlive a killed Setright writer, can survive.

| Command | Effect |
| --- | --- |
| `.lab/setright inspect ROOT` | Read the journal and live release. |
| `.lab/setright check ROOT v2` | Preview the change without launching a probe. |
| `.lab/setright apply ROOT v2` | Lock, recheck, then recover or apply. |
| `.lab/setright acknowledge ROOT JOURNAL_SHA256` | Clear a reviewed rejection after archiving the journal. |

In the version 1 reply, `observed` names the initial live release or is empty
if Setright couldn't identify one. `attempts` counts probe attempts.
`cause` describes the last failure without probe output.
Follow `next`: `help`, `inspect`, `check`, `apply`, `done` or `review`.

| Reply | What to do |
| --- | --- |
| `review` | Stop and preserve the directory. Failed restoration, a detached first install (`no_active_release`) and a conflicting pending link need manual review. |
| Missing output or `incomplete` without `review` | Inspect before retrying. The change may already be live. Output from an older writer needs the [offline steps](#resolve-an-unconfirmed-probe-offline) instead. |
| `busy` | Inspect again when the other command finishes. |
| `recovery_required` | Repeat the original apply only if you still want that version. Another writer may finish recovery first. |
| `recovered_not_applied` | Check the requested version again. |

**`cleanup_failed` or `cleanup_unrecorded`:** Stop and review the installation
and remaining processes. `cleanup_failed` means Setright created an empty
`ROOT/cleanup-review` directory or found an existing entry there.
`cleanup_unrecorded` means it couldn't save the warning.
Any entry there blocks inspection, checks, changes and acknowledgement.
Only an operator should remove the empty directory, after confirming the
processes are gone and checking the journal and live link. Inspect again.
Removing the marker does not clear an unconfirmed probe.

**`probe_unconfirmed`:** Setright journals each probe phase before launch.
If the writer dies before recording the outcome, further probes stop even
without a cleanup marker. Treat older `Switching` and `Restoring` records
the same way.

Older writers can leave an empty or `Verified` root during preflight, so `inspect`
can look healthy. After uncertain output from an older writer, follow the
[offline steps](#resolve-an-unconfirmed-probe-offline) before upgrading.

### After a rejected executable

If `candidate_rejected` reports `missing_candidate`, review the staged files.
There is no new rejection to acknowledge. Check again after correcting the setup.

A failed preflight can also return `candidate_rejected`. `rolled_back` means the previous executable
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
