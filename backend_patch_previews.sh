#!/usr/bin/env bash
set -euo pipefail

FILE="production_engine/routers/previews.py"
[ -f "$FILE" ] || { echo "Δεν βρέθηκε $FILE"; exit 1; }

cp -a "$FILE" "${FILE}.bak.$(date +%s)"  # backup

python3 - "$FILE" <<'PY'
import re, sys, json, time, pathlib

path = pathlib.Path(sys.argv[1])
txt  = path.read_text(encoding="utf-8")

# --- 1) Βάλε το from __future__ import annotations στην κορυφή (μετά από shebang/encoding/docstring) ---
def inject_future_import(src:str)->str:
    FUT = "from __future__ import annotations"
    if FUT in src:
        src = src.replace(FUT, "")
    lines = src.splitlines(True)
    i = 0
    # shebang
    if i < len(lines) and lines[i].startswith("#!"):
        i += 1
    # coding
    if i < len(lines) and "coding:" in lines[i]:
        i += 1
    # docstring ("""...""" ή '''...''')
    if i < len(lines) and (lines[i].lstrip().startswith('"""') or lines[i].lstrip().startswith("'''")):
        q = lines[i].lstrip()[:3]
        i += 1
        while i < len(lines):
            if lines[i].rstrip().endswith(q):
                i += 1
                break
            i += 1
    new = "".join(lines[:i]) + FUT + "\n" + "".join(lines[i:])
    return new

txt = inject_future_import(txt)

# --- 2) Πρόσθεσε logging logger αν λείπει ---
if "import logging" not in txt:
    # βάλ' το μετά το future import και πριν τα άλλα imports
    txt = re.sub(r"(from __future__ import annotations\s*)", r"\1import logging\n", txt, count=1)
if "logger = logging.getLogger(__name__)" not in txt:
    # βάλε τον logger μετά το 'import logging'
    txt = re.sub(r"(import logging\s*)", r"\1logger = logging.getLogger(__name__)\n", txt, count=1)

# --- helpers που θα εγχυθούν στα functions αν χρειαστούν PIL ---
helpers = r"""
try:
    from PIL import Image, UnidentifiedImageError
except Exception:  # Pillow ίσως να μην υπάρχει
    Image = None
    class UnidentifiedImageError(Exception): ...
"""

if "from PIL import Image" not in txt:
    # πρόσθεσέ το ακριβώς πριν τον πρώτο ορισμό του router ή μετά τα imports
    m = re.search(r"(logger\s=\slogging\.getLogger\(__name__\)\s*)", txt)
    if m:
        pos = m.end()
        txt = txt[:pos] + "\n" + helpers + txt[pos:]

# --- 3) Αντικατάσταση του handler του /previews/commit ---
commit_pat = re.compile(
    r"""@router\.post\(["']\s*/previews/commit\s*["']\)\s*[\r\n]+async\s+def\s+commit_preview\([^)]*\):\s*"""
    r"""(?P<body>.*?)"""
    r"""(?=^[ \t]*@router\.post\(|^[ \t]*def\s|\Z)""",
    re.DOTALL | re.MULTILINE,
)

commit_new = r"""@router.post("/previews/commit")
async def commit_preview(payload: dict):  # περιμένει {"preview_id": "prev_..."}
    # Διάβασε preview_id από JSON
    preview_id = None
    if isinstance(payload, dict):
        preview_id = payload.get("preview_id")
    if not preview_id or not isinstance(preview_id, str) or not preview_id.startswith("prev_"):
        from fastapi import HTTPException
        raise HTTPException(status_code=422, detail="preview_id is required")

    from pathlib import Path
    import json, time
    gen = Path("static/generated")
    gen.mkdir(parents=True, exist_ok=True)

    prev_png = gen / f"{preview_id}.png"
    if not prev_png.exists():
        logger.warning("commit_preview: missing %s", prev_png)
        from fastapi import HTTPException
        raise HTTPException(status_code=404, detail="Preview PNG not found")

    post_id = preview_id[len("prev_"):]
    post_jpg  = gen / f"post_{post_id}.jpg"
    meta_json = gen / f"post_{post_id}.meta.json"

    # Δημιούργησε JPG από PNG
    try:
        if Image is not None:
            with Image.open(prev_png) as im:
                im.convert("RGB").save(post_jpg, quality=92, optimize=True)
        else:
            # Fallback: απλό copy (όχι ιδανικό αλλά δουλεύει ως προσωρινό)
            post_jpg.write_bytes(prev_png.read_bytes())
    except UnidentifiedImageError:
        logger.exception("commit_preview: invalid image %s", prev_png)
        from fastapi import HTTPException
        raise HTTPException(status_code=500, detail="Invalid preview image")

    # Γράψε ελάχιστο meta αν λείπει
    if not meta_json.exists():
        meta_json.write_text(json.dumps({"created_at": int(time.time()), "preview_id": preview_id}), encoding="utf-8")

    return {"ok": True, "post_id": post_id}
"""

if commit_pat.search(txt):
    txt = commit_pat.sub(commit_new, txt)
else:
    print("WARN: δεν βρέθηκε η υφιστάμενη συνάρτηση commit_preview – δεν αντικαταστάθηκε", file=sys.stderr)

# --- 4) Αντικατάσταση/δημιουργία regenerate/{preview_id} να καλεί την ίδια λογική ---
regen_pat = re.compile(
    r"""@router\.post\(["']\s*/previews/regenerate/\{preview_id\}\s*["']\)\s*[\r\n]+async\s+def\s+\w+\([^)]*\):\s*"""
    r"""(?P<body>.*?)"""
    r"""(?=^[ \t]*@router\.post\(|^[ \t]*def\s|\Z)""",
    re.DOTALL | re.MULTILINE,
)

regen_new = r"""@router.post("/previews/regenerate/{preview_id}")
async def regenerate_preview(preview_id: str):
    # Κάνε reuse την commit λογική
    return await commit_preview({"preview_id": preview_id})
"""

if regen_pat.search(txt):
    txt = regen_pat.sub(regen_new, txt)
else:
    # Αν δεν υπάρχει καθόλου, πρόσθεσέ το στο τέλος
    txt = txt.rstrip() + "\n\n" + regen_new + "\n"

# --- 5) Γράψε πίσω ---
path.write_text(txt, encoding="utf-8")
print("Patched", path)
PY

echo "OK: previews.py patched"
