# Guarded system steps

The `system` binary previews, plans and applies guarded changes to root-owned
and local user-owned files, system directories, downloaded files, live kernel settings, Debian or
Ubuntu packages, systemd units, local accounts and groups, checks and programs.
A trusted operator installs it and runs it as root on Linux or macOS; there is no daemon.

## Windows check lab

The experimental Windows build supports `system.exe plan FILE` for `check`
steps only. **Planning runs the scripts as administrator.** Use a trusted
declaration and scripts that only read state. Setright checks file permissions
but cannot enforce what the scripts do.

```yaml
version: 2
steps:
  - kind: check
    name: status
    run: ['C:\Checks\status.ps1', 'local']
    equals: ready
```

Use a full `C:\` path with ASCII letters, digits, spaces, dots, underscores
and hyphens. The `.ps1` file must have one link. Setright checks every parent
and refuses reparse points and untrusted write access. Only the system copy of
Windows PowerShell may run the script. It must belong to TrustedInstaller and
have exactly one other name, in the PowerShell component directory in WinSxS.

Setright respects the effective Windows PowerShell execution policy.
`Restricted` blocks script checks and returns `review`. If the policy requires a
signature, the script must satisfy that requirement.

Checks run in order with `-NoProfile -NonInteractive -File`. Emit UTF-8;
Setright treats CRLF as LF. Each check has 30 seconds and a 64 KiB output
limit. The plan reports all failed checks for review. A successful plan reports
`current`. There is no approval fingerprint or apply command. `wait`,
`undo_after` and other step kinds are refused before any script runs.

## macOS

On macOS Setright runs as root for `file`, `directory`, `line`, `link`,
`absent`, `download`, `check` and `program` steps, with the same plan, apply,
review and pending rules.

- `/etc`, `/var` and `/tmp` are links and are not translated: a step path,
  program or file test at or below them is `invalid_input` and says to write
  `/private/...` instead.
- Owner is `root:wheel`; checks and programs use `HOME=/var/root`.
- State, downloads, writer lock, program lock and program log live in
  `/private/var/db/setright` (`root:wheel` `0700` under a `root:wheel` `0755`
  parent); the program wrapper locks with `/usr/bin/lockf`.
- Boot identity comes from `/usr/sbin/sysctl -n kern.bootsessionuuid`.
- `unit`, `setting`, `packages`, `package_lists`, `group`, `user`, a file or
  directory `owner` or `group`, `secret`, a program `user`, a download `member` and
  `undo_after` are `invalid_input`.

`examples/homebrew.sh` is a `program` script that keeps declared Homebrew
formulae installed and current through `brew as-brew-user`. The macOS root lab
in `src/system_macos_lab.blood` runs on GitHub's macOS machine.

The declaration is one YAML file:

```yaml
# Comments are allowed.
version: 2
undo_after: 600
steps:
  - kind: directory
    path: /etc/example.d
    mode: "0755"
  - kind: file
    path: /etc/example.d/10-example
    mode: "0644"
    text: |
      one
      two
    replaces: [ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff]
  - kind: file
    path: /etc/sudoers.d/10-example
    mode: "0440"
    text: |
      deploy ALL=(root) NOPASSWD: /usr/bin/id
    test: [/usr/sbin/visudo, -cf, "{}"]
  - kind: file
    path: /etc/example.d/20-once
    mode: "0644"
    text: ""
    once: true
  - kind: line
    path: /etc/default/example
    key: EXAMPLE_FLAG=
    line: EXAMPLE_FLAG=true
    replaces: [EXAMPLE_FLAG=false]
  - kind: absent
    path: /etc/example.old
    replaces: [ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff]
  - kind: link
    path: /etc/localtime
    to: /usr/share/zoneinfo/Etc/UTC
  - kind: download
    path: /usr/local/bin/example
    url: https://example.com/example-1.2.tar.gz
    sha256: ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff
    member: example-1.2/example
    file_sha256: ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff
    mode: "0755"
  - kind: download
    path: /usr/local/bin/ours
    from: ours
    sha256: ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff
    mode: "0755"
  - kind: setting
    name: net.ipv4.ip_forward
    value: "1"
    replaces: ["0"]
  - kind: package_lists
  - kind: packages
    names: [restic, sqlite3]
  - kind: group
    name: deploy
    gid: 1500
  - kind: user
    name: deploy
    uid: 1500
    group: deploy
    groups: [docker]
    home: /home/deploy
    shell: /bin/bash
  - kind: file
    path: /home/deploy/app.conf
    mode: "0640"
    text: |
      listen=127.0.0.1:8080
    owner: deploy
    group: deploy
  - kind: unit
    name: example.service
    idle: true
  - kind: unit
    name: slow.service
    enabled: true
    active: true
    wait: 120
    restart_on: [/etc/example.d/10-example]
    reload_on: [/etc/default/example]
  - kind: unit
    name: old.timer
    enabled: false
    active: false
  - kind: check
    name: service answers
    run: [/usr/bin/curl, -fsS, "http://127.0.0.1:8080/health"]
    contains: ["ok: true"]
    wait: 60
  - kind: program
    name: example build
    run: [/usr/local/sbin/example-build, /etc/default/example]
    after: [/etc/default/example]
    user: deploy
    wait: 300
```

The file holds one YAML 1.2 document. Comments are fine. Duplicate keys, anchors,
aliases, tags, merge keys and JSON files are refused. YAML reads some unquoted
text as another type, so Setright refuses `mode: 0644` and `value: 1` and asks for
quotes. Errors name the line and column. Replies are JSON.

Owner and group default to `root:root`; a `file` or `directory` step may set
optional `owner` and `group` local account and group names using the same name
rules as user and group steps. `owner` alone means that account's main group;
`group` alone means root with that group, and setuid or setgid modes are refused
when either field is set. `version` is `2`; `steps` has 1-128 entries and is
applied in the order written. `undo_after` is optional and sets the confirmation
duration in seconds from 30 to 3600, counted from before the first change; it is
part of the declaration and its fingerprint. All `wait` values together,
with 20 seconds for a unit that sets `active` without one, must be less than
`undo_after`. Unknown fields, unknown kinds,
duplicate targets across kinds (several `packages` steps share target `packages`
but must name disjoint packages), duplicate paths including pending and backup
names,
setting names or unit names, and relative or noncanonical paths are invalid.
`replaces` is optional.
For file and `absent` steps it lists lowercase SHA-256 digests of older content
that may be overwritten or removed. Each file has UTF-8 `text` of at most
64 KiB, or an encrypted `secret` instead of `text` (see [Secrets](#secrets)),
and a four-digit octal `mode` such as `"0644"`; setuid, setgid and
sticky bits such as `"2755"` and `"4750"` are allowed when declared, while
group/other write bits are invalid. The basename is at most 230 bytes so its
hidden pending and backup siblings fit a Linux name. A file step may set
`"once":true` and may declare `test` as 1-64 entries: an absolute canonical
program path and arguments of 1-1024 printable bytes. At most one argument may
be `{}`, and it must be the whole argument. The declaration path is read
without following symlinks, bounded to 16 MiB, and must stay an unchanged regular
file; otherwise it is `invalid_input`.

Each `directory` step has a unique `path` that follows the file path rules and a
four-digit octal `mode` with the same restrictions as files. It creates only the
last path component; the parent must already exist or be created by an earlier
`directory` step.

With `owner` or `group`, where a `file` or `directory` step lies decides whose
rights Setright uses; see [Files of another user](#files-of-another-user).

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
listed regular file of at most 512 MiB or an empty root-owned directory, never
a symlink or a non-empty directory, and never removes recursively.

Each link has a `path` that follows the file path rules, is not reserved, and is
unique across steps including pending names.
Its `to` and each `replaces` entry are absolute canonical paths of at most 1024
bytes, and `replaces` must not contain `to`. A dangling destination is allowed;
Setright never checks that `to` exists.

A `download` step writes one root-owned regular file from an `https` URL or a
file next to the declaration. It has a unique `path` following the file path
rules and a four-digit octal `mode` with the same restrictions as files.
Exactly one of `url` and `from` is required. `sha256` is a required lowercase
SHA-256 digest: the archive or direct file for `url`, the source file for
`from`. With `url`, `member` takes one regular file out of a `.tar.gz`,
`.tar.xz` or `.zip` archive and requires `file_sha256`, the member's SHA-256;
`file_sha256` without `member` is invalid. A direct URL omits both. `from` is a
basename with no slash, resolved beside the declaration, also when the
declaration's own path is relative, and must be a
root-owned regular file not writable by group or others under safe parents.
`replaces` lists lowercase SHA-256 digests of old installed files that may be
replaced. URLs are 9-2048 printable ASCII bytes starting with `https://`.

Each setting has a unique `name` of 2-8 dot-separated components, each one or
more lowercase letters, digits, `_` or `-`, at most 128 bytes total. It maps
to `/proc/sys/<components joined by />`. A component cannot contain a dot;
settings with dotted interface names such as `eth0.100` are unsupported. Its
`value` and each `replaces` entry are 1-128 printable ASCII bytes without
leading or trailing space, and `replaces` must not contain `value`.

Each unit step has a bounded lowercase `.service` or `.timer` name without a
path. An instance name such as `backup@home.service` has a nonempty instance of
lowercase letters, digits, `_`, `.` or `-`, without `..`, and the whole name is
at most 64 bytes. The template file `/etc/systemd/system/name@.service` and its
drop-ins count as the unit's own files. Without `enabled` and `active`, the step
only makes sure systemd has loaded the current unit file. Give both `true`, both
`false`, `enabled: true` alone, `active: true` alone or `active: false` alone:
both true manages enablement and activity; both false disables and then stops;
`enabled: true` alone enables without starting and leaves a running or stopped
unit as it is; `active: true` starts without changing enablement and accepts
static units; `active: false` stops without changing enablement and accepts
static units. Mixed true and false, `enabled: false` alone and other combinations
are invalid. `wait` is an integer from 1 to 900 seconds, default 20, allowed when
`active` is given; it limits start, restart, service reload and stop of that
step, not enable, disable or daemon-reload. Unknown fields, non-boolean `enabled`
or `active`, non-integer `wait`, bad names and duplicate names are
`invalid_input`. `restart_on` and `reload_on` are optional lists of unique
canonical paths naming targets of earlier `file`, `line`, `link` or `download` steps; both
require `enabled` and `active` both true, are invalid on a timer, are at most 128
entries each, and a path may not appear in both. They may not name an `absent`
step because a removed watched path stays missing and would fire on every run.
`idle` may be `true` only on a load-only `.service` unit; it is invalid with
`enabled` or `active`, on a timer, and when `false`.

