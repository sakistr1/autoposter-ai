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
