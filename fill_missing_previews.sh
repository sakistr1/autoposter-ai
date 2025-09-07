#!/usr/bin/env bash
set -euo pipefail

: "${BASE:?missing BASE}"
: "${TOKEN:?missing TOKEN}"
AUTHZ="Authorization: Bearer ${TOKEN}"

GEN="static/generated"
mkdir -p "$GEN"

# Βεβαιώσου ότι υπάρχει Pillow
python3 - <<'PY' 2>/dev/null || pip -q install pillow
import PIL; print("Pillow OK")
PY

limit=100
offset=0
pages=0

while :; do
  resp="$(curl -sS -H "$AUTHZ" -w $'\n%{http_code}' \
    "$BASE/previews/committed?limit=${limit}&offset=${offset}")"
  code="${resp##*$'\n'}"
  body="${resp%$'\n'$code}"

  if [ "$code" != "200" ]; then
    echo "HTTP $code από /previews/committed — έλεγξε TOKEN/headers" >&2
    exit 1
  fi

  ids="$(printf '%s' "$body" | jq -r '.items // [] | .[].preview_id')"
  [ -z "$ids" ] && break
  pages=$((pages+1))

  while read -r pid; do
    [ -z "$pid" ] && continue
    png="$GEN/${pid}.png"
    if [ -f "$png" ]; then
      echo "[keep] $pid"
      continue
    fi

    # Γράψε placeholder PNG με συμβατό τρόπο (χωρίς multiline_textsize)
    python3 - "$png" "$pid" <<'PY'
from PIL import Image, ImageDraw, ImageFont
import sys
out, pid = sys.argv[1], sys.argv[2]
W,H = 720,720
im = Image.new("RGB",(W,H),(32,32,36))
d  = ImageDraw.Draw(im)
txt = f"preview missing\n{pid}"
try:
    f = ImageFont.truetype("DejaVuSans.ttf", 24)
except Exception:
    f = None

# Υπολογισμός πλάτους/ύψους κειμένου με ό,τι υποστηρίζει η Pillow
def measure(text):
    try:
        # Pillow >= 8: multiline_textbbox
        x0,y0,x1,y1 = d.multiline_textbbox((0,0), text, font=f, spacing=6, align="center")
        return (x1-x0, y1-y0)
    except Exception:
        # Fallback: ανά γραμμή με textbbox ή textsize
        w = h = 0
        lines = text.splitlines()
        for i,line in enumerate(lines):
            try:
                x0,y0,x1,y1 = d.textbbox((0,0), line, font=f)
                lw, lh = (x1-x0, y1-y0)
            except Exception:
                lw, lh = d.textsize(line, font=f)
            w = max(w, lw)
            h += lh + (6 if i>0 else 0)
        return (w, h)

w, h = measure(txt)
cx = (W - w)//2
cy = (H - h)//2
d.multiline_text((cx, cy), txt, fill=(220,220,220), font=f, align="center", spacing=6)
im.save(out)
PY

    echo "[ph]   $pid"
  done <<< "$ids"

  offset=$((offset+limit))
done

echo "DONE (pages=$pages)"
