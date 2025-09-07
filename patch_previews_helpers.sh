#!/usr/bin/env bash
set -euo pipefail

F="production_engine/routers/previews.py"
[ -f "$F" ] || { echo "ERROR: $F not found"; exit 1; }
cp -a "$F" "$F.bak.$(date +%F-%H%M%S)"

python3 - "$F" <<'PY'
import re, sys, json
from pathlib import Path

path = Path(sys.argv[1])
s = path.read_text(encoding="utf-8")

def insert_after_last_import(src: str, block: str) -> str:
    m = list(re.finditer(r'^(?:from [^\n]+ import [^\n]+|import [^\n]+)\n', src, re.M))
    if m:
        end = m[-1].end()
        return src[:end] + block + src[end:]
    return block + src

def ensure_import_line(src: str, line: str) -> str:
    if re.search(rf'^{re.escape(line)}\s*$', src, re.M):
        return src
    return insert_after_last_import(src, line + "\n")

# ----- ensure imports -----
if re.search(r'^from pathlib import .*PurePosixPath', s, re.M) is None:
    if re.search(r'^from pathlib import [^\n]+', s, re.M):
        # try to amend existing pathlib import to include PurePosixPath
        def _add_pp(m):
            line = m.group(0)
            if "PurePosixPath" in line:
                return line
            line = line.rstrip("\n")
            if line.endswith("\\"):
                return line + "\n"  # don't touch weird multi-line
            if "Path" in line:
                # from pathlib import Path -> Path, PurePosixPath
                return re.sub(r'(\bPath\b)(\s*)$', r'\1, PurePosixPath\2', line) + "\n"
            return line + ", PurePosixPath\n"
        s2, n = re.subn(r'^from pathlib import [^\n]+$', _add_pp, s, count=1, flags=re.M)
        s = s2 if n else ensure_import_line(s, 'from pathlib import Path, PurePosixPath')
    else:
        s = ensure_import_line(s, 'from pathlib import Path, PurePosixPath')

s = ensure_import_line(s, 'import subprocess, shlex')
s = ensure_import_line(s, 'import json')

# ----- helpers block -----
if "_resolve_media_url" not in s:
    helper = r"""

# === helpers: media/urls for previews (idempotent) ===
GEN_DIR = Path("static/generated")

def _gen(p: str) -> Path:
    return GEN_DIR / p


def _first_existing(pid: str) -> Path | None:
    """
    Επιστρέφει το πρώτο υπαρκτό asset για preview_id (προτίμηση PNG).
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


def _ensure_png(pid: str) -> Path | None:
    """
    Αν δεν υπάρχει prev_<id>.png, βγάλε thumbnail από video (ffmpeg).
    """
    png = _gen(f"{pid}.png")
    if png.exists():
        return png
    media = _first_existing(pid)
    if not media or media.suffix == ".png":
        return png if png.exists() else None
    cmd = (
        f'ffmpeg -y -ss 0 -i {{str(media)!s}} '
        f'-frames:v 1 -vf thumbnail,scale=720:-2 {{str(png)!s}}'
    )
    import subprocess, shlex
    subprocess.run(
        f'ffmpeg -y -ss 0 -i {shlex.quote(str(media))} '
        f'-frames:v 1 -vf thumbnail,scale=720:-2 {shlex.quote(str(png))}',
        shell=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False
    )
    return png if png.exists() else None


def _resolve_media_url(pid: str) -> str | None:
    """
    Δώσε URL που υπάρχει πραγματικά κάτω από /generated (StaticFiles -> static/generated).
    Προτίμηση PNG, αλλιώς mp4/webm.
    """
    from pathlib import PurePosixPath  # safe import (already ensured)
    c = _first_existing(pid)
    if not c:
        return None
    return str(PurePosixPath("/generated") / c.name)
"""
    s = insert_after_last_import(s, helper)

path.write_text(s, encoding="utf-8")
print("Helpers injected/ensured OK")
PY

python -m py_compile "$F" && echo "compile OK"
grep -n "_resolve_media_url" "$F" | head -1 || true
