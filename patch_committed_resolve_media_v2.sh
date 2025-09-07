set -euo pipefail
F="production_engine/routers/previews.py"
[ -f "$F" ] || { echo "Δεν βρέθηκε $F"; exit 1; }
cp "$F" "$F.bak.$(date +%Y%m%d-%H%M%S)"

python3 - <<'PY'
import re
from pathlib import Path

p = Path("production_engine/routers/previews.py")
s = p.read_text(encoding="utf-8")

# 1) Ensure 'from pathlib import Path'
if "from pathlib import Path" not in s:
    s = 'from pathlib import Path\n' + s

# 2) Helper _resolve_media (inject if missing)
if "_resolve_media(" not in s:
    helper = '''
def _resolve_media(preview_id: str):
    # Return first existing media: PNG -> MP4(h264_bgm) -> MP4(h264) -> MP4 -> WEBM(vp9) -> WEBM
    from pathlib import Path
    base = Path("static/generated")
    pid = (preview_id or "").strip()
    if not pid:
        return None
    candidates = [
        (base / f"{pid}.png",         "image"),
        (base / f"{pid}_h264_bgm.mp4","video"),
        (base / f"{pid}_h264.mp4",    "video"),
        (base / f"{pid}.mp4",         "video"),
        (base / f"{pid}_vp9.webm",    "video"),
        (base / f"{pid}.webm",        "video"),
    ]
    for path, mtype in candidates:
        if path.exists():
            rel = f"/static/generated/{path.name}"
            return {"type": mtype, "url": rel, "absolute_url": rel}
    return None
'''
    s += "\n" + helper

# 3) Find committed handler and insert postprocess before its first 'return {'
decor = re.search(r'@router\.get\("/previews/committed"[^\)]*\)\s*\n\s*def\s+[^\(]+\([^\)]*\):', s)
if not decor:
    raise SystemExit('Δεν βρέθηκε @router.get("/previews/committed") handler')
start = decor.end()
retm = re.search(r'\n\s*return\s+\{', s[start:])
if not retm:
    raise SystemExit("Δεν βρέθηκε 'return {' μέσα στο committed handler")
insert_at = start + retm.start()

post = '''
    # --- RESOLVE MEDIA POSTPROCESS ---
    try:
        items_var = items
    except NameError:
        items_var = None
    if items_var is not None:
        _resolved = []
        for _it in items_var:
            _pid = _it.get("preview_id") or _it.get("id") or _it.get("pid") or _it.get("name")
            info = _resolve_media(str(_pid) if _pid else "")
            if not info:
                continue
            _it["type"] = info["type"]
            _it["media_url"] = info["url"]
            _it["absolute_url"] = info.get("absolute_url", info["url"])
            _resolved.append(_it)
        items = _resolved
    # --- /RESOLVE MEDIA POSTPROCESS ---
'''

if "RESOLVE MEDIA POSTPROCESS" not in s:
    s = s[:insert_at] + post + s[insert_at:]

p.write_text(s, encoding="utf-8")
print("Patched:", p)
PY

python -m py_compile production_engine/routers/previews.py && echo "compile OK"
