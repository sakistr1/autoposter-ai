#!/usr/bin/env bash
set -euo pipefail
BASE=${BASE:-http://127.0.0.1:8000}
AUTHZ=${AUTHZ:?missing AUTHZ env}
mkdir -p static/generated

# Πέρνα τα committed ids
curl -sS "$BASE/previews/committed?limit=500&offset=0" -H "$AUTHZ" \
| jq -r '.items // [] | .[].preview_id' \
| while read -r pid; do
  [ -z "$pid" ] && continue
  num=${pid#prev_}
  jpg="static/generated/post_${num}.jpg"
  png="static/generated/${pid}.png"

  # Αν υπάρχει ήδη PNG -> skip
  if [[ -f "$png" ]]; then
    echo "[SKIP] $pid PNG exists"
    continue
  fi

  # Αν λείπει τοπικά το JPG, δοκίμασε να το κατεβάσεις
  if [[ ! -f "$jpg" ]]; then
    for u in \
      "$BASE/generated/post_${num}.jpg" \
      "$BASE/post_${num}.jpg"; do
      code=$(curl -s -o /dev/null -w '%{http_code}' -I "$u")
      if [[ "$code" == "200" || "$code" == "304" ]]; then
        echo "[GET] $u -> $jpg"
        curl -sS "$u" -o "$jpg"
        break
      fi
    done
  fi

  # Αν έχουμε JPG, κάνε το PNG
  if [[ -f "$jpg" ]]; then
    python - <<PY
from PIL import Image, UnidentifiedImageError
try:
    Image.open("$jpg").convert("RGB").save("$png", optimize=True)
    print("OK: $jpg -> $png")
except UnidentifiedImageError:
    print("BAD JPG: $jpg")
PY
  else
    echo "[MISS] $pid no JPG"
  fi
done
