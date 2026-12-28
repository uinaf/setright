# Verify a Prometheus reload

Run the [trial](../examples/src/prometheus_lab.blood) only as an unprivileged user
on a disposable GitHub-hosted Linux x86_64 runner. The workflow stages
`.lab/setright`, node_exporter 1.13.1 and [Prometheus 3.17.0](https://github.com/prometheus/prometheus/releases/tag/v3.17.0)
from the checkout and verified release archives. Both servers bind ephemeral
IPv4 loopback ports. The Prometheus lifecycle endpoint allows local clients to
reload or stop the process. Use a dedicated runner with one writer.

From the checkout root, after staging:

```sh
(cd examples && blood --db ../.lab/example-store build prometheus_lab.main -o ../.lab/prometheus-lab)
.lab/prometheus-lab approve-reload after bad-config-control
```

The arguments authorize the `after` job reload and the deliberate invalid reload
in this fixture. The caller uses `resource plan` and `resource apply --plan`
for each config change, checks the bytes on disk and rejects stale reload
requests before posting to `/-/reload`. Setright only publishes files.

The [observer](../examples/src/prometheus_http.blood) queries `setright_jobs`
through the Prometheus instant query API. Each new value first appears in the
exporter's textfile after the action under test. A previous scrape cannot satisfy
the next check. Each query must converge to one series from the bound exporter.

| Action | Job | Value |
| --- | --- | ---: |
| Start with the first config | `before` | 17 |
| Publish the second config and refuse the stale reload | `before` | 23 |
| Reload the approved config | `after` | 31 |
| Request a two-second scrape timeout with a one-second interval | `after` | 41 |

The last request must return HTTP 500 with the timeout validation error.
The previous job must still collect 41 before the caller restores the valid
file. The lab checks the original child through `/proc`, waits for both children
to exit, requires connection refusal on both ports and removes its private
directory, including the time series database. On failure, inspect the printed
`.lab/prometheus-*` directory before discarding the runner. No service is installed.