A `packages` step installs named Debian or Ubuntu packages. A declaration may
have several `packages` steps, each with target `packages`; a package name may
appear in only one of them. `names` has 1-64 unique Debian package names of
1-64 lowercase letters, digits, `+`, `-` or `.`, starting with a letter or
digit. Versions, architectures and options are invalid. A package name means
the package for the machine's own architecture or `all`; rows for other
architectures do not satisfy it. Every named package must end up installed;
any installed version is accepted, and this kind never upgrades, downgrades or
removes a package. Every named package is also marked as manually installed, so
`apt autoremove` leaves it alone; when only that mark is missing, the action is
`correct`. A `packages` step after a `package_lists` step that plans a
refresh is `pending` when it needs to install packages; its reason names the
missing packages. Apply simulates it again at its own place with the same
limits, and its reply record lists the exact versions installed. When an earlier
`packages` step already brought a part of what a later one planned, the later
one installs the rest, and its reply record lists only that.

A `package_lists` step has no fields and a declaration may have at most one.
It has target `package_lists` and is `none` when no file under `/etc/apt` or
`/usr/share/keyrings` changed after the last successful refresh and every
package named by a later step is known. It is `refresh` otherwise: when a
watched file changed, when the refresh record is missing, when an earlier step
in the declaration changes a watched file, or when a later named package is
unknown to apt. Setright runs `apt-get update` with
`APT::Update::Error-Mode=any` and writes `/var/lib/setright/apt-refresh` as a
root-owned `0600` file holding the digest of the watched files after success.
Setright does not use apt list timestamps to decide, because they keep old
dates when a source fails and do not advance when nothing changes. When apt
cannot fetch a package during an install, Setright removes the record, so the
next plan refreshes the lists. A failed
refresh ends `incomplete`, names the failing source and runs no later step.
Write keys as `file` steps with ASCII armor (`.asc`) under a watched directory
and refer to them with `signed-by`; binary keys are unsupported.

A `group` step creates a local group when missing. `name` is 1-32 lowercase
letters, digits, `_` or `-`, starting with a letter or `_`. `gid` is optional
and 1 to 4294967294; without it the plan says the system picks the gid.
`system` selects the system group range when the group is created. An existing
group with another gid stops for `review`.

A `user` step creates a local user when missing and adds missing groups to an
existing one. `name` and `group` follow the group name rules; `group` is the
main group. `uid` is optional and 1 to 4294967294; without it the plan says
the system picks the uid. `groups` is an optional list of at most 32 unique
extra group names and must not name the main group. `home` is an absolute
canonical path, `shell` an absolute canonical path, `comment` optional
printable ASCII without `:`, `system` selects the system account range on
creation, and `create_home` defaults to `true`; `false` leaves the home folder
uncreated. Setright never deletes an account or its files and never changes a
password; new accounts are created locked. It handles local accounts only: a
name or id that getent finds outside the local files stops for `review`.
Existing extra groups an existing user has are left alone. A group created by
an earlier `group` step or by an earlier `packages` step may satisfy a later
`user` step; the plan names it as provided. If `create_home` is true, the home
tree matches `useradd -m`: it copies `/etc/skel` and takes its mode from
`/etc/login.defs` (`HOME_MODE`, else `UMASK`, else `0755`). The home is staged
as a hidden `.NAME.setright-pending` directory in the same parent; that pending
name is reserved against declared paths, and a leftover pending directory is
removed and rebuilt. If `create_home` is true and the home folder already exists
with another owner, is not a directory, or its parent is missing or unsafe, the
step stops for `review`. Another uid, home, shell, comment or main group stops
for `review`, and so does a name or id that already belongs to someone else.
With `undo_after`, an account change stops for `review` before any change.

A `check` step runs one declared command to read state and changes nothing.
`name` is 1-128 bytes, unique across targets, with no control characters.
`run` has 1-64 entries: an absolute canonical program path and arguments of
1-1024 bytes each. `equals`, each `contains` entry and each `lacks` entry are
1-1024 bytes with no control characters; `contains` and `lacks` each have at
most 32 entries. Give at most one of `equals` and `contains`; `lacks` may
accompany either. `wait` is an optional integer from 1 to 900 seconds; without
it a check runs once as before. There are no shell, regex, JSON, retry or
exit-code fields.
**Only read commands may be declared:** checks run during `plan` before
approval and again during `apply`. The command runs with `LC_ALL=C`, `LANG=C`,
`PATH=/usr/sbin:/usr/bin:/sbin:/bin` and `HOME=/root`, must exit 0, and is
stopped after 30 seconds or 64 KiB of output. `equals` compares stdout with
trailing newlines removed; `contains` requires every declared text literally
in stdout and `lacks` requires none of them. Command output is never shown in
replies or previews.

## Commands

```sh
system preview FILE
system plan FILE
system apply FILE --plan FINGERPRINT
system confirm FILE --plan FINGERPRINT
system undo
system --version
```

`--version` prints the release version, or `0.0.0` for a build without one.

`preview` prints target, action, old/new mode and owner, and removed/added
lines. Owner names come from local accounts and groups when known and fall back
to numeric ids; public plan, preview and reply never include internal owner ids. It escapes backslash as `\\`, tab/CR/LF as `\t`, `\r`, `\n`, other C0
and DEL as `\xHH`, and C1 controls U+0080-U+009F as `\xHH`. A line without a
trailing newline adds a literal `\ No newline at end of file` marker. Review
reasons name the target; unexpected content adds its SHA-256 digest for
`replaces`. For unexpected UTF-8 content, `preview` shows removed/added lines;
`plan` and `apply` JSON omit them. Preview prints one line per declared step in
declaration order. File and line steps show target, action, old/new mode and
owner, and line changes; a file step with `once` also shows `once: true`, a file
test shows `test: <command>` with escaped arguments, a file `pending` on its
test shows `fails now: ...` and `checked again after the changes above it`, and a
leftover backup shows `remove backup: <path>`. A directory step shows target, action and old/new mode
and owner without line changes. An absent step shows target, action, current mode and
owner for an existing target, and its removed lines; a missing target shows
only `none`. When there is no new mode or owner, preview prints just
`mode: 0644` and `owner: root:root`. A link step shows target and action, such
as `/etc/example: replace` followed by `  - old` and `  + new` with the same
escaping. A setting step shows target and action, such as
`net.ipv4.tcp_congestion_control: set` followed by `  - cubic` and `  + bbr`
(or `  value: bbr` for `none`). A download step shows target, action, old/new
mode and owner, and `sha256` of the installed file, without archive or file
bytes; ` (needs a program from an earlier packages step)` follows the action when
that applies. A unit step shows target and action, for
example `apt-daily.timer: enable_and_start` or `old.timer: disable_and_stop`,
with a plain-English reason for review. When a unit reloads first, preview puts
`reload, ` before its action,
for example `example.timer: reload, enable_and_start`; a daemon reload alone
shows `reload`, and a service reload shows `reload_service` or
`enable_and_reload_service`. A missing unit allowed by an earlier `packages` step adds
` (provided by earlier packages step)` after the action. A `packages` step
shows `packages: install` (or `none`) followed by one line per package with
its name, version, architecture and origin when apt gives one, for example
`  restic 0.14.0-1+b5 amd64 Debian:12.15/oldstable`; a review or pending
shows only the reason. A `package_lists` step shows `package_lists: none` or
`package_lists: refresh`, or `package_lists: review` with a reason. A `check`
step shows its name and action, for example
`architecture: none`, or `architecture: pending` followed by `fails now: ...`,
`checked again after the changes above it` and, when it has a `wait`,
`waits up to N seconds during apply`, or `architecture: review` with a reason.
A check reason names the exit code or signal, `equals`, or the
`contains` or `lacks` declaration text, and never includes command output. A
`program` step shows its name and action, for example `locale: none`, or
`locale: run` followed by the check lines, or `locale: pending` followed by
`changes can't be shown yet` and `script runs after those steps if its check
asks`, or `locale: review` with a reason. A program reason names the failed
script check without apply output. A program with `user` or `wait` also shows
`  user: NAME` or `  wait: SECONDS seconds` before its lines or reason. A
`group` step shows target, action and gid, or `(system picks)`. A `user` step
shows target, action, uid or `(system picks)`, main group, added groups, shell,
home, comment when given, `create home: PATH` when it will create a missing
home folder, and `remove pending: PATH` when it will remove a leftover home
pending folder.

`plan` prints one JSON line with every change in step order and a fingerprint:

```json
{"version":2,"result":"change_required","fingerprint":"<sha256>","changes":[{"kind":"directory","target":"/etc/example.d","action":"create","new_mode":"0755","new_owner":"root:root"},{"kind":"file","target":"/etc/example","action":"create","new_mode":"0644","new_owner":"root:root","pending_removal":false,"added_lines":["one"]},{"kind":"line","target":"/etc/default/example","action":"replace","old_mode":"0644","new_mode":"0644","old_owner":"root:root","new_owner":"root:root","pending_removal":false,"removed_lines":["EXAMPLE_FLAG=false"],"added_lines":["EXAMPLE_FLAG=true"]},{"kind":"absent","target":"/etc/example.old","action":"remove","old_mode":"0644","old_owner":"root:root","removed_lines":["old"]},{"kind":"link","target":"/etc/a","action":"replace","old":"/usr/share/b","new":"/usr/share/a"},{"kind":"setting","target":"net.ipv4.tcp_congestion_control","action":"set","old":"cubic","new":"bbr"},{"kind":"unit","target":"example.timer","action":"enable_and_start"}]}
```

