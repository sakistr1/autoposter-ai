set -euo pipefail
BASE=${BASE:-http://127.0.0.1:8000}
: "${TOKEN?Set TOKEN=Bearer <jwt>}"
AUTHZ="Authorization: ${TOKEN}"

jn() { jq -r "$1" 2>/dev/null || true; }

# Πάρε ό,τι μπορείς από API (αν φας 401/422 θα γυρίσει κενό)
api_json="$(curl -sfS -H "$AUTHZ" "$BASE/previews/committed?limit=500&offset=0" || echo '{}')"
pids_api="$(echo "$api_json" | jn '.items[].preview_id' | sort -u)"
pids_fs="$(ls -1 static/generated 2>/dev/null | sed -n 's/^\(prev_[0-9]\+\).*/\1/p' | sort -u || true)"
PIDS="$(printf "%s\n%s\n" "$pids_api" "$pids_fs" | awk 'NF' | sort -u)"

if [ -z "$PIDS" ]; then
  echo "Δεν βρέθηκαν preview_ids. Κάνε ένα render/commit και ξανατρέξε."
  exit 0
fi

ok=0; fixed=0; regen=0; deleted=0; miss=0

ensure_png_py='
from production_engine.routers import previews as P
import sys
pid=sys.argv[1]
try:
    out = P._ensure_png(pid)
    print(out or "")
except Exception as e:
    print(f"__ERR__{e}")
'

for pid in $PIDS; do
  # 1) Αν ήδη σερβίρεται PNG → ok
  code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/generated/${pid}.png")
  if [ "$code" = "200" ]; then
    echo "[✓] $pid -> 200"
    ok=$((ok+1)); continue
  fi

  # 2) Δοκίμασε helpers για να φτιάξεις PNG από media (ΣΩΣΤΗ σειρά arg στο here-doc!)
  out="$(
    python - "$pid" <<'PY'
'"$ensure_png_py"'
PY
  )"

  if [ -n "$out" ] && [ "${out#__ERR__}" = "$out" ]; then
    code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/generated/${pid}.png")
    if [ "$code" = "200" ]; then
      echo "[fix] $pid -> created $(basename "$out")"
      fixed=$((fixed+1)); continue
    fi
  fi

  # 3) Regenerate από meta.json αν υπάρχει render_context
  if [ -f "static/generated/${pid}.meta.json" ] && jq -e '.render_context' "static/generated/${pid}.meta.json" >/dev/null 2>&1; then
    curl -sS -X POST "$BASE/previews/regenerate" -H "$AUTHZ" -H 'Content-Type: application/json' \
      -d "{\"preview_id\":\"$pid\"}" >/dev/null || true
    sleep 0.5
    code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/generated/${pid}.png")
    if [ "$code" = "200" ]; then
      echo "[regen] $pid -> OK"
      regen=$((regen+1)); continue
    fi
  fi

  # 4) Αν δεν υπάρχει ΤΙΠΟΤΑ και δεν είναι στο API → καθάρισμα
  if [ ! -f "static/generated/${pid}.png" ] &&
     [ ! -f "static/generated/${pid}.mp4" ] &&
     [ ! -f "static/generated/${pid}_h264.mp4" ] &&
     [ ! -f "static/generated/${pid}.webm" ] &&
     [ ! -f "static/generated/${pid}_vp9.webm" ] &&
     ! jq -e '.items[] | select(.preview_id=="'"$pid"'")' <<<"${api_json:-{}}" >/dev/null 2>&1 &&
     [ ! -f "static/generated/${pid}.meta.json" ]; then
    curl -sS -X POST "$BASE/previews/delete" -H "$AUTHZ" -H 'Content-Type: application/json' \
      -d "{\"preview_id\":\"$pid\"}" >/dev/null || true
    echo "[delete] $pid -> orphan removed"
    deleted=$((deleted+1))
  else
    echo "[miss] $pid -> ούτε PNG ούτε media, παραμένει για έλεγχο"
    miss=$((miss+1))
  fi
done

echo "----- SUMMARY -----"
echo "ok=$ok fixed=$fixed regen=$regen deleted=$deleted miss=$miss"
