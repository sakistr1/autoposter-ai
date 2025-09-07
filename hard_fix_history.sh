#!/usr/bin/env bash
set -euo pipefail
D="static/dashboard.html"
[ -f "$D" ] || { echo "❌ Δεν βρέθηκε $D"; exit 1; }
cp -v "$D" "$D.bak.$(date +%Y%m%d-%H%M%S)"

# 1) Σβήσε ΟΛΑ τα παλιά history includes
sed -i -E \
  -e '/_history_inline\.css/d' \
  -e '/_history_inline\.js/d' \
  -e '/recent_strip_safe\.js/d' \
  -e '/history_grid_safe\.js/d' \
  -e '/history_grid_safe\.css/d' \
  "$D"

# 2) Φάκελος static και νέα αρχεία CSS/JS
mkdir -p static

cat > static/ap_history.css <<'CSS'
#recent-strip{display:flex;gap:8px;margin-top:12px;flex-wrap:wrap}
#recent-strip a{display:block;width:72px;height:72px;border-radius:8px;overflow:hidden;background:#111}
#recent-strip img{width:100%;height:100%;object-fit:cover;display:block}
CSS

cat > static/ap_recent.js <<'JS'
(()=>{try{
  const u=new URL(location.href); const tk=u.searchParams.get('token');
  if(tk) localStorage.setItem('autoposter_token', tk);
  const token=tk||localStorage.getItem('autoposter_token')||'';
  const headers= token? {Authorization:`Bearer ${token}`} : {};

  // Ζωγράφισε ΜΟΝΟ αν υπάρχει ρητό anchor
  const anchor=document.getElementById('history-anchor');
  if(!anchor) return;

  let strip=document.getElementById('recent-strip');
  if(!strip){ strip=document.createElement('div'); strip.id='recent-strip'; anchor.replaceChildren(strip); }
  else { strip.textContent=''; }

  fetch('/previews/committed?limit=5',{headers})
    .then(r=>r.ok?r.json():[])
    .then(list=>{
      list.forEach(x=>{
        const id=x.id;
        const href=x.absolute_url||x.post_url||`/post_${id}.jpg`;
        const src=x.thumb_url||x.post_url||`/post_${id}.jpg`;
        const a=document.createElement('a'); a.href=href; a.target='_blank';
        const img=document.createElement('img'); img.loading='lazy'; img.alt=`post ${id}`; img.src=src;
        a.appendChild(img); strip.appendChild(a);
      });
    }).catch(()=>{});
}catch(e){console.warn('ap_recent failed',e);}})();
JS

# 3) Βάλε link στο CSS (αν λείπει)
grep -q 'ap_history.css' "$D" || sed -i '/<\/head>/i\<link rel="stylesheet" href="/static/ap_history.css?v='"$(date +%s)"'">' "$D"

# 4) Βάλε ρητό anchor ΚΑΤΩ από το preview
if ! grep -q 'id="history-anchor"' "$D"; then
  if grep -n '<canvas' "$D" >/dev/null; then
    ln=$(grep -n '<canvas' "$D" | head -n1 | cut -d: -f1)
    awk -v ln="$ln" 'NR==ln{print; print "<div id=\"history-anchor\"></div>"; next} {print}' "$D" > "$D.__tmp" && mv "$D.__tmp" "$D"
    echo "→ Τοποθετήθηκε anchor μετά από πρώτο <canvas>"
  elif grep -nE '<[^>]+(id|class)="[^"]*preview[^"]*"' "$D" >/dev/null; then
    ln=$(grep -nE '<[^>]+(id|class)="[^"]*preview[^"]*"' "$D" | head -n1 | cut -d: -f1)
    awk -v ln="$ln" 'NR==ln{print; print "<div id=\"history-anchor\"></div>"; next} {print}' "$D" > "$D.__tmp" && mv "$D.__tmp" "$D"
    echo "→ Τοποθετήθηκε anchor μετά από preview container"
  elif grep -n '</main>' "$D" >/dev/null; then
    sed -i '0,/<\/main>/{s//<div id="history-anchor"><\/div>\n<\/main>/}' "$D"
    echo "→ Τοποθετήθηκε anchor πριν το </main>"
  else
    sed -i '0,/<\/body>/{s//<div id="history-anchor"><\/div>\n<\/body>/}' "$D"
    echo "→ Τοποθετήθηκε anchor πριν το </body>"
  fi
fi

# 5) Βάλε το ap_recent.js πριν το </body>
grep -q 'ap_recent.js' "$D" || sed -i '/<\/body>/i\<script src="/static/ap_recent.js?v='"$(date +%s)"'"></script>' "$D"

# 6) Ακύρωσε ό,τι παλιό loadHistory* τυχόν έμεινε σε άλλα bundles
awk '
  {print}
  END{
    print "<script>document.addEventListener(\"DOMContentLoaded\",function(){";
    print "try{ window.loadHistory=function(){}; window.loadHistoryBig=function(){}; }catch(e){}";
    print "document.querySelectorAll(\"#history-grid,[data-history-grid],.history-grid\").forEach(n=>n.remove());";
    print "});</script>";
  }' "$D" > "$D.__tmp" && mv "$D.__tmp" "$D"

echo "✅ Τέλος. Άνοιξε τώρα: /static/dashboard.html?token=<TOKEN>&v=$(date +%s) και κάνε Ctrl+F5"
