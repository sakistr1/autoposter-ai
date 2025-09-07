#!/usr/bin/env bash
set -euo pipefail
FILE=$(grep -RIl --include='*.py' 'def _committed_fallback' . | head -n1 || true)
[ -z "$FILE" ] && { echo "❌ Δεν βρέθηκε _committed_fallback"; exit 1; }
cp -v "$FILE" "$FILE.bak.$(date +%Y%m%d-%H%M%S)"

python3 - "$FILE" <<'PY'
from pathlib import Path, re
p=Path(input().strip()); s=p.read_text(encoding='utf-8'); o=s
# Γράψε absolute_url = base + /post_<id>.jpg
s=re.sub(r'abs_post\s*=\s*f"\{base\}\{post_rel\}"\s*if base else None',
         'abs_post = f"{base}/post_{_id}.jpg" if base else None', s)
if s!=o:
    p.write_text(s, encoding='utf-8')
    print("✅ absolute_url -> /post_<id>.jpg")
else:
    print("ℹ️ Καμία αλλαγή (ήδη διορθωμένο)")
PY <<< "$FILE"

python3 -m py_compile "$FILE" && echo "✅ Syntax OK"
