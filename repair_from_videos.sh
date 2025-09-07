#!/usr/bin/env bash
set -euo pipefail
: "${BASE:?missing BASE}"; : "${AUTHZ:?missing AUTHZ}"

# Μάζεψε preview_ids με ασφαλές jq (fallback σε [] για να μην σκάει)
ids=$(curl -sS "$BASE/previews/committed?limit=100&offset=0" -H "$AUTHZ" \
  | jq -r '.items // [] | .[].preview_id')

if [[ -z "${ids}" ]]; then
  echo "[!] Δεν ήρθαν ids από το API (ίσως 401/422). Δες: curl -i \"$BASE/previews/committed?limit=100&offset=0\" -H \"$AUTHZ\""
  exit 1
fi

mkdir -p static/generated
while read -r pid; do
  [[ -z "$pid" ]] && continue
  png="static/generated/${pid}.png"
  [[ -f "$png" ]] && { echo "[SKIP] $pid PNG υπάρχει"; continue; }

  found=""
  for v in \
    "static/generated/${pid}_h264_bgm.mp4" \
    "static/generated/${pid}_h264.mp4" \
    "static/generated/${pid}_vp9.webm" \
    "static/generated/${pid}.mp4" \
    "static/generated/${pid}.webm"
  do
    if [[ -f "$v" ]]; then
      if ffmpeg -y -ss 0 -i "$v" -frames:v 1 -vf "thumbnail,scale=720:-2" "$png" >/dev/null 2>&1; then
        echo "PNG from video: $pid"
        found="1"
        break
      fi
    fi
  done

  [[ -z "$found" ]] && echo "[MISS] Δεν βρέθηκε video για $pid"
done <<< "$ids"
