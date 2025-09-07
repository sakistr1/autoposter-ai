set -euo pipefail
BASE=${BASE:-http://127.0.0.1:8000}
: "${TOKEN?Set TOKEN=Bearer <jwt>}"
AUTHZ="Authorization: ${TOKEN}"

# Δοκίμασε να πάρεις preview_ids από το API
json="$(curl -sfS -H "$AUTHZ" "$BASE/previews/committed?limit=500&offset=0" || true)"
pids_api="$(echo "$json" | jq -r '.items[].preview_id' 2>/dev/null | sort -u || true)"

# Fallback: βρες ό,τι υπάρχει στο static/generated
pids_fs="$(ls -1 static/generated 2>/dev/null | sed -n 's/^\(prev_[0-9]\+\).*/\1/p' | sort -u || true)"

# Συνένωση & μοναδικοποίηση
PIDS="$(printf "%s\n%s\n" "$pids_api" "$pids_fs" | awk 'NF' | sort -u)"
if [ -z "$PIDS" ]; then
  echo "Κανένα preview_id. Φτιάξε ένα preview/commit πρώτα."
  exit 1
fi
export PIDS

# Κάλεσε τους helpers του backend για να φτιάξεις PNG όπου λείπει
python - <<'PY'
import os
from production_engine.routers import previews as P
pids = os.environ["PIDS"].split()
ok=miss=errs=0
for pid in pids:
    try:
        png = P._ensure_png(pid)
        if png:
            ok+=1; print(f"[✓] {pid} -> {png}")
        else:
            miss+=1; print(f"[–] {pid} -> no media")
    except Exception as e:
        errs+=1; print(f"[x] {pid} -> ERROR: {e}")
print(f"SUMMARY ok={ok} miss={miss} errs={errs}")
PY

# Smoke: βρες ένα PNG που σερβίρεται 200
for pid in $PIDS; do
  code="$(curl -s -o /dev/null -w '%{http_code}' "$BASE/generated/${pid}.png")"
  echo "$pid -> $code"
  [ "$code" = "200" ] && break
done
