#!/usr/bin/env bash
# Runs xcodebuild, prettifies output with xcbeautify (compiler errors and test failures become
# GitHub annotations), and on failure also re-emits raw "error:" lines from the log as
# annotations, so causes like package resolution or destination errors are visible without
# repository admin rights.
# Usage: scripts/ci-xcodebuild.sh <xcodebuild args...>
set -uo pipefail
LOG="$(mktemp)"
xcodebuild "$@" 2>&1 | tee "$LOG" | xcbeautify --renderer github-actions
STATUS=${PIPESTATUS[0]}
if [ "$STATUS" -ne 0 ]; then
  echo "::error title=xcodebuild exit $STATUS::xcodebuild $1 failed"
  grep -A4 -E "error:|Error:|fatal|Could not|Unable to|unable to" "$LOG" \
    | grep -v "^\s*$" | awk '!seen[$0]++' | head -40 \
    | while IFS= read -r line; do
        echo "::error title=xcodebuild::$(echo "$line" | cut -c1-400)"
      done
  tail -25 "$LOG" | while IFS= read -r line; do echo "::warning title=log tail::$(echo "$line" | cut -c1-300)"; done
fi
exit "$STATUS"
