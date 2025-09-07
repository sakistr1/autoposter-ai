#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

# Βρες previews.py
CANDS=(
  "$ROOT/production_engine/routers/previews.py"
  "$ROOT/routers/previews.py"
  "$ROOT/backend/routers/previews.py"
)
FILE=""
for p in "${CANDS[@]}"; do [[ -f "$p" ]] && FILE="$p" && break; done
if [[ -z "$FILE" ]]; then
  FILE="$(find "$ROOT" -maxdepth 4 -type f -name 'previews.py' | head -n1 || true)"
fi
[[ -z "$FILE" ]] && { echo "❌ Δεν βρέθηκε previews.py"; exit 1; }
echo "→ Βρέθηκε: $FILE"

cp -v "$FILE" "$FILE.bak.$(date +%Y%m%d-%H%M%S)"

python3 - "$FILE" <<'PY'
import re, sys
from pathlib import Path

path = Path(sys.argv[1])
txt  = path.read_text(encoding="utf-8")
lines = txt.splitlines(keepends=True)

def is_encoding(l):
    return bool(re.search(r'coding[:=]\s*[-\w.]+', l))

i = 0
# shebang
shebang = lines[i] if i < len(lines) and lines[i].startswith("#!") else ""
if shebang: i += 1
# encoding (συνήθως στη 1η/2η γραμμή)
enc = ""
if i < len(lines) and is_encoding(lines[i]): enc = lines[i]; i += 1
elif i+1 < len(lines) and is_encoding(lines[i+1]):
    enc = lines[i+1]; 
    # κρατάμε το κενό/σχόλια ενδιάμεσα
# skip αρχικά κενά/σχόλια
pre_comments = []
j = i
while j < len(lines) and (lines[j].strip() == "" or lines[j].lstrip().startswith("#")):
    pre_comments.append(lines[j]); j += 1

# module docstring (πρώτη δήλωση)
doc = []
if j < len(lines) and re.match(r'^\s*(?P<q>"""|\'\'\')', lines[j]):
    q = re.match(r'^\s*(?P<q>"""|\'\'\')', lines[j]).group('q')
    doc.append(lines[j]); j+=1
    closed = False
    while j < len(lines):
        doc.append(lines[j])
        if q in lines[j]:
            if lines[j].count(q) % 2 == 1:  # crude but works for plain docstrings
                closed = True
                j+=1
                break
        j+=1
    if not closed:
        # Αν δεν βρούμε κλείσιμο, μην πειράξεις – άστο χωρίς docstring
        doc = []
        j = i + len(pre_comments)

# Υπόλοιπο κώδικα
rest = "".join(lines[j:])

# Μάζεψε ΟΛΑ τα future imports
futures = re.findall(r'^[ \t]*from __future__ import .*$',
                     rest, flags=re.MULTILINE)
# Αφαίρεσέ τα από το υπόλοιπο
rest_wo_futures = re.sub(r'^[ \t]*from __future__ import .*$\n?',
                         '', rest, flags=re.MULTILINE)

# Μοναδικά, διατηρώντας σειρά
seen=set(); futures_uniq=[]
for ln in futures:
    if ln not in seen:
        futures_uniq.append(ln if ln.endswith("\n") else ln+"\n")
        seen.add(ln)

# Αναδόμηση: shebang, encoding, comments, docstring, FUTURES, κενό, rest
out = ""
out += shebang
out += enc
out += "".join(pre_comments)
out += "".join(doc)
if futures_uniq:
    # Βεβαιώσου ότι υπάρχει newline πριν/μετά
    if not out.endswith("\n"): out += "\n"
    out += "".join(futures_uniq)
    if not out.endswith("\n"): out += "\n"
    out += "\n" if not out.endswith("\n\n") else ""
out += rest_wo_futures

path.write_text(out, encoding="utf-8")
print("✅ Reordered __future__ imports to the top (after docstring).")
PY

python3 -m py_compile "$FILE" && echo "✅ Syntax OK"
