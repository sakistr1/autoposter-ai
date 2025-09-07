from pathlib import Path
p = Path("main.py")
s = p.read_text(encoding="utf-8")

# 1) Import StaticFiles στην αρχή αν λείπει
if "from fastapi.staticfiles import StaticFiles" not in s:
    s = "from fastapi.staticfiles import StaticFiles\n" + s

# 2) Καθάρισε ΠΙΘΑΝΑ σκουπίδια προηγούμενων patches
s = s.replace(")app.add_middleware", ")\napp.add_middleware")

# 3) Πρόσθεσε mounts στο ΤΕΛΟΣ αν λείπουν (ασφαλές)
lines = []
if 'app.mount("/static",' not in s:
    lines.append('app.mount("/static", StaticFiles(directory="static"), name="static")')
if 'app.mount("/generated",' not in s:
    lines.append('app.mount("/generated", StaticFiles(directory="static/generated"), name="generated")')

if lines:
    if not s.endswith("\n"):
        s += "\n"
    s += "\n" + "\n".join(lines) + "\n"

p.write_text(s, encoding="utf-8")
print("mounts: appended" if lines else "mounts: already present")