Results are `current`, `change_required`, `applied`, `stale_plan`, `review`,
`incomplete` and `invalid_input`. `changes` has one record per declared step in
order, with `kind` (`directory`, `file`, `download`, `line`, `absent`, `link`,
`setting`, `packages`, `package_lists`, `group`, `user`, `unit`, `check` or
`program`), `target` and `action`. File and download actions are `none`, `create`, `replace`,
`correct` or `review`; group actions are `none`, `create` or `review`; user
actions are `none`, `create`, `correct` or `review`; directory actions are
`none`, `create`, `correct` or `review`; line actions are `none`, `replace` or
`review`; absent actions are `none`, `remove` or `review`; link actions are
`none`, `create`, `replace` or `review`; setting actions are `none`, `set` or
`review`; `packages` actions are `none`, `install`, `correct`, `pending` or `review`;
`package_lists` actions are `none`, `refresh` or `review`; unit actions
are `none`, `reload`, `reload_service`, `enable`, `disable`, `stop`,
`disable_and_stop`, `start`, `restart`, `enable_and_start`,
`enable_and_restart`, `enable_and_reload_service` or `review`; check actions
are `none`, `pending` or `review`; program actions are `none`, `run`, `pending`
or `review`. A `packages` record has target `packages`
and a `packages` array of `name`, `version`, `architecture` and, when apt
reports one, `origin`; it lists the installed packages for `none` and the
complete simulated install set, dependencies included, for `install`, and the
packages to mark for `correct`. A
pending `packages` record has a `reason` naming the packages and no `packages`
array; apply replaces it with the install record and exact versions. A
`package_lists` record has target `package_lists`, `action` and, for review, a
`reason`. Unit
records also include `"reload":true` when the step reloads before its action
and `"provided":"packages"` when a missing unit relies on an earlier `packages`
step; they are omitted otherwise. Group records include `gid` when known. User
records include `uid` when known, `group`, `add_groups`, `home`, `shell`,
`comment` when given, `create_home` when true, `home_missing` when a new account
gets no home folder and none is there, `provided` when an added group
relies on an earlier step, and `pending_path` and `pending_removal` when a
leftover home pending folder is removed. File and line
records include `old_mode`, `new_mode`, `old_owner`, `new_owner`,
`removed_lines`, `added_lines`, `removed_no_newline`, `added_no_newline`,
`pending_path` and `pending_removal`. File and line changes always include
`pending_removal`, true when a pending file is removed and false otherwise;
other kinds omit it. A file record with a test includes `test`, one with `once`
includes `"once":true`, and leftover backup records include `backup_path`, plus `backup_removal`
when only removing it. Download records also include `sha256` of the installed
file, the same `pending_path` and `pending_removal` fields as files, and never
archive or file bytes. Directory records include `old_mode`, `new_mode`,
`old_owner` and `new_owner` and omit line and pending fields. Absent records include `old_mode`,
`old_owner`, `removed_lines` and `removed_no_newline` for an existing target
and never include `new_mode` or `new_owner`. Link and setting records put the
previous and desired destination or value in `old` and `new`; unit records
otherwise have only `target`, `action` and, for review, `reason`. A check
record has `target`, `action` and, for pending or review, `reason` naming the
failed expectation without command output; a pending check with `wait` also has
`wait`. A program record has `target`,
`action`, `lines` with the check lines for `run`, and `reason` for pending or
review; it also has `user` when declared and `wait` when declared. Apply output
never appears. Empty fields are omitted, and `reason`
appears for review and for a pending check or program. `plan` has a fingerprint
for `current` and `change_required`; `review` and `invalid_input` have none.
`apply` prints the same shape without a fingerprint and includes
`"undo_after":SECONDS`, the configured duration counted from before the first
change, while confirmation is pending; `system --help` shows usage. Commands
exit 0 on refusals: read `result`, stop on `review` and keep the target.
`system undo` exits nonzero when it fails so the timer service retries. `plan`
and `preview` never change targets; a `packages` step creates a temporary
directory under `/run` for apt's answer and removes it when the simulation ends.

## Decisions

Setright checks every parent directory of each target path, including `/`: it
must be a root-owned directory, not a symlink and not writable by group or
others. Any unsafe parent stops for `review` naming the target and parent. So
does creating or replacing an entry in a setgid parent whose group isn't root,
because the new entry would get that group. A
missing parent also stops for `review`, except for a `file`, `link`,
`download` or `directory` step when an earlier `directory` step in the same
declaration creates it; nothing else may be missing, and `line` still needs its
file to exist. The plan allows this ahead of time from one observation. At the apply
recheck, a parent may differ from the approved observation only in two ways: a
parent that was missing may now be the root-owned directory the earlier step
declared, with its declared mode and safe, with a new device and inode, and the
target must still be missing; or a parent that was a root-owned safe directory
may now have the declared mode of an earlier `directory` step in the same
declaration that corrects it from the approved old mode to its new mode, with
the same device and inode. The corrected-parent allowance applies to every path
kind. An unsafe parent at plan time still stops for `review`. Everything else
must match. One shared path helper checks this for all path kinds.

| Existing file target | Decision |
| --- | --- |
| Missing | `create` without replacing a competing file |
| Same text, owner and mode | `none` |
| Same text, different owner or mode | `correct` |
| Text listed in `replaces` | `replace` atomically, showing line differences |
| Other text | `review` with the content digest |
| Symlink, hard link, directory, other type | `review` |

With `once: true`, an existing root-owned or foreign-owned regular file with one
link is `none` whatever its text, mode or owner; a symlink, hard link, directory
or other type still stops for `review`. A missing file is still created.

A file `test` command uses the same trust rule, environment (`LC_ALL=C`,
`LANG=C`, `PATH=/usr/sbin:/usr/bin:/sbin:/bin`, `HOME=/root`), 30-second timeout
and 64 KiB output limit as a `check` step, and its output is never shown in
previews or replies. A missing, untrusted, timed-out, loud or non-UTF-8 test
stops for `review` before any change, or ends `incomplete` after a change.
A missing program or a failing test can be deferred by an earlier planned change
the same way as a `check` step: a file that needs a change keeps its action and
is tested at its own place during apply, while an already correct file becomes
`pending` and is tested again there, ending `incomplete` if it still fails. An
untrusted program always stops for `review`; without an earlier planned change a
missing program also stops for `review`.

Use the `{}` form when the tool can check one file by the path it is given, such
as `["/usr/sbin/visudo","-cf","{}"]` for `/etc/sudoers.d` files. Setright stages
the candidate as `.NAME.setright-pending` in the target directory with its final
owner and mode, never with broader access than the final file, and runs the test
with the staged path before publication. If it fails, the old file is never
touched and the pending file is removed. Tools that judge a file by its folder
or name (for example `sudoers.d` ignores names containing a dot) need a tool
that checks the explicit path, as `visudo -cf` does.

Use the form without `{}` when the program can only judge the whole
configuration, such as `["/usr/sbin/sshd","-t"]`. Setright publishes the new
file, runs the test, and on failure restores the old bytes, mode and owner from
a hidden `.NAME.setright-backup` sibling right away; a file that did not exist
before is removed again. Before replacing, Setright hard-links the old file to
that backup and syncs the directory, so a kill leaves the old file recoverable.
Whenever the target file is already correct, every plan and apply runs the test;
a failing test there stops for `review` (or is `pending` when an earlier change
is planned) and never reports `current`. A leftover backup whose target is
correct is removed after a passing test; a backup beside a target that needs
replacement or has an unexpected shape stops for `review`. When a correct file
fails its test beside a valid leftover backup, the reason also says the old file
is kept at the backup path. `test` output is hidden in both forms. With
`undo_after`, the undo record still restores the old file without rerunning the
test.

| Existing directory target | Decision |
| --- | --- |
| Missing with a safe or earlier-created parent | `create` root-owned with exactly the declared mode, whatever the umask |
| Root-owned directory with the declared mode | `none` |
| Root-owned directory with another mode | `correct` the mode |
| Other owner, symlink, regular file, other type | `review` |
| Unsafe parent, or missing parent without an earlier directory step | `review` |

### Files of another user

These rules hold for a `file` or `directory` step with `owner` or `group`.

- **Root's place:** every parent passes the root safety rule. Setright works as
  root and sets owner and group on the open file before it goes live.
- **The owner's place:** it starts at the first parent that belongs to the
  declared owner. Parents above it pass the root safety rule. From there on,
  every parent is a real directory of the same owner, and not writable by
  everybody unless it is sticky.
- **Rights in the owner's place:** Setright reads and writes with the owner's
  user and main group and no other groups, and opens each folder from the one
  above it. Swapped files, links and pipes only reach what the owner could reach
  alone.
- **One call stays root:** giving an open file or folder of the owner a declared
  group that the owner isn't in.
- **Getting root back:** it happens before the next step, also after an error.
  If Setright can't change between root and the owner, it exits with 101. If it
  still has root's capabilities as the owner, it exits with 102. Both print one
  line to stderr.
- **Review:** anything else among the parents, such as a link or a folder of a
  third user. So is a new entry in a setgid folder, unless that folder is
  `root:root`.
- **Limit:** a folder that the owner mounted through FUSE can make Setright
  wait, because the owner answers its reads.

| What is there | Decision |
| --- | --- |
| Nothing | `create` with the declared owner and group |
| Declared content with right owner, group and mode | `none` |
| Declared content with right owner but another mode or group | `correct` |
| Listed content with right owner | `replace` by rename |
| Root-owned file with declared or listed content, in root's place | `replace` by rename with the new owner |
| Root-owned empty directory, in root's place | `correct` owner, group and mode |
| Root-owned directory with entries | `review` |
| Any other owner, or unlisted file content | `review` |

- **Missing account, group or home folder:** `pending` when an earlier `user` or
  `group` step creates it, otherwise `review`. At its turn apply looks again and
  may only create, never replace.
- **Pending file after an interruption:** the next plan recognises it and the
  next run removes it. In the owner's place it must be a regular file of the
  owner with one link. In root's place it must be a private prefix or exact copy
  of the declared text, owned by root or as declared. Anything else is `review`.
- **`test`** is refused with an owner other than root: it runs as root, and the
  owner could change the file meanwhile. `once` works in both places.
- **`undo_after`** stops for `review` before any change.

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
| Root-owned regular file with one link whose digest is listed in `replaces` | `remove`, showing removed lines only for text up to 64 KiB |
| Root-owned regular file with an unlisted digest | `review` with the digest |
| Other file owner, hard links, over 512 MiB, unsupported type | `review` |
| Root-owned empty directory | `remove` |
| Non-root-owned or non-empty directory | `review` |
| Symlink | `review` |

