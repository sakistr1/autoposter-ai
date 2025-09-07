#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"
CANDS=(
  "$ROOT/production_engine/routers/previews.py"
  "$ROOT/routers/previews.py"
  "$ROOT/backend/routers/previews.py"
)
FILE=""
for p in "${CANDS[@]}"; do [[ -f "$p" ]] && FILE="$p" && break; done
[[ -z "$FILE" ]] && FILE="$(grep -RIl --include='*.py' 'router' "$ROOT" | grep 'previews.py' | head -n1 || true)"
[[ -z "$FILE" ]] && { echo "❌ Δεν βρέθηκε previews.py"; exit 1; }
cp -v "$FILE" "$FILE.bak.$(date +%Y%m%d-%H%M%S)"

python3 - "$FILE" <<'PY'
from pathlib import Path
import re, sys
p = Path(sys.argv[1])
s = p.read_text(encoding="utf-8")

# imports
if "from fastapi import HTTPException" not in s:
    s = s.replace("from fastapi import", "from fastapi import HTTPException,")
if "from fastapi.responses import FileResponse" not in s:
    s = s.replace("from fastapi", "from fastapi.responses import FileResponse\nfrom fastapi")
if "from pathlib import Path" not in s:
    s = "from pathlib import Path\n" + s

block = '''
@router.get("/preview/{pid}")
def get_preview(pid: str):
    gen = Path("static/generated")
    # δοκίμασε canonical extensions
    for ext in ("png","jpg","jpeg","webp"):
        p = gen / f"prev_{pid}.{ext}"
        if p.exists():
            return FileResponse(p)
    # δοκίμασε posters από βίντεο (π.χ. _h264*.png)
    for q in gen.glob(f"prev_{pid}_*.png"):
        return FileResponse(q)
    raise HTTPException(status_code=404, detail="preview not found")
'''
if 'def get_preview(pid: str):' not in s:
    if not s.endswith("\n"): s += "\n"
    s += block

p.write_text(s, encoding="utf-8")
print("✅ Added /previews/preview/{pid}")
PY

python3 -m py_compile "$FILE" && echo "✅ Syntax OK"
