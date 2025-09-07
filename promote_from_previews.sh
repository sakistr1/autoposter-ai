#!/usr/bin/env bash
set -euo pipefail
GEN=static/generated
mkdir -p "$GEN"

limit=500
offset=0
pages=0
while :; do
  resp="$(curl -sS -H "$AUTHZ" -w $'\n%{http_code}' "$BASE/previews/committed?limit=${limit}&offset=${offset}")"
  code="${resp##*$'\n'}"; body="${resp%$'\n'$code}"
  [ "$code" != "200" ] && { echo "HTTP $code από /previews/committed"; exit 1; }

  ids="$(printf '%s' "$body" | jq -r '.items // [] | .[].preview_id')"
  [ -z "$ids" ] && break
  pages=$((pages+1))

  while read -r pid; do
    [ -z "$pid" ] && continue
    id="${pid#prev_}"
    src="$GEN/${pid}.png"
    jpg="$GEN/post_${id}.jpg"
    meta="$GEN/post_${id}.meta.json"

    if [[ -f "$jpg" && -f "$meta" ]]; then
      echo "[keep]  $id"
      continue
    fi

    if [[ ! -f "$src" ]]; then
      echo "[miss]  $pid (λείπει ${pid}.png)"
      continue
    fi

    python3 - "$src" "$jpg" <<'PY'
from PIL import Image; import sys
Image.open(sys.argv[1]).convert("RGB").save(sys.argv[2], quality=92)
PY
    printf '{"preview_id":"%s","created_at":"%s"}\n' "$pid" "$(date -u +%FT%TZ)" > "$meta"
    echo "[post]  $id"
  done <<< "$ids"

  offset=$((offset+limit))
done
echo "DONE (pages=$pages)"
