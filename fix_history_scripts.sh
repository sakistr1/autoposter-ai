#!/usr/bin/env bash
set -euo pipefail

DASH="static/dashboard.html"
HIST="templates/history.html"
TS=$(date +%s)

echo "→ Backups..."
cp -v "$DASH" "$DASH.bak.$TS"
cp -v "$HIST" "$HIST.bak.$TS"

echo "→ Καθαρίζω παλιά history scripts από dashboard..."
# σβήσε γραμμές με _history_inline, loadHistory, recent_strip(παλιά)
sed -i -E '/_history_inline\.js|history_inline|loadHistory\(|window\.loadHistory|recent_strip\.js/d' "$DASH"

echo "→ Καθαρίζω παλιά history scripts από history.html..."
sed -i -E '/_history_inline\.js|history_inline|loadHistory\(|window\.loadHistory/d' "$HIST"

echo "→ Γράφω πρόσφατη λωρίδα (dashboard) ..."
cat > static/recent_strip_safe.js <<'JS'
(()=>{try{
  const u=new URL(location.href), tk=u.searchParams.get('token');
  if(tk) localStorage.setItem('autoposter_token',tk);
  const token=tk||localStorage.getItem('autoposter_token')||'';
  const headers= token? {Authorization:`Bearer ${token}`} : {};

  function findPreviewPanel(){
    return document.querySelector('[data-preview]') ||
           document.querySelector('#preview') ||
           document.querySelector('.preview') ||
           [...document.querySelectorAll('div,section')]
             .find(el=>/Preview|Κάνε Preview/i.test(el.textContent||'') && el.getBoundingClientRect().height>120) ||
           document.body;
  }
  function ensureStrip(anchor){
    let strip=document.getElementById('recent-strip');
    if(!strip){
      strip=document.createElement('div'); strip.id='recent-strip';
      strip.style.cssText='display:flex;gap:8px;flex-wrap:wrap;align-items:center;margin-top:12px';
      const st=document.createElement('style');
      st.textContent='#recent-strip img{width:72px;height:72px;object-fit:cover;border-radius:10px;background:#111;box-shadow:0 1px 8px rgba(0,0,0,.3)}';
      document.head.appendChild(st);
    }
    anchor.parentNode.insertBefore(strip, anchor.nextSibling);
    return strip;
  }

  const hrefOf=x=>x.absolute_url||x.post_url||`/post_${x.id}.jpg`;
  const imgOf =x=>x.thumb_url||x.post_url||`/post_${x.id}.jpg`;

  async function render(){
    const anchor=findPreviewPanel();
    const strip=ensureStrip(anchor);
    strip.innerHTML='';
    try{
      const r=await fetch('/previews/committed?limit=5',{headers});
      if(!r.ok) return;
      const items=await r.json();
      for(const it of items){
        const a=document.createElement('a'); a.href=hrefOf(it); a.target='_blank'; a.rel='noreferrer';
        const img=document.createElement('img'); img.loading='lazy'; img.src=imgOf(it); img.alt=String(it.id);
        a.appendChild(img); strip.appendChild(a);
      }
    }catch(_){}
  }

  if(document.readyState==='loading') document.addEventListener('DOMContentLoaded',render); else render();
}catch(e){ console.error('recent_strip_safe failed',e); }})();
JS

echo "→ Γράφω grid ιστορικού (history.html) ..."
cat > static/history_grid_safe.js <<'JS'
(()=>{try{
  const $=(s,r=document)=>r.querySelector(s);
  const u=new URL(location.href), tk=u.searchParams.get('token');
  if(tk) localStorage.setItem('autoposter_token', tk);
  const token=tk||localStorage.getItem('autoposter_token')||'';
  const headers= token? {Authorization:`Bearer ${token}`} : {};

  const css=`
  #history-root{padding:16px}
  #history-toolbar{display:flex;gap:8px;justify-content:space-between;align-items:center;margin:8px 0 16px}
  #history-toolbar button{background:#1f2937;border:0;color:#e5e7eb;padding:6px 10px;border-radius:10px;cursor:pointer}
  #history-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(160px,1fr));gap:12px}
  #history-grid a{display:block;background:#0b0d10;border-radius:12px;overflow:hidden;box-shadow:0 1px 8px rgba(0,0,0,.25)}
  #history-grid img{width:100%;height:160px;object-fit:cover;display:block}
  `;
  const st=document.createElement('style'); st.textContent=css; document.head.appendChild(st);

  let root=$('#history-root');
  if(!root){
    root=document.createElement('div'); root.id='history-root';
    const h=document.createElement('h2'); h.textContent='Ιστορικό';
    const tb=document.createElement('div'); tb.id='history-toolbar';
    tb.innerHTML=`<button id="hp-prev">◀ Προηγούμενα</button><div></div><button id="hp-next">Επόμενα ▶</button>`;
    const grid=document.createElement('div'); grid.id='history-grid';
    root.append(h,tb,grid); document.body.appendChild(root);
  }
  const grid=$('#history-grid'), prev=$('#hp-prev'), next=$('#hp-next');
  if(!grid){ console.warn('no #history-grid'); return; }

  const hrefOf=x=>x.absolute_url||x.post_url||`/post_${x.id}.jpg`;
  const imgOf =x=>x.thumb_url||x.post_url||`/post_${x.id}.jpg`;

  async function getCommitted(limit=60, offset=0){
    try{
      const r=await fetch(`/previews/committed?limit=${limit}&offset=${offset}`,{headers});
      if(!r.ok) return [];
      return await r.json();
    }catch(e){ console.warn(e); return []; }
  }

  let offset=0;
  async function render(){
    const items=await getCommitted(60, offset);
    grid.innerHTML='';
    if(!items.length){ grid.innerHTML='<p style="padding:24px;color:#9ca3af">Δεν βρέθηκαν στοιχεία.</p>'; return; }
    const frag=document.createDocumentFragment();
    for(const it of items){
      const a=document.createElement('a'); a.href=hrefOf(it); a.target='_blank'; a.rel='noreferrer';
      const img=document.createElement('img'); img.loading='lazy'; img.src=imgOf(it); img.alt=String(it.id);
      a.appendChild(img); frag.appendChild(a);
    }
    grid.appendChild(frag);
  }

  if(prev) prev.onclick=()=>{ offset=Math.max(0,offset-60); render(); };
  if(next) next.onclick=async()=>{ const probe=await getCommitted(60,offset+60); if(probe.length) offset+=60; render(); };

  if(document.readyState==='loading') document.addEventListener('DOMContentLoaded',render); else render();
}catch(e){ console.error('history_grid_safe failed',e); }})();
JS

echo "→ Κάνω include τα νέα JS αν λείπουν..."
grep -q 'recent_strip_safe.js' "$DASH" || \
  sed -i "s#</body>#<script src=\"/static/recent_strip_safe.js?v=$TS\"></script>\n</body>#" "$DASH"

grep -q 'history_grid_safe.js' "$HIST" || \
  sed -i "s#</body>#<script src=\"/static/history_grid_safe.js?v=$TS\"></script>\n</body>#" "$HIST"

echo "→ Έλεγχος ότι γράφτηκαν σωστά (μέγεθος αρχείων):"
wc -c static/recent_strip_safe.js static/history_grid_safe.js

echo "✅ Τέλος. Κάνε hard refresh (Ctrl+F5). Αν ζητηθεί token:"
echo "   localStorage.setItem('autoposter_token','<TO-KEN>'); location.reload();"
