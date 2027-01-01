# Guarded system steps

The `system` binary previews, plans and applies guarded changes to root-owned
files, system directories, live kernel settings and systemd units. A trusted
operator installs it and runs it as root on Linux; there is no daemon. The
declaration is one JSON document:

```json
{"version":2,"steps":[
 {"kind":"file","path":"/etc/example","text":"one\n","mode":"0644","replaces":["<sha256>"]},
 {"kind":"line","path":"/etc/default/example","key":"EXAMPLE_FLAG=","line":"EXAMPLE_FLAG=true","replaces":["EXAMPLE_FLAG=false"]},
 {"kind":"absent","path":"/etc/example.old","replaces":["<sha256>"]},
 {"kind":"link","path":"/etc/a","to":"/usr/share/a","replaces":["/usr/share/b"]},
 {"kind":"setting","name":"net.ipv4.tcp_congestion_control","value":"bbr","replaces":["cubic"]},
 {"kind":"unit","name":"example.timer","enabled":true,"active":true}]}
```

Owner is always `root:root`; `version` is `2`; `steps` has 1-32 entries and is
applied in the order written. Unknown fields, unknown kinds, duplicate targets
across kinds, duplicate paths including pending names, setting names or unit
names, and relative or noncanonical paths are invalid. `replaces` is optional.
For file and `absent` steps it lists lowercase SHA-256 digests of older text
that may be overwritten or removed. Each file has UTF-8 `text` of at most
64 KiB and a four-digit octal `mode` such as `"0644"`; setuid, setgid, sticky
and group/other write bits are invalid. The basename is at most 230 bytes so
its hidden pending sibling fits a Linux name. The declaration path is read
without following symlinks, bounded to 4 MiB, and must stay an unchanged regular
file; otherwise it is `invalid_input`.

A `line` step has a `path` that follows the file path rules and is unique across
steps. `key` is a literal prefix and `line` must start with it; both are single
lines of 1-1024 bytes with no newline or control characters. Without `line`, the
step removes the matching line. Each `replaces` entry is a single matching line
of the same kind and must not equal `line`. A `line` step never changes the file
mode, and a mode with setuid, setgid, sticky or group/other write bits stops for
`review`. An append or replacement whose result exceeds 64 KiB stops for
`review`.

An `absent` step has a unique `path` that follows the file path rules. Its
optional `replaces` entries are lowercase SHA-256 digests. It removes only a
listed regular file or an empty root-owned directory, never a symlink or a
non-empty directory, and never removes recursively.

Each link has a `path` that follows the file path rules, is not
`/run/setright-system.lock`, and is unique across steps including pending names.
Its `to` and each `replaces` entry are absolute canonical paths of at most 1024
bytes, and `replaces` must not contain `to`. A dangling destination is allowed;
Setright never checks that `to` exists.

Each setting has a unique `name` of 2-8 dot-separated components, each one or
more lowercase letters, digits, `_` or `-`, at most 128 bytes total. It maps
to `/proc/sys/<components joined by />`. A component cannot contain a dot;
settings with dotted interface names such as `eth0.100` are unsupported. Its
`value` and each `replaces` entry are 1-128 printable ASCII bytes without
leading or trailing space, and `replaces` must not contain `value`.

Each unit step has a bounded lowercase `.service` or `.timer` name without a
path or template instance, with both `enabled` and `active` true. Unknown
fields, missing booleans, false `enabled` or `active`, bad names and duplicate
names are `invalid_input`.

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
reasons name the target; unexpected content adds its SHA-256 digest for
`replaces`. For unexpected UTF-8 content, `preview` shows removed/added lines;
`plan` and `apply` JSON omit them. Preview prints one line per declared step in
declaration order. File and line steps show target, action, old/new mode and
owner, and line changes. An absent step shows target, action, current mode and
owner for an existing target, and its removed lines; a missing target shows
only `none`. When there is no new mode or owner, preview prints just
`mode: 0644` and `owner: root:root`. A link step shows target and action, such
as `/etc/example: replace` followed by `  - old` and `  + new` with the same
escaping. A setting step shows target and action, such as
`net.ipv4.tcp_congestion_control: set` followed by `  - cubic` and `  + bbr`
(or `  value: bbr` for `none`). A unit step shows target and action, for
example `apt-daily.timer: enable_and_start`, with a plain-English reason for
review.

`plan` prints one JSON line with every change in step order and a fingerprint:

