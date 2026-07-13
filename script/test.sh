#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
swift build -j 2

BINARY="$(swift build --show-bin-path)/OCXBar"
OUTPUT_FILE="$(mktemp)"
trap 'rm -f "$OUTPUT_FILE"' EXIT

pkill -x OCXBar >/dev/null 2>&1 || true
"$BINARY" --self-test >"$OUTPUT_FILE" 2>&1 &
PID=$!

for _ in $(seq 1 300); do
  if ! kill -0 "$PID" >/dev/null 2>&1; then
    set +e
    wait "$PID"
    STATUS=$?
    set -e
    cat "$OUTPUT_FILE"
    exit "$STATUS"
  fi
  sleep 0.1
done

kill "$PID" >/dev/null 2>&1 || true
wait "$PID" >/dev/null 2>&1 || true
cat "$OUTPUT_FILE"
echo "self-test timed out after 30 seconds" >&2
exit 1
