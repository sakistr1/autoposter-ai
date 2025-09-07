#!/usr/bin/env bash
set -euo pipefail
GEN="static/generated"
mkdir -p "$GEN"

curl -sS "$BASE/previews/committed?limit=500&offset=0" -H "$AUTHZ" \
| jq -r '.items // [] | .[].preview_id' \
| while read -r pid; do
  [ -z "$pid" ] && continue
  id="${pid#prev_}"
  png="$GEN/${pid}.png"
  jpg="$GEN/post_${id}.jpg"
  meta="$GEN/post_${id}.meta.json"

  if [[ -f "$jpg" && -f "$meta" ]]; then
    echo "[keep] $id"
    continue
  fi
  if [[ ! -f "$png" ]]; then
    echo "[skip] $id (no png)"
    continue
  fi

  # PNG -> JPG
  python3 - "$png" "$jpg" <<'PY'
from PIL import Image, UnidentifiedImageError
import sys
try:
    Image.open(sys.argv[1]).convert("RGB").save(sys.argv[2], quality=92)
except UnidentifiedImageError:
    raise SystemExit(1)
PY

  # Ελαφρύ meta
  printf '{"preview_id":"%s","created_at":%s}\n' "$pid" "$(date +%s)" > "$meta"
  echo "[made] $id"
done