File and line steps read up to 64 KiB and stop for review on invalid UTF-8. An
absent step reads up to 512 MiB. It still removes a listed digest when the file
is over 64 KiB or not UTF-8, but shows no removed lines.

| Existing download target | Decision |
| --- | --- |
| Missing | `create` without replacing a competing file |
| Regular file with the declared SHA-256, owner and mode | `none` |
| Regular file with the declared SHA-256, different owner or mode | `correct` owner and mode in place, syncing and reading back |
| Regular file with an unlisted SHA-256 | `review` with the content digest |
| Regular file with a listed SHA-256 | `replace` atomically by rename |
| Symlink, directory, other type, multiple hard links, over 512 MiB | `review` |

For a `download` step, plan never downloads or runs the network. It observes an
installed regular file by streaming SHA-256 in 64 KiB chunks and observes the
`from` source under the same trusted-parent, owner, mode and streaming digest
rules. A `from` source that is missing, non-root, writable by group or others,
not a regular file, under an untrusted parent, or whose digest differs stops
for `review`. A pending `.NAME.setright-pending` file is accepted for removal
only when it is a root-owned regular file with one hard link, mode `0600` or
the declared mode, and at most 512 MiB; its content does not matter. A foreign
pending file stops for `review` and is never deleted.

Apply downloads with `/usr/bin/curl -q --fail --silent --show-error --location
--proto =https --proto-redir =https --max-redirs 5`, so only HTTPS is allowed
including every redirect. It uses `/usr/bin/tar` or `/usr/bin/unzip` for a
member, and `/usr/bin/xz` for a `.tar.xz`, each through the same program trust
rule as check and program steps. Only a `create` or `replace` from a `url` needs
them. A missing program stops for `review`, unless an earlier `packages` step
installs something; then the record has `"provided":"packages"` and apply looks
again before it downloads. If the program is still missing, the run stops there.
Limits are 512 MiB for the archive, direct file and extracted member, 300
seconds for the download and 120 seconds for extraction; a direct download is
also capped by curl. The write itself reports a full disk; a failed write
leaves the old file in place and names the failure, for example `no space left
on device`.

Apply uses one staging folder `/var/lib/setright/download`, a root-owned mode
`0700` directory whose parent `/var/lib/setright` is checked like the undo
record. It empties and recreates that folder before the first download step
that needs it and removes it when the run ends, including after a failure. An
archive or direct file is stored there under its SHA-256, and that is the
whole per-run cache: if the file exists with matching digest it is reused. The
SHA-256 is checked before extraction or copying. For a member, the archive must
list exactly one exact entry with that name and it must be a regular file; tar
hard links, symlinks, devices, duplicate entries, and zip symlinks or duplicate
entries are refused, as are member paths with empty, `.` or `..` parts, a
leading `/` or `-`, backslashes or wildcards. The extracted path must be safe
root-owned directories and the final file a root-owned regular file with one
link and the declared `file_sha256`. The verified bytes are copied into the
hidden pending sibling with streaming SHA-256 verification and no bytes in the
plan or reply. Publication uses the same hard-link create and rename replace
paths as files, so a running executable that refuses a write open (`ETXTBSY`)
is still replaced by rename. `correct` changes owner and mode on the opened
file with `fchown` then `fchmod`, syncs and reads it back without copying. A
created download can be undone by removing it with its listed digest; a
replaced or corrected download cannot, so `undo_after` stops for `review`
before any change. Put the version in the path instead.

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

A load-only unit that systemd has loaded without a pending reload is `none`;
otherwise it plans `reload`. A unit with both `enabled` and `active` true that
is already enabled and active is `none`; otherwise Setright asks to `enable`,
`start`, `enable_and_start`, `restart`, `enable_and_restart`, `reload_service`
or `enable_and_reload_service`. An active unit restarts when `restart_on`
watches a file that changed; it reloads its service when `reload_on` watches a
file that changed; if both would fire, restart wins. An inactive unit with a
changed watched file is started instead. A unit without `CanReload=yes` is
`review` when `reload_on` is given. An `enabled: true` step without `active` is
`enable` when the unit is not enabled and `none` when it is; it reloads when an
owned reload is needed, does not start a stopped unit and leaves a running or
stopped unit as it is. An `active: true` step without `enabled` starts or
reloads a running unit without changing enablement and accepts static units; an
`active: false` step stops a running unit without changing enablement and
accepts static units. `inactive` and `failed` both count as stopped there.
A failed unit is started again only when its unit file, a drop-in or a watched
file changed after `InactiveEnterTimestamp`, using the same 10 ms tolerance as
`restart_on`; otherwise it stays `review` as before.

A both-false unit asks to `disable_and_stop` when it is enabled and running,
`stop` when it runs without being enabled, `disable` when it is enabled but not
running, and `none` otherwise. A unit that does not exist is `none`, unless an
earlier `packages` step will install something: a package can enable its
service, so the plan says `disable`, and apply disables the unit if the package
brought it. Without an install, systemd can
still know a running unit whose file is gone, and Setright stops it too.
`inactive` and `failed` both count as not running, and a masked unit that does
not run is `none`. Static or generated units cannot be disabled: Setright stops
them if they run and otherwise returns `none`. A unit that is linked,
`enabled-runtime` or in another unusual enable state is `review`.
`activating`, `deactivating`, `reloading`, `maintenance` and `refreshing` stay
`review` as today. Stopping a timer does not stop its service, and a timer or
socket may start a stopped service again. Missing, masked, static, failed,
changing, reload-needed, malformed or otherwise unsafe unit states outside the
cases above are `review` with a plain-English reason.

A unit owns its reload only when the same declaration has an earlier step
targeting `/etc/systemd/system/NAME` or `/etc/systemd/system/NAME.d/*.conf`;
for an instance, the template file `/etc/systemd/system/NAME@.service` and its
drop-ins count as the unit's own files. Only then may a needed reload be
planned instead of reviewed; removing such a drop-in with `absent` also plans a
reload. A missing unit is planned when an earlier step provides
`/etc/systemd/system/NAME` (or its template) itself or an earlier `packages`
step will install something; a drop-in alone, or an `absent` step for that
file, stays `review`. The preview says when a packages step provides the unit.
The plan is made from one observation, before the earlier file or package
exists: when an earlier step will create or change the unit's file, or a
packages step will install, the plan says `reload` before the enable, start,
restart or service reload that will follow. Reloading a changed unit file only
reloads its definition: a running service keeps its old definition until the
file is also listed in `restart_on`.

An `idle` unit is a load-only service guard. It stops for `review` while the
unit is running (`active`, `activating`, `reloading` or `deactivating`) and an
earlier step plans a change or a reload is needed; other running states also
stop for review as not idle. `inactive` or `failed` is idle. The plan is made
under the writer lock right before the first change, so the remaining window
is the run itself: a service that starts after that observation is not
caught. When idle, the step still reloads a unit that needs it; a running
unit with no earlier change and no reload needed is `none`.

For `packages`, Setright reads all dpkg package states in one query and checks
them plus leftover entries in `/var/lib/dpkg/updates` for unfinished dpkg work.
When a name is missing, it runs apt's own simulation of installing only the
missing names, without recommended packages, with the `system` binary as apt's
JSON hook. Each simulation creates `/run/setright-apt-<pid>-<slot>` with mode
`0700` and removes it when done. A later run removes leftover directories of
that name only when root owns them and the pid in the name is dead, so they do
not pile up and are never read as answers. The hook negotiates protocol 0.2,
tolerates unknown fields, bounds messages and answers, merges repeated package
lists and writes one answer file only after apt's bye notification. Setright
reads the complete simulated set with name, version, architecture and origin
when apt reports one; a missing, partial, invalid or conflicting hook answer,
or an answer that does not list every requested missing name in `install` mode,
stops for `review`. All names installed is `none`. When an earlier
`package_lists` step plans a refresh, a missing package is `pending` with a
reason naming the missing packages instead of simulating old lists. Otherwise
it plans `install`, and the preview lists every package with its version,
dependencies included. It stops for `review` when the
simulation would upgrade, downgrade or remove anything, including an upgrade a
dependency needs, when it includes a package for another architecture, when a
name has no candidate, when a package is not authenticated, when a name is held
or only partly installed, or when dpkg has unfinished work; unfinished dpkg
names `dpkg --configure -a`. Authentication still uses apt's
`Checking index: ... (Trusted=0)` diagnostic from the simulation because the
JSON protocol does not carry a trusted flag. The review reason is a plain
bounded list of the changed packages, removals first, with versions. Installed
names are not simulated, so an installed version with a newer candidate is left
alone. The fingerprint covers the whole simulated set and the installed
package state; a background apt refresh that leaves the simulated set the same
does not make a plan stale, while one that changes it does. Just before
installing, Setright simulates the missing names again; any difference stops
the run. After an earlier `packages` step installed something, a later one may
also find a part of its approved set already there; every one of those packages,
dependencies included, must have the approved version. A pending packages step runs the same simulation at its own place
during apply, with the same limits, and its reply record lists the exact
versions installed. A busy dpkg lock before any change is `review`.

For `package_lists`, Setright observes the watched files under `/etc/apt` and
`/usr/share/keyrings` (sources, keys, preferences and apt configuration), the
refresh record `/var/lib/setright/apt-refresh`, and whether each package named
by a later `packages` step is known to apt. It compares the watched files with
the digest recorded at the last successful refresh, also counting earlier
planned changes to watched paths. A watched path that is not a regular file or
symlink, or that is too large, stops for `review` naming the path. An invalid
or unsafe record stops for `review`; a missing record plans `refresh`. Refresh
runs `apt-get update` with `APT::Update::Error-Mode=any` and treats any `Err:`,
`E:` or failed-fetch warning line as failure even if apt exits zero. Failure
names the source from the first matching apt line, capped on a UTF-8 boundary.
A busy apt lock before any change is `review`; a timeout, kill or failed
refresh ends `incomplete` with the source named, writes no record and runs no
later step. After success Setright writes the watched files' digest to
`/var/lib/setright/apt-refresh` durably and verifies it. Later `packages` steps
that wait for the refresh are `pending`; in apply their observations are
rechecked after the refresh rather than treated as stale. A refresh inside the
run does not make later steps stale. A package_lists recheck binds the marker,
the watched files except those changed by earlier steps, and unknown packages;
a change to any of those before apply returns `stale_plan`. With `undo_after`,
a `package_lists` refresh is not undoable and stops for `review` before any
change, like packages. Keys are written as `file` steps with ASCII armor
(`.asc`); binary keys are out of scope.
`daemon-reload` affects the whole manager, so Setright runs it once for each
unit step that needs it.

