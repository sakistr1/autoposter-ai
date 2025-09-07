#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

# Βρες αρχείο που έχει το app και (κατά προτίμηση) τα static mounts
CAND=$(grep -RIl --include='*.py' 'app\.mount\("/generated"' "$ROOT" | head -n1 || true)
if [[ -z "$CAND" ]]; then
  CAND=$(grep -RIl --include='*.py' 'app\s*=\s*FastAPI' "$ROOT" | head -n1 || true)
fi
[[ -z "$CAND" ]] && { echo "❌ Δεν βρέθηκε αρχείο με app=FastAPI"; exit 1; }

echo "→ Πάτσαρω: $CAND"
cp -v "$CAND" "$CAND.bak.$(date +%Y%m%d-%H%M%S)"

python3 - "$CAND" <<'PY'
from pathlib import Path
import re, sys

p = Path(sys.argv[1])
s = p.read_text(encoding="utf-8")
orig = s

# 1) Εισαγωγές
if "from pathlib import Path" not in s:
    # βάλε μετά τα from __future__ αν υπάρχουν
    lines = s.splitlines(True)
    idx = 0
    for i,ln in enumerate(lines):
        if ln.lstrip().startswith("from __future__ import"):
            idx = i+1
    while idx < len(lines) and lines[idx].strip()=="":
        idx += 1
    lines.insert(idx, "from pathlib import Path\n")
    s = "".join(lines)

if "from fastapi import HTTPException" not in s:
    s = s.replace("from fastapi import", "from fastapi import HTTPException,")
if "from fastapi.responses import FileResponse" not in s:
    s = s.replace("from fastapi", "from fastapi.responses import FileResponse\nfrom fastapi")

# 2) Αν υπάρχει ήδη route για /post_{pid}.jpg ως @app.get → κάν'το api_route GET+HEAD
s = re.sub(
    r'@app\.get\(\s*["\']/post_\{pid\}\.jpg["\']\s*\)',
    '@app.api_route("/post_{pid}.jpg", methods=["GET","HEAD"])',
    s
)

# 3) Αν δεν υπάρχει καθόλου route, πρόσθεσέ το στο τέλος
if '/post_{pid}.jpg' not in s:
    block = '''
@app.api_route("/post_{pid}.jpg", methods=["GET","HEAD"])
def get_post_jpg(pid: str):
    path = Path("static/generated") / f"post_{pid}.jpg"
    if not path.exists():
        raise HTTPException(404, "Not Found")
    return FileResponse(path)
'''
    if not s.endswith("\n"): s += "\n"
    s += block

if s != orig:
    p.write_text(s, encoding="utf-8")
    print("✅ Route /post_{pid}.jpg με GET+HEAD προστέθηκε/διορθώθηκε")
else:
    print("ℹ️ Καμία αλλαγή (ήδη σωστό)")
PY

# Syntax check
python3 -m py_compile "$CAND" && echo "✅ Syntax OK"
echo "Done. Αν δεν τρέχεις με --reload, κάνε ένα restart στο uvicorn."
