#!/bin/sh
# setright: check apply
# Install and keep declared Homebrew formulae current as the Homebrew prefix owner.
# Setright runs this script as: homebrew.sh check|apply FORMULA...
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

# The check runs right before apply, so apply works on the list that was approved.
if [ "$mode" = check ]; then
  "$brew" as-brew-user update --quiet
fi
installed=$("$brew" as-brew-user list --formula -1)
outdated=$("$brew" as-brew-user outdated --formula --quiet)

missing=""
upgrading=""
for formula in "$@"; do
  if ! printf '%s\n' "$installed" | grep -qxF "$formula"; then
    missing="${missing:+$missing }$formula"
  elif printf '%s\n' "$outdated" | grep -qxF "$formula"; then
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
