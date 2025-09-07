set -euo pipefail
BASE_URL=${BASE:-http://127.0.0.1:8000}
AUTHZ=${AUTHZ:-}
DIR="static/generated"
mkdir -p "$DIR"
data=$(curl -sS "$BASE_URL/previews/committed?limit=500&offset=0" -H "$AUTHZ" || echo '{}')
pids=$(printf "%s" "$data" | jq -r '.items[].preview_id // empty')
shopt -s nullglob
count=0
for pid in $pids; do
  png="$DIR/${pid}.png"
  if [[ -f "$png" ]]; then continue; fi
  src=""
  for v in "$DIR/${pid}_h264_bgm.mp4" "$DIR/${pid}_h264.mp4" "$DIR/${pid}.mp4" \
           "$DIR/${pid}_vp9.webm" "$DIR/${pid}.webm"; do
    if [[ -f "$v" ]]; then src="$v"; break; fi
  done
  if [[ -n "$src" ]]; then
    ffmpeg -y -ss 0 -i "$src" -frames:v 1 -vf "thumbnail,scale=720:-2" "$png" </dev/null >/dev/null 2>&1 \
      && echo "PNG -> $png" && count=$((count+1))
  else
    echo "WARN: no media for $pid"
  fi
done
echo "created_png=$count"
