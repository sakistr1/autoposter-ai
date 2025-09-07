set -euo pipefail
F="main.py"
[ -f "$F" ] || { echo "main.py δεν βρέθηκε"; exit 1; }
cp "$F" "$F.bak.$(date +%Y%m%d-%H%M%S)"

python3 - <<'PY'
import re, pathlib
p = pathlib.Path("main.py")
s = p.read_text(encoding="utf-8")

# 0) Διόρθωση κολλημένου κειμένου από προηγούμενο patch
s = s.replace(')app.add_middleware', ')\napp.add_middleware')

# 1) Import StaticFiles αν λείπει
if 'from fastapi.staticfiles import StaticFiles' not in s:
    m = re.search(r'^(from fastapi import[^\n]*\n)', s, flags=re.M)
    if m:
        s = s[:m.end()] + 'from fastapi.staticfiles import StaticFiles\n' + s[m.end():]
    else:
        s = 'from fastapi.staticfiles import StaticFiles\n' + s

# 2) Mounts μετά το app = FastAPI(...)
need_static = 'app.mount("/static", StaticFiles(directory="static"), name="static")' not in s
need_generated = 'app.mount("/generated", StaticFiles(directory="static/generated"), name="generated")' not in s

if need_static or need_generated:
    m = re.search(r'^\s*app\s*=\s*FastAPI\([^\n]*\)\s*$', s, flags=re.M)
    if not m:
        m = re.search(r'^\s*app\s*=\s*FastAPI\([^\)]*\)', s, flags=re.M)
    if m:
        inject = ''
        if need_static:
            inject += '\napp.mount("/static", StaticFiles(directory="static"), name="static")'
        if need_generated:
            inject += '\napp.mount("/generated", StaticFiles(directory="static/generated"), name="generated")'
        s = s[:m.end()] + inject + s[m.end():]

# 3) Τερματικό newline
if not s.endswith('\n'):
    s += '\n'

p.write_text(s, encoding="utf-8")
print("OK: patched", p)
PY

# Compile check
python3 -m py_compile main.py && echo "compile OK"
