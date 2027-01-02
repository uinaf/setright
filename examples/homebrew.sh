#!/bin/sh
# setright: check apply
# Install declared Homebrew formulae as the Homebrew prefix owner.
# Setright runs this script as: homebrew.sh check|apply FORMULA...
set -eu

brew=/opt/homebrew/bin/brew
mode=${1:-}
if [ "$#" -lt 1 ]; then
  echo "usage: $0 check|apply FORMULA..." >&2
  exit 2
fi
shift
if [ "$#" -lt 1 ]; then
  echo "usage: $0 check|apply FORMULA..." >&2
  exit 2
fi

export HOMEBREW_NO_AUTO_UPDATE=1
export HOMEBREW_NO_INSTALL_CLEANUP=1

installed=$("$brew" as-brew-user list --formula -1 2>/dev/null) || installed=""
missing=""
for formula in "$@"; do
  present=0
  for name in $installed; do
    if [ "$name" = "$formula" ]; then
      present=1
      break
    fi
  done
  if [ "$present" -eq 0 ]; then
    missing="$missing $formula"
  fi
done

case "$mode" in
  check)
    if [ -z "$missing" ]; then
      exit 0
    fi
    for formula in $missing; do
      echo "install $formula"
    done
    exit 10
    ;;
  apply)
    if [ -z "$missing" ]; then
      exit 0
    fi
    # Formula names are simple tokens, so word splitting is intended here.
    "$brew" as-brew-user install --yes $missing
    ;;
  *)
    echo "usage: $0 check|apply FORMULA..." >&2
    exit 2
    ;;
esac
