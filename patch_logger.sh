#!/usr/bin/env bash
set -euo pipefail
F="production_engine/routers/previews.py"

# 1) import logging αν λείπει
grep -q '^import logging' "$F" || sed -i '1i import logging' "$F"

# 2) module-level logger αν λείπει
grep -q '^logger\s*=' "$F" || sed -i '2i logger = logging.getLogger(__name__)' "$F"

python -m py_compile "$F" && echo "compile OK"
