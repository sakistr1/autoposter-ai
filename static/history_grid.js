(()=>{ 
  const q=(s,r=document)=>r.querySelector(s);
  const hrefOf=x=>x.absolute_url||x.post_url||`/post_${x.id}.jpg`;
  const imgOf =x=>x.thumb_url   ||x.post_url||`/post_${x.id}.jpg`;
  async function loadHistory(limit=48,offset=0){
    const grid=q('#history-grid')||document.body.appendChild(Object.assign(document.createElement('div'),{id:'history-grid'}));
    grid.innerHTML='<div style="opacity:.6">Φόρτωση...</div>';
    try{
      const r=await fetch(`/previews/committed?limit=${limit}&offset=${offset}`);
      if(!r.ok) throw new Error(`HTTP ${r.status}`);
      const arr=await r.json();
      grid.innerHTML = (Array.isArray(arr)&&arr.length?arr.map(x=>(
        `<a href="${hrefOf(x)}" target="_blank" rel="noopener"><img loading="lazy" src="${imgOf(x)}" alt="post"></a>`
      )).join(''):'<div style="opacity:.6">Δεν υπάρχουν posts ακόμα.</div>');
    }catch(e){ grid.innerHTML=`<div style="color:#f66">Σφάλμα: ${e.message||e}</div>`; }
  }
  document.addEventListener('DOMContentLoaded',()=>loadHistory());
  window.loadHistory=loadHistory;
})();
