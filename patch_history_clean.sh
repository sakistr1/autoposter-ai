#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

# 1) Πού είναι το history.html
HIST=""
if [[ -f "$ROOT/templates/history.html" ]]; then
  HIST="$ROOT/templates/history.html"
elif [[ -f "$ROOT/static/history.html" ]]; then
  HIST="$ROOT/static/history.html"
else
  # Αν δεν υπάρχει, το δημιουργούμε στο static/
  mkdir -p "$ROOT/static"
  HIST="$ROOT/static/history.html"
  cat > "$HIST" <<'HTML'
<!doctype html><html lang="el"><head>
<meta charset="utf-8"/><meta name="viewport" content="width=device-width,initial-scale=1"/>
<title>Ιστορικό</title>
<link rel="stylesheet" href="/static/ap_history.css?v=__STAMP__">
</head><body>
<div id="history-root">
  <h2 style="margin:12px 0">Ιστορικό</h2>
  <div class="ap-pager"><button id="hp-prev" class="ap-btn" disabled>◀ Προηγούμενα</button><button id="hp-next" class="ap-btn">Επόμενα ▶</button></div>
  <div id="histGrid" class="ap-grid"></div>
</div>
<script src="/static/history_page.js?v=__STAMP__"></script>
</body></html>
HTML
fi

echo "→ Χρησιμοποιώ: $HIST"
cp -v "$HIST" "$HIST.bak.$(date +%Y%m%d-%H%M%S)"

# 2) CSS για ιστορικό
mkdir -p "$ROOT/static"
cat > "$ROOT/static/ap_history.css" <<'CSS'
#history-root{padding:16px}
.ap-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(160px,1fr));gap:12px}
.ap-grid a{display:block;aspect-ratio:1;border-radius:12px;overflow:hidden;background:#0e0e10;border:1px solid #232323}
.ap-grid img{width:100%;height:100%;object-fit:cover;display:block}
.ap-pager{display:flex;align-items:center;gap:12px;margin:8px 0}
.ap-btn{background:#1f2937;color:#cbd5e1;border:0;padding:6px 10px;border-radius:10px;cursor:pointer}
.ap-btn:disabled{opacity:.5;cursor:not-allowed}
CSS

# 3) JS για ιστορικό
cat > "$ROOT/static/history_page.js" <<'JS'
(()=>{ 'use strict';
  const $=s=>document.querySelector(s);
  const qs=new URLSearchParams(location.search);
  const tkParam=qs.get('token');
  if(tkParam) localStorage.setItem('token', tkParam);
  const token = tkParam || localStorage.getItem('token') || localStorage.getItem('autoposter_token') || '';
  const headers = token ? { Authorization: 'Bearer '+token } : {};

  const grid = $('#histGrid');
  const btnPrev = $('#hp-prev');
  const btnNext = $('#hp-next');

  let offset = 0;
  const limit = 24;

  const abs2rel = u => (u||'').replace(/^https?:\/\/[^/]+/,'');
  const fmt = v => { try{ return new Date(v).toLocaleString(); }catch{ return ''; } };

  function normalize(data){
    const list = Array.isArray(data) ? data : (data.items || data.results || data.committed || data.images || []);
    return list.map(x=>{
      if(typeof x==='string') return {url:x, created_at:null};
      const url = x.absolute_url || x.post_url || x.url || x.final_url || '';
      return {url, created_at: x.created_at || x.time || null};
    }).filter(i=>i.url);
  }

  async function load(){
    if(!grid) return;
    grid.innerHTML = '<div style="color:#94a3b8">Φόρτωση…</div>';
    try{
      const r = await fetch(`/previews/committed?limit=${limit}&offset=${offset}`, { headers });
      const j = r.ok ? await r.json() : [];
      const items = normalize(j);
      grid.innerHTML = '';
      if(items.length===0){
        grid.innerHTML = '<div style="color:#94a3b8">Δεν βρέθηκαν posts.</div>';
      }else{
        for(const it of items){
          const wrap=document.createElement('div'); wrap.style.display='flex'; wrap.style.flexDirection='column'; wrap.style.gap='4px';
          const a=document.createElement('a'); a.href=abs2rel(it.url); a.target='_blank'; a.rel='noopener';
          const img=document.createElement('img'); img.src=abs2rel(it.url); img.loading='lazy';
          a.appendChild(img);
          const cap=document.createElement('div'); cap.style.color='#94a3b8'; cap.style.fontSize='12px'; cap.textContent=it.created_at?fmt(it.created_at):'';
          wrap.appendChild(a); wrap.appendChild(cap); grid.appendChild(wrap);
        }
      }
      btnPrev && (btnPrev.disabled = offset<=0);
    }catch(e){
      grid.innerHTML = '<div style="color:#ef4444">Σφάλμα φόρτωσης ιστορικού</div>';
      console.warn(e);
    }
  }

  btnPrev && (btnPrev.onclick = ()=>{ if(offset>=limit){ offset -= limit; load(); } });
  btnNext && (btnNext.onclick = ()=>{ offset += limit; load(); });

  if(document.readyState==='loading'){ document.addEventListener('DOMContentLoaded', load); }
  else{ load(); }
})();
JS

# 4) Καθάρισε παλιά includes και βεβαιώσου ότι φορτώνει τα νέα αρχεία
stamp="$(date +%s)"
# a) βγάλε _history_inline.* από το history.html
sed -i -E 's#<link[^>]*_history_inline\.css[^>]*>##g; s#<script[^>]*_history_inline\.js[^<]*</script>##g' "$HIST" || true

# b) αν λείπουν τα placeholders, πρόσθεσέ τα
grep -q 'id="histGrid"' "$HIST" || sed -i 's#</body>#<div id="history-root">\n  <h2 style="margin:12px 0">Ιστορικό</h2>\n  <div class="ap-pager"><button id="hp-prev" class="ap-btn" disabled>◀ Προηγούμενα</button><button id="hp-next" class="ap-btn">Επόμενα ▶</button></div>\n  <div id="histGrid" class="ap-grid"></div>\n</div>\n</body>#' "$HIST"

# c) βεβαιώσου ότι γίνεται include CSS/JS μας (με cache buster)
grep -q 'ap_history.css' "$HIST" || sed -i "s#</head>#<link rel=\"stylesheet\" href=\"/static/ap_history.css?v=${stamp}\">\n</head>#" "$HIST"
grep -q 'history_page.js' "$HIST" || sed -i "s#</body>#<script src=\"/static/history_page.js?v=${stamp}\"></script>\n</body>#" "$HIST"

# d) αν υπάρχει παλιό query param v=..., ανανέωσέ το
sed -i -E "s#(ap_history\.css\?v=)[0-9]+#\1${stamp}#g" "$HIST"
sed -i -E "s#(history_page\.js\?v=)[0-9]+#\1${stamp}#g" "$HIST"

echo "✅ Έτοιμο. Άνοιξε: /history.html?token=<JWT>"
