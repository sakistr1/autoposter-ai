#!/usr/bin/env bash
set -euo pipefail
GEN="static/generated"; mkdir -p "$GEN"
curl -sS "$BASE/previews/committed?limit=500&offset=0" -H "$AUTHZ" \
| jq -r '.items[].preview_id' \
| while read -r pid; do
  [[ -z "$pid" ]] && continue
  id="${pid#prev_}"
  src="$GEN/${pid}.png"
  dst="$GEN/post_${id}.jpg"
  [[ -f "$dst" ]] && { echo "[keep] $(basename "$dst")"; continue; }
  [[ -f "$src" ]] || { echo "[skip-no-png] $pid"; continue; }
  python3 - "$src" "$dst" <<'PY'
from PIL import Image; import sys
Image.open(sys.argv[1]).convert("RGB").save(sys.argv[2], quality=92)
PY
  echo "[made] $(basename "$dst")"
done
