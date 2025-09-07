#!/usr/bin/env bash
set -euo pipefail
BASE=${BASE:-http://127.0.0.1:8000}; AUTHZ=${AUTHZ:-}
curl -sS "$BASE/previews/committed?limit=200&offset=0" -H "$AUTHZ" \
| jq -r '.items[].preview_id' | while read -r pid; do
  id="${pid#prev_}"
  have=()
  for v in \
    "static/generated/${pid}_h264_bgm.mp4" \
    "static/generated/${pid}_h264.mp4" \
    "static/generated/${pid}.mp4" \
    "static/generated/${pid}_vp9.webm" \
    "static/generated/${pid}.webm" \
    "static/generated/post_${id}.jpg"
  do [[ -f "$v" ]] && have+=("$(basename "$v")"); done
  if ((${#have[@]})); then
    echo "[OK]  $pid :: ${have[*]}"
  else
    echo "[MISS] $pid"
  fi
done