```json
{"version":2,"result":"change_required","fingerprint":"<sha256>","changes":[{"kind":"file","target":"/etc/example","action":"create","new_mode":"0644","new_owner":"root:root","pending_removal":false,"added_lines":["one"]},{"kind":"line","target":"/etc/default/example","action":"replace","old_mode":"0644","new_mode":"0644","old_owner":"root:root","new_owner":"root:root","pending_removal":false,"removed_lines":["EXAMPLE_FLAG=false"],"added_lines":["EXAMPLE_FLAG=true"]},{"kind":"absent","target":"/etc/example.old","action":"remove","old_mode":"0644","old_owner":"root:root","removed_lines":["old"]},{"kind":"link","target":"/etc/a","action":"replace","old":"/usr/share/b","new":"/usr/share/a"},{"kind":"setting","target":"net.ipv4.tcp_congestion_control","action":"set","old":"cubic","new":"bbr"},{"kind":"unit","target":"example.timer","action":"enable_and_start"}]}
```

Results are `current`, `change_required`, `applied`, `stale_plan`, `review`,
`incomplete` and `invalid_input`. `changes` has one record per declared step in
order, with `kind` (`file`, `line`, `absent`, `link`, `setting` or `unit`),
`target` and `action`. File actions are `none`, `create`, `replace`, `correct`
or `review`; line actions are `none`, `replace` or `review`; absent actions are
`none`, `remove` or `review`; link actions are `none`, `create`, `replace` or
`review`; setting actions are `none`, `set` or `review`; unit actions are
`none`, `enable`, `start`, `enable_and_start` or `review`. File and line
records include `old_mode`, `new_mode`, `old_owner`, `new_owner`,
`removed_lines`, `added_lines`, `removed_no_newline`, `added_no_newline`,
`pending_path` and `pending_removal`. File and line changes always include
`pending_removal`, true when a pending file is removed and false otherwise;
other kinds omit it. Absent records include `old_mode`,
`old_owner`, `removed_lines` and `removed_no_newline` for an existing target
and never include `new_mode` or `new_owner`. Link and setting records put the
previous and desired destination or value in `old` and `new`; unit records have
only `target`, `action` and, for review, `reason`.
Empty fields are omitted, and `reason` appears only for review. `plan` has a
fingerprint for `current` and `change_required`; `review` and `invalid_input`
have none. `apply` prints the same shape without a fingerprint; `system --help`
shows usage. Commands exit 0 on refusals: read `result`, stop on `review` and
keep the target. `plan` and `preview` never write.

## Decisions

Setright checks every parent directory of each target path, including `/`: it
must be a root-owned directory, not a symlink and not writable by group or
others. Any unsafe parent stops for `review` naming the target and parent.

| Existing file target | Decision |
| --- | --- |
| Missing | `create` without replacing a competing file |
| Same text, owner and mode | `none` |
| Same text, different owner or mode | `correct` |
| Text listed in `replaces` | `replace` atomically, showing line differences |
| Other text | `review` with the content digest |
| Symlink, hard link, directory, other type | `review` |

For a `line` step, the target must already exist as a root-owned regular file
with one link, at most 64 KiB, valid UTF-8 and an accepted mode; otherwise
`review`. A line matches when it starts with the literal `key`.

| Matching lines | Decision |
| --- | --- |
| No match, `line` present | append `line`, adding a newline to the last line first if it has none |
| No match, `line` absent | `none` |
| One match equal to `line` | `none` |
| One match listed in `replaces` | `replace` in place, keeping every other byte and the mode |
| One match not listed in `replaces` | `review`, showing the line difference |
| More than one match | `review` |
| Append or replacement over 64 KiB | `review` |

For an `absent` step, every parent that exists must be safe; a missing parent
directory means `none`. A leftover pending sibling of the target path is
`review`.

| Existing absent target | Decision |
| --- | --- |
| Missing | `none` |
| Root-owned regular file with one link whose digest is listed in `replaces` | `remove`, showing the removed lines |
| Root-owned regular file with an unlisted digest | `review` with the digest |
| Other file owner, hard links, over 64 KiB, unsupported type | `review` |
| Root-owned empty directory | `remove` |
| Non-root-owned or non-empty directory | `review` |
| Symlink | `review` |

Regular files are read up to 64 KiB. File and line steps stop for review on
invalid UTF-8; an absent step still removes a listed digest when its bytes are
not UTF-8 and shows no removed lines.

