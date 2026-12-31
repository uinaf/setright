# Guarded system files

The `system` binary previews, plans and applies root-owned files in system
directories. A trusted operator installs it and runs it as root on Linux. It
has no daemon. The declaration is one JSON document:

```json
{"version":1,
 "files":[{"path":"/etc/example.d/10-example","text":"one\n","mode":"0644","replaces":["<sha256>"]}],
 "units":[{"name":"example.timer","enabled":true,"active":true}]}
```

The owner is always `root:root`. `version` is `1`, `files` has 1–8 entries and
`units` has 0–8 entries. Unknown fields, duplicate file paths, duplicate unit
names and relative or noncanonical paths are invalid. `replaces` is optional
and lists lowercase SHA-256 digests of older file text that may be replaced.

Each file has a canonical absolute path, UTF-8 `text` of at most 64 KiB and a
four-digit octal `mode` such as `"0644"`. Modes with setuid, setgid, sticky or
group/other write bits are invalid; the leading digit must be `0`, and group
and other digits may not contain write (`2`). The basename is at most 230 bytes
so its hidden pending sibling fits a Linux name.

The declaration path is read as a regular file without following a symlink,
with a 4 MiB bound, and its identity must stay unchanged while reading. A
missing, oversized, non-regular, symlinked or changed declaration is
`invalid_input`.

`units` is decoded and validated now. Until the unit module is connected, a
non-empty `units` list returns `invalid_input` before any observation or write.

## Commands

```sh
system preview FILE
system plan FILE
system apply FILE --plan FINGERPRINT
```

`preview` prints the target, action, old and new mode and owner, and removed
and added lines for a person. It escapes control characters (tab, carriage
return, newline and other C0 bytes and DEL as `\t`, `\r`, `\n` or `\xHH`).
A line without a trailing newline adds `\ No newline at end of file`. Review
reasons name the target and explain why; unexpected content includes its
SHA-256 digest so an operator can add it to `replaces` to approve an overwrite.

`plan` prints one JSON line with every change and a fingerprint:

```json
{"version":1,"result":"change_required","fingerprint":"<sha256>",
 "changes":[{"target":"/etc/example.d/10-example","action":"create",
   "new_mode":"0644","new_owner":"root:root","pending_removal":false,
   "added_lines":["one"]}]}
```

Results are `current`, `change_required`, `applied`, `stale_plan`, `review`,
`incomplete` and `invalid_input`. Each change names `target` and `action`
(`none`, `create`, `replace`, `correct` or `review`), and carries `old_mode`,
`new_mode`, `old_owner`, `new_owner`, `removed_lines`, `added_lines`,
`pending_path`, `pending_removal` and `reason` when relevant. `plan` includes a
fingerprint for both `current` and `change_required`. `review` and
`invalid_input` carry no fingerprint. `apply` prints the same JSON shape
without a fingerprint. `system --help` prints usage.

Commands exit with status 0 when the reply itself is a refusal. Read the
`result`; on `review`, stop and preserve the target. `plan` and `preview` never
write.

## Decisions

Setright checks every parent directory of each target, including `/`: it must
be a root-owned directory, not a symlink and not writable by group or others.
A missing parent, another owner, group/other write or a symlink stops for
`review` with a reason naming the target and the parent.

| Existing target | Decision |
| --- | --- |
| Missing | `create` without replacing a competing file |
| Same text, owner and mode | `none` |
| Same text, different owner or mode | `correct`, showing old and new values |
| Text listed in `replaces` | `replace` atomically, showing line differences |
| Other text | `review` with the content digest |
| Symlink, hard link, directory, other type | `review` |

Only regular files with one hard link and at most 64 KiB are read. Existing
files that are not valid UTF-8 stop for review. One `review` anywhere stops the
whole plan before any write. `apply` observes the whole declaration again under
the writer lock and returns `review` before its first write if any target is
unsafe, even when the approval is also stale.

## Publication and pending files

Each file is published through a hidden sibling named
`.NAME.setright-pending` in the same directory. A hidden name is ignored by
APT's `conf.d` loader and other loaders that skip dot files. The pending file
is a regular root-owned file with mode `0600` and one hard link, written
bounded to the declared text and synced with `fsync` before publication.

- Creation stages the pending file, then hard-links it into the target with a
  no-replace link, sets the declared mode and removes the pending name. A
  competing writer that creates the target first makes the link fail; Setright
  removes only its own pending file, leaves the competing target untouched and
  returns `review`.
- Replacement and correction rename the staged pending file over the target
  atomically, set the declared mode and sync the file and its directory.
  Replacement has a small unavoidable gap between the last check and rename.
  Setright checks the target immediately before and after its change and verifies
  the published bytes, owner, mode and single link from disk before reporting
  `applied`.
- The file and its parent directory are synced before verification.

After an interruption a pending file may remain. Plan removes it only if it is
a private root-owned regular file (`root:root`, mode `0600`, one link) whose
UTF-8 text is a prefix of the declared text (part or all of it, including an
empty prefix). Otherwise the target returns `review` with a reason naming the
target and pending path. Never delete pending files by pattern. A pending file
left by an interrupted replacement with a different mode or owner is unsafe and
needs review.

## Approval, locking and interruption

A plan fingerprint is SHA-256 over the exact declaration bytes, the Linux boot
identity (`/proc/sys/kernel/random/boot_id`) and the complete observation: every
parent's kind, owner, mode and identity; every target's kind, owner, mode, link
count, identity, length and content digest; and the pending entry. Changing the
declaration, boot identity or any observed field changes the fingerprint.

`apply` opens `/`, takes a nonblocking exclusive lock on it and holds it while
it loads the declaration, observes every target, publishes files in declaration
order and verifies them. A busy lock returns `review` with the first target
named. Under the lock it refuses a mismatched fingerprint as `stale_plan` before
its first write. It re-reads the declaration and re-observes each target
immediately before its change; a changed declaration or target stops the apply
(`stale_plan` before the first write, otherwise `incomplete`). A failure after
some files were published returns `incomplete`; plan again to see only the
remaining work. Termination between two files leaves the completed earlier file
and no pending file for the later one; the next plan lists only the remaining
file.

## Lab

The native lab runs as root in a disposable Linux container with no network and
writes only beneath `/root/setright-system-lab-<pid>` in that container. It
covers fresh creation, current repeat, wrong mode and owner, listed older text,
unexpected text (including stopping before the first of two writes), target and
parent symlinks, writable and foreign parents, hard links, a competing creator,
stale approval for declaration, observation and boot changes, termination
between two files, partial and full pending cleanup, unsafe pending files, and
the `units` refusal. The [verify workflow](../.github/workflows/verify.yml)
builds `system.main` and `system_lab.main` and runs the lab in a disposable
root container, never as root on the runner's `/etc`.
