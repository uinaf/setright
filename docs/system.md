# Guarded system files

The `system` binary previews, plans and applies root-owned files in system
directories. A trusted operator installs it and runs it as root on Linux; there
is no daemon. The declaration is one JSON document:

```json
{"version":1,
 "files":[{"path":"/etc/example.d/10-example","text":"one\n","mode":"0644","replaces":["<sha256>"]}],
 "units":[{"name":"example.timer","enabled":true,"active":true}]}
```

Owner is always `root:root`; `version` is `1`; `files` has 1-8 entries and
`units` has 0-8. Unknown fields, duplicate paths or unit names, and relative or
noncanonical paths are invalid. `replaces` lists lowercase SHA-256 digests of
older text that may be overwritten. Each file has UTF-8 `text` of at most
64 KiB and a four-digit octal `mode` such as `"0644"`; setuid, setgid, sticky
and group/other write bits are invalid. The basename is at most 230 bytes so
its hidden pending sibling fits a Linux name. The declaration path is read
without following symlinks, bounded to 4 MiB, and must stay an unchanged
regular file; otherwise it is `invalid_input`. `units` is decoded and
validated, but a non-empty list returns `invalid_input` until units connect.

## Commands

```sh
system preview FILE
system plan FILE
system apply FILE --plan FINGERPRINT
```

`preview` prints target, action, old/new mode and owner, and removed/added
lines. It escapes backslash as `\\`, tab/CR/LF as `\t`, `\r`, `\n`, other C0
and DEL as `\xHH`, and C1 controls U+0080-U+009F as `\xHH`. A line without a
trailing newline adds a literal `\ No newline at end of file` marker. Review
reasons name the target; unexpected content adds its SHA-256 digest for `replaces`. For
unexpected UTF-8 content, `preview` shows removed/added lines; `plan` and
`apply` JSON omit them.

`plan` prints one JSON line with every change and a fingerprint:

```json
{"version":1,"result":"change_required","fingerprint":"<sha256>","changes":[{"target":"/etc/example.d/10-example","action":"create","new_mode":"0644","new_owner":"root:root","pending_removal":false,"added_lines":["one"]}]}
```

Results are `current`, `change_required`, `applied`, `stale_plan`, `review`,
`incomplete` and `invalid_input`. Changes carry `target`, `action` (`none`,
`create`, `replace`, `correct` or `review`), and relevant `old_mode`,
`new_mode`, `old_owner`, `new_owner`, `removed_lines`, `added_lines`,
`removed_no_newline`, `added_no_newline`, `pending_path`, `pending_removal`,
`reason`. `plan` has a fingerprint for
`current` and `change_required`; `review` and `invalid_input` have none.
`apply` prints the same shape without a fingerprint; `system --help` shows
usage. Commands exit 0 on refusals: read `result`, stop on `review` and keep
the target. `plan` and `preview` never write.

## Decisions

Setright checks every parent directory of each target, including `/`: it must
be a root-owned directory, not a symlink and not writable by group or others.
Any unsafe parent stops for `review` naming the target and parent.

| Existing target | Decision |
| --- | --- |
| Missing | `create` without replacing a competing file |
| Same text, owner and mode | `none` |
| Same text, different owner or mode | `correct` |
| Text listed in `replaces` | `replace` atomically, showing line differences |
| Other text | `review` with the content digest |
| Symlink, hard link, directory, other type | `review` |

Only regular files with one hard link and at most 64 KiB are read; invalid
UTF-8 stops for review. One `review` anywhere stops the whole plan before any
write. `apply` observes the whole declaration under the writer lock and returns
`review` before its first write if any target is unsafe, even when the approval
is also stale.

## Publication and pending files

Each file is published through a hidden sibling `.NAME.setright-pending` in the
same directory, ignored by loaders that skip dot files. Setright creates it
with no-replace semantics as a root-owned `0600` file with one hard link,
writes and syncs the declared text, sets the declared mode and syncs again
before publication, so the target never appears with the staging mode.

Creation hard-links the pending file to the target without replacing an
existing file, verifies the link and removes the pending name. A competing
creator makes the link fail; Setright removes only its own pending file, leaves
the competing target untouched and returns `review`. Replacement and correction
rename the pending file over the target atomically and sync file and directory.
After staging completes, Setright re-observes the target through the same
directory handle and requires equality with the approved observation before
link or rename; on mismatch it removes only its own pending file, leaves the
target and stops. The last check and rename cannot be one atomic step; the gap
is small. Setright verifies published bytes, owner, mode and single link from
disk before reporting `applied`.

After an interruption, a pending file may remain. Plan accepts its removal only
when it is a root-owned regular file with one link and either mode `0600` with
text that is a prefix of the declared text, or the declared mode with exactly
the declared text. If a crash happened between hard link and pending unlink,
target and pending are the same inode with two links, root:root, declared mode
and exact declared text; plan lists only pending removal and apply finishes.
Every other two-link state, pending file or ownership is `review`. Never delete
pending files by pattern.

## Approval, locking and interruption

A plan fingerprint is SHA-256 over the exact declaration bytes, the Linux boot
identity (`/proc/sys/kernel/random/boot_id`) and the complete observation: every
parent's kind, owner, mode and identity; every target's kind, owner, mode, link
count, identity, length and content digest; and the pending entry. Changing the
declaration, boot identity or any observed field changes the fingerprint.

`apply` opens `/run/setright-system.lock` without following symlinks, checks
that it is a root-owned regular file with mode `0600` and one hard link, takes a
nonblocking exclusive lock on it and leaves the file in place. The lock path is
reserved and cannot be a target. A busy lock returns `review` before any change. Under the lock `apply` loads the declaration
once and uses those bytes throughout; it does not re-read the declaration during
or after publication. It observes every target, refuses a mismatched
fingerprint as `stale_plan` before its first write, and re-observes each target
immediately before its change. A fresh observation must equal the approved
observation; otherwise apply stops. Before any file changes it reports `review`
or `stale_plan`; once any file has changed, any later stop reports `incomplete`.
Plan again to see only the remaining work.

## Lab

The native lab runs as root in a disposable Linux container with no network and
writes only beneath `/root/setright-system-lab-<pid>` in that container. It
covers creation, repeat, wrong mode and owner, listed older text, unexpected
text (preview lines and stopped-before-write), escaping, late target edits,
competing creators and partial publication, target and parent symlinks,
writable and foreign parents, hard links, stale approval for declaration,
observation and boot changes, termination between files, partial, declared-mode
and two-link pending recovery, unsafe pending files, the writer lock and the
`units` refusal. The [verify workflow](../.github/workflows/verify.yml) builds
`system.main` and `system_lab.main` and runs the lab in a disposable root
container, never as root on the runner's `/etc`.
