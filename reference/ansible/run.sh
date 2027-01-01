#!/bin/sh
set -eu
umask 077
printf 'ran\n' > /run/example-backup.marker
