#!/usr/bin/env bash
set -euo pipefail

F="production_engine/routers/previews.py"
[[ -f "$F" ]] || { echo "Missing $F"; exit 1; }

cp -a "$F" "$F.bak.$(date +%s)"

python3 - "$F" <<'PY'
from pathlib import Path
import re, sys

p = Path(sys.argv[1])
s = p.read_text(encoding="utf-8")

changed = False

# 1) Fix SQL: WHERE id=? (υπήρχε WHERE id= χωρίς ?)
pat_sql = re.compile(
    r"(UPDATE\s+committed_posts\s+SET\s+urls_json=\?,\s*created_at=strftime\('%s','now'\)\s+WHERE\s+id\s*=\s*)(?!\?)",
    flags=re.I
)
s_new, n = pat_sql.subn(r"\1?", s)
if n:
    s = s_new
    changed = True
    print(f"[fix] SQL UPDATE id placeholder -> applied {n} time(s)")

# 2) Video-branch: ensure_png try/except – βγάλε return από το except και βάλε return αμέσως ΜΕΤΑ το try/except
#    Ματσάρει block τύπου:
#    <indent>try:
#    <indent>    _ensure_png(preview_id)
#    <indent>except Exception as _e:
#    <indent>    logger.warning('ensure_png failed: %s', _e)
#    <indent>    return { ... }     <-- αυτό θα το βγάλουμε έξω
pat_try = re.compile(
    r"(?P<indent>^[ \t]*)try:\s*\n"
    r"(?P=indent)[ \t]*_ensure_png\(\s*preview_id\s*\)\s*\n"
    r"(?P=indent)[ \t]*except\s+Exception\s+as\s+[_a-zA-Z]\w*:\s*\n"
    r"(?P=indent)[ \t]*logger\.warning\([^ \n][^\n]*\)\s*\n"
    r"(?P<maybe_return>(?P=indent)[ \t]*return\s*\{[\s\S]*?\n(?P=indent)\}\s*\n)?",
    flags=re.M
)

def _move_return_out(m: re.Match) -> str:
    indent = m.group("indent")
    maybe = m.group("maybe_return") or ""
    # Καθάρισε τυχόν return μέσα στο except
    core = f"{indent}try:\n{indent}    _ensure_png(preview_id)\n{indent}except Exception as _e:\n{indent}    logger.warning('ensure_png failed: %s', _e)\n"
    # Αν δεν έχουμε ήδη return έξω, θα προσθέσουμε placeholder για εισαγωγή
    return core + f"{indent}# @@RETURN_OUTSIDE_TRY@@\n"

s2, n2 = pat_try.subn(_move_return_out, s)
if n2:
    s = s2
    changed = True
    print(f"[fix] ensure_png try/except normalized in video branch -> {n2} block(s)")

# Εισαγωγή του return dict αμέσως μετά το try/except (με σωστό indent)
# Θα πατήσει πάνω σε μεταβλητές: preview_id, dst, user (υπολογισμένες στο video branch)
ret_block = (
    "{indent}return {{\n"
    "{indent}    \"status\": \"ok\",\n"
    "{indent}    \"ok\": True,\n"
    "{indent}    \"preview_id\": preview_id,\n"
    "{indent}    \"committed_url\": f\"/static/generated/{dst.name}\",\n"
    "{indent}    \"absolute_url\": f\"http://127.0.0.1:8000/static/generated/{dst.name}\",\n"
    "{indent}    \"remaining_credits\": get_credits(user),\n"
    "{indent}}}\n"
)

def _insert_return_after(match: re.Match) -> str:
    block = match.group(0)
    # πάρε το indent από την πρώτη γραμμή
    first_line = block.splitlines()[0]
    indent = first_line[:len(first_line) - len(first_line.lstrip(" \t"))]
    return block.replace(f"{indent}# @@RETURN_OUTSIDE_TRY@@\n", ret_block.format(indent=indent))

s3, n3 = re.subn(r"(?m)^[ \t]*# @@RETURN_OUTSIDE_TRY@@\n", lambda m: _insert_return_after(m), s)
if n3:
    s = s3
    changed = True
    print(f"[fix] inserted return outside try -> {n3} place(s)")

# 3) Πέτα το λάθος endpoint: @router.post("/previews/regenerate{...}") block
def drop_decorator_block(src: str, deco_regex: str) -> tuple[str, int]:
    pat_start = re.compile(deco_regex, flags=re.M)
    count = 0
    while True:
        m = pat_start.search(src)
        if not m:
            break
        start = m.start()
        # βρες το επόμενο decorator ή EOF
        m2 = re.search(r"(?m)^\s*@router\.", src[m.end():])
        end = m.end() + (m2.start() if m2 else 0)
        # Αν δεν βρήκε επόμενο decorator, κόψε μέχρι τέλους
        if not m2:
            end = len(src)
        src = src[:start] + src[end:]
        count += 1
    return src, count

s4, n4 = drop_decorator_block(s, r'^\s*@router\.post\("/previews/regenerate[^"]*"\)')
if n4:
    s = s4
    changed = True
    print(f"[fix] removed bad /previews/regenerate{{id}} endpoint -> {n4} block(s)")

# 4) Πέτα το περιττό previews route για post_{id}.jpg
s5, n5 = drop_decorator_block(s, r'^\s*@router\.(get|head)\("/post_\{post_id\}\.jpg"\)')
if n5:
    s = s5
    changed = True
    print(f"[fix] removed /previews/post_{{id}}.jpg route(s) -> {n5} block(s)")

# Σώσε
if changed:
    Path(sys.argv[1]).write_text(s, encoding="utf-8")
    print("[ok] previews.py patched")
else:
    print("[info] Nothing to change (already patched)")
PY

# Έλεγχος σύνταξης
python -m py_compile production_engine/routers/previews.py && echo "compile OK"
