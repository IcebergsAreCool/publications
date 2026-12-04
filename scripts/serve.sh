#!/usr/bin/env bash
# Serve all books with `zensical serve` and restart it if it crashes.
#
# zensical 0.1.x can exit with "RuntimeError: No such file or directory"
# when pages are deleted, renamed, or saved via temp files while serving.
# This wrapper restarts the server so editing can continue.
# Extra arguments are passed through to `zensical serve`. Press Ctrl+C to stop.

set -u
cd "$(dirname "$0")/.."

if [ -x .venv/bin/zensical ]; then
  zensical=.venv/bin/zensical
else
  zensical=zensical
fi

trap 'echo; echo "Stopped."; exit 0' INT TERM

while true; do
  "$zensical" serve "$@"
  echo "zensical exited (status $?), restarting in 1s… (Ctrl+C to stop)"
  sleep 1
done
