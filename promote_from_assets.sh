#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob
GEN=static/generated

from_video(){ # $1 = pid
  local pid="$1"
  for v in "$GEN/${pid}_h264_bgm.mp4" "$GEN/${pid}_h264.mp4" "$GEN/${pid}.mp4" \
           "$GEN/${pid}_vp9.webm" "$GEN/${pid}.webm"; do
    [[ -f "$v" ]] || continue
    ffmpeg -nostdin -y -ss 0 -i "$v" -frames:v 1 -vf "thumbnail,scale=720:-2" "$GEN/$pid.png" >/dev/null 2>&1 && return 0
  done
  return 1
}

from_jpg(){ # $1 = pid
  local pid="$1"; local id="${pid#prev_}"; local jpg="$GEN/post_${id}.jpg"
  [[ -f "$jpg" ]] || return 1
  python3 - "$jpg" "$GEN/$pid.png" <<'PY'
from PIL import Image, UnidentifiedImageError
import sys
try:
    Image.open(sys.argv[1]).convert("RGB").save(sys.argv[2], quality=92)
except UnidentifiedImageError:
    raise SystemExit(1)
PY
}

# Πάρε όλα τα committed ids με ασφαλές limit
BASE=${BASE:-http://127.0.0.1:8000}
TOKEN=${TOKEN:?missing TOKEN}
AUTHZ="Authorization: Bearer ${TOKEN}"

limit=100; offset=0
promoted=0; skipped=0

while :; do
  resp="$(curl -sS -H "$AUTHZ" -w $'\n%{http_code}' "$BASE/previews/committed?limit=${limit}&offset=${offset}")"
  code="${resp##*$'\n'}"; body="${resp%$'\n'$code}"
  [[ "$code" == "200" ]] || { echo "HTTP $code (offset=$offset) — stop"; break; }

  ids="$(printf '%s' "$body" | jq -r '.items // [] | .[].preview_id')"
  [[ -z "$ids" ]] && break

  while read -r pid; do
    [[ -z "$pid" ]] && continue
    # Αν υπάρχει ήδη PNG που ΔΕΝ είναι placeholder, άστο
    # (προαιρετικά: αν θες πάντα αντικατάσταση, βγάλε αυτό το if)
    if [[ -f "$GEN/$pid.png" ]]; then
      : $((skipped++))
      continue
    fi
    from_video "$pid" || from_jpg "$pid" || true
    [[ -f "$GEN/$pid.png" ]] && : $((promoted++)) || : $((skipped++))
  done <<< "$ids"

  offset=$((offset+limit))
done

echo "promoted=$promoted skipped=$skipped"