| Existing link target | Decision |
| --- | --- |
| Missing | `create` without replacing an entry another writer creates first |
| Root-owned link to `to` | `none` |
| Root-owned link listed in `replaces` | `replace` atomically |
| Other link, file, directory, foreign owner, unsafe parent | `review` |

Link text is read without following it, bounded to 1024 bytes, and observed
with `lstat`, `readlink`, then `lstat` again for consistency. Non-UTF-8 or too
long link text stops for review. A regular file at a link path is always
`review`: the operator moves it away.

| Live setting value | Decision |
| --- | --- |
| Equal to `value` | `none` |
| Listed in `replaces` | `set`, write once and compare the read-back |
| Other value, missing, unsafe parent, not a root-owned writable regular file | `review` |

Setright walks from a root-owned `/proc/sys` without following symlinks and
checks that every directory on the way is procfs (`statfs` magic `40864`), a
root-owned directory not writable by group or others. The leaf must be a
root-owned regular file with owner write permission. Its value is read bounded,
one trailing newline is stripped, and a tab, invalid UTF-8 or more than 128
bytes stops for `review`. A setting changes only the running kernel; boot
settings stay ordinary files. Writing some settings makes the kernel do more,
for example `net.ipv4.tcp_congestion_control` with `bbr` loads the `tcp_bbr`
module; Setright reports only the setting and never runs `sysctl` or `modprobe`.

One `review` anywhere stops the whole plan before any write. `apply` observes
the whole declaration under the writer lock and returns `review` before its
first write if any step is unsafe, even when the approval is also stale.

A unit that is already enabled and active is `none`; otherwise Setright asks
to `enable`, `start` or `enable_and_start`. Missing, masked, static, failed,
changing, reload-needed, malformed or otherwise unsafe unit states are
`review` with a plain-English reason. Setright never runs `daemon-reload` or
restarts a unit.

## Publication and pending files

Each file and each `line` edit is published through a hidden sibling
`.NAME.setright-pending` in the same directory, ignored by loaders that skip
dot files. Setright creates it with no-replace semantics as a root-owned `0600`
file with one hard link, writes and syncs the declared text, sets the target
mode (the declared mode for a file, the existing mode for a line edit) and syncs
again before publication, so the target never appears with the staging mode.

Creation hard-links the pending file to the target without replacing an
existing file, verifies the link and removes the pending name. A competing
creator makes the link fail; Setright removes only its own pending file, leaves
the competing target untouched and returns `review`. Replacement, correction
and line edits rename the pending file over the target atomically and sync file
and directory. After staging completes, Setright re-observes the target through
the same directory handle and requires equality with the approved observation
before link or rename; on mismatch it removes only its own pending file, leaves
the target and stops. The last check and rename cannot be one atomic step; the
gap is small. Setright verifies published bytes, owner, mode and single link
from disk before reporting `applied`.

After an interruption, a pending file may remain. Plan accepts its removal only
when it is a root-owned regular file with one link and either mode `0600` with
text that is a prefix of the declared text, or the target mode with exactly the
declared text. If a crash happened between hard link and pending unlink, target
and pending are the same inode with two links, root:root, declared mode and
exact declared text; plan lists only pending removal and apply finishes. Every
other two-link state, pending file or ownership is `review`. Never delete
pending files by pattern. An `absent` step never creates or deletes a pending
sibling; a leftover pending sibling of its path is `review`.

An `absent` removal opens the verified parent directory without following
symlinks, checks the parent identity, re-observes the target through that
handle and requires it to match the approved observation. A directory is
removed with a non-recursive rmdir that also refuses a directory that became
non-empty. A target that changes type before the call is treated as stale.
Setright syncs the parent and reads the entry back to require it is gone.

A missing link is created with `symlinkat` directly at the target, which never
replaces an existing entry; `EEXIST` means a competing writer and stops. A
replacement creates the hidden pending sibling link, syncs the directory, then
renames it over the target and syncs the directory again; the directory is
synced after each link change. If a crash leaves a pending link, the next plan
accepts a root-owned pending link whose text equals `to` and apply finishes by
renaming it over the target. Every other pending entry is `review`. Never
delete pending links by pattern.

## Approval, locking and order

