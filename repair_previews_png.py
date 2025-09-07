from pathlib import Path
from PIL import Image
import sys, glob

DIR = Path("static/generated")
DIR.mkdir(parents=True, exist_ok=True)

def best_source(pid: str):
    # προτεραιότητα εικόνων χωρίς/με h264 suffix
    for pat in [f"prev_{pid}.png", f"prev_{pid}.jpg", f"prev_{pid}.jpeg", f"prev_{pid}.webp",
                f"prev_{pid}_h264*.png", f"prev_{pid}_*.png"]:
        for p in DIR.glob(pat):
            return p
    return None

def is_valid_png(p: Path) -> bool:
    try:
        im = Image.open(p)
        im.verify()  # μόνο έλεγχος
        return True
    except Exception:
        return False

fixed = created = failed = 0
# Πιάσε ΟΛΑ τα ids που υπάρχουν ως prev_*.*
ids = set()
for p in DIR.glob("prev_*.*"):
    name = p.name
    if not name.startswith("prev_"): continue
    ids.add(name.split(".",1)[0].replace("prev_","").split("_")[0])

for pid in sorted(ids):
    out = DIR / f"prev_{pid}.png"
    src = best_source(pid)
    if src is None:
        print(f"⚠️  no source for {pid}")
        continue

    # αν υπάρχει ήδη PNG αλλά είναι άκυρο → re-encode
    if out.exists():
        if is_valid_png(out):
            continue
        try:
            im = Image.open(src)
            if im.mode not in ("RGB","RGBA"): im = im.convert("RGB")
            im.save(out, "PNG", optimize=True)
            fixed += 1
            print(f"✅ fixed: {out.name}  ← {src.name}")
        except Exception as e:
            failed += 1
            print(f"❌ repair failed for {pid}: {e}")
        continue

    # δεν υπάρχει PNG → δημιουργία
    try:
        im = Image.open(src)
        if im.mode not in ("RGB","RGBA"): im = im.convert("RGB")
        im.save(out, "PNG", optimize=True)
        created += 1
        print(f"✅ created: {out.name}  ← {src.name}")
    except Exception as e:
        failed += 1
        print(f"❌ create failed for {pid}: {e}")

print(f"\nSummary: fixed={fixed}, created={created}, failed={failed}")
