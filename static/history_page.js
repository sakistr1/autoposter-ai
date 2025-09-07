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
