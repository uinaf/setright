![Setright: preview and repair machine state.](https://uinaf.dev/og/banner/setright.png)

# Setright

Setright is an experimental tool for configuring machines. Choose the command by task:

- **Configure Linux:** the [release build](CONTRIBUTING.md#release) ships `system` for Linux x86_64.
  A trusted operator runs it as root. Read the [system guide](docs/system.md)
  before previewing YAML: `preview` and `plan` already run its check commands,
  file tests and program scripts in check mode, before any approval.
- **Try a local change:** the example below builds `.lab/setright`. It previews,
  applies and verifies one file, directory or relative symlink at a time.
  On Apple silicon Macs and Linux x86_64 it also switches executable versions
  and recovers interrupted upgrades.

## Try a file and a directory

Use a disposable checkout. On **macOS with Apple silicon**, install the Xcode
Command Line Tools and put the [Blood release](https://github.com/anomalyco/blood/releases)
(pre-alpha) set in [`package.blood`](package.blood) on `PATH`. For **Debian 12 x86_64**, use the [Linux instructions](examples/README.md).

From the checkout root on macOS:

```sh
blood --db .lab/store build agent.main -o .lab/setright &&
  (cd examples && blood --db ../.lab/example-store build -o ../.lab/example) &&
  .lab/example
```

The [example](examples/src/main.blood) creates a [config file](examples/file/desired.json)
and a [cache directory](examples/directory/desired.json) under `.lab`. It changes the
port from `8080` to `9090` and discards the apply reply. The check finds the
new file and the next apply leaves it untouched (paths omitted):

```text
web apply: output discarded
web check: current observed=file next=done cause=none
web apply: current observed=file next=done cause=none
```

`current` means the file matches its declaration. Check the running worker
separately to find out which port it uses.

The final `refused` is intentional. The example asks Setright to replace the
file with a directory. A successful run removes its temporary directories and prints:

```text
worker.conf: 8080 -> 9090; cache/keep unchanged; probes=0
```

If the example fails after printing an evidence path, inspect that directory.

## After a lost reply

For `.lab/setright`, use a private directory with one writer. Keep secrets out of declarations.
Setright can refuse a change and exit with status 0. Read `result`, `cause`
and `next` in the JSON reply. **On `review`, stop and preserve the directory.**

| Command | Run next |
| --- | --- |
| `resource apply ROOT` | `resource check ROOT` |
| `resource apply ROOT --plan FINGERPRINT` | `resource plan ROOT` and get fresh approval for any change |
| `apply ROOT VERSION` | `inspect ROOT` |

## Guides

- [Files and directories](docs/cli.md#files-and-directories): write `desired.json` and choose whether to require approval.
- [Relative links](docs/cli.md#relative-links): switch between two files in the same directory.
- [Executable upgrades](docs/cli.md#executable-upgrades): inspect a switch and handle a rejected release.
- Experiments: [local rollouts](docs/local.md), [worker restarts](docs/worker.md) and [SSH in disposable containers](docs/ssh.md).
- [Contributing](CONTRIBUTING.md): run the checks and reproduce failures.

[MIT license](LICENSE)
