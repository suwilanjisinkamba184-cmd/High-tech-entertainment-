(()=>{'use strict';
const db=window.HTE_SUPABASE_CLIENT;
const selects=[...document.querySelectorAll('[data-artist-select]')];
if(!db||!selects.length)return;
(async()=>{
  try{
    const {data,error}=await db.from('artists').select('id,name').eq('is_published',true).order('name',{ascending:true});
    if(error)throw error;
    for(const select of selects){
      const current=select.value;
      const first=select.options[0]?.outerHTML||'<option value="">No profile link / collaboration</option>';
      select.innerHTML=first+(data||[]).map(artist=>'<option value="'+String(artist.id).replace(/[^a-f0-9-]/gi,'')+'">'+String(artist.name||'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]))+'</option>').join('');
      if([...select.options].some(option=>option.value===current))select.value=current;
      select.disabled=false;
    }
  }catch(error){
    console.warn('HTE artist selector could not load profiles:',error);
    for(const select of selects){select.disabled=false;select.title='Artist profiles could not be loaded. You can save without linking a profile.'}
  }
})();
})();