#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob

BASE=${BASE:-http://127.0.0.1:8000}
AUTHZ=${AUTHZ:-}
GEN=static/generated
mkdir -p "$GEN"

have_png(){ [[ -f "$GEN/$1.png" ]]; }

from_video(){
  local pid="$1"
  for v in \
    "$GEN/${pid}_h264_bgm.mp4" \
    "$GEN/${pid}_h264.mp4" \
    "$GEN/${pid}.mp4" \
    "$GEN/${pid}_vp9.webm" \
    "$GEN/${pid}.webm"
  do
    [[ -f "$v" ]] || continue
    ffmpeg -nostdin -y -ss 0 -i "$v" -frames:v 1 -vf "thumbnail,scale=720:-2" "$GEN/$pid.png" >/dev/null 2>&1 && return 0
  done
  return 1
}

from_jpg(){
  local pid="$1"; local id="${pid#prev_}"
  local jpg="$GEN/post_${id}.jpg"
  [[ -f "$jpg" ]] || return 1
  python3 - "$jpg" "$GEN/$pid.png" <<'PY'
from PIL import Image, UnidentifiedImageError
import sys
try:
    Image.open(sys.argv[1]).convert("RGB").save(sys.argv[2], quality=92)
except UnidentifiedImageError:
    sys.exit(1)
PY
}

fix_one(){
  local pid="$1"
  have_png "$pid" && { echo "[skip] $pid"; return 0; }
  from_video "$pid" && { echo "[png]  $pid (from video)"; return 0; }
  from_jpg "$pid"   && { echo "[png]  $pid (from jpg)";   return 0; }
  echo "[miss] $pid"
}

limit=100; offset=0; pages=0
while :; do
  json=$(curl -sS -H "$AUTHZ" "$BASE/previews/committed?limit=$limit&offset=$offset") || exit 1
  n=$(echo "$json" | jq '.items|length')
  (( n > 0 )) || break
  mapfile -t ids < <(echo "$json" | jq -r '.items[].preview_id')
  for pid in "${ids[@]}"; do fix_one "$pid"; done
  ((pages++))
  offset=$((offset+limit))
done

echo "---- SUMMARY ----"
echo "pages=$pages"
