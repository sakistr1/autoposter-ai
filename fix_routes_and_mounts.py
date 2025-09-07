from pathlib import Path
import re, sys

root = Path(".")

# --------- Βρες previews.py ----------
cands = [
    root / "production_engine/routers/previews.py",
    root / "routers/previews.py",
    root / "backend/routers/previews.py",
]
previews = None
for p in cands:
    if p.exists(): previews = p; break
if not previews:
    for p in root.rglob("previews.py"):
        if "routers" in str(p.parent):
            previews = p; break
if not previews:
    print("❌ Δεν βρέθηκε previews.py"); sys.exit(1)

txt = previews.read_text(encoding="utf-8")
orig = txt

# --- 1a) /previews/preview/{pid}: επέτρεψε GET+HEAD ---
# Αν υπάρχει @router.get("/preview/{pid}"), κάν' το api_route με methods=["GET","HEAD"]
txt = re.sub(
    r'@router\.get\(\s*["\']/preview/\{pid\}["\']\s*\)',
    '@router.api_route("/preview/{pid}", methods=["GET","HEAD"])',
    txt
)

# Αν δεν υπάρχει καθόλου, πρόσθεσέ το
if "/preview/{pid}" not in txt:
    add = '''
@router.api_route("/preview/{pid}", methods=["GET","HEAD"])
def get_preview(pid: str):
    from fastapi import HTTPException
    from fastapi.responses import FileResponse
    from pathlib import Path as _Path
    gen = _Path("static/generated")
    # canonical extensions
    for ext in ("png","jpg","jpeg","webp"):
        p = gen / f"prev_{pid}.{ext}"
        if p.exists(): return FileResponse(p)
    # posters από βίντεο
    for q in gen.glob(f"prev_{pid}_*.png"):
        return FileResponse(q)
    raise HTTPException(status_code=404, detail="preview not found")
'''
    if not txt.endswith("\n"): txt += "\n"
    txt += add

# --- 1b) /previews/commit alias -> fallback ---
if "def commit_preview_fallback" not in txt:
    print("⚠️ Δεν βρέθηκε commit_preview_fallback — συνεχίζω, αλλά έλεγξε.")
if '@router.post("/commit")' not in txt and "@router.post('/commit')" not in txt:
    txt += '''

@router.post("/commit")
def _commit_proxy_to_fallback(payload: dict, request=None):
    return commit_preview_fallback(payload, request)
'''

# Disable οποιοδήποτε άλλο /commit decorator ώστε να μην κλέβει το path
txt = re.sub(
    r'(@router\.post\(\s*([\'"])(?:/previews/commit|/commit)\2[^)]*\)\s*\n(?!def _commit_proxy_to_fallback))',
    r'#DISABLED:\1',
    txt
)

if txt != orig:
    previews.write_text(txt, encoding="utf-8")
    print(f"✅ Patched {previews}")
else:
    print(f"ℹ️ Καμία αλλαγή σε {previews}")

# --------- Φτιάξε mounts (/generated, /static) ----------
# Βρες ένα αρχείο που περιέχει app.mount("/generated"
mount_file = None
for p in root.rglob("*.py"):
    s = p.read_text(encoding="utf-8", errors="ignore")
    if 'app.mount("/generated' in s:
        mount_file = p; break
if not mount_file:
    print("❌ Δεν βρέθηκε app.mount(\"/generated\", ...)"); sys.exit(0)

s = mount_file.read_text(encoding="utf-8")

# import StaticFiles αν λείπει
if "from fastapi.staticfiles import StaticFiles" not in s:
    # βάλε το import μετά από τυχόν from __future__
    lines = s.splitlines(True)
    idx = 0
    for i,l in enumerate(lines):
        if l.lstrip().startswith("from __future__ import"):
            idx = i+1
    while idx < len(lines) and lines[idx].strip()=="":
        idx += 1
    lines.insert(idx, "from fastapi.staticfiles import StaticFiles\n")
    s = "".join(lines)

# Διόρθωσε το /generated να δείχνει σε static/generated
s = re.sub(
    r'app\.mount\(\s*["\']/generated["\']\s*,\s*StaticFiles\(directory\s*=\s*["\'].*?["\']\)\s*,\s*name\s*=\s*["\']generated["\']\s*\)',
    'app.mount("/generated", StaticFiles(directory="static/generated"), name="generated")',
    s
)

# Πρόσθεσε mount /static αν λείπει
if 'app.mount("/static",' not in s and "app.mount('/static'," not in s:
    s = s.replace(
        'app.mount("/generated", StaticFiles(directory="static/generated"), name="generated")',
        'app.mount("/generated", StaticFiles(directory="static/generated"), name="generated")\n'
        'app.mount("/static", StaticFiles(directory="static"), name="static")'
    )

mount_file.write_text(s, encoding="utf-8")
print(f"✅ Patched mounts in {mount_file}")
