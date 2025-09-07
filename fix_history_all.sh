set -euo pipefail
: "${BASE:=http://127.0.0.1:8000}"
: "${AUTHZ:=}"
DIR="static/generated"
mkdir -p "$DIR"

jget(){ jq -r "$1" 2>/dev/null || echo; }

echo "[1/4] Fetch committed…"
DATA=$(curl -sS "$BASE/previews/committed?limit=500&offset=0" -H "$AUTHZ" || echo '{}')
PIDS=$(printf "%s" "$DATA" | jq -r '.items[].preview_id // empty')

created=0; regenerated=0; failed=0; ok=0

thumb_png(){
  in="$1"; pid="$2"; out="$DIR/${pid}.png"
  [[ -f "$out" ]] && return 0
  ffmpeg -y -ss 0 -i "$in" -frames:v 1 -vf "thumbnail,scale=720:-2" "$out" </dev/null >/dev/null 2>&1 \
    && echo "PNG -> $out" && return 0
  return 1
}

for pid in $PIDS; do
  png="$DIR/${pid}.png"
  if [[ -f "$png" ]]; then ok=$((ok+1)); continue; fi

  mp4=""
  for v in "$DIR/${pid}_h264_bgm.mp4" "$DIR/${pid}_h264.mp4" "$DIR/${pid}.mp4" \
           "$DIR/${pid}_vp9.webm" "$DIR/${pid}.webm"; do
    [[ -f "$v" ]] && { mp4="$v"; break; }
  done

  if [[ -n "$mp4" ]]; then
    if thumb_png "$mp4" "$pid"; then created=$((created+1)); continue; fi
  fi

  echo ">> regen $pid (no media present)"
  R=$(curl -sS -X POST "$BASE/previews/regenerate" -H "$AUTHZ" -H 'Content-Type: application/json' \
       -d "{\"preview_id\":\"$pid\"}" || echo '{}')
  # δώσε μισό δευτερόλεπτο για να γραφτούν τα αρχεία
  sleep 0.6

  mp4=""
  for v in "$DIR/${pid}_h264_bgm.mp4" "$DIR/${pid}_h264.mp4" "$DIR/${pid}.mp4" \
           "$DIR/${pid}_vp9.webm" "$DIR/${pid}.webm"; do
    [[ -f "$v" ]] && { mp4="$v"; break; }
  done

  if [[ -n "$mp4" ]] && thumb_png "$mp4" "$pid"; then
    created=$((created+1)); regenerated=$((regenerated+1))
  else
    echo "!! FAIL $pid (no media even after regen)"
    failed=$((failed+1))
  fi
done

echo "---- SUMMARY ----"
echo "ok_png_already=$ok"
echo "png_created=$created  (regenerated=$regenerated)"
echo "failed=$failed"
echo "missing_list:"
for pid in $PIDS; do [[ -f "$DIR/${pid}.png" ]] || echo "  - $pid"; done