A check passes only when the command exits 0 and every declared expectation
holds. A passing check is never a change; a declaration with only passing
checks is `current`. A failing check with no earlier planned change stops the
whole plan for `review` before any write. A failing check with an earlier
planned change is `pending`: preview says it fails now and is checked again
after earlier changes, and the fingerprint binds that outcome. A command that
cannot start, times out, exceeds 64 KiB or is not UTF-8 stops for `review` with
its own reason and never passes or becomes pending; a missing program is the
only exception and is `pending` only when an earlier step plans a change.
During `apply` every check runs at its own place, including checks that passed
during planning. A passing check is not a change and does not advance undo or
completion state; any failing or unanswered check ends `incomplete`, names the
check and reason, and later steps do not run. `plan` never waits: it runs the
check once and decides as today, so a failing check with no earlier planned
change is still `review`. The recheck under the lock before the first change
also never waits. With `wait`, apply runs the check, and if the answer can
change by waiting, runs it again about every 2 seconds until it passes or the
time is over; the first pass ends the wait at once. Only a non-zero exit or
signal, a failed `equals`, `contains` or `lacks`, and a timed-out attempt are
tried again. An untrusted program, a missing program, too much output and
non-UTF-8 output end `incomplete` at once, as today; the program's trust is
checked before every attempt. One attempt runs 30 seconds at most and never
past the end of `wait`. When the time is over, apply ends `incomplete` with
the last reason and that it was tried for N seconds; later steps do not run.
Killing Setright during a wait leaves nothing to clean up; the next plan starts
from live state, and a failing check with nothing left to change is then
`review`, never `current`.

Before running a check, Setright follows the declared path through symlinks
and requires the final file and every directory traversed on both the declared
and resolved paths to be root-owned and not writable by group or others; an
untrusted program stops for `review` (never pending or a pass) and ends
`incomplete` during apply. Arguments are not checked, including a script
passed to `/bin/sh`; Setright runs the declared path to preserve `argv[0]` for
busybox and alternatives, which is safe because no other user can replace any
checked link or target.

A `program` step runs a one-off job only when its own check asks. `name` is
1-128 bytes with no control characters and unique across targets. `run` has
1-64 entries: an absolute canonical script path and arguments of 1-1024 bytes
each. `after` is an optional list of up to 128 unique targets of earlier steps
the script depends on. The script's own path counts as named when an earlier
step writes it. `user` is an optional local account name of 1-32 lowercase
letters, digits, `_` or `-`, starting with a letter or `_`, other than `root`.
`wait` is optional, 1 to 7200 seconds, default 900, and limits the change only;
the check timeout stays 30 seconds. A program has no shell, regex, JSON, retry
or exit-code fields.

Setright reads the script before running it. It must pass the same trust rule as
a check program, be UTF-8 text starting with `#!`, and contain either
`# setright: check apply` or `# setright: check apply undo` in its first 10
lines; otherwise the plan stops for `review` and the script never runs. A binary or other non-text file is
refused. The shebang interpreter must be an absolute canonical path and pass
the trust rule too. `env` and every interpreter whose name starts with `python`
are refused. When an earlier `file` step writes the script, the same rules apply
to its text, and its mode must be `0700`, `0750` or `0755`; anything else is
`invalid_input` before the first change.

**A script that can be undone** has the line `# setright: check apply undo`
instead. With `undo_after`, every program that would run needs it and can't have
a `user`; otherwise apply stops for `review` before any change.

- **`SCRIPT apply ARGS`** gets `SETRIGHT_UNDO`, the path of an empty folder only
  root can read. Before its first change the script saves there what it needs to
  go back, completely or not at all: write, sync, rename. Without `undo_after`
  the variable isn't set and the script saves nothing.
- **`SCRIPT undo ARGS`** gets the same folder and puts the old state back. It
  exits 0 only when that worked. If nothing was saved, nothing was changed: exit
  0 and leave everything alone. It may be killed and run again.
- **Both run from a copy** that Setright makes, so `$0` isn't the declared path.

This one blocks a port in its own nft table. Saving and restoring only your own
table keeps the rules other programs add in the meantime.

```sh
#!/bin/sh
# setright: check apply undo
set -e
old=$SETRIGHT_UNDO/old
empty='table inet example
delete table inet example'
case "$1" in
check)
  if nft list table inet example 2>/dev/null | grep -q 'tcp dport 8080 drop'
  then exit 0; fi
  echo 'block port 8080'
  exit 10 ;;
apply)
  if [ -n "$SETRIGHT_UNDO" ]; then
    echo "$empty" >"$old.tmp"
    if nft list tables | grep -qx 'table inet example'
    then nft list table inet example >>"$old.tmp"; fi
    sync
    mv "$old.tmp" "$old"
    sync
  fi
  nft -f - <<END ;;
$empty
table inet example {
  chain input {
    type filter hook input priority 0;
    tcp dport 8080 drop
  }
}
END
undo)
  if [ -f "$old" ]; then nft -f "$old"; fi ;;
esac
```

With `user`, both the check and the change run as that account. A missing
account or home folder stops for `review`, unless earlier steps plan to create
everything that is missing, in which case the program is `pending`: a `user` step
the account, and a `user` or `directory` step the home folder. The program runs through
`/usr/bin/setpriv` with the account's uid, gid and `--init-groups` groups, its
home directory as working directory, and exactly `HOME`, `USER`, `LOGNAME`, the
usual `PATH`, `LC_ALL=C`, `LANG=C` and, only when `/run/user/UID` exists and
belongs to the account, `XDG_RUNTIME_DIR`. It has no new privileges,
capabilities or root rights. The kernel decides whether that account can reach
the script and interpreter: an unreadable or unexecutable script fails its check
through `setpriv` with exit code 126 or 127 and stops for `review`, with a
reason naming the user, exit code and bounded escaped first stderr line when
captured.

Setright runs `SCRIPT check ARGS...` during `plan`. Exit 0 means nothing to do
(`none`). Exit 10 means a change is needed and stdout must be 1-64 printable
UTF-8 lines, at most 8 KiB, with no empty line; preview and the reply show
those lines under `run`. Any other exit code, signal, timeout, missing text,
too much output or unreadable output is no answer and stops for `review`, never
`none`. **Check lines are shown in previews and replies, so never print secrets
from a check.**

If an earlier step named in `after`, or an earlier step writing the script's own
path, would change, the plan marks the program `pending` without running the
old script. Preview says the changes cannot be shown yet and that the script
runs after those steps if its check asks. During apply Setright runs the script
at its own place, after those changes: it checks, then applies only when the
check asks. If an earlier step not named in `after` changes the check answer,
apply ends `incomplete` and tells the operator to name that step in `after`.

During apply Setright reads the script and runs its check again at the program's
own place. Another script or other check lines stop the run before apply, except
for a pending program whose script or dependency was replaced by an earlier
step. After a successful `SCRIPT apply ARGS...`, the check must exit 0; otherwise
apply ends `incomplete` and later steps do not run. The script's apply must be
safe to rerun after an interruption. Check waits are 30 seconds and apply waits
are `wait` seconds, 900 by default; a timeout or kill ends `incomplete`, and the
next plan starts over from the check. Apply output goes to the fixed root-owned
mode 0600 log `/run/setright-program.log`, never to the reply; output does not
limit or kill the script. A failed apply names its exit code or signal and that
log path. If Setright is killed, the script may go on alone; it keeps
`/run/setright-program.lock` until it ends, and another program step ends
`incomplete` meanwhile and leaves its log alone. Root and user programs inherit
the program lock descriptor on fd 9 and any descriptor Setright inherited from
its caller without close-on-exec; Setright opens its own descriptors
close-on-exec except that lock and does not close caller descriptors. Do not
leave processes running; start services through systemd. Scripts run with umask
022.
Setright never shows apply output.

`restart_on` and `reload_on` name targets of earlier file, line, link or download steps
on a service unit. The unit restarts, or reloads its service process, when one
of them changes in this run, or when one changed after the running unit's main
process started (for `restart_on`) or after its last finished reload (for
`reload_on`). Setright compares the file's inode change time (ctime) with the
main process start time or the unit's `StateChangeTimestamp` from systemd in
microseconds; because file change times come from a coarser clock, a change
within 10 ms before the start or reload counts as after it. `StateChangeTimestamp`
moves when systemd enters and leaves `reloading` for Type=simple, notify and
notify-reload units, and survives `daemon-reload`; a failed reload is refused
by `ReloadResult`, and an unknown or zero timestamp reloads once more rather
than never. The inode change time advances when a file is renamed into place,
corrected or copied with preserved times, unlike its modification time.
Touching a watched file, even without changing its bytes, also causes a restart
or service reload. A clock set back between the start or reload and the change
can hide a restart or reload after an interrupted run. A running unit with
`restart_on` files but no main process start time is `review`. A service reload
keeps the main process and invocation ID; a unit without `CanReload=yes` is
refused with `review` in any plan that uses `reload_on`.

## Secrets

A file step can write one secret decrypted from an encrypted fnox file instead
of `text`:

```yaml
  - kind: file
    path: /etc/app/token
    secret:
      file: /etc/app/keys.fnox.toml
      name: APP_TOKEN
      key: /root/.config/sops/age/keys.txt
    mode: "0600"
    owner: app
```

Setright decrypts the value on the machine with `/usr/local/bin/fnox`, as root,
and writes it with the ordinary file step.

- **The secret is the whole file.** `secret` replaces `text`. The file gets
  exactly what fnox prints, including its last newline. To store a config with
  several secrets, encrypt the whole config as one value.
- **`name`** is a letter or `_`, then up to 127 letters, digits or `_`.
- **`file` and `key`** are regular root-owned files with one link under safe
  parents. Nobody but root may read `key`.
- **`mode`** gives others no access. `once` and `test` are refused.
- **Before any change,** a problem with the key, the encrypted file or fnox stops
  for `review`. So does an empty value, one over 64 KiB, one that isn't UTF-8 and
  a run over 30 seconds. The reason names the file, never what fnox printed.
