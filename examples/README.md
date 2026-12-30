# Replay the resource example on Linux

Use a clean checkout in a disposable Debian 12 x86_64 sandbox with `clang-16`, `lld-16`
and `libc6-dev`. Use a local filesystem and one writer. Set `BLOOD_ARCHIVE` to the
[Blood v0.0.27 Linux x86_64 release tarball](https://github.com/anomalyco/blood/releases/download/v0.0.27/blood-0.0.27-linux-x86_64.tar.gz).
From the checkout root:

```sh
(
set -eu
uname -srm
stat -f -c %T .
digest=$(awk '/linux-x86_64/ { print $1 }' .github/blood.sha256)
printf '%s  %s\n' "$digest" "$BLOOD_ARCHIVE" | sha256sum -c -
mkdir -p .lab/compiler
tar -xzf "$BLOOD_ARCHIVE" -C .lab/compiler
export PATH="$PWD/.lab/compiler:/usr/lib/llvm-16/bin:$PATH"
.lab/compiler/blood --version
clang --version
ld.lld --version
blood --db .lab/store build agent.main -o .lab/setright
(cd examples && blood --db ../.lab/example-store build -o ../.lab/example)
.lab/example
.lab/example
)
```

Record `git rev-parse HEAD` before syncing a clean checkout to a sandbox.
Each run creates new roots. Expect both runs to remove their roots and leave Git clean.
Check the [transcript](../README.md#try-a-file-and-a-directory) for the edit and lost reply.
Both link types must return `unsafe_state` without changing the link or peer. With the root
locked, apply must return `busy` and leave the original file intact. After release, check
must report `change_required` before the edit. The example checks owners with Blood's
standard `fstat` binding. Its FFI declaration adds no external symbols.

Run `.lab/example NAME` separately for each control. Expect exit 1 at the named check:

| NAME | Planted fault | Diagnostic |
| --- | --- | --- |
| `owner` | Expect a different UID without changing privileges | `wrong owner` |
| `mode` | Make the file read-only | `file metadata` |
| `symlink`, `hardlink` | Replace the refused link with a file | `symlink refusal mutated root`, `hardlink refusal mutated root` |
| `busy` | Rewrite identical bytes under the lock | `busy refusal mutated root` |
| `release` | Keep the lock through the next check | `expected change after lock release` |
| `wrong`, `rewrite`, `probe` | Change bytes, repeat a write or run a probe | `wrong bytes`, `redundant rewrite`, `wrong bytes` on `receipts` |

Save redacted output and exit codes. Inspect retained failure roots before disposing of
the sandbox. This replay covers local resources only. It does not test changing ownership,
Mach-O activation, process supervision or service recovery on Linux.

The separate [hosted Linux trial](../src/owner_lab.blood) changes ownership
inside a disposable container after approval. It checks the root, declaration
and target separately. Setright runs as `tester` throughout. Both a fresh
plan and the previously approved apply must report `wrong_owner` and stop for
review. The container retains all three fixtures until teardown.

## Replay local rollout decisions

Run the [project example](src/project_lab.blood) from the checkout root:

```sh
blood --db .lab/store build rollout.main -o .lab/rollout
(cd examples && blood --db ../.lab/example-store build project_lab.main -o ../.lab/project-lab)
.lab/project-lab
```

Both callers try a stale approval after drift and verify that disk stays
unchanged. After a lost reply, each caller inspects the same selection.
The archive needs fresh approval for its second host. The worker inventory
is already current and stops. A separate repeat checks for redundant writes.

The [policy checks](src/project_decisions_policy.blood) reject retries with
stale approval and stopping after a lost reply. The replay makes no model
calls. On failure, inspect the printed `.lab/project-decisions-*` directory.
