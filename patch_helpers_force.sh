#!/usr/bin/env bash
set -euo pipefail

F="production_engine/routers/previews.py"
[ -f "$F" ] || { echo "ERROR: $F not found"; exit 1; }
cp -a "$F" "$F.bak.$(date +%F-%H%M%S)"

# 1) Βάλε PurePosixPath στην import του pathlib
python3 - "$F" <<'PY'
import re, sys
p=sys.argv[1]
s=open(p,'r',encoding='utf-8').read()
s = re.sub(r'(^\s*from\s+pathlib\s+import\s+)([^\n]+)',
           lambda m: m.group(1)+ (m.group(2) if 'PurePosixPath' in m.group(2) else m.group(2)+', PurePosixPath'),
           s, count=1, flags=re.M)
open(p,'w',encoding='utf-8').write(s)
PY

# 2) Κόλλησε helpers στο τέλος αν λείπουν
python3 - "$F" <<'PY'
import sys
from pathlib import Path
p=Path(sys.argv[1])
s=p.read_text(encoding='utf-8')
if '_resolve_media_url' not in s:
    block = r'''

# ==== injected helpers (do not remove) ====
from pathlib import Path  # safe re-import
GEN_DIR = Path("static/generated")

def _gen(p: str) -> Path:
    return GEN_DIR / p

def _first_existing(pid: str):
    """
    Return first existing asset for a preview id (preferring PNG).
    """
    candidates = [
        _gen(f"{pid}.png"),
        _gen(f"{pid}_h264_bgm.mp4"),
        _gen(f"{pid}_h264.mp4"),
        _gen(f"{pid}.mp4"),
        _gen(f"{pid}_vp9.webm"),
        _gen(f"{pid}.webm"),
    ]
    for c in candidates:
        if c.exists():
            return c
    return None

def _ensure_png(pid: str):
    """
    Make sure prev_<id>.png exists by extracting a thumbnail via ffmpeg.
    """
    import subprocess, shlex
    png = _gen(f"{pid}.png")
    if png.exists():
        return png
    media = _first_existing(pid)
    if not media or media.suffix == ".png":
        return png if png.exists() else None
    cmd = f'ffmpeg -y -ss 0 -i {shlex.quote(str(media))} -frames:v 1 -vf thumbnail,scale=720:-2 {shlex.quote(str(png))}'
    subprocess.run(cmd, shell=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
    return png if png.exists() else None

def _resolve_media_url(pid: str):
    """
    Build a real URL that exists under /generated (StaticFiles serves static/generated).
    """
    from pathlib import PurePosixPath
    c = _first_existing(pid)
    if not c:
        return None
    return str(PurePosixPath("/generated") / c.name)
'''
    p.write_text(s + block, encoding='utf-8')
print("helpers present")
PY

python -m py_compile "$F" && echo "compile OK"
grep -n '_resolve_media_url' "$F" | head -1
grep -n 'PurePosixPath' "$F" | head -1
