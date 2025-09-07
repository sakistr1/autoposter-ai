#!/usr/bin/env bash
set -euo pipefail
FILE=$(grep -RIl --include='*.py' 'def _committed_fallback' . | head -n1 || true)
[[ -z "$FILE" ]] && { echo "❌ Δεν βρέθηκε _committed_fallback"; exit 1; }
cp -v "$FILE" "$FILE.bak.$(date +%Y%m%d-%H%M%S)"

python3 - "$FILE" <<'PY'
import sys, re
from pathlib import Path

path = Path(sys.argv[1])
s = path.read_text(encoding='utf-8')
orig = s

# abs_post = f"{base}{post_rel}" if base else None  -->  abs_post = f"{base}/post_{_id}.jpg" if base else None
s = re.sub(
    r'abs_post\s*=\s*f"\{base\}\{post_rel\}"\s*if base else None',
    'abs_post = f"{base}/post_{_id}.jpg" if base else None',
    s
)

if s != orig:
    path.write_text(s, encoding='utf-8')
    print("✅ absolute_url -> /post_<id>.jpg")
else:
    print("ℹ️ Καμία αλλαγή (ήδη σωστό)")
PY

python3 -m py_compile "$FILE" && echo "✅ Syntax OK"