- **An earlier step may bring `file` or fnox.** The step is then `pending` and
  decrypts at its turn. A failure there ends `incomplete`. A link, folder or
  wrong owner at `path` still stops the plan. The key is never brought by a
  declaration.
- **`undo_after`** stops for `review` if the secret would change or is pending.

**What a plan shows.** Setright replaces each secret with a keyed digest right
after reading it. Plan, preview, reply and fingerprint only ever see that digest,
mode and owner. It is `keyed:` and the HMAC-SHA-256 of
`setright.secret.v1\0PATH\0VALUE`, with the SHA-256 of the key file as key. Anyone
could guess a short secret from a plain digest. Guessing from this one needs the
age key, and whoever has that can decrypt the secret anyway.

**Replacing and removing.** Other content in the file stops for `review`, and the
reason gives its keyed digest. List that in `replaces` to approve it. An `absent`
step with `key: PATH` removes a secret file the same way.

**Where plain text can be.** In the file, and in its pending file until that goes
live or the next run removes it after an interruption. The pending file starts as
`0600`.

**Limits**

- A `default` in the encrypted file makes fnox succeed when decrypting fails.
  Don't set one there.
- Besides `file`, fnox reads only what an `import` in it names. Setright doesn't
  check those files.
- An ordinary `file`, `line` or `absent` step without `key` shows the lines of a
  file that holds a secret.
- A `program` can print a secret it reads. Its output goes to the root-only log,
  but the lines its own check prints appear in the plan.

## Publication and pending files

Each file, `download` and each `line` edit is published through a hidden
sibling `.NAME.setright-pending` in the same directory, ignored by loaders that
skip dot files. A download stages its archive and extraction in the root-owned
mode `0700` `/var/lib/setright/download` folder and copies the verified bytes
into the pending sibling. Setright creates the pending file with no-replace
semantics as a root-owned `0600`
file with one hard link, writes and syncs the declared text, sets the target
mode (the declared mode for a file, the existing mode for a line edit) and syncs
again before publication, so the target never appears with the staging mode.
For a file test with `{}`, the test runs on that staged path after the final
mode and owner are set and before link or rename. For a test without `{}`,
Setright first hard-links the old target to `.NAME.setright-backup` and syncs
the directory, publishes the new target, runs the test, removes the backup on
success, or renames the backup over the target on failure; a created target is
unlinked on failure. If a kill leaves the backup, the next plan accepts a
two-link target and backup of the same inode for replacement, or a valid
root-owned regular backup beside a correct target for cleanup; anything else
stops for `review`.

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

After an interruption, a pending file may remain. For files and lines, plan
accepts its removal only when it is a root-owned regular file with one link and
either mode `0600` with text that is a prefix of the declared text, or the
target mode with exactly the declared text. For downloads, plan accepts only a
root-owned regular file with one link, mode `0600` or the declared mode, and at
most the limit, whatever its content. If a crash happened between hard link and
pending unlink, target and pending are the same inode with two links, root:root,
declared mode and matching content; plan lists only pending removal and apply
finishes. Every other two-link state, pending file or ownership is `review`.
Never delete pending files by pattern. An `absent` step never creates or deletes a pending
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

Directory creation opens the verified parent directory without following
symlinks, checks its identity against the approved observation and creates only
the last component with `mkdirat`. The declared mode never grants group or other
write, so a restrictive umask can only make the new directory more restrictive
until Setright opens it without following symlinks, sets the exact declared mode
with `fchmod`, syncs the directory and parent, and reads the entry back to
require kind, owner, mode and identity. `EEXIST` means a competing writer and
stops with `review` before changing anything. Mode correction re-observes the
target through the parent handle, requires equality with the approved
observation, opens it without following symlinks, verifies its metadata, sets
the mode, syncs and reads back. Directories have no pending file.

## Approval, locking and order

A plan fingerprint is SHA-256 over the exact declaration bytes, the Linux boot
identity (`/proc/sys/kernel/random/boot_id`) and the complete observation: every
parent's kind, owner, mode and identity; every target's kind, owner, mode, link
count, identity, length and content digest (keyed digests for secret steps),
with an absent directory recording whether it is occupied; every file, line and
download pending entry and any file backup entry and text (keyed digests for
secret pending entries); every file test outcome when it runs (passed or which
failure), never its command output; each download's source state, trusted tools
and source digest; every link's kind, owner, identity and exact link text
(bound as a digest) including its pending entry; each setting's path, parent
safety and metadata, entry kind, owner, mode and raw content digest and stripped
value, with procfs inode identity zeroed because the kernel allocates procfs
inodes lazily; and each unit's complete
`UnitState` (load state, unit-file state, active state, fragment, drop-ins,
reload flag, invocation ID, main process start time, `CanReload`,
`StateChangeTimestamp`, `InactiveEnterTimestamp` and `ReloadResult`) together
with its watched file paths, presence and change times and its unit-file change
times. The reload fields count only with `reload_on`, and the failure time and
unit-file times only for a failed unit, so a timer that fires keeps an approval
valid; each package step's installed states, unfinished flag, architecture and
complete simulated set; each package_lists step's watched file paths and
digests, refresh record digest and unknown package names; each check's outcome
(passed or which expectation failed), never its command output; and each
program's script SHA-256, check outcome and shown lines. Changing the
declaration, boot identity or any bound observation field changes the
fingerprint.

