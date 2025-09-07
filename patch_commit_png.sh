set -euo pipefail
F=production_engine/routers/previews.py
cp "$F" "$F.bak.$(date +%s)"

python3 - "$F" <<'PY'
import sys, re
from pathlib import Path
p=Path(sys.argv[1]); s=p.read_text()
assert '_ensure_png(' in s, "helpers not present in previews.py"

# Βάλε κλήση στο commit_preview, πριν από το return
s = re.sub(
    r"(def\s+commit_preview[^\n]*\n(?:.|\n)*?)(\n\s*return\b)",
    r"\1\n    # ensure preview PNG exists\n    try:\n        _ensure_png(preview_id)\n    except Exception as _e:\n        logger.warning('ensure_png failed: %s', _e)\n\2",
    s, count=1, flags=re.S
)
p.write_text(s, encoding="utf-8")
print("inserted _ensure_png in commit_preview")
PY

python -m py_compile "$F" && echo "compile OK"
