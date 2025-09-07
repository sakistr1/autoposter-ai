#!/usr/bin/env bash
set -euo pipefail
BASE="${BASE:-http://127.0.0.1:8000}"
TOKEN="${TOKEN:?βάλε TOKEN env}"
AUTHZ="Authorization: Bearer $TOKEN"

cd static/generated
F="$(ls -1t prev_*.png prev_*.jpg prev_*.jpeg prev_*.webp 2>/dev/null | head -n1 || true)"
[ -z "$F" ] && { echo "❌ Δεν βρέθηκε preview εικόνα"; exit 1; }
PID="${F%.*}"; PID="$(basename "$PID")"
echo "→ PID=$PID (file=$F)"

curl -s -X POST "$BASE/previews/commit" \
  -H "$AUTHZ" -H "Content-Type: application/json" \
  -d "{\"preview_id\":\"$PID\"}" | jq

ID="${PID#prev_}"
curl -I "$BASE/generated/post_${ID}.jpg" || true
curl -i "$BASE/post_${ID}.jpg?v=$(date +%s)" || true
