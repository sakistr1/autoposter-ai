set -euo pipefail
: "${BASE:=http://127.0.0.1:8000}"
: "${AUTHZ:=}"
: "${LIMIT:=50}"   # ΜΗΝ το μεγαλώνεις, αλλιώς 422
DIR="static/generated"; mkdir -p "$DIR"; shopt -s nullglob

has_media(){ local pid="$1"; for v in "$DIR/${pid}_h264_bgm.mp4" "$DIR/${pid}_h264.mp4" "$DIR/${pid}.mp4" "$DIR/${pid}_vp9.webm" "$DIR/${pid}.webm"; do [[ -f "$v" ]] && { echo "$v"; return 0; }; done; return 1; }
mk_png(){ local pid="$1" in="$2" out="$DIR/${pid}.png"; [[ -f "$out" ]] && return 0; ffmpeg -y -ss 0 -i "$in" -frames:v 1 -vf "thumbnail,scale=720:-2" "$out" </dev/null >/dev/null 2>&1; }

total_created=0; total_regen=0; total_deleted=0; total_skipped=0; total_failed=0
offset=0
while :; do
  page=$(curl -sS "$BASE/previews/committed?limit=${LIMIT}&offset=${offset}" -H "$AUTHZ") || page=''
  # Αν πήραμε 422/μη-JSON, σταμάτα
  if ! echo "$page" | jq -e . >/dev/null 2>&1; then
    echo "[!] stop: non-JSON (ίσως 422) για offset=$offset"; break
  fi
  pids=($(echo "$page" | jq -r '.items? // [] | .[].preview_id'))
  [[ ${#pids[@]} -eq 0 ]] && { echo "[*] τέλος (offset=$offset)"; break; }
  echo "[*] page offset=$offset items=${#pids[@]}"

  created=0; regen=0; deleted=0; skipped=0; failed=0
  for pid in "${pids[@]}"; do
    [[ -n "$pid" ]] || continue
    png="$DIR/${pid}.png"
    if [[ -f "$png" ]]; then ((skipped++)); continue; fi

    if media=$(has_media "$pid"); then
      if mk_png "$pid" "$media"; then echo "PNG <- media :: $pid"; ((created++)); continue; fi
    fi

    meta="$DIR/${pid}.meta.json"
    if [[ -f "$meta" ]] && jq -e '.render_context' "$meta" >/dev/null 2>&1; then
      echo "regen :: $pid"
      curl -sS -X POST "$BASE/previews/regenerate" -H "$AUTHZ" -H 'Content-Type: application/json' \
        -d "{\"preview_id\":\"$pid\"}" >/dev/null || true
      sleep 0.8
      if media=$(has_media "$pid"); then
        if mk_png "$pid" "$media"; then echo "PNG <- regen :: $pid"; ((created++)); ((regen++)); continue; fi
      fi
      echo "FAIL regen :: $pid"; ((failed++)); continue
    fi

    echo "delete :: $pid (no media, no render_context)"
    curl -sS -X POST "$BASE/previews/delete" -H "$AUTHZ" -H 'Content-Type: application/json' \
      -d "{\"preview_id\":\"$pid\"}" >/dev/null || true
    ((deleted++))
  done

  echo "--- PAGE SUMMARY (offset=$offset) ---"
  echo "png_created=$created (regenerated=$regen)"
  echo "deleted_orphan=$deleted"
  echo "skipped_already_ok=$skipped"
  echo "failed=$failed"

  total_created=$((total_created+created))
  total_regen=$((total_regen+regen))
  total_deleted=$((total_deleted+deleted))
  total_skipped=$((total_skipped+skipped))
  total_failed=$((total_failed+failed))

  offset=$((offset+LIMIT))
done

echo "==== TOTAL SUMMARY ===="
echo "png_created=$total_created (regenerated=$total_regen)"
echo "deleted_orphan=$total_deleted"
echo "skipped_already_ok=$total_skipped"
echo "failed=$total_failed"
