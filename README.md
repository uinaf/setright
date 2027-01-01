![Setright: preview and repair machine state.](https://uinaf.dev/og/banner/setright.png)

# Setright

Setright is an experimental CLI that previews a change to one local file,
directory or relative symlink, applies it and checks the result on disk. On Apple silicon Macs and Linux x86_64,
it can also switch between executable versions and recover interrupted upgrades.

Suppose you change the port in `worker.conf` from `8080` to `9090` and lose
the reply to `resource apply`. Run `resource check` to see what reached disk.
If the file already matches, applying again leaves it untouched.

## Try a file and a directory

Use a disposable checkout. On **macOS with Apple silicon**, install the Xcode
Command Line Tools and put [Blood 0.0.27](https://github.com/anomalyco/blood/releases/tag/v0.0.27)
(pre-alpha) on `PATH`. For **Debian 12 x86_64**, use the [Linux instructions](examples/README.md).

From the checkout root on macOS:

```sh
blood --db .lab/store build agent.main -o .lab/setright &&
  (cd examples && blood --db ../.lab/example-store build -o ../.lab/example) &&
  .lab/example
```

The [example](examples/src/main.blood) creates a [config file](examples/file/desired.json)
and a [cache directory](examples/directory/desired.json) under `.lab`. It changes the
port and discards the reply. Look for these lines (paths omitted):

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

Use a private directory with one writer. Keep secrets out of declarations.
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

Docs-only change for timing skip proof.
