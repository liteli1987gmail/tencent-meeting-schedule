#!/usr/bin/env bash
# Capture the current iPhone Mirroring window and convert visible text to compact JSON nodes.
# This script does not click, type, scroll, or submit anything.
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
CAPTURE="$DIR/iphone_mirror.swift"
OCR="$DIR/compact_vision.swift"
OUT_DIR="${1:-"$DIR/output"}"
STEP="${2:-compact-probe}"
MAX_ELEMENTS="${MAX_ELEMENTS:-300}"

mkdir -p "$OUT_DIR"

swift "$CAPTURE" capture "$OUT_DIR" "$STEP"
swift "$OCR" "$OUT_DIR/step-${STEP}.png" "$OUT_DIR/step-${STEP}.json" "$MAX_ELEMENTS"

echo "Screenshot: $OUT_DIR/step-${STEP}.png"
echo "Compact JSON: $OUT_DIR/step-${STEP}.json"
