#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob
GEN=static/generated
mkdir -p "$GEN"

make_from_video(){ # $1=pid
  local pid="$1"
  for v in "$GEN/${pid}_h264_bgm.mp4" "$GEN/${pid}_h264.mp4" "$GEN/${pid}.mp4" "$GEN/${pid}_vp9.webm" "$GEN/${pid}.webm"; do
    [[ -f "$v" ]] || continue
    ffmpeg -nostdin -y -ss 0 -i "$v" -frames:v 1 -vf "thumbnail,scale=720:-2" "$GEN/$pid.png" >/dev/null 2>&1 && return 0
  done
  return 1
}

make_from_jpg(){ # $1=pid
  local pid="$1"; local id="${pid#prev_}"; local jpg="$GEN/post_${id}.jpg"
  [[ -f "$jpg" ]] || return 1
  python3 - "$jpg" "$GEN/$pid.png" <<'PY'
from PIL import Image, UnidentifiedImageError
import sys
try:
    img=Image.open(sys.argv[1]).convert("RGB")
    img.save(sys.argv[2], quality=92)
except UnidentifiedImageError:
    sys.exit(1)
PY
}

make_placeholder(){ # $1=pid
  local pid="$1"
  python3 - "$GEN/$pid.png" "$pid" <<'PY'
from PIL import Image, ImageDraw, ImageFont
import sys
out, pid = sys.argv[1], sys.argv[2]
W,H=720,720
im=Image.new("RGB",(W,H),(32,32,36))
d=ImageDraw.Draw(im)
msg="media missing\n" + pid
try: f=ImageFont.truetype("DejaVuSans.ttf",24)
except: f=None
w,h=d.multiline_textsize(msg,font=f,spacing=6)
d.multiline_text(((W-w)//2,(H-h)//2), msg, fill=(220,220,220), font=f, align="center", spacing=6)
im.save(out)
PY
}

have_png(){ [[ -f "$GEN/$1.png" ]]; }

# loop committed
BASE=${BASE:-http://127.0.0.1:8000}; AUTHZ=${AUTHZ:-}
created=0; placeholders=0; miss=0
curl -sS "$BASE/previews/committed?limit=200&offset=0" -H "$AUTHZ" \
| jq -r '.items[].preview_id' | while read -r pid; do
  if have_png "$pid"; then
    echo "[keep] $pid"
  elif make_from_video "$pid"; then
    echo "[png]  $pid (video)"; ((created++))||true
  elif make_from_jpg "$pid"; then
    echo "[png]  $pid (jpg)"; ((created++))||true
  else
    make_placeholder "$pid" && { echo "[ph]   $pid (placeholder)"; ((placeholders++))||true; } || { echo "[miss] $pid"; ((miss++))||true; }
  fi
done
echo "---- SUMMARY ----"
echo "png_created=$created placeholders=$placeholders still_missing=$miss"
