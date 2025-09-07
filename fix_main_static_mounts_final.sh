set -euo pipefail
F="main.py"
[ -f "$F" ] || { echo "main.py δεν βρέθηκε"; exit 1; }
cp "$F" "$F.bak.$(date +%Y%m%d-%H%M%S)"

python3 - <<'PY'
from pathlib import Path
import re

p = Path("main.py")
txt = p.read_text(encoding="utf-8")

# 0) Ξεκόλλησε οτιδήποτε τύπου ")app.add_middleware"
txt = re.sub(r'\)\s*app\.add_middleware', ')\napp.add_middleware', txt)

# 1) Split σε γραμμές για πιο ασφαλή επεξεργασία
lines = txt.splitlines()

# 2) Βάλε import StaticFiles αν λείπει
if 'from fastapi.staticfiles import StaticFiles' not in txt:
    inserted = False
    for i, l in enumerate(lines):
        if l.startswith('from fastapi import'):
            lines.insert(i+1, 'from fastapi.staticfiles import StaticFiles')
            inserted = True
            break
    if not inserted:
        lines.insert(0, 'from fastapi.staticfiles import StaticFiles')

# 3) Καθάρισε ΟΛΑ τα προηγούμενα mounts και τυχόν ορφανά "name="static")"/"name="generated")"
clean = []
for l in lines:
    if 'app.mount(' in l:
        continue
    if re.search(r'name="(static|generated)"\)\s*$', l):
        continue
    clean.append(l)
lines = clean

# 4) Βρες γραμμή "app = FastAPI(" για injection
idx = None
for i, l in enumerate(lines):
    if 'app = FastAPI(' in l:
        idx = i
        break
if idx is None:
    raise SystemExit('Δε βρέθηκε "app = FastAPI(" στο main.py')

# 5) Βάλε τα σωστά mounts ακριβώς μετά
mounts = [
    'app.mount("/static", StaticFiles(directory="static"), name="static")',
    'app.mount("/generated", StaticFiles(directory="static/generated"), name="generated")',
]
for m in reversed(mounts):
    lines.insert(idx+1, m)

# 6) Γράψε πίσω
out = '\n'.join(lines) + '\n'
p.write_text(out, encoding="utf-8")
print("OK: patched", p)
PY

# Compile check
python3 -m py_compile main.py && echo "compile OK"
