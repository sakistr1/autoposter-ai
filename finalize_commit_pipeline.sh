#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

# Βρες το κύριο previews.py
CANDS=(
  "$ROOT/production_engine/routers/previews.py"
  "$ROOT/routers/previews.py"
  "$ROOT/backend/routers/previews.py"
)
FILE=""
for p in "${CANDS[@]}"; do [[ -f "$p" ]] && FILE="$p" && break; done
[[ -z "$FILE" ]] && FILE="$(grep -RIl --include='*.py' 'commit_preview_fallback' "$ROOT" | head -n1 || true)"
[[ -z "$FILE" ]] && { echo "❌ Δεν βρέθηκε previews.py"; exit 1; }
echo "→ $FILE"
cp -v "$FILE" "$FILE.bak.$(date +%Y%m%d-%H%M%S)"

python3 - "$FILE" <<'PY'
from pathlib import Path
import re, sys, textwrap

path = Path(sys.argv[1])
txt = path.read_text(encoding="utf-8")

# 1) Αντικατάσταση μπλοκ του /commit-fallback με έκδοση που υπολογίζει absolute_url
pat_fallback = re.compile(
    r'@router\.post\((["\'])/commit-fallback\1\)\s*?\ndef\s+commit_preview_fallback\([^\)]*\)\s*:\s*\n'
    r'(?:\s{4}|\t).*?(?=^\s*@router\.post|\Z)',
    re.DOTALL | re.MULTILINE
)

new_fallback = textwrap.dedent(r'''
@router.post("/commit-fallback")
def commit_preview_fallback(payload: dict, request: "Request" = None):
    """
    Fallback commit: παίρνει preview_id, βρίσκει το αρχείο prev_<ID>.(png|jpg|jpeg|webp)
    και γράφει post_<ID>.jpg στο static/generated, χωρίς render-context.
    """
    from fastapi import HTTPException
    import time, json
    from pathlib import Path as _Path
    from PIL import Image

    pid = str((payload or {}).get("preview_id", "")).strip()
    if not pid.startswith("prev_"):
        raise HTTPException(status_code=400, detail="invalid preview_id")

    gen = _Path("static/generated")
    gen.mkdir(parents=True, exist_ok=True)

    candidates = [
        gen / f"{pid}.png",
        gen / f"{pid}.jpg",
        gen / f"{pid}.jpeg",
        gen / f"{pid}.webp",
    ]
    src = next((p for p in candidates if p.exists()), None)
    if src is None:
        raise HTTPException(status_code=404, detail=f"Preview image not found on disk for id: {pid}")

    post_id = pid[5:]
    dst = gen / f"post_{post_id}.jpg"

    im = Image.open(src)
    if im.mode != "RGB":
        im = im.convert("RGB")
    im.save(dst, "JPEG", quality=92, optimize=True)

    meta = {
        "from_preview": pid,
        "src": f"/generated/{src.name}",
        "dst": f"/generated/{dst.name}",
        "created_at": int(time.time()),
    }
    (gen / f"post_{post_id}.meta.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8")

    url = f"/generated/{dst.name}"
    abs_url = (str(getattr(request, "base_url", ""))).rstrip("/") + url if request else None
    return {"ok": True, "id": post_id, "url": url, "absolute_url": abs_url}
''').strip("\n")

if pat_fallback.search(txt):
    txt = pat_fallback.sub(new_fallback + "\n", txt)
else:
    # αν δεν υπάρχει, πρόσθεσέ το στο τέλος
    if not txt.endswith("\n\n"): txt += "\n\n"
    txt += new_fallback + "\n"

# 2) Βεβαιώσου ότι υπάρχει alias /commit -> fallback (μία φορά)
if '@router.post("/commit")' not in txt and "@router.post('/commit')" not in txt:
    txt += textwrap.dedent('''

@router.post("/commit")
def _commit_proxy_to_fallback(payload: dict, request: "Request" = None):
    # Router prefix "/previews" => πλήρες path: /previews/commit
    return commit_preview_fallback(payload, request)
''')

# 3) Απενεργοποίησε ΟΛΑ τα άλλα /commit decorators (legacy)
txt = re.sub(
    r'(@router\.post\(\s*([\'"])(?:/previews/commit|/commit)\2[^)]*\)\s*\n(?!def _commit_proxy_to_fallback))',
    r'#DISABLED:\1', txt, flags=re.MULTILINE
)

path.write_text(txt, encoding="utf-8")
print("✅ Patched fallback + alias + disabled legacy")
PY

python3 -m py_compile "$FILE" && echo "✅ Syntax OK"
