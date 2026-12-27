(()=>{'use strict';
const db=window.HTE_SUPABASE_CLIENT;
if(!db)return;
const timeout=(promise,ms,message)=>Promise.race([Promise.resolve(promise),new Promise((_,reject)=>setTimeout(()=>reject(new Error(message)),ms))]);
const $=s=>document.querySelector(s);
const escape=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
let dialog;
async function founder(){
 const {data,error}=await timeout(db.auth.getSession(),12000,'Founder sign-in check timed out.');
 if(error)throw error;
 if(!data.session?.user)throw Error('Founder sign-in required.');
 const {data:allowed,error:roleError}=await timeout(db.rpc('hte_is_admin'),12000,'Founder permission check timed out.');
 if(roleError)throw roleError;
 if(allowed!==true)throw Error('Founder access required.');
}
function validYoutube(value){
 if(!value)return true;
 try{const u=new URL(value);return u.protocol==='https:'&&['youtube.com','www.youtube.com','m.youtube.com'].includes(u.hostname.toLowerCase())&&/^\/(?:channel\/UC[A-Za-z0-9_-]{20,}|@[^/?#]+|c\/[^/?#]+|user\/[^/?#]+)\/?$/.test(u.pathname)}catch{return false}
}
function validSpotify(value){
 if(!value)return true;
 try{const u=new URL(value);return u.protocol==='https:'&&u.hostname.toLowerCase()==='open.spotify.com'&&/^\/artist\/[A-Za-z0-9]+\/?$/.test(u.pathname)}catch{return false}
}
function ensureDialog(){
 if(dialog)return;
 dialog=document.createElement('dialog');dialog.className='hte-edit-dialog';
 dialog.innerHTML='<form method="dialog" class="hte-edit-card" id="hte-artist-links-form"><div class="eyebrow">FOUNDER STUDIO / ARTIST PROFILE</div><h2>Edit official profile links</h2><p class="muted small" data-artist-name></p><input type="hidden" name="id"><div class="field"><label for="hte-edit-artist-youtube">Official YouTube channel URL</label><input id="hte-edit-artist-youtube" name="youtube_url" type="url" maxlength="1000" placeholder="https://www.youtube.com/@artist"><small class="admin-field-help">Use a channel URL or @handle, not a video URL.</small></div><div class="field"><label for="hte-edit-artist-spotify">Official Spotify artist profile URL</label><input id="hte-edit-artist-spotify" name="spotify_url" type="url" maxlength="1000" placeholder="https://open.spotify.com/artist/…"><small class="admin-field-help">Use the artist profile link, not an album or track link.</small></div><div class="hte-edit-actions"><button type="button" class="btn" data-artist-cancel>Cancel</button><button type="submit" class="btn gold">Save profile links</button></div><p class="status" data-artist-status role="status" aria-live="polite"></p></form>';
 document.body.append(dialog);
 dialog.addEventListener('click',e=>{if(e.target===dialog)dialog.close();if(e.target.closest('[data-artist-cancel]'))dialog.close()});
 dialog.querySelector('form').addEventListener('submit',save);
}
async function openEditor(id){
 await founder();
 const {data,error}=await timeout(db.from('artists').select('id,name,youtube_url,spotify_url').eq('id',id).single(),12000,'Artist profile request timed out.');
 if(error)throw error;
 ensureDialog();
 const form=$('#hte-artist-links-form');
 form.elements.id.value=data.id;
 form.elements.youtube_url.value=data.youtube_url||'';
 form.elements.spotify_url.value=data.spotify_url||'';
 dialog.querySelector('[data-artist-name]').textContent=data.name;
 dialog.querySelector('[data-artist-status]').textContent='';
 dialog.showModal();
}
async function save(event){
 event.preventDefault();
 const form=event.currentTarget,button=form.querySelector('[type=submit]'),status=form.querySelector('[data-artist-status]');
 const youtube=String(form.elements.youtube_url.value||'').trim(),spotify=String(form.elements.spotify_url.value||'').trim();
 if(!validYoutube(youtube)){status.textContent='Enter an official YouTube channel URL or @handle.';status.className='status error';return}
 if(!validSpotify(spotify)){status.textContent='Enter an official Spotify artist profile URL.';status.className='status error';return}
 button.disabled=true;status.textContent='Saving profile links…';status.className='status';
 try{
  await founder();
  const {error}=await timeout(db.from('artists').update({youtube_url:youtube||null,spotify_url:spotify||null}).eq('id',form.elements.id.value),15000,'Artist profile update timed out.');
  if(error)throw error;
  status.textContent='Artist profile links saved.';status.className='status success';
  setTimeout(()=>{dialog.close();document.querySelector('#refresh-admin')?.click()},500);
 }catch(error){status.textContent=error.message||'Could not save artist profile links.';status.className='status error'}
 finally{button.disabled=false}
}
document.addEventListener('click',event=>{
 const button=event.target.closest('[data-artist-links]');
 if(!button)return;
 openEditor(button.dataset.artistLinks).catch(error=>alert(error.message||'Could not open artist profile editor.'));
});
})();