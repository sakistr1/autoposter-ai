#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"
DASH="$ROOT/static/dashboard.html"
HIST_T="$ROOT/templates/history.html"
HIST_S="$ROOT/static/history.html"

[[ -f "$DASH" ]] || { echo "❌ Δεν βρέθηκε $DASH"; exit 1; }

ts() { date +%s; }

# -----------------------------
# 1) Γράψε/ανανεώσε τα αρχεία CSS/JS που χρειαζόμαστε
# -----------------------------
mkdir -p "$ROOT/static"

cat > "$ROOT/static/ap_history.css" <<'CSS'
#recent-strip{display:flex;gap:8px;margin-top:12px;flex-wrap:wrap}
#recent-strip a{display:block;width:72px;height:72px;border-radius:8px;overflow:hidden;background:#111}
#recent-strip img{width:100%;height:100%;object-fit:cover;display:block}
CSS

cat > "$ROOT/static/ap_recent.js" <<'JS'
(()=>{ try {
  const u=new URL(location.href); const tk=u.searchParams.get('token');
  if(tk) localStorage.setItem('autoposter_token',tk);
  const token=tk||localStorage.getItem('autoposter_token')||'';
  const headers= token? {Authorization:`Bearer ${token}`} : {};

  // 1) Προτίμησε ρητό anchor
  const anchor = document.getElementById('history-anchor');

  // 2) Fallback σε γνωστά preview containers
  const preview = anchor ||
    document.querySelector('[data-preview]') ||
    document.querySelector('#preview') ||
    document.querySelector('.preview-panel') ||
    document.querySelector('#previewCanvas') ||
    document.querySelector('#preview-container');

  if(!preview) return;

  // Αν υπάρχει anchor, θα ζωγραφίσουμε ΜΕΣΑ στο anchor (όχι πάνω στο preview)
  const mount = anchor || preview.parentNode;

  let strip=document.getElementById('recent-strip');
  if(!strip){
    strip=document.createElement('div'); strip.id='recent-strip';
    if(anchor){
      anchor.replaceChildren(strip);
    }else{
      preview.parentNode.insertBefore(strip, preview.nextSibling);
    }
  } else {
    strip.textContent='';
  }

  fetch('/previews/committed?limit=5',{headers})
    .then(r=>r.ok?r.json():[])
    .then(list=>{
      list.forEach(x=>{
        const id=x.id, href=x.absolute_url||x.post_url||`/post_${id}.jpg`, src=x.thumb_url||x.post_url||`/post_${id}.jpg`;
        const a=document.createElement('a'); a.href=href; a.target='_blank';
        const img=document.createElement('img'); img.loading='lazy'; img.alt=`post ${id}`; img.src=src;
        a.appendChild(img); strip.appendChild(a);
      });
    }).catch(()=>{});
} catch(e){ console.warn('ap_recent failed',e); }})();
JS

cat > "$ROOT/static/ap_history.js" <<'JS'
(()=>{ try {
  const u=new URL(location.href); const tk=u.searchParams.get('token');
  if(tk) localStorage.setItem('autoposter_token',tk);
  const token=tk||localStorage.getItem('autoposter_token')||'';
  const headers= token? {Authorization:`Bearer ${token}`} : {};

  let root=document.getElementById('history-root');
  if(!root){
    root=document.createElement('div'); root.id='history-root';
    const pager=document.createElement('div'); pager.className='ap-pager';
    const prev=document.createElement('button'); prev.className='ap-btn'; prev.id='hp-prev'; prev.textContent='‹';
    const info=document.createElement('span'); info.id='hp-info';
    const next=document.createElement('button'); next.className='ap-btn'; next.id='hp-next'; next.textContent='›';
    pager.append(prev,info,next);
    const grid=document.createElement('div'); grid.id='history-grid'; grid.className='ap-grid';
    (document.querySelector('main')||document.body).appendChild(root); root.append(pager,grid);
  }
  const grid=document.getElementById('history-grid'), prev=document.getElementById('hp-prev'), next=document.getElementById('hp-next'), info=document.getElementById('hp-info');
  const hrefOf=x=>x.absolute_url||x.post_url||`/post_${x.id}.jpg`, imgOf=x=>x.thumb_url||x.post_url||`/post_${x.id}.jpg`;
  let offset=0, limit=24;
  function render(list){ grid.innerHTML=''; list.forEach(x=>{ const a=document.createElement('a'); a.href=hrefOf(x); a.target='_blank'; const img=document.createElement('img'); img.loading='lazy'; img.alt=`post ${x.id}`; img.src=imgOf(x); a.appendChild(img); grid.appendChild(a); }); if(info) info.textContent=`offset ${offset}`; if(prev) prev.disabled=offset<=0; if(next) next.disabled=list.length<limit; }
  async function load(){ try{ const r=await fetch(`/previews/committed?limit=${limit}&offset=${offset}`,{headers}); render(r.ok?await r.json():[]);}catch(_){ render([]);} }
  if(prev) prev.addEventListener('click',()=>{ offset=Math.max(0,offset-limit); load(); });
  if(next) next.addEventListener('click',()=>{ offset+=limit; load(); });
  load();
} catch(e){ console.warn('ap_history failed',e); }})();
JS

