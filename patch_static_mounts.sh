set -euo pipefail
F="main.py"
[ -f "$F" ] || { echo "main.py δεν βρέθηκε"; exit 1; }
cp "$F" "$F.bak.$(date +%Y%m%d-%H%M%S)"

python3 - <<'PY'
import re, pathlib
p = pathlib.Path("main.py")
s = p.read_text(encoding="utf-8")

# import StaticFiles αν λείπει
if "from fastapi.staticfiles import StaticFiles" not in s:
    # βάλε το import αμέσως μετά από ένα υπάρχον import fastapi
    s = re.sub(r'(^from\s+fastapi\s+import[^\n]*\n)',
               r'\1from fastapi.staticfiles import StaticFiles\n', s, count=1, flags=re.M)

# βρες πού φτιάχνεται το app
m = re.search(r'^\s*app\s*=\s*FastAPI\([^\)]*\)\s*', s, flags=re.M)
if not m:
    # αν δεν το βρούμε (περίεργο), απλά κάνε append στο τέλος
    mounts = []
    if 'app.mount("/static"' not in s:
        mounts.append('app.mount("/static", StaticFiles(directory="static"), name="static")')
    if 'app.mount("/generated"' not in s:
        mounts.append('app.mount("/generated", StaticFiles(directory="static/generated"), name="generated")')
    if mounts:
        s += "\n" + "\n".join(mounts) + "\n"
else:
    idx = m.end()
    inject = ""
    if 'app.mount("/static"' not in s:
        inject += '\napp.mount("/static", StaticFiles(directory="static"), name="static")'
    if 'app.mount("/generated"' not in s:
        inject += '\napp.mount("/generated", StaticFiles(directory="static/generated"), name="generated")'
    if inject:
        s = s[:idx] + inject + s[idx:]

p.write_text(s, encoding="utf-8")
print("Patched:", p)
PY

# 2) Compile check
python -m py_compile main.py && echo "compile OK"
