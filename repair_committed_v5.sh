set -euo pipefail
: "${BASE:=http://127.0.0.1:8000}"; : "${AUTHZ:=}"; : "${LIMIT:=10}"
DIR="static/generated"; mkdir -p "$DIR"; shopt -s nullglob
has_media(){ local p="$1"; for v in "$DIR/${p}_h264_bgm.mp4" "$DIR/${p}_h264.mp4" "$DIR/${p}.mp4" "$DIR/${p}_vp9.webm" "$DIR/${p}.webm"; do [[ -f "$v" ]] && { echo "$v"; return 0; }; done; return 1; }
mk_png(){ local p="$1" in="$2" out="$DIR/${p}.png"; [[ -f "$out" ]] && return 0; ffmpeg -y -ss 0 -i "$in" -frames:v 1 -vf "thumbnail,scale=720:-2" "$out" </dev/null >/dev/null 2>&1; }
fetch(){ curl -sS -w '\n%{http_code}' "$BASE/previews/committed?limit=$1&offset=$2" -H "$AUTHZ"; }
offset=0; tc=0; tr=0; td=0; ts=0; tf=0
while :; do
  r="$(fetch "$LIMIT" "$offset")"; b="$(printf '%s' "$r" | sed '$d')"; c="$(printf '%s' "$r" | tail -n1)"
  [[ "$c" == 401 ]] && { echo '[!] 401 – ξαναβάλε TOKEN'; exit 2; }
  if [[ "$c" == 422 ]]; then [[ "$LIMIT" -gt 10 ]] && { LIMIT=10; continue; } || { echo "$b"; exit 1; }; fi
  [[ "$c" != 200 ]] && { echo "[!] HTTP $c"; echo "$b"; exit 1; }
  mapfile -t pids < <(echo "$b" | jq -r '.items? // [] | .[].preview_id')
  [[ ${#pids[@]} -eq 0 ]] && { echo "[*] τέλος (offset=$offset)"; break; }
  echo "[*] page offset=$offset items=${#pids[@]}"
  c1=0; r1=0; d1=0; s1=0; f1=0
  for pid in "${pids[@]}"; do
    [[ -n "$pid" ]] || continue
    png="$DIR/${pid}.png"
    if [[ -f "$png" ]]; then ((s1++)); continue; fi
    if media=$(has_media "$pid"); then mk_png "$pid" "$media" && { echo "PNG <- media :: $pid"; ((c1++)); continue; }; fi
    meta="$DIR/${pid}.meta.json"
    if [[ -f "$meta" ]] && jq -e '.render_context' "$meta" >/dev/null 2>&1; then
      echo "regen :: $pid"
      curl -sS -X POST "$BASE/previews/regenerate" -H "$AUTHZ" -H 'Content-Type: application/json' -d "{\"preview_id\":\"$pid\"}" >/dev/null || true
      sleep 0.8
      if media=$(has_media "$pid"); then mk_png "$pid" "$media" && { echo "PNG <- regen :: $pid"; ((c1++)); ((r1++)); continue; }; fi
      echo "FAIL regen :: $pid"; ((f1++)); continue
    fi
    echo "delete :: $pid"; curl -sS -X POST "$BASE/previews/delete" -H "$AUTHZ" -H 'Content-Type: application/json' -d "{\"preview_id\":\"$pid\"}" >/dev/null || true; ((d1++))
  done
  echo "--- PAGE (offset=$offset) ---"; echo "png_created=$c1 (regenerated=$r1)"; echo "deleted_orphan=$d1"; echo "skipped_already_ok=$s1"; echo "failed=$f1"
  tc=$((tc+c1)); tr=$((tr+r1)); td=$((td+d1)); ts=$((ts+s1)); tf=$((tf+f1))
  offset=$((offset+LIMIT))
done
echo "==== TOTAL ===="; echo "png_created=$tc (regenerated=$tr)"; echo "deleted_orphan=$td"; echo "skipped_already_ok=$ts"; echo "failed=$tf"
