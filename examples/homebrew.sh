#!/bin/sh
# setright: check apply
# Install and keep declared Homebrew formulae current as the Homebrew prefix owner.
# Setright runs this script as: homebrew.sh check|apply FORMULA...
# A formula from a tap is named in full: USER/TAP/FORMULA.
set -eu

brew=/opt/homebrew/bin/brew
usage="usage: $0 check|apply FORMULA..."
if [ "$#" -lt 2 ]; then
  echo "$usage" >&2
  exit 2
fi
mode=$1
shift
case "$mode" in
  check|apply) ;;
  *)
    echo "$usage" >&2
    exit 2
    ;;
esac

# Only the check refreshes the list of versions, as `brew outdated` needs it. It
# changes no formula, and apply works on the list that was approved.
if [ "$mode" = check ]; then
  "$brew" as-brew-user update --quiet
fi
installed=$("$brew" as-brew-user list --formula --full-name -1)
outdated=$("$brew" as-brew-user outdated --formula --quiet)

missing=""
upgrading=""
for formula in "$@"; do
  # Both lists omit the official core tap only. Keep the declared name for brew.
  name=${formula#homebrew/core/}
  if ! printf '%s\n' "$installed" | grep -qxF -e "$name"; then
    missing="${missing:+$missing }$formula"
  elif printf '%s\n' "$outdated" | grep -qxF -e "$name"; then
    upgrading="${upgrading:+$upgrading }$formula"
  fi
done

if [ "$mode" = check ]; then
  if [ -z "$missing" ] && [ -z "$upgrading" ]; then
    exit 0
  fi
  for formula in $missing; do
    echo "install $formula"
  done
  for formula in $upgrading; do
    echo "upgrade $formula"
  done
  exit 10
fi

# Formula names are simple tokens, so word splitting is intended here.
if [ -n "$missing" ]; then
  "$brew" as-brew-user install --formula $missing
fi
if [ -n "$upgrading" ]; then
  "$brew" as-brew-user upgrade --formula $upgrading
fi
