#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob
cnt=0
for f in static/generated/prev_*_h264.png; do
  base="${f%_h264.png}"
  out="${base}.png"
  if [[ ! -f "$out" ]]; then
    cp -a "$f" "$out"
    echo "[alias] $(basename "$f") -> $(basename "$out")"
    ((cnt++))||true
  fi
done
echo "aliases_created=$cnt"
