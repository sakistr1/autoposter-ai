#!/usr/bin/env bash
set -euo pipefail
BASE="${BASE:-http://127.0.0.1:8000}"
TOKEN="${TOKEN:?βαλε TOKEN env}"
AUTHZ="Authorization: Bearer $TOKEN"

F=$(ls -1t static/generated/prev_*.png static/generated/prev_*.jpg static/generated/prev_*.jpeg static/generated/prev_*.webp 2>/dev/null | head -n1)
[ -z "$F" ] && { echo "❌ Δεν βρέθηκε preview εικόνα"; exit 1; }
PID="$(basename "${F%.*}")"
echo "PID=$PID   (file=$F)"

curl -s -X POST "$BASE/previews/commit" \
  -H "$AUTHZ" -H "Content-Type: application/json" \
  -d "{\"preview_id\":\"$PID\"}" | jq

ID="${PID#prev_}"
curl -I "$BASE/generated/post_${ID}.jpg"
curl -i "$BASE/post_${ID}.jpg?v=$(date +%s)" | head -n 20
