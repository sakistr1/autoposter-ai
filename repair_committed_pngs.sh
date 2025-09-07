#!/usr/bin/env bash
set -euo pipefail
: "${BASE:?missing BASE}"; : "${AUTHZ:?missing AUTHZ}"
LIMIT="${LIMIT:-100}"   # κράτα το 100 (500 συχνά γυρίζει 422)

mkdir -p static/generated
total=0 fixed=0 miss=0
offset=0

while :; do
  page="$(curl -sS "$BASE/previews/committed?limit=${LIMIT}&offset=${offset}" -H "$AUTHZ")"
  count="$(jq -r '.items // [] | length' <<<"$page")"
  [[ "$count" -eq 0 ]] && break

  jq -r '.items // [] | .[].preview_id' <<<"$page" | while read -r pid; do
    ((total++)) || true
    png="static/generated/${pid}.png"
    [[ -f "$png" ]] && { echo "[OK] $pid -> PNG υπάρχει"; continue; }

    # 1) από post_<id>.jpg
    if [[ -f "static/generated/post_${pid}.jpg" ]]; then
      python - "$png" "static/generated/post_${pid}.jpg" <<'PY'
import sys
from PIL import Image
out, inp = sys.argv[1], sys.argv[2]
Image.open(inp).convert("RGB").save(out, quality=92)
print("POST->PNG", out)
PY
      echo "[FIX] $pid από post_.jpg"
      ((fixed++)) || true
      continue
    fi

    # 2) από prev_<id>.jpg (αν υπάρχει)
    if [[ -f "static/generated/${pid}.jpg" ]]; then
      python - "$png" "static/generated/${pid}.jpg" <<'PY'
import sys
from PIL import Image
out, inp = sys.argv[1], sys.argv[2]
Image.open(inp).convert("RGB").save(out, quality=92)
print("JPG->PNG", out)
PY
      echo "[FIX] $pid από prev_.jpg"
      ((fixed++)) || true
      continue
    fi

    # 3) από video (frame 0)
    made=""
    for v in \
      "static/generated/${pid}_h264_bgm.mp4" \
      "static/generated/${pid}_h264.mp4" \
      "static/generated/${pid}_vp9.webm" \
      "static/generated/${pid}.mp4" \
      "static/generated/${pid}.webm"
    do
      if [[ -f "$v" ]]; then
        if ffmpeg -nostdin -y -ss 0 -i "$v" -frames:v 1 -vf "thumbnail,scale=720:-2" "$png" >/dev/null 2>&1; then
          echo "[FIX] $pid από video ($v)"
          ((fixed++)) || true
          made="1"
          break
        fi
      fi
    done

    [[ -n "$made" || -f "$png" ]] || { echo "[MISS] $pid -> δεν βρέθηκε media"; ((miss++)) || true; }
  done

  (( offset += count ))
done

echo
echo "---- SUMMARY ----"
echo "total=$total fixed=$fixed miss=$miss"
echo "[check] HEAD στα 20 πιο πρόσφατα PNG:"
ls -1t static/generated/prev_*.png 2>/dev/null | head -20 | while read -r f; do
  b="$(basename "$f")"
  code="$(curl -s -o /dev/null -w '%{http_code}' "$BASE/generated/$b")"
  echo "$b -> $code"
done
