set -euo pipefail
F="main.py"
[ -f "$F" ] || { echo "main.py δεν βρέθηκε"; exit 1; }
cp "$F" "$F.bak.$(date +%Y%m%d-%H%M%S)"

python3 - <<'PY'
import re, pathlib
p = pathlib.Path("main.py")
s = p.read_text(encoding="utf-8")

# 0) Φτιάξε ΟΛΕΣ τις περιπτώσεις που έχουν κολλήσει χωρίς newline πριν από app.add_middleware
s = re.sub(r'\)\s*app\.add_middleware', ')\napp.add_middleware', s)

# 1) Βάλε import StaticFiles αν λείπει
if 'from fastapi.staticfiles import StaticFiles' not in s:
    m = re.search(r'^(from fastapi import[^\n]*\n)', s, flags=re.M)
    if m:
        s = s[:m.end()] + 'from fastapi.staticfiles import StaticFiles\n' + s[m.end():]
    else:
        s = 'from fastapi.staticfiles import StaticFiles\n' + s

# 2) Βρες το app = FastAPI(...)
m = re.search(r'^\s*app\s*=\s*FastAPI\([^\n]*\)\s*$', s, flags=re.M)
if not m:
    m = re.search(r'^\s*app\s*=\s*FastAPI\([^\)]*\)', s, flags=re.M)
if not m:
    raise SystemExit("Δε βρέθηκε γραμμή app = FastAPI(...) στο main.py")

# 3) Καθάρισε παλιά mounts για να μην έχουμε διπλά/σπασμένα
s = re.sub(r'^\s*app\.mount\("/static".*?\)\s*\n?', '', s, flags=re.M)
s = re.sub(r'^\s*app\.mount\("/generated".*?\)\s*\n?', '', s, flags=re.M)

# 4) Βάλε τα σωστά mounts ακριβώς μετά το FastAPI(...)
injection = '\napp.mount("/static", StaticFiles(directory="static"), name="static")' \
            '\napp.mount("/generated", StaticFiles(directory="static/generated"), name="generated")'
s = s[:m.end()] + injection + s[m.end():]

# 5) Τελικό newline
if not s.endswith('\n'):
    s += '\n'

p.write_text(s, encoding="utf-8")
print("OK: patched", p)
PY

python3 -m py_compile main.py && echo "compile OK"
