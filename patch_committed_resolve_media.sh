set -euo pipefail
F="production_engine/routers/previews.py"
[ -f "$F" ] || { echo "Δεν βρέθηκε $F"; exit 1; }
cp "$F" "$F.bak.$(date +%Y%m%d-%H%M%S)"

python3 - <<'PY'
import re
from pathlib import Path

p = Path("production_engine/routers/previews.py")
s = p.read_text(encoding="utf-8")

# 1) Βάλε import Path αν λείπει
if "from pathlib import Path" not in s:
    s = s.replace("\nimport os\n", "\nimport os\nfrom pathlib import Path\n")

# 2) Πρόσθεσε helper _resolve_media αν δεν υπάρχει ήδη
if "_resolve_media(" not in s:
    helper = r"""
# === RESOLVE MEDIA PATCH ===
def _resolve_media(preview_id: str):
    """
    Επιστρέφει dict για υπαρκτό media αρχείο του preview_id:
    προτεραιότητα: PNG -> MP4(h264_bgm) -> MP4(h264) -> MP4 -> WEBM(vp9) -> WEBM
    """
    base = Path("static/generated")
    pid = (preview_id or "").strip()
    if not pid:
        return None

    candidates = [
        (base / f"{pid}.png",        "image"),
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
"""
    # βάλε το helper κοντά στις υπόλοιπες helpers (ή στο τέλος)
    s += "\n" + helper

# 3) Εντόπισε το handler του /previews/committed
m = re.search(r'@router\.get\(\"/previews/committed\"[^\n]*\)\s*\ndef\s+[^\(]+\(', s)
if not m:
    raise SystemExit("Δεν βρέθηκε το @router.get(\"/previews/committed\")")

# Βρες το πρώτο 'return {' μετά τον handler για να κάνουμε inject ΠΡΙΝ απ’ αυτό
ret = re.search(r'@router\.get\(\"/previews/committed\"[^\n]*\)\s*\ndef\s+[^\n]+\n(?P<body>.*?)(?P<ret>\n\s*return\s+\{)', s, re.S)
if not ret:
    # πιο χαλαρό fallback: απλώς ψάξε το 'return' μετά το decorator
    pos = m.end()
    ret2 = re.search(r'\n\s*return\s+\{', s[pos:], re.S)
    if not ret2:
        raise SystemExit("Δεν βρέθηκε 'return {' μέσα στο committed handler")
    insert_at = pos + ret2.start()
else:
    insert_at = ret.start("ret")

# Μην ξανακάνεις διπλό inject
if "RESOLVE MEDIA POSTPROCESS" not in s:
    patch_block = r"""
    # --- RESOLVE MEDIA POSTPROCESS ---
    # Χτίσε πάντα υπαρκτό media (PNG/MP4/WEBM). Ό,τι δεν έχει media πετιέται.
    try:
        items_var = items  # αναμένουμε να υπάρχει 'items' στη λογική του handler
    except NameError:
        # αν ο handler επιστρέφει inline, προσπάθησε να βρεις 'items' αλλιώς μην πειράξεις τίποτα
        items_var = None
    if items_var is not None:
        _resolved = []
        for _it in items_var:
            _pid = _it.get("preview_id") or _it.get("id") or _it.get("pid") or _it.get("name")
            info = _resolve_media(str(_pid) if _pid else "")
            if not info:
                # skip entries χωρίς αρχεία για να μην γυρίζουμε 404 links
                continue
            _it["type"] = info["type"]
            _it["media_url"] = info["url"]
            # absolute_url: βάλε relative αν δεν έχεις request.base_url διαθέσιμο εδώ
            _it["absolute_url"] = info.get("absolute_url", info["url"])
            _resolved.append(_it)
        items = _resolved
    # --- /RESOLVE MEDIA POSTPROCESS ---
"""
    s = s[:insert_at] + patch_block + s[insert_at:]

p.write_text(s, encoding="utf-8")
print("Patched:", p)
PY

# 4) Compile check
python -m py_compile production_engine/routers/previews.py && echo "compile OK"
