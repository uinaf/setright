# Setright

Read the [scope](README.md) and the issue that owns the change. Work in a disposable directory.
Never point a fixture at an installed program or use fleet credentials.

Write executable code, probes, tests and benchmarks in Blood. Keep policy pure.
Give effects to the smallest service that needs them. Decode once at each boundary.
Separate interrupted changes from verified state. Preserve evidence if rollback fails.

Follow the [lab instructions](CONTRIBUTING.md#lab) in a disposable checkout.
Run `blood --db .lab/store test` for timing policy, `blood --db .lab/store run -- work`
for native process and work changes, and `blood --db .lab/store run` for timing changes.
For CLI changes, run the [agent checks](CONTRIBUTING.md#agent-commands).
Check Markdown links and the 256 × 256 icon when changing docs or artwork.
Report the revision, exact checks, planted failures, skipped evidence and cleanup.
Before merging, wait for CI and all other required checks to pass and for required reviewers to approve.
Reserve council review for explicit requests, significant design decisions and agreed milestones.
