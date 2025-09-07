set -euo pipefail
FILE="production_engine/routers/previews.py"
[ -f "$FILE" ] || { echo "Δεν βρέθηκε $FILE"; exit 1; }
cp "$FILE" "${FILE}.bak.$(date +%Y%m%d-%H%M%S)"

python3 - << 'PY'
import re, pathlib

p = pathlib.Path("production_engine/routers/previews.py")
s = p.read_text(encoding="utf-8")

# 1) Αντικατάστησε τυχόν χαλασμένη γραμμή "meta sidecardef _write_meta..."
s = re.sub(
    r"#\s*─+.*meta sidecardef _write_meta\(.*\):\s*\n",
    "# ───────── meta sidecar\n",
    s,
    count=1,
    flags=re.M
)

# 2) Αν ΔΕΝ υπάρχει σωστό def _write_meta(...), πρόσθεσέ το (append στο τέλος είναι ΟΚ)
if "def _write_meta(" not in s:
    s += """

def _write_meta(preview_rel: str, meta: dict):
    # Γράφει static/generated/prev_XXXX.meta.json (ασφαλές, χωρίς with_suffix('.meta.json'))
    from pathlib import Path
    import json
    rel = preview_rel.lstrip("/")
    p = Path(rel)
    meta_path = p.parent / (p.stem + ".meta.json")
    meta_path.parent.mkdir(parents=True, exist_ok=True)
    meta_path.write_text(json.dumps(meta, ensure_ascii=False))

"""
p.write_text(s, encoding="utf-8")
print("Patched _write_meta in", p)
PY

python -m py_compile production_engine/routers/previews.py && echo "compile OK"
