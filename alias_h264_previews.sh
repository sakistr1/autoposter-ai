#!/usr/bin/env bash
set -euo pipefail
DIR="static/generated"
shopt -s nullglob

created=0
for f in "$DIR"/prev_*_h264*.png; do
  # Πάρε μόνο το numeric ID
  id="$(basename "$f" | sed -E 's/^prev_([0-9]+).*\.png$/\1/')"
  dst="$DIR/prev_${id}.png"
  if [[ -z "$id" ]]; then
    echo "skip: $f (δεν βγήκε ID)"; continue
  fi
  if [[ ! -f "$dst" ]]; then
    cp -p "$f" "$dst"
    echo "created: $(basename "$dst")  ←  $(basename "$f")"
    ((created++))
  fi
done
echo "Done. created=${created}"
