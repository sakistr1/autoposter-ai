#!/usr/bin/env bash
set -euo pipefail

# 1) Δημιούργησε απλή σελίδα ιστορικού
cat > static/history.html <<'HTML'
<!doctype html>
<html lang="el">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Ιστορικό</title>
<style>
:root { color-scheme: dark; }
body{margin:0;background:#0b0d10;color:#e5e7eb;font-family:system-ui,-apple-system,Segoe UI,Roboto,Ubuntu,"Helvetica Neue",Arial,"Noto Sans",sans-serif;}
.header{display:flex;justify-content:space-between;align-items:center;padding:14px 18px;border-bottom:1px solid #1f2937;background:#0f141a;position:sticky;top:0;z-index:10}
.header a.btn{background:#1f2937;padding:8px 12px;border-radius:10px;color:#e5e7eb;text-decoration:none}
.toolbar{display:flex;gap:8px;justify-content:space-between;align-items:center;padding:12px 18px}
.toolbar button{background:#1f2937;border:0;color:#e5e7eb;padding:8px 12px;border-radius:10px;cursor:pointer}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(180px,1fr));gap:12px;padding:0 18px 24px}
.card{background:#0f141a;border-radius:12px;overflow:hidden;box-shadow:0 1px 8px rgba(0,0,0,.25)}
.card img{width:100%;height:180px;object-fit:cover;display:block;background:#111}
.empty{padding:30px 18px;color:#9ca3af}
</style>
</head>
<body>
  <div class="header">
    <div>Ιστορικό</div>
    <div style="display:flex;gap:8px">
      <a class="btn" href="/dashboard.html">Dashboard</a>
    </div>
  </div>
  <div class="toolbar">
    <button id="hp-prev">◀ Προηγούμενα</button>
    <div id="hp-info"></div>
    <button id="hp-next">Επόμενα ▶</button>
  </div>
  <div id="history-grid" class="grid" aria-live="polite"></div>

<script>
(function(){
  const url=new URL(location.href);
  const tk=url.searchParams.get('token');
  if(tk) localStorage.setItem('autoposter_token', tk);
  const token = tk || localStorage.getItem('autoposter_token') || '';
  const headers = token ? { Authorization: 'Bearer '+token } : {};
  const grid = document.getElementById('history-grid');
  const info = document.getElementById('hp-info');
  const btnPrev = document.getElementById('hp-prev');
  const btnNext = document.getElementById('hp-next');
  let offset = 0, limit = 60;

  const hrefOf = it => (it && (it.absolute_url||it.post_url)) || ('/post_'+it.id+'.jpg');
  const imgOf  = it => (it && (it.thumb_url||it.post_url)) || ('/post_'+it.id+'.jpg');

  async function fetchPage(){
    try{
      const r = await fetch('/previews/committed?limit='+limit+'&offset='+offset,{headers});
      if(!r.ok) return [];
      return await r.json();
    }catch{ return []; }
  }

  function renderItems(items){
    grid.innerHTML='';
    if(!items.length){
      grid.innerHTML = '<div class="empty">Δεν βρέθηκαν στοιχεία.</div>';
      return;
    }
    const frag = document.createDocumentFragment();
    for(const it of items){
      const a = document.createElement('a');
      a.className='card'; a.href=hrefOf(it); a.target='_blank'; a.rel='noreferrer';
      const img = new Image(); img.loading='lazy'; img.src=imgOf(it); img.alt=String(it.id||'post');
      a.appendChild(img); frag.appendChild(a);
    }
    grid.appendChild(frag);
    info.textContent = 'offset '+offset;
  }

  async function load(){
    const items = await fetchPage();
    renderItems(items);
  }

  btnPrev.addEventListener('click', ()=>{ offset = Math.max(0, offset - limit); load();});
  btnNext.addEventListener('click', async ()=>{
    const probe = await (async()=>{try{const r=await fetch('/previews/committed?limit='+limit+'&offset='+(offset+limit),{headers}); return r.ok?await r.json():[];}catch{return []}})();
    if(probe.length) offset += limit;
    load();
  });

  document.addEventListener('DOMContentLoaded', load);
})();
</script>
</body>
</html>
HTML

# 2) Κάνε το link "Ιστορικό" στο dashboard να δείχνει εδώ
sed -i -E '0,/<a([^>]*?)>([[:space:]]*Ιστορικό[[:space:]]*)<\/a>/{s//<a\1 href="\/static\/history.html">\2<\/a>/}' static/dashboard.html

echo "✅ Άνοιξε:  http://127.0.0.1:8000/static/history.html  (ή από το μενού Ιστορικό). Κάνε Ctrl+F5."