A plan fingerprint is SHA-256 over the exact declaration bytes, the Linux boot
identity (`/proc/sys/kernel/random/boot_id`) and the complete observation: every
parent's kind, owner, mode and identity; every target's kind, owner, mode, link
count, identity, length and content digest, with an absent directory recording
whether it is occupied; every file and line pending entry; every link's kind,
owner, identity and exact link text (bound as a digest) including its pending
entry; each setting's path, parent safety and metadata, entry kind, owner, mode
and raw content digest and stripped value, with procfs inode identity zeroed
because the kernel allocates procfs inodes lazily; and each unit's complete
`UnitState` (load state, unit-file state, active state, fragment, drop-ins,
reload flag and invocation ID). Changing the declaration, boot identity or any
bound observation field changes the fingerprint.

`apply` opens `/run/setright-system.lock` without following symlinks, checks
that it is a root-owned regular file with mode `0600` and one hard link, takes a
nonblocking exclusive lock on it and leaves the file in place. The lock path is
reserved and cannot be a target. A busy lock returns `review` before any change.
Under the lock `apply` loads the declaration once and uses those bytes
throughout; it does not re-read the declaration during or after publication.
It observes every step, refuses a mismatched fingerprint as `stale_plan` before
its first write, and re-observes each step immediately before acting. A fresh
observation must equal the approved observation; otherwise apply stops. Steps
are applied in declaration order. A setting write happens once in a single
write call and is read back and compared; Setright never retries, rolls back or
runs `sysctl` or `modprobe`. A setting that cannot be opened for writing
returns `review` with the kernel error name. A refused write whose read-back
still shows the old value returns `review` with the kernel error name if no
earlier change was made, and `incomplete` otherwise; any other read-back
returns `incomplete`. If a
file or line change alters a unit's state or `NeedDaemonReload`, the unit step
stops as `incomplete` instead of guessing. An already correct system returns
`current`, writes nothing and runs no `systemctl` command other than `show`.
Before any change it reports `review` or `stale_plan`; once any step has
changed, any later stop reports `incomplete`.
Plan again to see only the remaining work.

## Lab

The file lab runs as root in a disposable Linux container with no network and
writes only beneath `/root/setright-system-lab-<pid>` in that container. It
covers creation, repeat, wrong mode and owner, listed older text, unexpected
text (preview lines and stopped-before-write), escaping, late target edits,
competing creators and partial publication, target and parent symlinks,
writable and foreign parents, hard links, stale approval for declaration,
observation and boot changes, termination between files, partial, declared-mode
and two-link pending recovery, unsafe pending files, the writer lock, line
replace, append, remove and current checks with preserved mode, exact and
oversized 64 KiB line edits, line unexpected and multiple-match review, partial
line recovery, line late edit and kill
between a line edit and an absent removal, absent listed file and empty
directory removal, unlisted digest review, absent missing parent as `none`,
unsafe parent, symlink, leftover pending sibling and non-empty directory
review, absent late rechecks, link create and repeat, listed replace, unlisted
link, regular file and directory at a link target, foreign-owned link, unsafe
parent, competing link creator, late link target change, pending link recovery,
unsafe pending link, a bad link blocking a file write, mixed step order in
preview, plan and apply, read-only setting plan, preview, current, stale and
review checks including missing settings, and an invalid unit step. The
[verify workflow](../.github/workflows/verify.yml) builds `system.main` and
`system_lab.main` and runs the lab in a disposable root container, never as
root on the runner's `/etc` and without writing settings.

The hosted unit lab in [units.yml](../.github/workflows/units.yml) runs the real
`system` binary against disposable `setright-lab-*` systemd units, a file and a
link in a root-owned disposable directory: fresh apply of a file, link and unit
in one plan, repeat current without changing an invocation ID or link identity,
stopped and disabled timers, a review unit stopping the file write, a kill after
the link change followed by a plan listing only the remaining unit changes, an incomplete stop
after a partial change, and a real settings trial in a new network namespace:
set `net.ipv4.ip_default_ttl`, repeat current, compare the plan fingerprint
across `drop_caches`, an unlisted value stopping a file write, a late live
change making the plan stale, a kernel-refused value, `system-cut` after the
setting change leaving only the unit, and a host value check after deleting the
namespace. The disposable trial helper
`system-cut N FILE --plan FINGERPRINT` runs the real apply path and SIGKILLs
after the Nth completed file, link, setting or unit change before printing a
reply; it refuses unless `/proc/cmdline` marks the system disposable or it runs
in the lab.
