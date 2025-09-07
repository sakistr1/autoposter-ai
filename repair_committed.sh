set -euo pipefail
: "${BASE:=http://127.0.0.1:8000}"
: "${AUTHZ:=}"
DIR="static/generated"; shopt -s nullglob
mkdir -p "$DIR"

png_from_media() {
  local pid="$1"; local in="$2"; local out="$DIR/${pid}.png"
  [[ -f "$out" ]] && return 0
  ffmpeg -y -ss 0 -i "$in" -frames:v 1 -vf "thumbnail,scale=720:-2" "$out" </dev/null >/dev/null 2>&1
}

has_media() {
  local pid="$1"
  for v in "$DIR/${pid}_h264_bgm.mp4" "$DIR/${pid}_h264.mp4" "$DIR/${pid}.mp4" \
           "$DIR/${pid}_vp9.webm" "$DIR/${pid}.webm"; do
    [[ -f "$v" ]] && { echo "$v"; return 0; }
  done
  return 1
}

echo "[*] fetch committed..."
data=$(curl -sS "$BASE/previews/committed?limit=500&offset=0" -H "$AUTHZ" || echo '{}')
pids=$(printf "%s" "$data" | jq -r '.items[].preview_id // empty')
created=0; regenerated=0; deleted=0; skipped=0; fail=0

for pid in $pids; do
  png="$DIR/${pid}.png"
  if [[ -f "$png" ]]; then
    ((skipped++)); continue
  fi

  if media=$(has_media "$pid"); then
    if png_from_media "$pid" "$media"; then
      echo "PNG <- media :: $pid"
      ((created++)); continue
    fi
  fi

  meta="$DIR/${pid}.meta.json"
  if [[ -f "$meta" ]] && jq -e '.render_context' "$meta" >/dev/null 2>&1; then
    echo "regen :: $pid"
    curl -sS -X POST "$BASE/previews/regenerate" -H "$AUTHZ" -H 'Content-Type: application/json' \
      -d "{\"preview_id\":\"$pid\"}" >/dev/null || true
    sleep 0.7
    if media=$(has_media "$pid"); then
      if png_from_media "$pid" "$media"; then
        echo "PNG <- regen :: $pid"
        ((created++)); ((regenerated++)); continue
      fi
    fi
    echo "!! regen failed :: $pid"; ((fail++)); continue
  fi

  echo "delete :: $pid (no media, no render_context)"
  curl -sS -X POST "$BASE/previews/delete" -H "$AUTHZ" -H 'Content-Type: application/json' \
    -d "{\"preview_id\":\"$pid\"}" >/dev/null || true
  ((deleted++))
done

echo "---- SUMMARY ----"
echo "png_created=$created (regenerated=$regenerated)"
echo "deleted_orphan=$deleted"
echo "skipped_already_ok=$skipped"
echo "failed=$fail"
