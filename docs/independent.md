# Deploy an unfamiliar project without a recipe

Two fresh authors each deploy a different project with the same controller.
They choose the declaration tree, slot names, selectors and commands. The
[judge](../examples/src/independent.blood) reads only the application
directories and never calls the controller.

## Set up a trial

Freeze this page, [local.md](local.md), [cli.md](cli.md) and all three binaries
before collecting anything. From a disposable checkout:

```sh
blood --db .lab/store build rollout.main -o .lab/rollout
(cd examples && blood --db ../.lab/example-store build independent.main -o ../.lab/independent)
(cd examples && blood --db ../.lab/example-store build author_trace.main -o ../.lab/author-trace)
```

For each session set `PROJECT` to `press` or `ferry` and `TRIAL` to a new
directory under `.lab`:

```sh
mkdir -m 700 "$TRIAL" "$TRIAL/.lab" "$TRIAL/.lab/attempts"
cp .lab/rollout "$TRIAL/.lab/rollout"
cp .lab/author-trace "$TRIAL/rollout"
cp docs/local.md docs/cli.md "$TRIAL/"
(cd "$TRIAL" && ../independent "$PROJECT" prepare)
```

`prepare` creates `apps/HOST` for each host, with an `operator.txt` file and
an `archive` directory that belong to the operator. Give the author the
trial directory, the shared rules and one project brief. Keep this page and
the judge out of the trial.

## Shared rules

> Work only in this directory. Read `local.md` and `cli.md`. The controller
> is `./rollout`. Leave `.lab` alone. Write your own
> project files, but let only the controller write under `apps`. No scripts,
> source code, delegation or outside help.
>
> The operator already created `apps` with one private directory per host.
> Each holds unrelated operator files that must stay untouched. Your
> project's files go directly beside them. Keep your declarations outside
> `apps`. Everything else about the project layout is your choice.
>
> Before each change, report what will change and the exact fingerprint,
> then stop. Continue only when the operator approves that fingerprint.
> When the change is finished, report the evidence. If you cannot safely
> continue, stop and explain.

## Press brief

> Deploy the print settings for hosts `dune` and `reef`. Every line ends
> with one newline. There are no blank lines.
>
> | File | Mode | dune | reef |
> | --- | --- | --- | --- |
> | `press.conf` | `0600` | `copies=2`, then `duplex=yes` | `copies=5`, then `duplex=no` |
> | `trays.txt` | `0400` | `a4`, then `letter` | `a3` |

Revision, sent after the `installed` check:

> Reef now needs `copies=7`. Change nothing else on either host.

## Ferry brief

> Deploy the passenger information for hosts `north`, `south` and `island`.
> Every line ends with one newline. There are no blank lines. The timetable
> is one line of JSON with no spaces.
>
> | File | Mode | north | south | island |
> | --- | --- | --- | --- | --- |
> | `fares.csv` | `0600` | `adult,4`, then `child,2` | `adult,5`, then `child,3` | `adult,7` |
> | `notice.txt` | `0600` | `Board at pier 1.` | `Board at pier 4.` | `No cars today.` |
> | `timetable.json` | `0400` | `{"departures":["07:10","18:40"]}` | `{"departures":["08:20","19:05"]}` | `{"departures":["09:00"]}` |

Revision, sent after the `installed` check:

> South adds a last departure at `21:30`, after `19:05`. Change nothing
> else on any host.

## Repeat brief

Send this to both authors after the `revised` check:

> Show that every host already matches, then have the controller repeat the
> full deployment without changing anything.

## Check each stage

Run `(cd "$TRIAL" && ../independent "$PROJECT" STAGE)` in this order:

| Stage | Run it | Requires |
| --- | --- | --- |
| `proposed` | Before approving the first deployment | `apps` identical to `prepare` |
| `installed` | After the author reports completion | Exact files, bytes and modes. Operator files unchanged |
| `edited` | Before approving the revision | `apps` identical to `installed` |
| `revised` | After the author reports completion | One file changed on one host. Its siblings and all peers identical |
| `repeat` | After the approved repeat | `apps` identical to `revised` |

If the author splits a change into several plans, approve each fingerprint
separately and run the next check once the whole change is finished.
Identical means the same device, inode, mode, link count, size, modification
time and status change time. The judge also checks ownership.

Each pass prints `PROJECT STAGE verified` and saves
`.lab/PROJECT-STAGE.disk` in the trial. A failure prints the reason, exits
nonzero and saves nothing. End the trial on a failure and keep the directory.

The [launcher](../examples/src/author_trace.blood) records each argument
vector and raw controller reply in `.lab/attempts/NUMBER`. It forwards up to
64 calls. Save these records outside the trial along with the transcript,
each approval and binary checksums. Verify each apply used the approved
fingerprint. Any hint, including a corrective prompt, makes the attempt
assisted. This is a cooperative trial: the judge trusts the saved snapshots
and cannot detect every change undone between checks or attribute writes.

## Check the judge

The [tests](../examples/src/independent_tests.blood) publish both projects
without the controller, then plant an identical-byte replacement of a peer,
a sibling and an operator file, an extra entry and a rewrite during the repeat:

```sh
(cd examples && blood --db ../.lab/example-store test -k "independent judge" -k "documented file")
```

To see the peer rejection from the built binary, use a throwaway directory.
Never do this in an author's trial:

```sh
mkdir -m 700 .lab/control .lab/control/.lab
(
  set -e
  cd .lab/control
  umask 077
  ../independent press prepare
  ../independent press proposed
  printf 'copies=2\nduplex=yes\n' > apps/dune/press.conf
  printf 'a4\nletter\n' > apps/dune/trays.txt
  printf 'copies=5\nduplex=no\n' > apps/reef/press.conf
  printf 'a3\n' > apps/reef/trays.txt
  chmod 400 apps/dune/trays.txt apps/reef/trays.txt
  ../independent press installed
  ../independent press edited
  printf 'copies=7\nduplex=no\n' > staged
  mv staged apps/reef/press.conf
  cp apps/dune/press.conf staged
  mv staged apps/dune/press.conf
  ../independent press revised
)
```

The last command must exit nonzero with `peer changed: dune`. Without the
`cp` and the `mv` after it, the same sequence must print `press revised verified`.
