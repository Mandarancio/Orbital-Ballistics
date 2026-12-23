#!/bin/sh
# Starts the game from the sources, from any folder
dir="$(dirname "$(readlink -f "$0")")"
if ! command -v love >/dev/null; then
  echo "LÖVE 11.5 is needed to run the game: https://love2d.org" >&2
  exit 1
fi
exec love "$dir/src" "$@"