`apply` opens `/run/setright-system.lock` without following symlinks, checks
that it is a root-owned regular file with mode `0600` and one hard link, takes a
nonblocking exclusive lock on it and leaves the file in place. The lock path,
`/var/lib/setright` and below, the undo timer and service files, their pending
names, the wants link and the two undo units are reserved and cannot be targets.
A busy lock returns `review` before any change.
Under the lock `apply` loads the declaration once and uses those bytes
throughout; it does not re-read the declaration during or after publication.
It observes every step, refuses a mismatched fingerprint as `stale_plan` before
its first write, and re-observes each step immediately before acting. A fresh
observation must equal the approved observation, except for the parent recheck
allowances described in [Decisions](#decisions) and a `packages` step that an
earlier one left less to install; a package_lists recheck binds
the refresh record, the watched files except those changed by earlier steps,
and unknown packages; checks and programs are instead read and checked again
at their own place. A passing check is no
change; a failing or unanswered check ends `incomplete`. A file test runs
again when the file is already correct, before publication on the staged path
for `{}`, and after publication for the whole-config form with rollback on
failure; a failing verification ends `incomplete`. A program runs its
check again and applies only if it asks; another script or other check lines
stop before apply, except for a pending program whose script or dependency was
replaced by an earlier step. An earlier unnamed step that changes a program's
answer ends `incomplete` and names `after`. After a program applies, its check
must exit 0 or apply ends `incomplete`. Otherwise apply stops. Just
before a unit acts, it may differ only in the reload flag, when this run changed
its file or a drop-in; in the load state becoming `loaded`, the fragment becoming
`/etc/systemd/system/NAME` (or its template) and an empty unit-file state
becoming disabled or static, when this run changed that file itself; in
`CanReload` and drop-in paths that this run's earlier steps changed; in the
presence and change time of watched files and unit files this run changed; and
nothing else. When a unit was `not-found` at plan time and an earlier `packages`
step installs, it may also become `loaded` with a fragment in
`/usr/lib/systemd/system/NAME` or `/lib/systemd/system/NAME` and an empty
unit-file state becoming `enabled` or `disabled`; it must still be inactive.
When an earlier step provides the missing unit, its unit-file, state-change and
inactive-enter observations may appear. A unit that was already loaded gets no
new allowance. This works with a drop-in for that unit from an earlier `file`
step. If the unit is still missing after the package install and reload, apply
ends `incomplete`. Anything else, including a new invocation ID, stops as
before. Steps are applied in declaration order. A
setting write happens once in a single write call and is read back and
compared; Setright never retries, rolls back or runs `sysctl` or `modprobe`. A
setting that cannot be opened for writing returns `review` with the kernel
error name. A refused write whose read-back still shows the old value returns
`review` with the kernel error name if no earlier change was made, and
`incomplete` otherwise; any other read-back returns `incomplete`. A unit runs
its planned actions in order: `reload` first when set, then `enable` or
`disable`, then `start`, `restart` or service reload, and `stop` last.
Disabling therefore happens before stopping in `disable_and_stop`, so a crash
between them cannot bring the unit back at boot. Start, restart, service reload
and stop use the step's `wait` timeout; enable, disable and daemon-reload keep
the 20-second short timeout. When a timeout expires, apply ends `incomplete`
with a reason that the unit did not settle in N seconds and that systemd may
still be working on it; the next plan says `review` while the unit is changing,
as today. When the unit has watched files, Setright waits 20 ms before `start`,
`restart` or service reload so a process started or reload finished within the
10 ms allowance is not taken for an old one. After a restart the unit must be
active with a new invocation ID, every watched file must exist, and its main
process must have started after every watched file's change, using the same
10 ms allowance. After a service reload the unit must be active with the same
invocation ID, `ReloadResult=success`, and a state-change time after every
watched file's change. After a start or enable without restart, an already
active unit keeps its invocation ID. After a both-false action the unit must be
not running and not enabled; an enabled-only action must leave a running unit
running with the same invocation ID and a stopped unit stopped; an active-only
action must leave enablement unchanged. If reading the unit back after an
action fails, apply stops as `incomplete`. An already correct
system returns `current`, writes nothing and runs no `systemctl` command other
than `show`. Before any change it reports `review` or `stale_plan`; once any
step has changed, any later stop reports `incomplete`.
Plan again to see only the remaining work.

A `packages` install runs `apt-get` noninteractively with `--no-install-recommends`,
`--no-remove`, existing config files kept (`Dpkg::Options::=--force-confold`),
unauthenticated packages refused (`APT::Get::AllowUnauthenticated=false`), and
downgrades refused by apt (Setright never passes `--allow-downgrades`). It
installs the exact approved `name:architecture=version` set, including
dependencies. It runs apt with `SYSTEMD_OFFLINE=1`, which makes systemd ignore
service start requests, and `NEEDRESTART_SUSPEND=1`, which stops apt's
needrestart hook from restarting services; starting a service is a `unit`
step's job. apt's output goes to a root-owned log file rather than a bounded
capture, so output cannot block or kill apt; Setright reads only a bounded
tail for the failure reason. The install wait is 900 seconds so a slow
download or unpack is not killed; if it expires, Setright kills apt. apt runs
dpkg in its own process group, so dpkg may keep configuring after apt is
killed. After apt exits successfully, Setright marks the approved packages that were
not declared with `apt-mark auto`, so `apt autoremove` can remove dependencies
later; if that fails, it returns `incomplete`. It then reads dpkg again and
requires every approved package to be `install ok installed` with the approved
version and architecture and no unfinished work; otherwise it returns
`incomplete`. A timed-out or failed install returns `incomplete` with a short
reason, including the first `E: ` line from the apt output tail when present,
bounded to 160 bytes. Setright does not repair dpkg.

Account steps read `/etc/passwd`, `/etc/group` and `/etc/shadow` and ask
`getent` only about names and ids missing locally. Shadow observation records
only whether a password is missing, locked or set, never the hash. Apply
re-observes under the lock, runs the distribution's `groupadd`, `useradd` and
`usermod -aG` with fixed arguments and a fixed environment, never through a
shell, and reads the result back. A new user is created without a home folder,
then its missing groups are added with `usermod -aG`. When `create_home` is
true, its home is built as a hidden `.NAME.setright-pending` directory in the
verified root-owned parent with private mode `0700`, `/etc/skel` is copied with
`cp`, the tree is chowned to the user and main group without following links,
the final mode from `/etc/login.defs` (`HOME_MODE`, else `UMASK`, else `0755`)
is set last and synced, then the directory is renamed to the home path without
replacing anything. The resulting tree matches `useradd -m`. A leftover pending
home folder from an interrupted run is removed safely without following
symlinks, listed as `remove pending` in the plan, and rebuilt. A kill after
`useradd`, after groups or at any home stage leaves the account matching its
declared fields and the next plan finishes it. A competing writer that creates
the home before the rename stops for `review` and leaves that home untouched. A
home folder that survives with another owner stops for `review` with its path
and owner. The plan binds the observed home mode and pending folder. A later
step in the same run observes the new account.

## Timed undo

With `undo_after`, `apply` arms a deadline before its first change. Under the
writer lock it builds an undo record from the approved observations; if any
change cannot be undone it stops with `review`, names the target and changes
nothing. Account changes cannot be undone in this version. It then installs `/etc/systemd/system/setright-undo.timer` and
`setright-undo.service`, enables the timer, starts it and checks that systemd
reports it active, and writes `/var/lib/setright/undo.json` durably in a
root-owned `0700` directory as a root-owned `0600` file. Only then does it run
the normal apply loop. The reply carries `undo_after` with the configured
duration; the countdown started before the first change, so less remains when
the reply arrives. An `incomplete` apply keeps the record, so the deadline
still undoes it.

The timer uses monotonic time (`OnActiveSec`), so a clock change does not move
the deadline; because the timer is enabled, a reboot while waiting starts the
countdown again. The service runs the absolute path of the `system` program,
which must be a root-owned regular file under safe root-owned parents; keep the
program at that path while a change is waiting. The service retries failed undo
attempts with no systemd start limit. If the timer fires while apply still
holds the writer lock, undo cannot take the lock: it exits nonzero with
`review` naming the busy lock, and the service retries every 2 seconds until
apply releases the lock, so undo still happens then. A declaration whose
check and unit `wait` values total `undo_after` or more is `invalid_input`. A timer without a record removes itself
and succeeds. If the apply loop ends `review`, `stale_plan` or `current`, apply
removes the record and timer and returns no `undo_after`; only `applied` and
`incomplete` keep them.

The record holds the plan key, restore steps in reverse order, unit names with
their restart wait, the paths of directories the run created, and the programs
that may have to be undone. It holds old file contents, so keep the directory
and file private. Undo reuses the ordinary kinds and plan checks.

**Programs are undone first,** in reverse order, before files and services. A
file somebody edited or a service that won't start can't keep a wrong firewall
rule in place.

- **Just before a program runs,** Setright copies its script to
  `/var/lib/setright/undo/`. Without a copy the script never ran and is skipped.
- **A program runs no longer than `undo_after`,** even with a longer `wait`.
  `wait` doesn't limit its undo script, which has 5 minutes for each attempt.
- **If an undo script fails,** the rest is still undone, and the service tries
  that script again. The reply names the program and its log, never its output.
- **If Setright itself is killed during `apply`,** the script goes on, and undo
  waits until it ends.
- **Setright can't judge what a script saves.** One that restores too little is
  a bug in the script.

| Change | Undo |
| --- | --- |
| `file` or `line`: replace or correct | `file` with the old text and mode, `replaces` = new digest |
| `file`: create | `absent`, `replaces` = new digest |
| `file` with a `test`: replace, correct or create | same restore step, without `test` or `once`; undo restores the old file even if the old file would fail the test |
| `directory`: create | not a restore step: the path is removed after units recover, only when it is a root-owned empty directory |
| `directory`: correct | `directory` with the old mode when that mode is allowed |
| `link`: replace | `link` to the old destination |
| `setting`: set | `setting` with the old value |
| `unit`: reload or restart, already enabled and active | unit name to restart with the step's `wait`, default 20 |
| `unit`: service reload, already enabled and active | unit name to reload with the step's `wait`, default 20; the restored file is reloaded again |
| `check`: pass or pending | not a restore step: skipped in the undo record; a failing check keeps apply `incomplete` and a fresh plan not `current`, so `confirm` refuses |
| `program`: none | not a change: skipped in the undo record |
| `program`: can be undone | its script runs with `undo` |
| `program`: any other | not undoable: `review` before any change |
| `packages`: install | not undoable: `review` before any change |
| `download`: create | `absent`, `replaces` = new digest |
| `download`: replace or correct | not undoable: `review` before any change |
| `package_lists`: refresh | not undoable: `review` before any change |
| anything else: removed file or directory, created link, newly enabled, started, stopped or disabled unit, old file not root-owned or not UTF-8, or old mode refused by `file` or `directory` | not undoable: `review` before any change |

Undo steps are in reverse order, so files created by the run are removed before
the directories that contain them.

Without a record, `undo` only removes the timer and the undo folder. After the
programs it removes pending siblings of recorded path targets, except
directories, through their verified parent when they are root-owned with at most
two links, stopping for `review` if one is foreign. It then plans and applies
the restore steps; already restored is fine. If another change touched a file
since approval (`review`), it stops before touching any service, keeps the
record and fails loudly. When the record names any unit, undo runs
`daemon-reload` once. It then runs `reset-failed` and restarts or reloads every
recorded unit, even after one fails, and verifies that each is active, needs no
reload and, for a reload, keeps its invocation ID. Units that recovered leave
the record, so a retry restarts or reloads only the failed ones and doesn't cut
connections again. After all units recover, undo removes the directories the run
created, deepest first, each only when it is still a root-owned empty directory
through a safe parent. A missing directory is fine; a non-empty one stays and
undo succeeds. Any other cleanup failure keeps the record and timer. Finally
undo deletes the record and then removes the timer. Undo is safe to kill and
retry.

`confirm` under the lock requires a waiting record with the given key, the same
declaration bytes that were applied, and a fresh plan that is `current`. It deletes the record and then
removes the timer. Otherwise it returns `review` with a reason: nothing is
waiting, a different change or declaration is waiting, or the change is not
complete. Setright
cannot tell whether the connection is new, so the caller must open a new
connection before confirming. While a record exists, any other `apply` stops
with `review`; `preview` and `plan` still work. If the caller's connection dies
with a restarted daemon during apply, systemd finishes the queued restart; the
caller reconnects and confirms only when a fresh plan is current.

## Deploying a service

A new version is a declaration made of ordinary steps. The timed undo is the way
back.

- **Who confirms:** the caller. It runs `plan` and `apply`. After `applied` it
  checks the service from outside and runs `confirm`. After anything else it
  runs `undo` at once. If the caller dies, the timer goes back.
- **First install:** there is nothing to go back to, so leave out `undo_after`
  and the `replaces` of the link or compose file.
- **Data that can't go back to an older version:** leave out `undo_after`. A
  failed check then ends `incomplete`, the new version stays and a person
  decides.
- **A changed secret** can't be undone. Change it in a run of its own.

**A program.** Each version has its own file, and one link names the current
one. Remove an old version later with an `absent` step.

<!-- deploy-program -->
```yaml
version: 2
undo_after: 30
steps:
  - kind: file
    path: /etc/systemd/system/example.service
    mode: "0644"
    text: |
      [Service]
      ExecStart=/opt/example/current

      [Install]
      WantedBy=multi-user.target
  - kind: download
    path: /opt/example/bin/example-2.0.0
    from: example-2.0.0
    sha256: aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
    mode: "0755"
  - kind: link
    path: /opt/example/current
    to: /opt/example/bin/example-2.0.0
    replaces: [/opt/example/bin/example-1.0.0]
  - kind: unit
    name: example.service
    enabled: true
    active: true
    restart_on: [/opt/example/current]
  - kind: check
    name: example answers
    run: [/usr/bin/curl, -fsS, "http://127.0.0.1:8080/version"]
    equals: "2.0.0"
    wait: 5
```
<!-- /deploy-program -->

**Containers.** Compose keeps images, networks, volumes and orphans. Pin images
by digest. Start and reload run the same command and there is no `ExecStop`, so
only the containers that changed are replaced.

<!-- deploy-compose -->
```yaml
version: 2
undo_after: 30
steps:
  - kind: file
    path: /etc/systemd/system/example-compose.service
    mode: "0644"
    text: |
      [Unit]
      Requires=docker.service
      After=docker.service

      [Service]
      Type=oneshot
      RemainAfterExit=yes
      WorkingDirectory=/opt/example-compose
      ExecStart=/usr/bin/docker compose up -d --wait --remove-orphans
      ExecReload=/usr/bin/docker compose up -d --wait --remove-orphans

      [Install]
      WantedBy=multi-user.target
  - kind: file
    path: /opt/example-compose/compose.yaml
    mode: "0644"
    text: |
      services:
        app:
          image: sha256:dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd
          command: ["/app"]
          healthcheck:
            test: ["CMD", "/app", "check"]
            interval: 1s
            retries: 1
        sidecar:
          image: sha256:eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee
          command: ["/app"]
    replaces: [cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc]
  - kind: unit
    name: example-compose.service
    enabled: true
    active: true
    reload_on: [/opt/example-compose/compose.yaml]
  - kind: check
    name: example is healthy
    run: [/usr/bin/docker, inspect, --format, "{{.State.Health.Status}}", example-compose-app-1]
    equals: healthy
    wait: 5
```
<!-- /deploy-compose -->

## Lab

The file lab runs as root in a disposable Linux container with no network and
writes only beneath `/root/setright-system-lab-<pid>` in that container. It
covers creation, repeat, wrong mode and owner, listed older text, unexpected
text (preview lines and stopped-before-write), escaping, late target edits,
competing creators and partial publication, file `test` in both forms including
staged owner/mode and environment, failed rollback and created-file removal,
plan-time test failure on a correct file, hidden output, output limit, untrusted
and missing test programs, a test program created by an earlier step passing and
failing, a missing program without an earlier change, leftover backup cleanup,
kills during staging, after the backup link, after rename and after create, the
backup path in the post-kill failure reason, undo restoring an old special
mode without rerunning the test, `once` leaving foreign-owned files alone while
refusing links and directories, special file and directory modes, target and
parent symlinks,
writable and foreign parents, hard links, stale approval for declaration,
observation and boot changes, termination between files, partial, declared-mode
and two-link pending recovery, unsafe pending files, the writer lock, line
replace, append, remove and current checks with preserved mode, exact and
oversized 64 KiB line edits, line unexpected and multiple-match review, partial
line recovery, line late edit and kill
between a line edit and an absent removal, absent listed file and empty
directory removal, unlisted digest review, absent missing parent as `none`,
unsafe parent, symlink, leftover pending sibling and non-empty directory
review, absent late rechecks, nested directories with files in one plan, repeat
current, exact directory mode under a restrictive umask, a kill between
directory and file, competing directory creator, wrong directory mode corrected,
foreign-owned, symlinked, regular-file, unsafe-parent and missing-parent
directory review, plan-ahead for file, link and directory, path recheck
allowances, absent directory occupied by earlier removals, undo of a created
directory with a file inside and of a corrected directory mode, link create and repeat, listed replace, unlisted
link, regular file and directory at a link target, foreign-owned link, unsafe
parent, competing link creator, late link target change, pending link recovery,
unsafe pending link, a bad link blocking a file write, mixed step order in
preview, plan and apply, read-only setting plan, preview, current, stale and
review checks including missing settings, check steps whose precondition fails
before any write, pending checks that pass, pending checks that fail after an
earlier change with later steps left undone, a check that passed in the plan
but fails at its own place during apply, a missing check program pending only
after an earlier change and ending `incomplete` during apply, too much check
output and invalid UTF-8 check output, `contains` and `lacks` reasons that
name declared text without command output, trusted program paths including
group-writable files, foreign owners, writable parents, symlinks into writable
directories, `/bin` and alternatives links, untrusted apply ending `incomplete`,
a kill between a file change and its check followed by a fresh plan and apply,
check undo skipping, waiting checks that pass after a background job creates a file, a failing waiting check without wait, a kill during a check wait followed by a fresh plan, plan and the recheck before the first change never waiting, program `none` and `run` with check lines, apply output in
the root-only log and never the reply including more than 64 KiB of output,
pending programs after their own script is installed, replaced or changed
through `after`, a realistic locale-gen script after a changed line, changed
script and answer after approval, an undeclared dependency ending `incomplete`
with `after`, failing apply naming exit code and log, a check still asking after
apply, check timeout ending `incomplete`, a script killed during apply with the
next plan finishing, missing marker proof that the script never ran, a binary
script refused, Python refused directly and through `/usr/bin/env`, untrusted
scripts and interpreters, program undo refusals, copy and marker checks,
state and retries, kills, and an invalid unit step. The
[labs workflow](../.github/workflows/labs.yml) builds `system.main` and
`system_lab.main` and runs the lab in a disposable root container, never as
root on the runner's `/etc` and without writing settings.

The download lab in `src/system_download_lab.blood` runs as root on Linux with a
local HTTPS server and its own temporary CA installed in the system trust store
and removed afterwards, also after a failure. `lab_download_exercise(base)` is
called from the hosted unit lab in [units.yml](../.github/workflows/units.yml)
next to the other exercises; it needs `/usr/bin/curl`, `/usr/bin/tar`,
`/usr/bin/unzip`, `/usr/bin/zip`, `/usr/bin/openssl`,
`/usr/sbin/update-ca-certificates` and a tmpfs mount for the full-disk case. It
covers plan making no request, tar.gz, tar.xz and zip members, direct files over
one chunk, wrong archive and member checksums, HTTPS redirects and refusal of
HTTP redirects, duplicate, symlink, hardlink and missing members, same URL and
SHA-256 downloading once per run, hand edits and listed replaces, from source
trust and checksum, from folder plan-ahead with identical files in another
folder, directory plan-ahead, in-place mode correction, undo_after review, busy
executable rename, partial pending and leftover staging recovery, full disk,
kills at every download completion point for URL archive, direct URL, from and
correct steps followed by a fresh plan and apply, and cleanup of the staging
folder.
The program undo lab in `src/system_program_undo_lab.blood` has its own root
`main` for a lease without systemd: copy trust, limits, old snapshots, script
lifecycle, retries, kills, and a real `nft` rule in a namespace it creates
and removes. Its hosted systemd cases cover confirm, reboot stand-in, retry,
and a timer restoring a cut connection while the host ruleset stays unchanged.
The deploy lab in `src/system_deploy_lab.blood` runs both declarations from
[Deploying a service](#deploying-a-service) on the hosted runner, with its own
names, digests and health command filled in. It covers a good and a bad new
version, undo by hand and by timer, kills after download, link and restart, a
failed check without `undo_after`, removal of an old version, and a sidecar that
keeps its container.
The hosted unit lab in [units.yml](../.github/workflows/units.yml) runs the real
`system` binary against disposable `setright-lab-*` systemd units, a file and a
link in a root-owned disposable directory. It also runs the local account cases
and user-program cases against disposable accounts: identity, groups, home,
fixed environment, no capabilities, no sudo or setuid escalation, missing user
review and pending behind an earlier `user` step, unreadable or unexecutable
scripts stopping for review, `wait` apply timeout and check timeout
independence, and a killed Setright during a long user program still keeping
the lock. It also builds small packages with
`dpkg-deb` and serves them from a local directory repository that is removed
afterwards, without a public mirror: a package whose service postinst calls
both `deb-systemd-invoke start` and `systemctl start` starts nothing, then an
earlier drop-in and unit step start it; a dependency is listed in the preview;
a candidate changed between plan and apply stops as `stale_plan`; an install
that would need a removal stops for `review`; a failing postinst ends
`incomplete` and the next plan names `dpkg --configure -a`; a repeat is
`current`; and an `idle` service reviews while running and is idle after it
stops. The same lab runs the package lists cases against a signed local `file:`
repository, with the machine's own apt sources present and untouched: a new
source, its ASCII-armored key and packages install in one run; a background
apt refresh that leaves the simulated set the same keeps the approval valid,
while one that changes the set returns `stale_plan`; an unreachable source ends
`incomplete` naming the source; a watched non-regular path is refused naming
the path; a missing package file ends `incomplete` with apt's own line; a kill
after each step resumes cleanly; a second run changes nothing; and the lab
restores `/etc/apt` and the refresh record before returning. The existing cases are: fresh apply of a file, link and unit
in one plan, repeat current without changing an invocation ID or link identity,
new service and timer in one plan, repeat current with the same invocation ID,
changed unit file, a line edit restarting a watched service, a removed drop-in
reloading its unit, stopped and disabled timers, a review unit stopping the file
write, a kill after the link change followed by a plan listing only the
remaining unit changes, a kill after a unit file change before reload, a kill
after a watched file change before restart with its modification time set back
and its change time new, a unit changed by someone else between plan and apply,
a reload needed for an unowned unit, a service that fails to start after a
restart ending incomplete, an incomplete stop after a
partial change, stopping and disabling a running service and timer with repeat
current, stopping a unit then removing its file in one declaration and repeating
current, stopping a running unit whose file is gone, a static unit, enabling
alone without starting, active alone starting and stopping without changing
enablement and on a static unit, a service reload keeping its main process
number and invocation ID, a reload after daemon-reload, a touched watched file
reloading again, a kill after a file change before reload found by the next
plan, a service without `CanReload=yes` refused in the plan, a failed unit
started after its unit file changed, an instance unit owning its template file,
a service that takes 25 seconds to start failing with
the default wait and working with `wait` 60, undo of that restart finishing with
its recorded wait, killing Setright between disable and stop followed by a fresh
plan, a service that is active at once but answers about 5 seconds later with a waiting check after it, and a real settings trial in a new network namespace:
set `net.ipv4.ip_default_ttl`, repeat current, compare the plan fingerprint
across `drop_caches`, an unlisted value stopping a file write, a late live
change making the plan stale, a kernel-refused value, `system-cut` after the
setting change leaving only the unit, and a host value check after deleting the
namespace. It also runs timed-undo cases against a second loopback `sshd` lab
unit: a good change confirmed over a new connection and still changed after the
deadline while a created drop-in is undone, a config that stops `sshd`, a valid
config that refuses the user, nobody confirming, a timer restarted from its
enabled state, a kill after the file change before restart, a kill during undo
while a slow recorded unit is still restarting with small restored files, a
file edited while waiting, and pending files placed as apply would leave them
after a partial write and during a two-link create (the lab cannot hook
mid-pending). The disposable trial helper
`system-cut N FILE --plan FINGERPRINT` runs the real apply path and SIGKILLs
after the Nth completed download, file, link, setting or unit change before
printing a reply. It refuses unless `/proc/cmdline` marks the system disposable
or it runs in the lab. `system-cut undo` is for the timer that such a run leaves
behind: it cuts nothing and does the same as `system undo`.

The guest boot workflow [boot.yml](../.github/workflows/boot.yml) also runs the
timed-undo power-cut trial: a root oneshot applies a line change and unit
restart with `undo_after` 30, QEMU is killed from outside at its ready line,
the first disk is checked offline with `e2fsck` and `debugfs`, and two parallel
second boots of the same disk compare timer-driven undo with a control whose
timer wants link was removed. Whoever changes `src/system_undo*.blood` or the
boot files starts it on the branch before merging and links the run in the PR;
see [CONTRIBUTING.md](../CONTRIBUTING.md).
