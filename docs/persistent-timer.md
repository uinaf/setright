# Enabled timer across user manager restarts

Run this lab only through the `timers-monitoring` job in [Labs](../.github/workflows/labs.yml) on GitHub-hosted Ubuntu.
It owns a fresh disposable account, proves that each restart replaced that
account's user manager, collects evidence and verifies account cleanup.
The fixture runs unprivileged in the account's home with one writer. It never
starts the service or restarts a manager.

Stage `setright`, `cycle-job` and `persistent-timer` in `.lab` with mode 0700
on the directory and binaries. The fixture expects `HOME` to match the working
directory, `GITHUB_ACTIONS=true`, `RUNNER_ENVIRONMENT=github-hosted`, the
standard user unit search path and a ready user bus at `/run/user/UID/bus`.
It uses `/usr/bin/systemctl --user` and `/usr/bin/busctl --user`.

1. `.lab/persistent-timer publish` plans and applies each fragment separately
   with Setright. Stdout contains only the schedule fingerprint and a newline.
   Retain that fingerprint as `KEY` for the three keyed commands.
2. `.lab/persistent-timer enable KEY` rechecks the fragments, program and
   input, links the service and enables the timer under `timers.target`.
   Both units must remain inactive with zero receipts.
3. After the coordinator replaces the manager, `.lab/persistent-timer verify KEY`
   waits up to 15 seconds for the oneshot service to exit. It checks the enabled
   dependency, loaded fragments, invocation IDs, monotonic trigger order and
   successful exit. The only receipt must contain `1:schedule` followed by LF.
4. `.lab/persistent-timer remove KEY` requires the separate verification record
   for those same invocations, links and receipt. It stops both units, removes
   the service link, disables the timer and checks for leftover links and loaded
   units before deleting the fragments.
5. After a second manager replacement, `.lab/persistent-timer absent` checks
   absence and the unchanged receipt twice, 3.5 seconds apart. This exceeds
   the two-second activation delay and 10 ms accuracy window.

## Missed calendar deadline

The [calendar trial](../examples/src/calendar_trial.blood) uses a separate
unit pair and approval. It publishes one absolute UTC deadline 30 seconds
ahead with `Persistent=yes`. After rejecting a stale key, the fixture enables
and starts the timer. It requires the raw D-Bus deadline to match, a stamp
before the deadline and no receipts.

The coordinator stops the disposable manager. It checks inactivity on both
sides of the deadline and looks for intervening manager events in the system
journal. A bounded wait must begin more than two seconds before the deadline
and finish at least two seconds after it. A missed window is inconclusive.
The stamp must stay unchanged and the receipt directory must still contain
only the input.

After startup, the service must finish within 15 seconds of the resume
observation. The fixture checks raw realtime and monotonic timestamps,
the updated stamp and exactly one receipt. A second restart must restore
the previous trigger without a new monotonic trigger. The fixture checks
twice, 3.5 seconds apart, before cleaning the stamp and removing both units.
A final restart checks absence and the original receipt.

On failure, stop the sequence. Preserve `.lab/persistent-*`, `.lab/calendar-*`,
the timer stamp under `.local/share/systemd/timers`, the user unit links
under `.config/systemd/user` and coordinator diagnostics before account
cleanup. An interrupted command can leave partial state. The fixture assumes
exclusive access; its local verification records do not authenticate a writer.
The observation covers a bounded interval on one boot. It makes no claim about
reboot, clock changes or multiple missed deadlines.

## Automatic startup across guest boots

The [guest workflow](../.github/workflows/boot.yml) boots each of two disposable
Ubuntu 24.04 disks six times with KVM. The virtual machine has no network
interface or host mounts. Only the guest powers off. Its `srguest` account
has lingering enabled so the user manager starts without a login.

On each boot a [system service](../.github/boot/setright-boot@.service)
runs the [observer](../examples/src/boot_trial.blood) as `srguest`.
The observer waits for the user manager and invokes the same persistent
timer fixture described above. The first three checks use the activation
timer without starting it or its service explicitly.

1. `arm` publishes and enables the units. Both must remain inactive.
2. `verify` checks one automatic execution against the original approval,
   then removes the units.
3. `absent` checks the removed units and the unchanged receipt over 3.5 seconds.

At the end of boot three, the observer publishes and arms a separate
calendar timer. The first disk uses one deadline. On the second disk the
same timer has three `OnCalendar` entries three seconds apart. The observer
checks all three next execution times in the manager's `TimersCalendar`
property before shutdown. After QEMU
exits, the host checks the installed timer against the deadlines on disk.
The [host wait](../examples/src/boot_wait.blood) must begin more than two
seconds before the first deadline and finish at least two seconds after
the last. A difference over 250 ms between elapsed realtime and monotonic time
makes the run inconclusive. The stamp and empty receipt list must stay
unchanged while the guest is off.

4. `catchup` checks one automatic execution within 15 seconds of the host
   resume observation, including the trigger time and updated stamp.
5. `remove` checks that the restored trigger produces no duplicate over
   3.5 seconds, then removes the calendar units and stamp.
6. `clean` confirms absence and one unchanged receipt after another boot.

The workflow requires six distinct kernel boot IDs per disk, checks the filesystem
after each shutdown and reads receipts directly from the stopped disk.
It saves serial logs and collects the fixture home on failure before
removing the guest container and writable disk. Both cases require exactly
one service execution after orderly shutdown. Power loss and clock changes
are untested.
