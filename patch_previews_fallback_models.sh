#!/usr/bin/env bash
set -euo pipefail

F="production_engine/routers/previews.py"
cp -a "$F" "$F.bak.$(date +%s)"

python3 - "$F" <<'PY'
from pathlib import Path
import re, textwrap, sys

p = Path(sys.argv[1])
s = p.read_text(encoding='utf-8')

# 1) Αντικατάσταση import RenderRequest/RegenerateRequest με fallback alias ονομάτων
#    Θα χρησιμοποιούμε RenderRequestModel / RegenerateRequestModel στον κώδικα.
s = re.sub(r'from\s+schemas\s+import\s+([^\\n]+)',
           lambda m: m.group(0).replace('RenderRequest', 'RenderRequest as _RenderRequest').replace('RegenerateRequest', 'RegenerateRequest as _RegenerateRequest'),
           s)

# 2) Αν δεν υπάρχει ήδη BaseModel import, πρόσθεσέ το
if 'from pydantic import BaseModel' not in s:
    # βάλε το μετά από τα άλλα imports (μετά το πρώτο block imports)
    m = re.search(r'^(from\s+\S+\s+import\s+.*|import\s+.*)(\n(from\s+\S+\s+import\s+.*|import\s+.*))*', s, re.M)
    if m:
        insert_at = m.end()
        s = s[:insert_at] + '\nfrom pydantic import BaseModel\nfrom typing import List, Optional\n' + s[insert_at:]
    else:
        s = 'from pydantic import BaseModel\nfrom typing import List, Optional\n' + s

# 3) Εισαγωγή fallback κλάσεων, ακριβώς μετά τα imports
inject = textwrap.dedent('''
# --- Fallback models (αν λείπουν από schemas.py) ---
try:
    RenderRequestModel = _RenderRequest  # type: ignore[name-defined]
except Exception:
    class RenderRequestModel(BaseModel):
        mode: str
        ratio: str
        images: List[str] = []
        image_url: Optional[str] = None
try:
    RegenerateRequestModel = _RegenerateRequest  # type: ignore[name-defined]
except Exception:
    class RegenerateRequestModel(BaseModel):
        preview_id: str
# --- end fallback ---
''').strip()

# βάλε τα fallbacks μετά το τελευταίο import block
m = re.search(r'^(?:from\s+\S+\s+import\s+.*|import\s+.*)(?:\n(?:from\s+\S+\s+import\s+.*|import\s+.*))*', s, re.M)
if m:
    s = s[:m.end()] + '\n' + inject + '\n' + s[m.end():]
else:
    s = inject + '\n' + s

# 4) Αντικατέστησε τα type hints ώστε να μη ζητάει το ανύπαρκτο RenderRequest
s = s.replace('RenderRequest)', 'RenderRequestModel)')
s = s.replace('RenderRequest,', 'RenderRequestModel,')
s = s.replace('RenderRequest =', 'RenderRequestModel =')
s = s.replace(': RenderRequest', ': RenderRequestModel')

s = s.replace('RegenerateRequest)', 'RegenerateRequestModel)')
s = s.replace('RegenerateRequest,', 'RegenerateRequestModel,')
s = s.replace('RegenerateRequest =', 'RegenerateRequestModel =')
s = s.replace(': RegenerateRequest', ': RegenerateRequestModel')

Path(sys.argv[1]).write_text(s, encoding='utf-8')
print("ok: fallback models injected & type hints updated")
PY

python -m py_compile "$F" && echo "compile OK"
