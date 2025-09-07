(function(){
  const TOKEN = new URLSearchParams(location.search).get('token');
  const AUTHZ = TOKEN ? {'Authorization':'Bearer '+TOKEN} : {};

  async function getCommitted(limit=60, offset=0){
    try{
      const r = await fetch(`/previews/committed?limit=${limit}&offset=${offset}`, {headers: AUTHZ});
      if(!r.ok) return {items:[], total:0};
      const data = await r.json();
      const items = Array.isArray(data) ? data : (data.items || []);
      const total = (data.total ?? items.length);
      return {items, total};
    }catch(_){ return {items:[], total:0};}
  }

  const idOf = (item) => (item?.id) || ((item?.url||'').match(/post_(\d+)/)?.[1]) || String(item).replace(/^\D+/,'');
  const postUrl = (id) => `/post_${id}.jpg`;
  const prevUrl = (id) => `/previews/preview/${id}`;

  // ---- MINI HISTORY κάτω από το Preview (Editor) ----
  function mountMini(){
    if(document.getElementById('mini-history-row')) return;

    // Βρες το κείμενο “Κάνε Preview … η εικόνα” και πάρε τον container του Preview
    let marker = Array.from(document.querySelectorAll('*')).find(el => /Κάνε\s+Preview/i.test(el.textContent||''));
    if(!marker) return;
    let panel = marker.closest('section, .card, .panel, .box, .container, .content') || marker.parentElement;
    if(!panel) return;

    // Φτιάξε host ακριβώς ΚΑΤΩ από το preview panel
    const host = document.createElement('div');
    host.id = 'mini-history-row';
    host.className = 'mini-history-row';
    panel.insertAdjacentElement('afterend', host);

    getCommitted(5,0).then(({items})=>{
      host.innerHTML = (items.slice(0,5).map(it=>{
        const id = idOf(it);
        const src = postUrl(id), fallback = prevUrl(id);
        return `<a class="mini-thumb" href="${src}" target="_blank">
                  <img loading="lazy" src="${src}" onerror="this.onerror=null;this.src='${fallback}'" alt="post ${id}">
                </a>`;
      }).join('')) || '';
    });
  }

  // ---- GRID με βελάκια ΜΟΝΟ στη σελίδα “Ιστορικό” ----
  function mountHistoryGrid(){
    const root = document.querySelector('#history-grid,[data-history-root]');
    if(!root) return;      // δεν είναι σελίδα ιστορικού

    let page=0, pageSize=20, cached=[], total=0;
    const prevBtn = document.getElementById('hist-prev');
    const nextBtn = document.getElementById('hist-next');

    async function load(){
      if(cached.length===0){
        const out = await getCommitted(200,0);
        cached = out.items || [];
        total  = out.total || cached.length;
      }
      render();
    }
    function render(){
      const start = page * pageSize;
      const slice = cached.slice(start, start + pageSize);
      root.innerHTML = slice.map(it=>{
        const id = idOf(it);
        const src = postUrl(id), fallback = prevUrl(id);
        return `<a class="hist-card" href="${src}" target="_blank">
                  <img loading="lazy" src="${src}" onerror="this.onerror=null;this.src='${fallback}'" alt="post ${id}">
                </a>`;
      }).join('') || `<div class="hist-empty">— Δεν υπάρχουν posts —</div>`;
      if(prevBtn) prevBtn.disabled = (page===0);
      if(nextBtn) nextBtn.disabled = ((page+1)*pageSize >= cached.length);
    }

    prevBtn?.addEventListener('click', ()=>{ if(page>0){ page--; render(); }});
    nextBtn?.addEventListener('click', ()=>{ if((page+1)*pageSize < cached.length){ page++; render(); }});

    load();
  }

  // Εκκίνηση
  document.addEventListener('DOMContentLoaded', ()=>{
    mountMini();        // μόνο στον Editor θα βρει marker και θα τοποθετηθεί
    mountHistoryGrid(); // μόνο αν υπάρχει #history-grid (σελίδα Ιστορικού)
  });
})();
