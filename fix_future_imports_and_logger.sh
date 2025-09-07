#!/usr/bin/env bash
set -euo pipefail
F="production_engine/routers/previews.py"

python3 - "$F" <<'PY'
import sys, re
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
lines = s.splitlines(True)
n = len(lines)
i = 0

# skip shebang/encoding
while i < n and (lines[i].startswith('#!') or lines[i].startswith('# -*- coding') or lines[i].startswith('# coding')):
    i += 1

def skip_blank(i):
    while i < n and (lines[i].strip() == '' or lines[i].lstrip().startswith('#')):
        i += 1
    return i

i = skip_blank(i)

# skip module docstring
if i < n and (lines[i].lstrip().startswith('"""') or lines[i].lstrip().startswith("'''")):
    q = lines[i].lstrip()[:3]
    i += 1
    while i < n and q not in lines[i]:
        i += 1
    if i < n:
        i += 1
i = skip_blank(i)

# advance past all consecutive "from __future__ import ..."
while i < n and re.match(r'\s*from\s+__future__\s+import\b', lines[i]):
    i += 1

need_logging = 'import logging' not in s
need_logger  = re.search(r'^\s*logger\s*=\s*logging\.getLogger\(__name__\)', s, re.M) is None

if need_logging:
    lines.insert(i, 'import logging\n'); i += 1
if need_logger:
    lines.insert(i, 'logger = logging.getLogger(__name__)\n')

open(p, 'w', encoding='utf-8').write(''.join(lines))
print('patched')
PY

python -m py_compile production_engine/routers/previews.py && echo "compile OK"
