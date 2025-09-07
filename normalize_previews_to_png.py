from pathlib import Path
from PIL import Image
import sys

DIR = Path(sys.argv[1] if len(sys.argv)>1 else "static/generated")
if not DIR.exists():
    print(f"❌ Δεν υπάρχει φάκελος: {DIR}")
    sys.exit(1)

def magic(p: Path) -> bytes:
    try:
        with p.open('rb') as f:
            return f.read(12)
    except Exception:
        return b""

def is_png(p: Path) -> bool:
    m = magic(p)
    return m.startswith(b"\x89PNG\r\n\x1a\n")

def pick_source(id_: str):
    # προτεραιότητα: png, jpg, jpeg, webp
    for ext in ("png","jpg","jpeg","webp"):
        q = DIR / f"prev_{id_}.{ext}"
        if q.exists():
            return q
    return None

fixed = 0
created = 0
errors = 0

# μαζεύουμε όλα τα ids από prev_* αρχεία
ids = set()
for p in DIR.glob("prev_*.*"):
    name = p.name
    if not name.startswith("prev_"): continue
    core = name.split(".",1)[0]  # prev_<id>
    ids.add(core.split("prev_")[1])

for id_ in sorted(ids):
    png_path = DIR / f"prev_{id_}.png"
    src = pick_source(id_)
    if not src:
        print(f"⚠️  Δεν βρέθηκε πηγή για prev_{id_}.*")
        continue

    # Αν υπάρχει .png αλλά ΔΕΝ είναι πραγματικό PNG, μετατροπή
    if png_path.exists():
        if is_png(png_path):
            continue  # ήδη σωστό
        try:
            bak = png_path.with_suffix(".png.bak")
            if not bak.exists():
                png_path.rename(bak)
            im = Image.open(bak)
            if im.mode not in ("RGB","RGBA"):
                im = im.convert("RGB")
            im.save(png_path, "PNG", optimize=True)
            fixed += 1
            print(f"✅ fixed (re-encoded PNG): {png_path.name}  ← {bak.name}")
        except Exception as e:
            errors += 1
            print(f"❌ fail fix {png_path.name}: {e}")
        continue

    # Αν ΔΕΝ υπάρχει .png, φτιάξ’ το από την καλύτερη διαθέσιμη πηγή
    try:
        im = Image.open(src)
        if im.mode not in ("RGB","RGBA"):
            im = im.convert("RGB")
        im.save(png_path, "PNG", optimize=True)
        created += 1
        print(f"✅ created PNG: {png_path.name}  ← {src.name}")
    except Exception as e:
        errors += 1
        print(f"❌ fail create {png_path.name} from {src.name}: {e}")

print(f"\nSummary: fixed={fixed}, created={created}, errors={errors}")
