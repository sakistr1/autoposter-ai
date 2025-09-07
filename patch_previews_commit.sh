#!/usr/bin/env bash
set -euo pipefail

ROOT="${1:-.}"

# 1) Βρες previews.py
CANDIDATES=(
  "$ROOT/routers/previews.py"
  "$ROOT/backend/routers/previews.py"
  "$ROOT/production_engine/routers/previews.py"
)
FILE=""
for p in "${CANDIDATES[@]}"; do
  [[ -f "$p" ]] && FILE="$p" && break
done
if [[ -z "${FILE}" ]]; then
  FILE="$(find "$ROOT" -maxdepth 4 -type f -name 'previews.py' | head -n1 || true)"
fi
[[ -z "${FILE}" ]] && { echo "❌ Δεν βρέθηκε previews.py"; exit 1; }

echo "→ Βρέθηκε: $FILE"

# 2) Backup
TS="$(date +%Y%m%d-%H%M%S)"
cp -v "$FILE" "${FILE}.bak.${TS}"

# 3) Patch με Python (σωστό πέρασμα ορίσματος μέσω heredoc)
python3 - "$FILE" <<'PY'
import re, sys, textwrap
from pathlib import Path

path = Path(sys.argv[1])
src = path.read_text(encoding="utf-8")

def ensure_imports(code:str)->str:
    want = [
        "from pathlib import Path",
        "from fastapi import HTTPException, Request",
        "from pydantic import BaseModel",
        "from PIL import Image",
        "import time, json",
    ]
    # βάλε imports κοντά στην κορυφή αν λείπουν
    head, tail = "", code
    m = re.match(r'((?:\s*from [^\n]+\n|\s*import [^\n]+\n)+)', code)
    if m:
        head = code[:m.end(1)]
        tail = code[m.end(1):]
    to_add = [ln for ln in want if ln not in code]
    if to_add:
        block = ("" if head.endswith("\n") else "\n") + "\n".join(to_add) + "\n"
        return head + block + tail
    return code

NEW_HANDLER = textwrap.dedent('''
    # === Fallback commit χωρίς render-context (PIL, όχι OpenCV) ===
    class CommitIn(BaseModel):
        preview_id: str

    @router.post("/previews/commit")
    def commit_preview(body: CommitIn, request: Request):
        pid = body.preview_id.strip()
        if not pid.startswith("prev_"):
            raise HTTPException(status_code=400, detail="invalid preview_id")

        gen = Path("static/generated")
        gen.mkdir(parents=True, exist_ok=True)

        # Βρες source preview από δίσκο
        candidates = [gen / f"{pid}.png", gen / f"{pid}.jpg", gen / f"{pid}.jpeg", gen / f"{pid}.webp"]
        src = next((p for p in candidates if p.exists()), None)
        if not src:
            raise HTTPException(status_code=404, detail=f"Preview image not found on disk for id: {pid}")

        post_id = pid.replace("prev_", "", 1)
        dst = gen / f"post_{post_id}.jpg"

        from PIL import Image  # safe import in handler scope too
        im = Image.open(src)
        if im.mode != "RGB":
            im = im.convert("RGB")
        im.save(dst, "JPEG", quality=92, optimize=True)

        meta = {
            "from_preview": pid,
            "src": f"/generated/{src.name}",
            "dst": f"/generated/{dst.name}",
            "created_at": __import__("time").time().__int__(),
        }
        (gen / f"post_{post_id}.meta.json").write_text(__import__("json").dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8")

        url = f"/generated/{dst.name}"
        abs_url = (str(request.base_url).rstrip("/") + url)
        return {"ok": True, "id": post_id, "url": url, "absolute_url": abs_url}
''').strip("\n")

pattern = re.compile(
    r'@[\w\.]+\.(?:post|api_route)\s*\(\s*["\']/previews/commit["\'][^)]*\)\s*\n'
    r'(?:\s*@[\w\.\(\)\'",= _\n-]+\n)*'
    r'\s*def\s+\w+\s*\([^)]*\)\s*:\s*\n'
    r'(?:\s{4}|\t).*?(?=^\s*@|\Z)',
    re.DOTALL | re.MULTILINE
)

if pattern.search(src):
    src = pattern.sub(NEW_HANDLER + "\n", src)
else:
    if not src.endswith("\n\n"):
        src += "\n\n"
    src += NEW_HANDLER + "\n"

src = ensure_imports(src)
path.write_text(src, encoding="utf-8")
print("✅ /previews/commit patched successfully")
PY

# 4) Syntax check
python3 -m py_compile "$FILE"
echo "✅ Patch ολοκληρώθηκε: $FILE"