# -----------------------------
# 2) Backup dashboard και καθάρισε τα παλιά history includes
# -----------------------------
cp -v "$DASH" "$DASH.bak.$(ts)"

# βγάλε τα παλιά history scripts/css που μπλέκουν
sed -i -E '/_history_inline\.css/d; /_history_inline\.js/d; /recent_strip_safe\.js/d; /history_grid_safe\.js/d' "$DASH" || true

# βάλε CSS και JS με cache-buster
grep -q 'ap_history.css' "$DASH" || sed -i "/<\/head>/i\\<link rel=\"stylesheet\" href=\"/static/ap_history.css?v=$(ts)\">" "$DASH"
grep -q 'ap_recent.js'  "$DASH" || sed -i "/<\/body>/i\\<script src=\"/static/ap_recent.js?v=$(ts)\"></script>" "$DASH"

# προληπτικό no-op των παλιών loadHistory* (αν υπάρχουν αλλού στο αρχείο)
awk '
  BEGIN{printed=0}
  {print}
  END{
    print "<script>document.addEventListener(\"DOMContentLoaded\",function(){";
    print "  try{ window.loadHistory=function(){}; window.loadHistoryBig=function(){}; }catch(e){}";
    print "});</script>";
  }' "$DASH" > "$DASH.__tmp" && mv "$DASH.__tmp" "$DASH"

# -----------------------------
# 3) Βάλε ρητό anchor ΚΑΤΩ από το preview
#    Προσπάθησε να τοποθετήσεις μετά από γνωστά preview containers.
#    Αν δεν βρεθούν, τοποθέτησέ το πριν το </main> ή πριν το </body>.
# -----------------------------
if ! grep -q 'id="history-anchor"' "$DASH"; then
  # Προσπάθεια 1: μετά από γραμμή που έχει id/class με "preview"
  if grep -nE '<[^>]+(id|class)="[^"]*preview[^"]*"' "$DASH" >/dev/null; then
    ln=$(grep -nE '<[^>]+(id|class)="[^"]*preview[^"]*"' "$DASH" | head -n1 | cut -d: -f1)
    awk -v ln="$ln" 'NR==ln{print; print "<div id=\"history-anchor\"></div>"; next} {print}' "$DASH" > "$DASH.__tmp" && mv "$DASH.__tmp" "$DASH"
    echo "→ Τοποθετήθηκε anchor μετά από preview-line $ln"
  # Προσπάθεια 2: μετά από πρώτο <canvas>
  elif grep -n '<canvas' "$DASH" >/dev/null; then
    ln=$(grep -n '<canvas' "$DASH" | head -n1 | cut -d: -f1)
    awk -v ln="$ln" 'NR==ln{print; print "<div id=\"history-anchor\"></div>"; next} {print}' "$DASH" > "$DASH.__tmp" && mv "$DASH.__tmp" "$DASH"
    echo "→ Τοποθετήθηκε anchor μετά από πρώτο <canvas>"
  # Προσπάθεια 3: πριν το </main>
  elif grep -n '</main>' "$DASH" >/dev/null; then
    sed -i '0,/<\/main>/{s//<div id="history-anchor"><\/div>\n<\/main>/}' "$DASH"
    echo "→ Τοποθετήθηκε anchor πριν το </main>"
  else
    # Προσπάθεια 4: πριν το </body> ως έσχατο
    sed -i '0,/<\/body>/{s//<div id="history-anchor"><\/div>\n<\/body>/}' "$DASH"
    echo "→ Τοποθετήθηκε anchor πριν το </body>"
  fi
fi

# -----------------------------
# 4) Σελίδα Ιστορικό (αν χρησιμοποιείς)
# -----------------------------
for H in "$HIST_T" "$HIST_S"; do
  [[ -f "$H" ]] || continue
  cp -v "$H" "$H.bak.$(ts)"
  sed -i -E '/_history_inline\.css/d; /_history_inline\.js/d; /history_grid_safe\.js/d' "$H" || true
  grep -q 'ap_history.css' "$H" || sed -i "/<\/head>/i\\<link rel=\"stylesheet\" href=\"/static/ap_history.css?v=$(ts)\">" "$H"
  grep -q 'ap_history.js' "$H" || sed -i "/<\/body>/i\\<script src=\"/static/ap_history.js?v=$(ts)\"></script>" "$H"
  grep -q 'id="history-root"' "$H" || sed -i '/<body[^>]*>/a\<div id="history-root"></div>' "$H"
done

echo "✅ Έτοιμο. Άνοιξε /static/dashboard.html?token=<TOKEN>&v=$(ts) και κάνε Ctrl+F5."
