#!/usr/bin/env bash
set -euo pipefail

ROOT="${1:-.}"

# Βρες το βασικό HTML του dashboard (εκεί που είχαμε περάσει το history patch)
CAND=( "$ROOT/templates/auth.html" "$ROOT/static/dashboard.html" )
FILE=""
for p in "${CAND[@]}"; do [[ -f "$p" ]] && FILE="$p" && break; done
if [[ -z "$FILE" ]]; then
  FILE="$(grep -RIl --include='*.html' 'history-grid' "$ROOT" 2>/dev/null | head -n1 || true)"
fi
[[ -z "$FILE" ]] && { echo "❌ Δεν βρήκα dashboard html (με history-grid)."; exit 1; }

cp -v "$FILE" "$FILE.bak.$(date +%Y%m%d-%H%M%S)"

# 1) CSS: κρύψε το παλιό grid & βελτίωσε το ιστορικό
# 2) Προσθήκη strip 5 τελευταίων μέσα στο preview
# 3) Ομορφιά στο πλήρες ιστορικό
awk -v now="$(date +%Y-%m-%dT%H:%M:%S)" '
BEGIN{patched=0}
{
  print $0
}
/<\/head>/ && patched==0 {
  print "<style id=\"history-ui-beautify\">"
  print "  /* "+now+" — UI patch */"
  print "  /* Κρύψε το παλιό μεγάλο grid κάτω από τα προϊόντα */"
  print "  #history-grid{ display:none !important; }"
  print ""
  print "  /* Strip 5 τελευταίων μέσα στο Preview */"
  print "  #history-strip{ display:flex; gap:10px; padding:8px 0; overflow-x:auto; }"
  print "  #history-strip img{ width:80px; height:80px; object-fit:cover; border-radius:12px; box-shadow:0 2px 12px rgba(0,0,0,.25); }"
  print ""
  print "  /* Πλήρες Ιστορικό (σελίδα/section ιστορικού) */"
  print "  [data-history-grid], #full-history-grid{"
  print "    display:grid; grid-template-columns:repeat(auto-fill,minmax(160px,1fr)); gap:12px;"
  print "  }"
  print "  [data-history-grid] a, #full-history-grid a{"
  print "    position:relative; display:block; background:#111; border-radius:12px; overflow:hidden;"
  print "  }"
  print "  [data-history-grid] img, #full-history-grid img{ width:100%; aspect-ratio:1/1; object-fit:cover; display:block; }"
  print "  [data-history-grid] a::after, #full-history-grid a::after{"
  print "    content: attr(data-id); position:absolute; bottom:6px; right:8px; font-size:10px; color:#fff9;"
  print "  }"
  print "</style>"
  patched=1
}
END{}' "$FILE" > "$FILE.tmp1"

# Script που φτιάχνει τη μικρή ταινία (strip) στο Preview + ομορφαίνει/γεμίζει το πλήρες ιστορικό
awk -v now="$(date +%Y-%m-%dT%H:%M:%S)" '
BEGIN{patched=0}
{
  print $0
}
/<\/body>/ && patched==0 {
  print "<script id=\"history-ui-beautify-js\">"
  print "(()=>{"
  print "  const token = new URLSearchParams(location.search).get(\"token\");"
  print "  const api = (p)=>fetch(p,{headers:{Authorization:`Bearer ${token}`}});"
  print ""
  print "  function injectStrip(){"
  print "    // Βρες το panel που γράφει «Κάνε Preview για να εμφανιστεί εδώ η εικόνα»"
  print "    const hint = Array.from(document.querySelectorAll(\"div\")).find(d=>d.textContent && d.textContent.includes(\"Κάνε Preview\"));"
  print "    if(!hint) return;"
  print "    let strip = document.getElementById(\"history-strip\");"
  print "    if(!strip){"
  print "      strip = document.createElement(\"div\");"
  print "      strip.id = \"history-strip\";"
  print "      // Βάλτο μέσα στο ίδιο container με το preview"
  print "      (hint.parentElement||hint).appendChild(strip);"
  print "    }"
  print "    strip.innerHTML = \"\";"
  print "    api(\"/previews/committed?limit=5\").then(r=>r.json()).then(list=>{"
  print "      list.slice(0,5).forEach(x=>{"
  print "        const img = new Image();"
  print "        img.loading = \"lazy\";"
  print "        img.src = `/post_${x.id}.jpg`;"
  print "        img.alt = x.id;"
  print "        img.title = x.id;"
  print "        strip.appendChild(img);"
  print "      });"
  print "    }).catch(()=>{});"
  print "  }"
  print ""
  print "  // Δημιούργησε/γέμισε το πλήρες ιστορικό όπου υπάρχει placeholder"
  print "  window.loadHistory = function(){"
  print "    const host = document.querySelector(\"[data-history-grid]\") || document.getElementById(\"full-history-grid\") || document.getElementById(\"history-grid\");"
  print "    if(!host) return;"
  print "    host.innerHTML = \"\";"
  print "    api(\"/previews/committed?limit=60\").then(r=>r.json()).then(list=>{"
  print "      list.forEach(x=>{"
  print "        const a = document.createElement(\"a\");"
  print "        a.href = `/post_${x.id}.jpg`;"
  print "        a.target = \"_blank\";"
  print "        a.setAttribute(\"data-id\", x.id);"
  print "        const img = new Image();"
  print "        img.loading = \"lazy\";"
  print "        img.src = `/post_${x.id}.jpg`;"
  print "        img.alt = x.id;"
  print "        a.appendChild(img);"
  print "        host.appendChild(a);"
  print "      });"
  print "    }).catch(()=>{});"
  print "  };"
  print ""
  print "  // Μην ξαναδείχνεις το μεγάλο grid κάτω από τα προϊόντα"
  print "  const big = document.getElementById(\"history-grid\");"
  print "  if(big) big.style.display = \"none\";"
  print ""
  print "  // Ξεκίνα το strip στο Preview"
  print "  injectStrip();"
  print ""
  print "  // Αν πατήσεις το tab \"Ιστορικό\", γέμισέ το όμορφα"
  print "  document.addEventListener(\"click\", (e)=>{"
  print "    const t = e.target.closest(\"a,button,div\");"
  print "    if(!t) return;"
  print "    if(String(t.textContent||\"\").trim().toLowerCase().includes(\"ιστορικό\")){"
  print "      setTimeout(()=>window.loadHistory(), 200);"
  print "    }"
  print "  });"
  print ""
  print "})();"
  print "</script>"
  patched=1
}
END{}' "$FILE.tmp1" > "$FILE.tmp2"

mv -f "$FILE.tmp2" "$FILE"
rm -f "$FILE.tmp1"

echo "✅ Έτοιμο: $FILE"
echo "👉 Κάνε hard refresh (Ctrl+F5). Στο Preview θα βλέπεις strip με τα 5 τελευταία."
echo "👉 Στη σελίδα/καρτέλα «Ιστορικό» το grid θα είναι πιο καθαρό/όμορφο."
