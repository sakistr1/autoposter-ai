#!/usr/bin/env bash
set -euo pipefail

BASE="http://127.0.0.1:8000"
TOKEN='eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJkZW1vMTBAZ21haWwuY29tIiwiZXhwIjoxNzU3MTUxODUyfQ.cRqJNT26wvEQmqYLP7UbyfTbGSPTJ0mGu0QFmPhIr7s'
AUTHZ="Authorization: Bearer $TOKEN"

# 0) τι previews υπήρχαν πριν
before=$(ls -1 static/generated/prev_*.png static/generated/prev_*_h264*.png 2>/dev/null \
  | sed -E 's#.*prev_([0-9]+).*#\1#' | sort -u || true)

echo "👉 Πάτα τώρα 'Preview' στο UI. Περιμένω να εμφανιστεί νέο prev_*..."
for i in {1..90}; do
  ids=$(ls -1 static/generated/prev_*.png static/generated/prev_*_h264*.png 2>/dev/null \
    | sed -E 's#.*prev_([0-9]+).*#\1#' | sort -u || true)
  new=$(comm -13 <(echo "$before") <(echo "$ids") || true)
  if [ -n "$new" ]; then ID=$(echo "$new" | tail -n1); break; fi
  sleep 1
done
[ -z "${ID:-}" ] && { echo "❌ Δεν βρέθηκε νέο preview (δεν πάτησες ή άργησε)."; exit 1; }
PID="prev_${ID}"
echo "✅ Νέο preview: $PID"

# 1) αν υπάρχει μόνο _h264*.png, φτιάξε canonical PNG
if [ ! -f "static/generated/${PID}.png" ]; then
  SRC=$(ls static/generated/prev_${ID}_*.png 2>/dev/null | head -n1 || true)
  [ -n "$SRC" ] && cp -p "$SRC" "static/generated/${PID}.png"
fi

# 2) preview check (GET με auth)
curl -s -H "$AUTHZ" "$BASE/previews/preview/${ID}" -o /tmp/preview.png >/dev/null
file /tmp/preview.png || true

# 3) commit
echo "→ Commit..."
curl -s -X POST "$BASE/previews/commit" \
  -H "$AUTHZ" -H "Content-Type: application/json" \
  -d "{\"preview_id\":\"${PID}\"}" | jq

# 4) post check (HEAD/GET)
curl -I "$BASE/post_${ID}.jpg?v=$(date +%s)"
curl -s "$BASE/post_${ID}.jpg?v=$(date +%s)" -o /tmp/post.jpg >/dev/null
file /tmp/post.jpg || true

echo "📸 Post URL: $BASE/post_${ID}.jpg"
echo "🖼  Preview URL: $BASE/previews/preview/${ID}"
echo "✅ Άνοιξε το dashboard: το tile πρέπει να είναι γεμάτο."
