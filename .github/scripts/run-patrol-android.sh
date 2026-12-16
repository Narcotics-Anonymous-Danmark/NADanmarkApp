#!/usr/bin/env bash
set -uo pipefail

device="${1:?usage: run-patrol-android.sh <adb device id>}"
attempts=2

adb devices
attempt=1
until ./bin/na test e2e --device "$device" --coverage; do
  if [ "$attempt" -ge "$attempts" ]; then
    echo "::error::Patrol tests failed after $attempt attempts"
    exit 1
  fi
  attempt=$((attempt + 1))
  echo "::warning::Patrol tests failed, retrying (attempt $attempt of $attempts)"
  adb -s "$device" shell am force-stop dk.nadanmark.app || true
done
