(()=>{'use strict';const $=s=>document.querySelector(s),$$=s=>[...document.querySelectorAll(s)],C=window.HTE_SUPABASE_CONFIG||{};
document.querySelectorAll('form').forEach(form=>{if(!form.dataset.startedAt)form.dataset.startedAt=String(Date.now())});const db=window.supabase&&C.url&&C.publishableKey?window.supabase.createClient(C.url,C.publishableKey,{auth:{persistSession:true,autoRefreshToken:true,detectSessionInUrl:true,flowType:'pkce'}}):null;if(db)window.HTE_SUPABASE_CLIENT=db;if(db&&!window.__HTE_ERROR_REPORTER_LOADED){window.__HTE_ERROR_REPORTER_LOADED=true;const reporter=document.createElement('script');reporter.src=new URL('hte-error-reporter.js',document.currentScript?.src||location.href).href;reporter.defer=true;document.head.appendChild(reporter);}let session=null,profile=null,avatarDisplay='',tracks=[],artists=[],releases=[],founderAccess=false,founderRole='',authRevision=0;function withTimeout(promise,ms,message){let timer;return Promise.race([Promise.resolve(promise),new Promise((_,reject)=>{timer=window.setTimeout(()=>reject(new Error(message)),ms)})]).finally(()=>window.clearTimeout(timer))}function logDiagnostic(label,error){if(founderAccess)console.error(label,error)}const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c])),slugify=value=>String(value||'item').normalize('NFKD').replace(/[\u0300-\u036f]/g,'').toLowerCase().replace(/[^a-z0-9]+/g,'-').replace(/^-|-$/g,'').slice(0,70)||'item',staticArtistIds=(()=>{try{return new Set(JSON.parse($('#public-artists')?.dataset.staticArtistIds||'[]').map(String))}catch{return new Set()}})(),staticReleaseIds=(()=>{try{return new Set(JSON.parse($('#public-releases')?.dataset.staticReleaseIds||'[]').map(String))}catch{return new Set()}})(),staticTrackIds=(()=>{try{return new Set(JSON.parse($('#public-tracks')?.dataset.staticTrackIds||'[]').map(String))}catch{return new Set()}})(),admin=u=>!!u&&!!session&&u.id===session.user.id&&founderAccess,siteBasePath=()=>location.pathname.startsWith('/High-tech-entertainment-/')?'/High-tech-entertainment-/':'/',safeUiMessage=(value,fallback='Something went wrong. Please try again.')=>{const message=String(value??'');if(founderAccess)return message||fallback;if(/(?:PGRST|Postgrest|PostgreSQL|SQLSTATE|row.level security|permission denied|violates .* constraint|duplicate key|relation .* does not exist|column .* does not exist|invalid input syntax|JWT|supabase|failed to fetch|networkerror|typeerror|unexpected token|stack trace|HTTP\s*\d{3}|status code| at .*:\d+)/i.test(message))return /timeout|timed out/i.test(message)?'The request took too long. Check your connection and try again.':'Something went wrong. Please try again.';return message||fallback},notice=(el,s,type='')=>{if(type==='error')s=safeUiMessage(s);if(el){el.textContent=s;el.className='status '+type;const isError=type==='error';el.setAttribute('role',isError?'alert':'status');el.setAttribute('aria-live',isError?'assertive':'polite');el.setAttribute('aria-atomic','true')}},toast=s=>{s=safeUiMessage(s);let e=$('#toast');if(e){e.textContent=s;e.classList.add('show');setTimeout(()=>e.classList.remove('show'),2500)}},initials=s=>String(s||'HT').trim().split(/\s+/).slice(0,2).map(x=>x[0]||'').join('').toUpperCase()||'HT',image=(u,n)=>u?'<img src="'+esc(u)+'" alt="">':esc(initials(n)),cover=(u,n)=>{const safe=safeHttpsUrl(u),fallback=siteBasePath()+'images/brand/high-tech-hero.svg',src=safe||fallback,alt=safe?String(n||'Track')+' cover':'High-Tech Entertainment promotional artwork used as the default cover';return '<img src="'+esc(src)+'" alt="'+esc(alt)+'" loading="lazy" onerror="this.onerror=null;this.src=\''+esc(fallback)+'\'">'};function safeHttpsUrl(value){try{const url=new URL(String(value||''));return url.protocol==='https:'&&!url.username&&!url.password?url.href:''}catch{return ''}}
async function rows(t,cols='*',pub=true){let q=db.from(t).select(cols);if(pub)q=q.eq('is_published',true);let {data,error}=await q.order('created_at',{ascending:false}).limit(100);if(error)throw error;return data||[]}function spotifyEmbed(raw){
  const value=String(raw||'').trim();
  let type='',id='';
  if(value.startsWith('spotify:')){
    const parts=value.split(':');if(parts.length===3){type=parts[1];id=parts[2]}
  }else{
    try{
      const u=new URL(value);const host=u.hostname.toLowerCase();
      if(host!=='open.spotify.com'&&!host.endsWith('.spotify.com'))return null;
      const parts=u.pathname.split('/').filter(Boolean),offset=parts[0]==='embed'?1:0;
      type=parts[offset]||'';id=parts[offset+1]||'';
    }catch{return null}
  }
  if(!['track','album','playlist','episode','show'].includes(type)||! /^[A-Za-z0-9]+$/.test(id))return null;
  return 'https://open.spotify.com/embed/'+type+'/'+id+'?utm_source=generator&theme=0';
}
function spotifyLink(raw){
  const embed=spotifyEmbed(raw);
  if(embed)return embed.replace('/embed/','/').split('?')[0];
  const value=String(raw||'').trim();
  return /^https:\/\//i.test(value)?value:'#';
}
function youtubeVideoId(raw){
  try{
    const u=new URL(String(raw||'')),host=u.hostname.toLowerCase().replace(/^www\./,'');
    let id='';
    if(host==='youtu.be')id=u.pathname.split('/').filter(Boolean)[0]||'';
    else if((host==='youtube.com'||host.endsWith('.youtube.com'))||host==='youtube-nocookie.com'){
      id=u.searchParams.get('v')||u.pathname.split('/').filter(Boolean).slice(-1)[0]||'';
    }else return '';
    return /^[A-Za-z0-9_-]{11}$/.test(id)?id:'';
  }catch{return ''}
}
function trackPlayer(x){
  const source=String(x.source_url||'').trim(),raw=source||String(x.audio_url||'').trim();
  const platform=String(x.source_platform||'').toLowerCase(),youtubeId=youtubeVideoId(raw);
  if(platform==='youtube'||youtubeId){
    if(!youtubeId){const safeSource=safeHttpsUrl(raw);return safeSource?'<p class="muted small">This YouTube link is not available. <a target="_blank" rel="noopener noreferrer" href="'+esc(safeSource)+'">Open source ↗</a></p>':'<p class="muted small">This YouTube link is not available.</p>'}
    return '<iframe title="Watch '+esc(x.title)+' on YouTube" src="https://www.youtube-nocookie.com/embed/'+esc(youtubeId)+'?rel=0&modestbranding=1" width="100%" height="200" style="border:0;border-radius:12px" loading="lazy" allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share" allowfullscreen></iframe><a class="btn gold" style="width:100%;margin-top:8px" target="_blank" rel="noopener noreferrer" data-track-open="'+esc(x.id)+'" href="'+esc(raw)+'">Open on YouTube ↗</a>';
  }
  const embed=spotifyEmbed(raw),safe=safeHttpsUrl(raw);
  if(embed)return '<iframe title="Listen to '+esc(x.title)+' on Spotify" src="'+esc(embed)+'" width="100%" height="152" style="border:0" loading="lazy" allow="autoplay; clipboard-write; encrypted-media; fullscreen; picture-in-picture"></iframe><a class="btn gold" style="width:100%;margin-top:8px" target="_blank" rel="noopener noreferrer" data-track-open="'+esc(x.id)+'" href="'+esc(spotifyLink(raw))+'">Open in Spotify ↗</a>';
  if(/spotify\.link|spotify\.com/i.test(raw))return '<a class="btn gold" style="width:100%;margin-top:8px" target="_blank" rel="noopener noreferrer" data-track-open="'+esc(x.id)+'" href="'+esc(spotifyLink(raw))+'">Open Spotify for offline options ↗</a>';
  if(safe){
    const url=new URL(safe),path=url.pathname.toLowerCase(),storage=path.includes('/storage/v1/object/'),direct=storage||/\.(mp3|mp4|m4a|wav|aac|ogg|flac|opus|webm)$/i.test(path);
    if(direct){
      const downloadReady=x.download_allowed===true&&x.rights_status==='owned_or_licensed'&&x.download_branding_status==='ready'&&!!safeHttpsUrl(x.branded_audio_url);
      const downloadUrl=siteBasePath()+'download/?track='+encodeURIComponent(x.id);
      const download=downloadReady?'<a class="btn gold" style="width:100%;margin-top:8px" href="'+esc(downloadUrl)+'" data-track-download="'+esc(x.id)+'">↓ Download audio</a>':storage?'<button class="btn" style="width:100%;margin-top:8px" type="button" disabled>Download unavailable — rights review</button>':'<p class="muted small">Downloads are not enabled for this source.</p>';
      return '<audio controls preload="none" src="'+esc(safe)+'" aria-label="Play '+esc(x.title)+'" data-track-play="'+esc(x.id)+'"></audio>'+download;
    }
    return '<a class="btn gold" style="width:100%;margin-top:8px" target="_blank" rel="noopener noreferrer" data-track-open="'+esc(x.id)+'" href="'+esc(safe)+'">Open audio ↗</a>';
  }
  return '<p class="muted small">Audio is being prepared.</p>';
}
function releasePlayer(x){
  const raw=String(x.spotify_url||'').trim();if(!raw)return '';
  const embed=spotifyEmbed(raw);
  if(!embed)return '<a class="btn gold" target="_blank" rel="noopener noreferrer" href="'+esc(spotifyLink(raw))+'">Open Spotify for offline options ↗</a>';
  const type=embed.includes('/album/')||embed.includes('/playlist/')?352:152;
  return '<iframe title="Listen to '+esc(x.title)+' on Spotify" src="'+esc(embed)+'" width="100%" height="'+type+'" style="border:0" loading="lazy" allow="autoplay; clipboard-write; encrypted-media; fullscreen; picture-in-picture"></iframe><a class="btn gold" target="_blank" rel="noopener noreferrer" href="'+esc(spotifyLink(raw))+'">Open in Spotify ↗</a>';
}
function renderPublic(){
  const t=$('#public-tracks');
  if(t)t.innerHTML=tracks.length?tracks.map(x=>{const spotify=!!spotifyEmbed(x.source_url||x.audio_url),placeholderTitle=spotify&&/^spotify track(?:\s+[a-z0-9]{22})?$/i.test(String(x.title||'').trim()),placeholderArtist=spotify&&(!String(x.artist||'').trim()||/^(artist details pending|unknown artist|tba|to be announced)$/i.test(String(x.artist||'').trim())),title=placeholderTitle?'Spotify track':x.title,artist=placeholderArtist?'':(x.artist||'High Tech Entertainment'),track={...x,title};return '<article class=\"music-card\" data-track-id=\"'+esc(x.id)+'\"><div class=\"cover\">'+cover(x.cover_url,title)+'</div><span class=\"pill\">'+esc(x.genre||'Music')+'</span><h3>'+esc(title)+'</h3>'+(artist?'<div class=\"muted small\">'+esc(artist)+'</div>':'')+trackPlayer(track)+(staticTrackIds.has(String(x.id))?'<a class="track-detail-link" href="'+esc(siteBasePath()+'tracks/'+encodeURIComponent(x.id)+'-'+slugify(x.title,'track')+'/')+'">Track details ↗</a>':'')+'</article>'}).join(''):'<div class=\"empty\">New music is on the way. Check back soon.</div>';
  const a=$('#public-artists');
  if(a)a.innerHTML=artists.length?artists.map(x=>{const photo=safeHttpsUrl(x.image_url),avatar=photo?'<img src="'+esc(photo)+'" alt="'+esc(x.name)+'" loading="lazy">':'<span class="artist-initials" aria-hidden="true">'+esc(initials(x.name))+'</span>',yt=safeHttpsUrl(x.youtube_url),sp=safeHttpsUrl(x.spotify_url),youtube=yt&&/^https:\/\/(www\.)?youtube\.com\/(?:@|channel\/|c\/|user\/)/i.test(yt),spotify=sp&&/^https:\/\/open\.spotify\.com\/artist\/[A-Za-z0-9]{22}(?:[/?#]|$)/i.test(sp);return '<article class="artist-card" style="padding:14px"><div class="cover artist-cover">'+avatar+'</div><h3>'+esc(x.name)+'</h3><p class="muted small">'+esc(x.bio||'High Tech Entertainment artist')+'</p>'+(youtube?'<a class="catalogue-detail-link" target="_blank" rel="noopener noreferrer" href="'+esc(yt)+'">YouTube channel ↗</a>':'')+(spotify?'<a class="catalogue-detail-link" target="_blank" rel="noopener noreferrer" href="'+esc(sp)+'">Spotify profile ↗</a>':'')+(staticArtistIds.has(String(x.id))?'<a class="catalogue-detail-link" href="'+esc(siteBasePath()+'artists/'+encodeURIComponent(x.id)+'-'+slugify(x.name,'artist')+'/')+'">Artist profile ↗</a>':'')+'</article>'}).join(''):'<div class="empty">Artist profiles will appear here soon.</div>';
  const r=$('#public-releases');
  if(r)r.innerHTML=releases.length?releases.map(x=>{const placeholder=/^spotify album\s*[—-]\s*[a-z0-9]{10,}$/i.test(String(x.title||'').trim()),title=placeholder?'Featured album':x.title,release={...x,title};return '<article class=\"release-card\" style=\"padding:14px\"><div class=\"cover\">'+cover(x.cover_url,title)+'</div><h3>'+esc(title)+'</h3><p class=\"muted small\">'+esc(x.release_date||(placeholder?'Listen on Spotify':'Official release'))+'</p>'+releasePlayer(release)+(staticReleaseIds.has(String(x.id))?'<a class="catalogue-detail-link" href="'+esc(siteBasePath()+'releases/'+encodeURIComponent(x.id)+'-'+slugify(x.title,'release')+'/')+'">Release details ↗</a>':'')+'</article>'}).join(''):'<div class=\"empty\">No official releases have been published yet.</div>';
}function showCatalogError(message){['#public-tracks','#public-artists','#public-releases'].forEach(selector=>{const el=$(selector);if(el)el.innerHTML='<div class="empty" role="alert">'+esc(message)+' <button class="btn" type="button" data-retry-catalog>Retry catalogue</button></div>'})}async function loadCatalog(){
 if(!db){showCatalogError('The music catalogue is temporarily unavailable. Check your connection and try again.');return}
 const targets=[['tracks','tracks','id,title,artist,uploader,audio_url,source_url,source_platform,rights_status,download_allowed,branded_audio_url,download_branding_status,cover_url,genre,duration_seconds,created_at'],['artists','artists','id,name,slug,bio,image_url,youtube_url,spotify_url,created_at'],['releases','releases','id,title,slug,cover_url,release_date,spotify_url,created_at']];
 let timeoutId;
 try{
  const results=await Promise.race([
   Promise.allSettled(targets.map(target=>rows(target[0],target[2],true))),
   new Promise((_,reject)=>{timeoutId=window.setTimeout(()=>reject(new Error('The music catalogue request timed out after 12 seconds.')),12000)})
  ]);
  const values={tracks,artists,releases};let failed=[];
  results.forEach((result,index)=>{const table=targets[index][0];if(result.status==='fulfilled')values[table]=result.value;else{failed.push(table);logDiagnostic('HTE public '+table+' query failed',result.reason)}});
  tracks=values.tracks;artists=values.artists;releases=values.releases;renderPublic();
  failed.forEach(table=>{const el=$('#public-'+table);if(el)el.innerHTML='<div class="empty" role="alert">'+(table==='releases'?'Official releases could not be loaded.':'This section could not be loaded.')+' <button class="btn" type="button" data-retry-catalog>Retry</button></div>'});
 }catch(error){
  logDiagnostic('HTE public catalogue load failed',error);
  showCatalogError('The music catalogue is taking too long to respond. Check your connection and retry.');
 }finally{
  if(timeoutId)window.clearTimeout(timeoutId);
 }
}async function loadAccountDownloads(){
 const el=$('#account-downloads');if(!el||!db)return;
 el.innerHTML='<div class="empty">Loading available downloads…</div>';
 try{
  const {data,error}=await withTimeout(db.from('tracks').select('id,title,artist,genre,audio_url,source_url,source_platform,rights_status,download_allowed,branded_audio_url,download_branding_status,cover_url').eq('is_published',true).order('created_at',{ascending:false}).limit(100),12000,'Downloads request timed out.');
  if(error)throw error;
  const items=data||[];
  el.innerHTML=items.length?'<div class="cards">'+items.map(x=>{
   const source=String(x.source_url||'').trim(),platform=String(x.source_platform||'').toLowerCase(),audioPath=String(x.audio_url||'');const storageAudio=/\/storage\/v1\/object\//i.test(audioPath);
   const branded=safeHttpsUrl(x.branded_audio_url),ready=x.download_allowed===true&&x.download_branding_status==='ready'&&!!branded;
   let action='';
   if(platform==='youtube'||youtubeVideoId(source))action='<a class="btn" href="'+esc(source)+'" target="_blank" rel="noopener noreferrer">Open on YouTube ↗</a>';
   else if(platform==='spotify'||spotifyEmbed(source))action='<a class="btn" href="'+esc(spotifyLink(source))+'" target="_blank" rel="noopener noreferrer">Open Spotify for offline options ↗</a>';
   else if(ready&&x.download_allowed===true&&x.rights_status==='owned_or_licensed')action='<a class="btn gold" href="'+esc(siteBasePath()+'download/?track='+encodeURIComponent(x.id))+'" data-track-download="'+esc(x.id)+'">Download audio ↓</a>';
   else if(storageAudio)action='<button class="btn" type="button" disabled>Download unavailable — rights review</button>';
   else action='<span class="muted small">Download is unavailable for this source</span>';
   return '<article class="music-card"><div class="cover">'+cover(x.cover_url,x.title)+'</div><h3>'+esc(x.title)+'</h3><p class="muted small">'+esc(x.artist||'High Tech Entertainment')+' · '+esc(x.genre||'Music')+'</p>'+action+'</article>';
  }).join('')+'</div>':'<div class="empty">No published music is available yet.</div>';
 }catch(error){logDiagnostic('HTE account downloads failed',error);el.innerHTML='<div class="empty" role="alert">Downloads could not be loaded. Check your connection and retry.</div>'}
}
async function loadAccountActivity(){
 const uid=session?.user?.id;if(!uid||!db)return;
 const targets={favorites:$('#account-favourites'),playlists:$('#account-playlists'),history:$('#account-history'),bookings:$('#account-bookings'),notifications:$('#account-notifications')};
 Object.values(targets).forEach(el=>{if(el)el.innerHTML='<div class="empty">Loading…</div>'});
 const safeRows=async request=>{try{const {data,error}=await withTimeout(request,12000,'Member activity request timed out.');if(error)throw error;return data||[]}catch(error){return null}};
 const [favoriteRows,playlistRows,historyRows,legacyBookings,messageBookings,notifications]=await Promise.all([
  safeRows(db.from('user_favorites').select('track_id,created_at').eq('user_id',uid).order('created_at',{ascending:false}).limit(50)),
  safeRows(db.from('playlists').select('id,name,description,is_public,created_at').eq('user_id',uid).order('created_at',{ascending:false}).limit(50)),
  safeRows(db.from('listening_history').select('track_id,played_at,completed').eq('user_id',uid).order('played_at',{ascending:false}).limit(20)),
  safeRows(db.from('bookings').select('id,booking_type,requested_date,message,status,created_at').eq('user_id',uid).order('created_at',{ascending:false}).limit(20)),
  safeRows(db.from('contact_messages').select('id,subject,message,created_at').eq('user_id',uid).like('subject','Booking request%').order('created_at',{ascending:false}).limit(20)),
  safeRows(db.from('app_notifications').select('id,title,body,category,created_at').or('user_id.is.null,user_id.eq.'+uid).order('created_at',{ascending:false}).limit(20))
 ]);
 const favoriteIds=(favoriteRows||[]).map(x=>x.track_id),historyIds=(historyRows||[]).map(x=>x.track_id);
 const trackIds=[...new Set([...favoriteIds,...historyIds])];
 const trackRows=trackIds.length?await safeRows(db.from('tracks').select('id,title,artist,cover_url').in('id',trackIds).eq('is_published',true)):[];
 const trackMap=new Map((trackRows||[]).map(x=>[x.id,x]));
 const when=value=>{const date=value?new Date(value):null;return date&&!Number.isNaN(date.getTime())?date.toLocaleString():''};
 const trackCard=id=>{const track=trackMap.get(id);return track?'<article class="account-activity-item"><strong>'+esc(track.title)+'</strong><span class="account-activity-meta">'+esc(track.artist||'High-Tech Entertainment')+'</span><a class="text-link" href="../#music">Open music catalogue ↗</a></article>':''};
 if(targets.favorites)targets.favorites.innerHTML=favoriteRows===null?'<div class="empty">Saved tracks could not be loaded. Refresh to retry.</div>':favoriteIds.length?'<div class="account-activity-list">'+favoriteIds.map(trackCard).filter(Boolean).join('')+'</div>':'<div class="empty">No saved tracks yet. Save tracks from the music catalogue or Android app.</div>';
 let playlistCounts={};
 if(playlistRows?.length){const rows=await safeRows(db.from('playlist_tracks').select('playlist_id,track_id').in('playlist_id',playlistRows.map(x=>x.id)));(rows||[]).forEach(x=>playlistCounts[x.playlist_id]=(playlistCounts[x.playlist_id]||0)+1)}
 if(targets.playlists)targets.playlists.innerHTML=playlistRows===null?'<div class="empty">Playlists could not be loaded. Refresh to retry.</div>':playlistRows.length?'<div class="account-activity-list">'+playlistRows.map(x=>'<article class="account-activity-item"><strong>'+esc(x.name)+'</strong><span class="account-activity-meta">'+(x.is_public?'Public':'Private')+' · '+(playlistCounts[x.id]||0)+' tracks</span>'+(x.description?'<p>'+esc(x.description)+'</p>':'')+'</article>').join('')+'</div>':'<div class="empty">No playlists yet. Your app playlists will appear here.</div>';
 if(targets.history)targets.history.innerHTML=historyRows===null||trackRows===null?'<div class="empty">Listening history could not be loaded. Refresh to retry.</div>':historyIds.length?'<div class="account-activity-list">'+[...new Set(historyIds)].map(id=>{const track=trackMap.get(id);const record=historyRows.find(x=>x.track_id===id);return track?'<article class="account-activity-item"><strong>'+esc(track.title)+'</strong><span class="account-activity-meta">'+esc(track.artist||'High-Tech Entertainment')+' · '+esc(when(record?.played_at))+(record?.completed?' · Completed':'')+'</span></article>':''}).filter(Boolean).join('')+'</div>':'<div class="empty">No listening history yet. Plays from the website or Android app will appear here.</div>';
 const bookingItems=[...(legacyBookings||[]).map(x=>({id:x.id,type:x.booking_type,date:x.requested_date,status:x.status||'pending',created:x.created_at})),...(messageBookings||[]).map(x=>({id:x.id,type:String(x.subject||'').replace(/^Booking request\s*[—-]\s*/i,'')||'Service request',date:(String(x.message||'').match(/^Preferred date:\s*(.+)$/m)||[])[1]||null,status:'pending',created:x.created_at}))].sort((a,b)=>String(b.created||'').localeCompare(String(a.created||'')));
 if(targets.bookings)targets.bookings.innerHTML=legacyBookings===null||messageBookings===null?'<div class="empty">Booking history could not be loaded. Refresh to retry.</div>':bookingItems.length?'<div class="account-activity-list">'+bookingItems.slice(0,15).map(x=>'<article class="account-activity-item"><strong>'+esc(x.type)+'</strong><span class="account-activity-meta">'+esc(x.status)+' · '+esc(when(x.created))+'</span>'+(x.date&&x.date!=='Flexible'?'<span class="account-activity-meta">Preferred date: '+esc(x.date)+'</span>':'')+'</article>').join('')+'</div>':'<div class="empty">No booking requests yet.</div>';
 if(targets.notifications)targets.notifications.innerHTML=notifications===null?'<div class="empty">Notifications could not be loaded. Refresh to retry.</div>':notifications.length?'<div class="account-activity-list">'+notifications.map(x=>'<article class="account-activity-item"><strong>'+esc(x.title)+'</strong><p>'+esc(x.body)+'</p><span class="account-activity-meta">'+esc(x.category)+' · '+esc(when(x.created_at))+'</span></article>').join('')+'</div>':'<div class="empty">No notifications yet.</div>';
}
async function profileLoad(){const u=session?.user;if(!u)throw Error('No authenticated user is available.');const read=()=>db.from('profiles').select('*').eq('id',u.id).maybeSingle();let result=await withTimeout(read(),12000,'Your profile request timed out. Please retry.');if(result.error)throw result.error;if(result.data){profile=result.data;return profile}const seed={id:u.id,display_name:String(u.user_metadata?.full_name||u.user_metadata?.name||u.user_metadata?.preferred_username||'').trim(),bio:'',phone:'',avatar_url:''};const created=await withTimeout(db.from('profiles').insert(seed).select('*').single(),12000,'Profile creation timed out. Please retry.');if(!created.error&&created.data){profile=created.data;return profile}if(created.error?.code==='23505'){result=await withTimeout(read(),12000,'Your profile request timed out. Please retry.');if(result.error)throw result.error;if(result.data){profile=result.data;return profile}}const reason=created.error?.message||'Supabase did not return the newly created profile row.';throw Error('Your sign-in succeeded, but your member profile is missing. Profile creation was rejected: '+reason+'. Check the authenticated own-profile INSERT policy and Data API permissions.');}async function resolveAvatar(){avatarDisplay='';if(profile?.avatar_url){if(/^https:\/\//i.test(profile.avatar_url))avatarDisplay=profile.avatar_url;else{let r=await withTimeout(db.storage.from('hte-avatars').createSignedUrl(profile.avatar_url,3600),10000,'Profile image request timed out.');if(!r.error)avatarDisplay=r.data.signedUrl}}}function updateUserUI(){let name=profile?.display_name||session?.user?.user_metadata?.full_name||session?.user?.email||'My account';$$('[data-user-name]').forEach(e=>e.textContent=name);$$('[data-user-avatar]').forEach(e=>e.innerHTML=image(avatarDisplay,name));$$('[data-user-email]').forEach(e=>e.textContent=session?.user?.email||'')}async function refreshAuth(nextSession,fromAuthEvent=false){
 const revision=++authRevision;
 if(!db){
  founderAccess=false;
  $('[data-founder-studio-link]').forEach(el=>el.hidden=true);
  if($('#account-login'))$('#account-login').hidden=false;
  if($('#account-content'))$('#account-content').hidden=true;
  notice($('[data-auth-status]'),'Supabase could not initialise in this browser. Check your connection, then reload the page.','error');
  return;
 }
 if(fromAuthEvent){
  session=nextSession||null;
 }else{
  const {data,error}=await withTimeout(db.auth.getSession(),12000,'Sign-in check timed out. Please reload and try again.');
  if(revision!==authRevision)return;
  if(error)logDiagnostic('HTE session restore failed',error);
  session=data?.session||null;
 }
 const u=session?.user;
 founderAccess=false;
 founderRole='';
 let founderCheckFailed=false;
 if(u){
  try{
   const {data:roleName,error:roleError}=await withTimeout(db.rpc('hte_my_role'),12000,'Founder permission check timed out.');
   if(roleError)throw roleError;
   founderRole=typeof roleName==='string'?roleName:'';
   founderAccess=founderRole==='owner'||founderRole==='admin';
  }catch(roleError){
   founderCheckFailed=true;
   logDiagnostic('HTE founder role verification failed',roleError);
  }
 }else{
  profile=null;
  avatarDisplay='';
 }
 if(revision!==authRevision)return;
 const isAdmin=admin(u);
 $('[data-founder-studio-link]').forEach(el=>el.hidden=!founderAccess);
 $('[data-owner-only]').forEach(el=>el.hidden=founderRole!=='owner');
 $('[data-signed-in]').forEach(e=>e.hidden=!u);
 $$('[data-signed-out]').forEach(e=>e.hidden=!!u);
 $$('[data-admin-only]').forEach(e=>e.hidden=!isAdmin);
 if(u){
  try{
   await profileLoad();
   if(revision!==authRevision)return;
   await withTimeout(resolveAvatar(),10000,'Profile image request timed out.');
   if(revision!==authRevision)return;
   updateUserUI();
   if(revision!==authRevision)return;
  }catch(e){
   if(revision!==authRevision)return;
   logDiagnostic('HTE profile load failed',e);
   profile={id:u.id,display_name:u.user_metadata?.full_name||u.user_metadata?.name||'',bio:'',phone:'',avatar_url:''};
   updateUserUI();
   const message=e.message||'Supabase profile access failed';
   notice($('#profile-status')||$('[data-auth-status]'),'You are signed in, but your profile could not be loaded yet. '+message,'error');
  }
  if(location.pathname.includes('/account/')){
   const panelLoads=await Promise.allSettled([
    withTimeout(loadAccountDownloads(),15000,'Downloads are taking too long to load.'),
    withTimeout(loadAccountActivity(),20000,'Member activity is taking too long to load.')
   ]);
   panelLoads.forEach((result,index)=>{if(result.status==='rejected')logDiagnostic(index===0?'HTE account downloads panel failed':'HTE account activity panel failed',result.reason)});
  }
 }
 if(u&&!location.pathname.includes('/admin/')&&!location.pathname.includes('/account/')){
  const next=new URLSearchParams(location.search).get('next');
  if(next==='admin'||next==='account'){
   const base=siteBasePath();
   location.replace(location.origin+base+next+'/');
   return;
  }
 }
 if(location.pathname.includes('/admin/')){
  if(!isAdmin){
   $('#admin-login').hidden=false;
   $('#admin-app').hidden=true;
   if(u&&founderCheckFailed){
    notice($('#login-status'),'Your session is active, but Founder Studio permissions could not be verified. Access is denied until the check succeeds. Reload and try again.','error');
   }else if(u){
    notice($('#login-status'),'This account has not been approved by the founder for Founder Studio. You have been signed out of this browser session.','error');
    const {error:signOutError}=await db.auth.signOut({scope:'local'});
    if(signOutError)console.warn('HTE Founder Studio denied an unapproved account; local sign-out could not be completed.');
    return;
   }
  }else{
   $('#admin-login').hidden=true;
   $('#admin-app').hidden=false;
   await adminRefresh();
  }
 }
 if(location.pathname.includes('/account/')){
  if($('#account-login'))$('#account-login').hidden=!!u;
  if($('#account-content'))$('#account-content').hidden=!u;
  if(u){
   $('#profile-email')&&($('#profile-email').textContent=u.email||'');
   const bookingForm=$('#booking-form');
   if(bookingForm){
    bookingForm.elements.name.value=profile?.display_name||u.user_metadata?.full_name||u.user_metadata?.name||'';
    bookingForm.elements.email.value=u.email||'';
   }
   let f=$('#profile-form');
   if(f&&profile){
    ['display_name','bio','phone'].forEach(k=>{if(f.elements[k])f.elements[k].value=profile[k]||''});
    $('#profile-avatar')&&($('#profile-avatar').innerHTML=image(avatarDisplay,profile.display_name));
   }
  }
  if(founderCheckFailed)notice($('[data-auth-status]'),'Your account is signed in, but Founder Studio permissions could not be verified. Please reload and try again.','error');
 }
}function tab(t){if(t==='access'&&founderRole!=='owner')t='overview';$$('[data-tab]').forEach(e=>e.classList.toggle('active',e.dataset.tab===t));$$('[data-view]').forEach(e=>e.hidden=e.dataset.view!==t||(e.dataset.ownerOnly!==undefined&&founderRole!=='owner'));let h=$('#view-title');if(h)h.textContent=({overview:'Overview',videos:'Video library',tracks:'Music catalogue',artists:'Artists',releases:'Releases',inbox:'Enquiries inbox',ads:'AI Ad Studio',marketing:'AI Marketing Agent',settings:'Settings',access:'Access Management',submissions:'Music submissions'})[t]||'Dashboard'}async function adminRefresh(){if(!admin(session?.user))return;const status=$('#admin-status'),refresh=$('#refresh-admin');if(refresh){refresh.disabled=true;refresh.setAttribute('aria-busy','true')}notice(status,'Refreshing Founder Studio data…');const jobs=[['tracks',()=>rows('tracks','id,title,artist,audio_url,is_published,created_at',false)],['artists',()=>rows('artists','id,name,bio,is_published,created_at',false)],['releases',()=>rows('releases','id,title,release_date,is_published,created_at',false)]];try{const results=await withTimeout(Promise.allSettled(jobs.map(([,load])=>load())),20000,'Founder catalogue request timed out.');const failed=[];results.forEach((result,index)=>{const name=jobs[index][0];if(result.status==='fulfilled'){if(name==='tracks')tracks=result.value;if(name==='artists')artists=result.value;if(name==='releases')releases=result.value}else{failed.push(name);logDiagnostic('HTE admin '+name+' query failed',result.reason)}});populateTrackReleaseOptions();if($('#stat-tracks'))$('#stat-tracks').textContent=tracks.length;if($('#stat-artists'))$('#stat-artists').textContent=artists.length;if($('#stat-releases'))$('#stat-releases').textContent=releases.length;tableRender();await inboxLoad();if(failed.length){notice(status,'Some Founder Studio sections could not be refreshed: '+failed.join(', ')+'. Other sections remain available. Check the section permissions or connection, then retry.','error')}else{notice(status,'Founder Studio data refreshed.','success')}}catch(e){logDiagnostic('HTE admin refresh failed',e);notice(status,e.message||'Founder Studio could not refresh. Check your connection and retry.','error')}finally{if(refresh){refresh.disabled=false;refresh.removeAttribute('aria-busy')}}}function populateTrackReleaseOptions(){
  const select=$('#track-form select[name="release_id"]');
  if(!select)return;
  const current=select.value;
  select.innerHTML='<option value="">Choose a release</option>'+releases.map(r=>'<option value="'+esc(r.id)+'">'+esc(r.title)+(r.is_published?' · Published':' · Draft')+'</option>').join('');
  if([...select.options].some(option=>option.value===current))select.value=current;
}
function tableRender(){let t=$('#admin-tracks');if(t)t.innerHTML=tracks.length?tracks.map(x=>'<tr><td>'+esc(x.title)+'</td><td>'+esc(x.artist||'—')+'</td><td>'+(x.is_published?'Published':'Draft')+'</td><td><div class="table-actions"><button class="btn" data-toggle-track="'+esc(x.id)+'" data-published="'+(!x.is_published)+'">'+(x.is_published?'Unpublish':'Publish')+'</button><button class="btn danger" data-delete-track="'+esc(x.id)+'">Delete</button></div></td></tr>').join(''):'<tr><td colspan="4">No tracks yet.</td></tr>';let a=$('#admin-artists');if(a)a.innerHTML=artists.length?artists.map(x=>'<tr><td>'+esc(x.name)+'</td><td>'+(x.is_published?'Published':'Draft')+'</td><td><div class="table-actions"><button class="btn" data-artist-links="'+esc(x.id)+'">Profile links</button><button class="btn" data-toggle-artist="'+esc(x.id)+'" data-published="'+(!x.is_published)+'">'+(x.is_published?'Unpublish':'Publish')+'</button><button class="btn danger" data-delete-artist="'+esc(x.id)+'">Delete</button></div></td></tr>').join(''):'<tr><td colspan="3">No artists added yet.</td></tr>';let r=$('#admin-releases');if(r)r.innerHTML=releases.length?releases.map(x=>'<tr><td>'+esc(x.title)+'</td><td>'+esc(x.release_date||'—')+'</td><td>'+(x.is_published?'Published':'Draft')+'</td><td><div class="table-actions"><button class="btn" data-toggle-release="'+esc(x.id)+'" data-published="'+(!x.is_published)+'">'+(x.is_published?'Unpublish':'Publish')+'</button><button class="btn danger" data-delete-release="'+esc(x.id)+'">Delete</button></div></td></tr>').join(''):'<tr><td colspan="4">No releases added yet.</td></tr>'}async function inboxLoad(){const el=$('#admin-inbox');if(!el)return;el.setAttribute('aria-busy','true');el.innerHTML='<div class=\"empty\">Loading enquiries…</div>';try{const {data,error}=await withTimeout(db.from('contact_messages').select('id,name,email,subject,message,created_at').order('created_at',{ascending:false}).limit(100),12000,'Founder inbox request timed out.');if(error)throw error;el.innerHTML=data?.length?data.map(x=>'<article class=\"panel\" style=\"margin-bottom:12px\"><div class=\"eyebrow\">'+esc(new Date(x.created_at).toLocaleString())+'</div><h3>'+esc(x.subject||'Website enquiry')+'</h3><p class=\"muted small\">'+esc(x.name)+' · '+esc(x.email)+'</p><p style=\"white-space:pre-wrap\">'+esc(x.message)+'</p><a class=\"btn\" href=\"mailto:'+encodeURIComponent(x.email)+'?subject='+encodeURIComponent('Re: '+(x.subject||'Website enquiry'))+'\">Reply by email</a></article>').join(''):'<div class=\"empty\">No enquiries yet.</div>'}catch(error){logDiagnostic('HTE founder inbox query failed',error);el.innerHTML='<div class=\"empty\" role=\"alert\">Enquiries could not be loaded. Check the founder inbox read policy and connection, then use Refresh to retry.</div>'}finally{el.removeAttribute('aria-busy')}}async function upload(file,bucket,uid){if(!file)throw Error('Choose a file first.');const ext=String(file.name||'').split('.').pop().toLowerCase();const inferred={mp3:'audio/mpeg',m4a:'audio/mp4',mp4:'audio/mp4',aac:'audio/aac',wav:'audio/wav',ogg:'audio/ogg',flac:'audio/flac',webm:'audio/webm',jpg:'image/jpeg',jpeg:'image/jpeg',png:'image/png',webp:'image/webp'}[ext];const contentType=(file.type&&file.type!=='application/octet-stream')?file.type:(inferred||file.type||'application/octet-stream');let {data,error}=await withTimeout(db.storage.from(bucket).upload(uid+'/'+Date.now()+'-'+file.name.replace(/[^a-zA-Z0-9._-]/g,'_'),file,{upsert:false,contentType}),30000,'File upload timed out. Check your connection and try again.');if(error)throw error;return data.path}async function loadFounderAccess(){
 const body=$('#founder-access-list'),status=$('#founder-access-status');
 if(!body)return;
 if(!admin(session?.user)||founderRole!=='owner'){body.innerHTML='<tr><td colspan="4">Founder permission required.</td></tr>';return}
 body.innerHTML='<tr><td colspan="4">Loading authorized accounts…</td></tr>';
 try{
  const {data,error}=await withTimeout(db.rpc('hte_list_roles'),12000,'Access list request timed out.');
  if(error)throw error;
  const accounts=Array.isArray(data)?data:[];
  body.innerHTML=accounts.length?accounts.map(row=>{
   const owner=row.role==='owner';
   const delegatedAdmin=row.role==='admin';
   const active=row.is_active===true;
   const action=owner?'<span class="admin-setting-state">FOUNDER · PROTECTED</span>':delegatedAdmin?'<button class="btn" type="button" data-access-toggle data-user-id="'+esc(row.user_id)+'" data-role="admin" data-active="'+(!active)+'">'+(active?'Revoke access':'Restore access')+'</button>':'<span class="muted small">Other HTE role · unchanged</span>';
   return '<tr><td>'+esc(row.email||'Account')+'</td><td>'+esc(row.role)+'</td><td>'+(active?'Active':'Inactive')+'</td><td>'+action+'</td></tr>';
  }).join(''):'<tr><td colspan="4">No delegated accounts have been added.</td></tr>';
  notice(status,'Authorized account list updated.','success');
 }catch(error){
  body.innerHTML='<tr><td colspan="4">Access list unavailable. Retry after checking the connection.</td></tr>';
  notice(status,error.message||'Could not load authorized accounts.','error');
 }
}
async function grantFounderStudioAccess(form){
 if(!admin(session?.user)||founderRole!=='owner')throw Error('Only the founder can grant Founder Studio access.');
 const email=String(new FormData(form).get('email')||'').trim();
 if(!email)throw Error('Enter the registered account email.');
 const {data:roles,error:rolesError}=await withTimeout(db.rpc('hte_list_roles'),12000,'Access list request timed out.');
 if(rolesError)throw rolesError;
 const existing=(Array.isArray(roles)?roles:[]).find(row=>String(row.email||'').toLowerCase()===email.toLowerCase());
 if(existing&&existing.role!=='admin')throw Error('This account already has a different HTE role. Its role was not overwritten.');
 const {error}=await withTimeout(db.rpc('hte_assign_role_by_email',{_email:email,_role:'admin',_active:true}),12000,'Access grant request timed out.');
 if(error)throw error;
 form.reset();
 if(window.HTEFounderStudioAudit)await window.HTEFounderStudioAudit('access.admin_granted','user',null,{role:'admin'});notice($('#founder-access-status'),'Founder Studio access granted to the approved account.','success');
 await loadFounderAccess();
}
async function updateFounderStudioAccess(button){
 if(!admin(session?.user)||founderRole!=='owner')throw Error('Only the founder can change account permissions.');
 const userId=String(button.dataset.userId||''),role=String(button.dataset.role||''),active=button.dataset.active==='true';
 if(!userId||role!=='admin')throw Error('Only delegated Studio Admin access can be changed from this screen.');
 const {error}=await withTimeout(db.rpc('hte_assign_role',{_user_id:userId,_role:role,_active:active}),12000,'Access update request timed out.');
 if(error)throw error;
 if(window.HTEFounderStudioAudit)await window.HTEFounderStudioAudit(active?'access.admin_restored':'access.admin_revoked','user',userId,{role:'admin'});notice($('#founder-access-status'),active?'Account access restored.':'Account access revoked.','success');
 await loadFounderAccess();
}
async function signout(){if(!db){location.href='../';return}const {error}=await db.auth.signOut({scope:'local'});if(error)throw error;session=null;profile=null;avatarDisplay='';location.href='../'}async function switchAccount(){if(!db)throw Error('Authentication service is unavailable.');const {error}=await db.auth.signOut({scope:'local'});if(error)throw error;session=null;profile=null;avatarDisplay='';updateUserUI();await refreshAuth();notice($('#login-status'),'You are signed out. Enter the other account email and password to switch accounts.','success')}function verifyPublicForm(form,f){if(String(f.get('website')||'').trim())throw Error('Your message could not be submitted.');const started=Number(form.dataset.startedAt||0);if(started&&Date.now()-started<1200)throw Error('Please wait a moment before submitting.');}async function contact(form){let f=new FormData(form);verifyPublicForm(form,f);let {error}=await withTimeout(db.from('contact_messages').insert({name:String(f.get('name')).trim(),email:String(f.get('email')).trim(),subject:String(f.get('subject')||'Website enquiry').trim(),message:[String(f.get('message')).trim(),f.get('rating')?'Rating: '+String(f.get('rating'))+'/5':''].filter(Boolean).join('\n\n')}),12000,'Message submission timed out. Please retry.');if(error)throw error;form.reset()}async function booking(form){
  let f=new FormData(form);verifyPublicForm(form,f);
  let name=String(f.get('name')||'').trim(),email=String(f.get('email')||'').trim(),service=String(f.get('service')||'').trim(),phone=String(f.get('phone')||'').trim(),date=String(f.get('date')||'').trim(),time=String(f.get('time')||'').trim(),details=String(f.get('details')||'').trim();
  if(!service||!details)throw Error('Choose a service and add project details.');
  if(form.dataset.publicBooking==='true'){
    const {data,error}=await withTimeout(db.functions.invoke('public-booking-request',{body:{name,email,phone,service,date,time,details,website:String(f.get('website')||''),started_at:Number(form.dataset.startedAt||0)}}),20000,'Booking submission timed out. Please check your connection before retrying.');
    if(error){
      let message=error.message||'Your booking request could not be submitted.';
      const context=error.context;
      if(context&&typeof context.clone==='function'){
        const body=await context.clone().json().catch(()=>null);
        if(typeof body?.error==='string'&&body.error.trim())message=body.error;
      }
      throw Error(message);
    }
    if(data?.saved!==true)throw Error(data?.error||'Your booking request could not be saved.');
    form.reset();
    return {saved:true,notified:data.email_sent===true,error:data.error||''};
  }
  let message='Service: '+service+'\nPreferred date: '+(date||'Flexible')+'\nPreferred time: '+(time||'Flexible')+'\nPhone / WhatsApp: '+(phone||'Not provided')+'\n\nProject details:\n'+details;
  let {data,error}=await withTimeout(db.rpc('submit_booking_request',{p_name:name,p_email:email,p_subject:'Booking request — '+service,p_message:message}),15000,'Booking submission timed out. Please retry.');
  if(error)throw error;
  form.reset();
  let notification;
  try{notification=await db.functions.invoke('booking-notification',{body:{message_id:data}})}catch(error){notification={error}}
  let notificationError=notification.error?.message||notification.data?.error||'';
  const notificationContext=notification.error?.context;
  if(notificationContext&&typeof notificationContext.clone==='function'){
    const body=await notificationContext.clone().json().catch(()=>null);
    if(typeof body?.error==='string'&&body.error.trim())notificationError=body.error;
  }
  const notified=!notificationError&&(notification.data?.email_sent===true||notification.data?.already_sent===true);
  return {saved:true,notified,error:notificationError};
}function playBookingConfirmation(statusElement){
  if(!statusElement)return;
  const audio=new Audio(new URL(siteBasePath()+'assets/booking-confirmation.mp3',location.origin).href);
  audio.preload='auto';
  const showRetry=()=>{
    if(statusElement.querySelector('[data-play-booking-sound]'))return;
    const button=document.createElement('button');
    button.type='button';button.className='btn';button.dataset.playBookingSound='';
    button.textContent='Play confirmation sound';
    button.style.marginTop='8px';
    button.addEventListener('click',()=>{
      audio.currentTime=0;
      audio.play().then(()=>button.remove()).catch(()=>{button.textContent='Audio unavailable in this browser';button.disabled=true;});
    });
    statusElement.append(document.createElement('br'),button);
  };
  try{const playback=audio.play();if(playback&&typeof playback.catch==='function')playback.catch(showRetry)}catch{showRetry()}
}
async function saveProfile(f){let d=new FormData(f),row={id:session.user.id,display_name:String(d.get('display_name')||'').trim(),bio:String(d.get('bio')||'').trim(),phone:String(d.get('phone')||'').trim(),avatar_url:profile?.avatar_url||''},photo=d.get('avatar');if(photo?.size){if(!['image/jpeg','image/png','image/webp'].includes(photo.type))throw Error('Use JPG, PNG or WebP.');if(photo.size>5*1024*1024)throw Error('Photo must be 5 MB or less.');row.avatar_url=await upload(photo,'hte-avatars',session.user.id)}let {error}=await withTimeout(db.from('profiles').upsert(row),15000,'Profile save timed out. Please retry.');if(error)throw error;profile=row;await resolveAvatar();updateUserUI();$('#profile-avatar')&&($('#profile-avatar').innerHTML=image(avatarDisplay,row.display_name));toast('Profile saved')}async function mutate(table,id,patch,del=false){if(!admin(session?.user))throw Error('Founder access required.');let q=db.from(table);q=del?q.delete().eq('id',id):q.update(patch).eq('id',id);let {error}=await withTimeout(q,15000,'Founder update timed out. Please refresh and check the item status.');if(error)throw error;if(location.pathname.includes('/admin/')&&window.HTEFounderStudioAudit)await window.HTEFounderStudioAudit(del?'catalogue.deleted':'catalogue.updated',table,id,del?{}:patch);await adminRefresh();toast(del?'Item deleted':'Updated')}document.addEventListener('click',e=>{if(e.target.closest('[data-retry-catalog]'))loadCatalog()});document.addEventListener('click',async e=>{let b=e.target.closest('[data-tab]');if(b){if(b.dataset.ownerOnly!==undefined&&founderRole!=='owner')return;tab(b.dataset.tab);if(b.dataset.tab==='access')loadFounderAccess();return}if(e.target.closest('[data-access-toggle]')){try{await updateFounderStudioAccess(e.target.closest('[data-access-toggle]'))}catch(error){notice($('#founder-access-status'),error.message||'Could not update account access.','error')}return}if(e.target.closest('[data-logout]')){await signout();return}if(e.target.closest('[data-switch-account]')){try{await switchAccount()}catch(err){notice($('#auth-status'),err.message||'Could not switch accounts.','error')}return}let x=e.target.closest('[data-toggle-track],[data-delete-track],[data-toggle-artist],[data-delete-artist],[data-toggle-release],[data-delete-release]');if(x){try{let del=x.hasAttribute('data-delete-track')||x.hasAttribute('data-delete-artist')||x.hasAttribute('data-delete-release');if(!confirm(del?'Delete this item permanently?':'Change this item’s publication status?'))return;if(x.dataset.toggleTrack)await mutate('tracks',x.dataset.toggleTrack,{is_published:x.dataset.published==='true'});if(x.dataset.deleteTrack)await mutate('tracks',x.dataset.deleteTrack,{},true);if(x.dataset.toggleArtist)await mutate('artists',x.dataset.toggleArtist,{is_published:x.dataset.published==='true'});if(x.dataset.deleteArtist)await mutate('artists',x.dataset.deleteArtist,{},true);if(x.dataset.toggleRelease)await mutate('releases',x.dataset.toggleRelease,{is_published:x.dataset.published==='true'});if(x.dataset.deleteRelease)await mutate('releases',x.dataset.deleteRelease,{},true)}catch(err){toast(err.message||'Action failed')}}});document.addEventListener('submit',async e=>{let f=e.target;if(f.matches('#login-form')){e.preventDefault();try{if(!db)throw Error('Authentication service is not configured. Please try again later.');const mode=f.dataset.mode||'signin',email=f.elements.email.value.trim(),password=f.elements.password.value;let result;if(mode==='signup'){if(password.length<8)throw Error('Use a password with at least 8 characters.');if(password!==f.elements.confirm_password.value)throw Error('The passwords do not match.');notice($('#login-status'),'Creating your account…');result=await db.auth.signUp({email,password,options:{data:{full_name:String(f.elements.display_name.value||'').trim()},emailRedirectTo:location.origin+siteBasePath()+'?next=account'}});if(result.error)throw result.error;if(result.data.session){notice($('#login-status'),'Your account is ready. Signing you in…','success');await refreshAuth()}else{notice($('#login-status'),'Account created. Check your email for the confirmation link, then return here to sign in.','success')}}else{notice($('#login-status'),'Signing in…');result=await db.auth.signInWithPassword({email,password});if(result.error)throw result.error;await refreshAuth()}}catch(x){notice($('#login-status'),x.message||'Authentication failed.','error')}}else if(f.matches('#password-update-form')){e.preventDefault();try{if(!db||!session?.user)throw Error('Open the password recovery link again before changing your password.');const password=f.elements.password.value;if(password.length<8)throw Error('Use a password with at least 8 characters.');const {error}=await db.auth.updateUser({password});if(error)throw error;f.reset();notice($('#password-update-status'),'Your password has been updated successfully.','success')}catch(x){notice($('#password-update-status'),x.message||'Password could not be updated.','error')}}else if(f.matches('#contact-form,#feedback-form')){e.preventDefault();const feedback=f.matches('#feedback-form'),status=$(feedback?'#feedback-status':'#contact-status');let b=f.querySelector('[type=submit]');b.disabled=true;notice(status,feedback?'Submitting feedback…':'Sending…');try{await contact(f);notice(status,feedback?'Thank you. Your feedback has been sent to the High Tech Entertainment team.':'Thank you. Your message has been sent.','success')}catch(x){notice(status,x.message||'Could not submit this message.','error')}finally{b.disabled=false}}else if(f.matches('#booking-form')){e.preventDefault();let b=f.querySelector('[type=submit]');b.disabled=true;notice($('#booking-status'),'Sending booking request…');try{let result=await booking(f);if(location.pathname.includes('/account/'))await loadAccountActivity();if(result.notified){notice($('#booking-status'),'Booking request received. An email alert has been sent to the High Tech Entertainment team. Your date and time still need confirmation.','success')}else{notice($('#booking-status'),'Your booking request was saved successfully, but the email alert could not be sent. The team can still see it in Founder Studio → Inbox. Please contact us if it is urgent.','error');logDiagnostic('Booking notification error:',result.error)}playBookingConfirmation($('#booking-status'))}catch(x){notice($('#booking-status'),x.message||'Could not send booking request. Please try the contact form.','error')}finally{b.disabled=false}}else if(f.matches('#profile-form')){e.preventDefault();try{notice($('#profile-status'),'Saving…');await saveProfile(f);notice($('#profile-status'),'Profile saved successfully.','success')}catch(x){notice($('#profile-status'),x.message||'Could not save profile. Check your profile permissions and avatar storage policy.','error')}}else if(f.matches('#track-form')){
  e.preventDefault();
  let b=f.querySelector('[type=submit]');b.disabled=true;notice($('#track-status'),'Saving track…');
  try{
    let d=new FormData(f),file=d.get('audio'),spotifyUrl=String(d.get('spotify_url')||'').trim(),audioUrl='';
    if(spotifyUrl){
      if(!spotifyEmbed(spotifyUrl))throw Error('Enter a valid Spotify track URL (open.spotify.com/track/…).');
      audioUrl=spotifyUrl;
    }else{
      const ext=String(file?.name||'').split('.').pop().toLowerCase();
      if(!file||!file.size)throw Error('Provide a Spotify track URL or choose an audio file.');
      if(file.size>100*1024*1024||!['mp3','m4a','mp4','aac','wav','ogg','flac','webm'].includes(ext)||(file.type&&!file.type.startsWith('audio/')&&file.type!=='application/octet-stream'))throw Error('Choose an MP3, M4A, AAC, WAV, OGG, FLAC or WebM audio file under 100 MB.');
      const path=await upload(file,'hte-audio',session.user.id);
      audioUrl=db.storage.from('hte-audio').getPublicUrl(path).data.publicUrl;
    }
    const {error}=await db.from('tracks').insert({
      title:String(d.get('title')).trim(),
      artist:String(d.get('artist')).trim(),
      artist_id:String(d.get('artist_id')||'').trim()||null,
      release_id:String(d.get('release_id')||'').trim()||null,
      uploader:String(d.get('uploader')||'High Tech Entertainment').trim(),
      genre:String(d.get('genre')||'').trim(),
      cover_url:String(d.get('cover_url')||'').trim()||null,
      audio_url:audioUrl,
      is_published:!!d.get('is_published')
    });
    if(error)throw error;
    f.reset();await adminRefresh();notice($('#track-status'),'Track saved successfully.','success');
  }catch(x){notice($('#track-status'),x.message||'Could not save track.','error')}
  finally{b.disabled=false}
}else if(f.matches('#artist-form')){e.preventDefault();let artworkPath='';try{const d=new FormData(f),name=String(d.get('name')||'').trim(),rawImageUrl=String(d.get('image_url')||'').trim(),youtubeUrl=String(d.get('youtube_url')||'').trim(),spotifyUrl=String(d.get('spotify_url')||'').trim(),artwork=d.get('artist_image');let imageUrl=rawImageUrl;if(rawImageUrl&&!safeHttpsUrl(rawImageUrl))throw Error('Use a secure HTTPS image URL or upload an image file.');if(youtubeUrl&&!/^https:\/\/(?:www[.])?youtube[.]com\/(?:channel\/UC[A-Za-z0-9_-]{20,}|@[^/?#]+|c\/[^/?#]+|user\/[^/?#]+)(?:[/?#].*)?$/i.test(youtubeUrl))throw Error('Enter an official YouTube channel URL or @handle.');if(spotifyUrl&&!/^https:\/\/open[.]spotify[.]com\/artist\/[A-Za-z0-9]+(?:[/?#].*)?$/i.test(spotifyUrl))throw Error('Enter an official Spotify artist profile URL.');if(artwork instanceof File&&artwork.size){if(!['image/jpeg','image/png','image/webp'].includes(artwork.type))throw Error('Choose a JPG, PNG or WebP artist image.');if(artwork.size>20*1024*1024)throw Error('Artist artwork must be smaller than 20 MB.');if(!session?.user?.id)throw Error('Your Founder session expired. Sign in again.');const safeName=artwork.name.replace(/[^a-zA-Z0-9._-]/g,'_'),path='artists/'+session.user.id+'/'+Date.now()+'-'+safeName,{data:stored,error:uploadError}=await db.storage.from('hte-artwork').upload(path,artwork,{upsert:false,contentType:artwork.type});if(uploadError)throw uploadError;artworkPath=stored.path;imageUrl=db.storage.from('hte-artwork').getPublicUrl(stored.path).data.publicUrl}const {error}=await db.from('artists').insert({name,slug:name.toLowerCase().replace(/[^a-z0-9]+/g,'-').replace(/^-|-$/g,''),bio:String(d.get('bio')||'').trim(),image_url:imageUrl||null,youtube_url:youtubeUrl||null,spotify_url:spotifyUrl||null,is_published:!!d.get('is_published')});if(error)throw error;if(window.HTEFounderStudioAudit)await window.HTEFounderStudioAudit('catalogue.artist_created','artist',name,{published:!!d.get('is_published')});artworkPath='';f.reset();await adminRefresh();notice($('#artist-status'),'Artist added.','success')}catch(x){if(artworkPath){const {error:cleanupError}=await db.storage.from('hte-artwork').remove([artworkPath]);if(cleanupError)logDiagnostic('HTE artist artwork cleanup failed',cleanupError)}notice($('#artist-status'),x.message||'Could not add artist.','error')}}else if(f.matches('#release-form')){e.preventDefault();let artworkPath='';try{let d=new FormData(f),title=String(d.get('title')).trim(),coverUrl=String(d.get('cover_url')||'').trim(),artwork=d.get('cover_image');if(artwork instanceof File&&artwork.size){if(!['image/jpeg','image/png','image/webp'].includes(artwork.type))throw Error('Choose a JPG, PNG or WebP cover image.');if(artwork.size>20*1024*1024)throw Error('Cover artwork must be smaller than 20 MB.');if(!session?.user?.id)throw Error('Your Founder session expired. Sign in again.');const safeName=artwork.name.replace(/[^a-zA-Z0-9._-]/g,'_'),path='releases/'+session.user.id+'/'+Date.now()+'-'+safeName,{data:stored,error:uploadError}=await db.storage.from('hte-artwork').upload(path,artwork,{upsert:false,contentType:artwork.type});if(uploadError)throw uploadError;artworkPath=stored.path;coverUrl=db.storage.from('hte-artwork').getPublicUrl(stored.path).data.publicUrl}const {error}=await db.from('releases').insert({title,slug:title.toLowerCase().replace(/[^a-z0-9]+/g,'-').replace(/^-|-$/g,''),cover_url:coverUrl||null,release_date:String(d.get('release_date')||'')||null,spotify_url:(()=>{const value=String(d.get('spotify_url')||'').trim();if(!value)return null;try{const u=new URL(value);if(u.protocol!=='https:'||u.hostname.toLowerCase()!=='open.spotify.com')throw Error();const parts=u.pathname.split('/').filter(Boolean),offset=parts[0]==='embed'?1:0,type=parts[offset],id=parts[offset+1];if(!['album','track','playlist'].includes(type)||!id)throw Error();return 'https://open.spotify.com/'+type+'/'+id}catch{throw Error('Enter a valid Spotify album, track or playlist URL.')}})(),is_published:!!d.get('is_published')});if(error)throw error;if(window.HTEFounderStudioAudit)await window.HTEFounderStudioAudit('catalogue.release_created','release',title,{published:!!d.get('is_published')});artworkPath='';f.reset();await adminRefresh();notice($('#release-status'),'Release added.','success')}catch(x){if(artworkPath){const {error:cleanupError}=await db.storage.from('hte-artwork').remove([artworkPath]);if(cleanupError)logDiagnostic('HTE release artwork cleanup failed',cleanupError)}notice($('#release-status'),x.message||'Could not add release.','error')}}});$('#auth-mode-toggle')?.addEventListener('click',()=>{const form=$('#login-form');if(!form)return;const signup=form.dataset.mode!=='signup';form.dataset.mode=signup?'signup':'signin';$('#auth-mode-copy').textContent=signup?'Create your free HTE member account to save your profile and manage bookings.':'Sign in with Google or your registered email and password to access your account.';$('#auth-mode-title').textContent=signup?'Create your account.':'Welcome back.';$('#login-submit').textContent=signup?'Create account':'Sign in securely';$('#auth-mode-toggle').textContent=signup?'Already a member? Sign in':'New to HTE? Create an account';$('#forgot-password').hidden=signup;$('#account-display-name-field').hidden=!signup;$('#account-confirm-password-field').hidden=!signup;form.elements.confirm_password.required=signup;form.elements.password.autocomplete=signup?'new-password':'current-password';notice($('#login-status'),'')});$('#forgot-password')?.addEventListener('click',async()=>{try{if(!db)throw Error('Authentication service is not configured.');const email=$('#account-email')?.value.trim();if(!email)throw Error('Enter your email address first.');notice($('#login-status'),'Sending a password recovery link…');const {error}=await db.auth.resetPasswordForEmail(email,{redirectTo:location.origin+siteBasePath()+'?next=account'});if(error)throw error;notice($('#login-status'),'If an account exists for this email, a password recovery link has been sent. Check your inbox.','success')}catch(x){notice($('#login-status'),x.message||'Password recovery could not be started.','error')}});$('#google-login')?.addEventListener('click',async()=>{try{if(!db)throw Error('Authentication service is not configured. Please try again later.');let base=siteBasePath();let next=location.pathname.includes('/account/')?'account':'admin';let url=location.origin+base+'?next='+next;let {error}=await db.auth.signInWithOAuth({provider:'google',options:{redirectTo:url}});if(error)throw error}catch(x){notice($('#login-status'),x.message||'Google sign-in failed.','error')}});$('#refresh-admin')?.addEventListener('click',adminRefresh);$('#founder-access-form')?.addEventListener('submit',async event=>{event.preventDefault();const button=event.currentTarget.querySelector('[type=submit]');if(button)button.disabled=true;try{await grantFounderStudioAccess(event.currentTarget)}catch(error){notice($('#founder-access-status'),error.message||'Could not grant Founder Studio access.','error')}finally{if(button)button.disabled=false}});$('#founder-access-refresh')?.addEventListener('click',()=>loadFounderAccess());$('#profile-form')?.addEventListener('change',e=>{if(e.target.name==='avatar'&&e.target.files?.[0]){let u=URL.createObjectURL(e.target.files[0]);$('#profile-avatar').innerHTML='<img src="'+u+'" alt="Profile photo preview">'}});const authStateSubscription=db?.auth.onAuthStateChange((event,nextSession)=>{Promise.resolve().then(()=>refreshAuth(nextSession,true)).catch(error=>{logDiagnostic('HTE auth-state update failed',error);notice($('[data-auth-status]'),'Your sign-in state could not be refreshed. Please reload the page.','error')});});function hteUuid(){
  const cryptoApi=globalThis.crypto;
  if(typeof cryptoApi?.randomUUID==='function')return cryptoApi.randomUUID();
  if(typeof cryptoApi?.getRandomValues!=='function')throw new Error('Secure random generation is unavailable in this browser.');
  const bytes=new Uint8Array(16);
  cryptoApi.getRandomValues(bytes);
  bytes[6]=(bytes[6]&0x0f)|0x40;
  bytes[8]=(bytes[8]&0x3f)|0x80;
  const hex=Array.from(bytes,value=>value.toString(16).padStart(2,'0')).join('');
  return `${hex.slice(0,8)}-${hex.slice(8,12)}-${hex.slice(12,16)}-${hex.slice(16,20)}-${hex.slice(20)}`;
}
function hteAudienceIdentity(key,storage){
  try{let value=storage.getItem(key);if(!value){value=hteUuid();storage.setItem(key,value)}return value}catch{return hteUuid()}
}
const hteVisitorId=hteAudienceIdentity('hte.audience.visitor.v1',localStorage);
const hteSessionId=hteAudienceIdentity('hte.audience.session.v1',sessionStorage);
function recordAudienceEvent(eventType,trackId=null,artistId=null){
  if(!db)return;
  const payload={visitor_id:hteVisitorId,session_id:hteSessionId,event_type:eventType,track_id:trackId||null,artist_id:artistId||null,page_path:(location.pathname+location.hash).slice(0,300),source:'website'};
  db.from('hte_audience_events').insert(payload).then(({error})=>{if(error)logDiagnostic('HTE audience event was not recorded',error)}).catch(error=>logDiagnostic('HTE audience event request failed',error));
}
let hteCatalogueChannel=null;
function subscribeCatalogueChanges(){
  if(!db||hteCatalogueChannel)return;
  hteCatalogueChannel=db.channel('hte-public-catalogue-sync')
    .on('postgres_changes',{event:'*',schema:'public',table:'tracks'},()=>loadCatalog())
    .on('postgres_changes',{event:'*',schema:'public',table:'artists'},()=>loadCatalog())
    .on('postgres_changes',{event:'*',schema:'public',table:'releases'},()=>loadCatalog())
    .subscribe(status=>{if(status==='CHANNEL_ERROR'||status==='TIMED_OUT')console.warn('HTE live catalogue sync is temporarily unavailable; refresh will still work.')});
}
document.addEventListener('play',event=>{
  const audio=event.target;
  if(audio instanceof HTMLAudioElement&&audio.dataset.trackPlay&&!audio.dataset.hteCounted){
    audio.dataset.hteCounted='true';
    recordAudienceEvent('track_play',audio.dataset.trackPlay);
  }
},true);
document.addEventListener('click',event=>{
  const link=event.target.closest?.('[data-track-download],[data-track-open]');
  if(!link)return;
  if(link.dataset.trackDownload)recordAudienceEvent('track_download',link.dataset.trackDownload);
  else if(link.dataset.trackOpen)recordAudienceEvent('track_play',link.dataset.trackOpen);
});
if($('#year'))$('#year').textContent=new Date().getFullYear();$$('[data-start-form],#contact-form,#booking-form,#feedback-form').forEach(f=>f.dataset.startedAt=String(Date.now()));refreshAuth().catch(error=>{logDiagnostic('HTE authentication initialisation failed',error);if($('#account-login'))$('#account-login').hidden=false;if($('#account-content'))$('#account-content').hidden=true;notice($('[data-auth-status]'),'We could not check your sign-in session. Please reload the page and try again.','error')});if($('#public-tracks')){loadCatalog();subscribeCatalogueChanges()}if(!location.pathname.includes('/admin/')&&!location.pathname.includes('/account/'))recordAudienceEvent('page_view')})();