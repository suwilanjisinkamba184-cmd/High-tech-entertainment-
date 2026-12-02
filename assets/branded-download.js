(()=>{'use strict';
const $=s=>document.querySelector(s),params=new URLSearchParams(location.search),trackId=params.get('track');
const config=window.HTE_SUPABASE_CONFIG||{},client=window.HTE_SUPABASE_CLIENT||(window.supabase&&config.url&&config.publishableKey?window.supabase.createClient(config.url,config.publishableKey):null);
const button=$('#create-download'),status=$('#download-status'),title=$('#track-title'),artist=$('#track-artist'),progress=$('#download-progress');
let track=null,busy=false;
function message(text,type=''){status.textContent=text;status.className='status '+type}
function createRequestNonce(){
 const bytes=new Uint8Array(16);crypto.getRandomValues(bytes);
 bytes[6]=(bytes[6]&0x0f)|0x40;bytes[8]=(bytes[8]&0x3f)|0x80;
 const hex=Array.from(bytes,value=>value.toString(16).padStart(2,'0')).join('');
 return hex.slice(0,8)+'-'+hex.slice(8,12)+'-'+hex.slice(12,16)+'-'+hex.slice(16,20)+'-'+hex.slice(20);
}
async function load(){
 if(!client){message('The secure catalogue connection is unavailable. Reload this page and try again.','error');return}
 if(!trackId){message('No track was selected. Return to the HTE catalogue and choose a song.','error');return}
 try{
  const result=await client.from('tracks').select('id,title,artist,audio_url,branded_audio_url,download_branding_status,source_platform,rights_status,download_allowed,is_published').eq('id',trackId).eq('is_published',true).single();
  if(result.error)throw result.error;track=result.data;
  title.textContent=track.title||'HTE track';artist.textContent=track.artist||'High-Tech Entertainment';
  if(track.source_platform!=='direct'||track.download_allowed!==true||track.rights_status!=='owned_or_licensed')throw Error('Download is available only for HTE-owned or licensed audio with confirmed permissions.');
  if(track.download_branding_status!=='ready'||!track.branded_audio_url)throw Error('The branded HTE download is not ready yet.');
  button.disabled=false;
  message('Ready. Supabase will copy the authorised audio into private temporary storage and prepare your download.','success');
 }catch(error){console.error('HTE download eligibility check failed',error);message('This download is not currently available. Please try again later.','error');button.disabled=true}
}
async function startDownload(){
 if(busy||!track)return;busy=true;button.disabled=true;progress.style.width='8%';
 try{
  message('Checking rights and preparing a private temporary Supabase copy…');
  const sessionResult=await client.auth.getSession();
  const accessToken=sessionResult?.data?.session?.access_token;
  const headers={'Content-Type':'application/json','apikey':config.publishableKey};
  if(accessToken)headers.Authorization='Bearer '+accessToken;
  const endpoint=config.url?config.url.replace(/\/+$/,'')+'/functions/v1/hte-download-delivery':'';
  if(!endpoint)throw new Error('The secure download service is not configured.');
  const response=await fetch(endpoint,{
   method:'POST',headers,body:JSON.stringify({action:'prepare',trackId:track.id,requestNonce:createRequestNonce()})
  });
  const data=await response.json().catch(()=>({}));
  if(!response.ok||!data?.success||!data?.downloadUrl)throw new Error(data?.error||'The secure download could not be prepared.');
  progress.style.width='100%';
  const anchor=document.createElement('a');anchor.href=data.downloadUrl;anchor.download=data.fileName||'HTE-audio';anchor.rel='noopener';anchor.style.display='none';document.body.append(anchor);anchor.click();anchor.remove();
  message('Your download is ready. The private Supabase copy is automatically removed after 30 minutes; this download link expires in 3 minutes.','success');
 }catch(error){console.error('HTE secure download preparation failed',error);message('The secure download could not be prepared. Please try again later.','error')}
 finally{busy=false;button.disabled=false}
}
button.addEventListener('click',startDownload);
load();
})();