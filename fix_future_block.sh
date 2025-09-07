#!/usr/bin/env bash
set -euo pipefail
F="production_engine/routers/previews.py"

python3 - "$F" <<'PY'
import sys, re
from collections import OrderedDict

p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
lines = s.splitlines(True)
n = len(lines)
i = 0

def is_docstring(line):
    t = line.lstrip()
    return t.startswith('"""') or t.startswith("'''")

# κρατά shebang/encoding στην αρχή
while i < n and (lines[i].startswith('#!') or 'coding' in lines[i][:20]):
    i += 1
# άδεια/σχόλια
while i < n and (lines[i].strip() == '' or lines[i].lstrip().startswith('#')):
    i += 1
# module docstring (αν υπάρχει)
if i < n and is_docstring(lines[i]):
    q = lines[i].lstrip()[:3]
    i += 1
    while i < n and q not in lines[i]:
        i += 1
    if i < n:
        i += 1

head = lines[:i]
body = ''.join(lines[i:])

# μάζεψε όλα τα __future__ features σε σειρά εμφάνισης
features = OrderedDict()
for m in re.finditer(r'^[ \t]*from[ \t]+__future__[ \t]+import[ \t]+([^\n#]+)', s, re.M):
    for part in m.group(1).split(','):
        feat = part.strip()
        if feat:
            features[feat] = None

# βγάλε τις __future__ γραμμές από το body
body = re.sub(r'^[ \t]*from[ \t]+__future__[ \t]+import[^\n]*\n', '', body, flags=re.M)

# φτιάξε normalized future block
future_block = ''
if features:
    future_block = 'from __future__ import ' + ', '.join(features.keys()) + '\n'

# βεβαιώσου ότι υπάρχει logging + logger αμέσως μετά
need_logging = 'import logging' not in s
need_logger  = re.search(r'^\s*logger\s*=\s*logging\.getLogger\(__name__\)', s, re.M) is None
logging_block = ''
if need_logging:
    logging_block += 'import logging\n'
if need_logger:
    logging_block += 'logger = logging.getLogger(__name__)\n'

out = ''.join(head) + future_block + logging_block + body
open(p, 'w', encoding='utf-8').write(out)
print('reordered')
PY

python -m py_compile production_engine/routers/previews.py && echo "compile OK"
