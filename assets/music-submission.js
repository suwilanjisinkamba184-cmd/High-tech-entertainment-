(()=>{
"use strict";
const $=s=>document.querySelector(s);
const form=$("#music-submission-form"),authBox=$("#submission-auth"),listBox=$("#my-submissions"),status=$("#submission-status"),trackHost=$("#submission-tracks");
const cfg=window.HTE_SUPABASE_CONFIG||{};
if(!form||!window.supabase||!cfg.url||!cfg.publishableKey){if(status)status.textContent="The submission service could not load. Refresh and try again.";return}
const db=window.supabase.createClient(cfg.url,cfg.publishableKey,{auth:{persistSession:true,autoRefreshToken:true,detectSessionInUrl:true,flowType:"pkce"}});
const esc=value=>String(value??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
const names=value=>String(value||"").split(",").map(x=>x.trim()).filter(Boolean).slice(0,12);
const say=(message,type="")=>{if(!status)return;status.textContent=message;status.className="submission-status "+type;status.setAttribute("role",type==="error"?"alert":"status");status.setAttribute("aria-live",type==="error"?"assertive":"polite")};
let session=null,formStartedAt=Date.now();
$("#form-started-at").value=String(formStartedAt);
function fileExt(file){return String(file?.name||"").split(".").pop().toLowerCase()}
function safeName(name){return String(name||"upload").normalize("NFKD").replace(/[^a-zA-Z0-9._-]/g,"_").slice(0,120)||"upload"}
function mimeFor(file,kind){const ext=fileExt(file);const types=kind==="artwork"?{jpg:"image/jpeg",jpeg:"image/jpeg",png:"image/png",webp:"image/webp"}:{mp3:"audio/mpeg",m4a:"audio/mp4",wav:"audio/wav",flac:"audio/flac",ogg:"audio/ogg",aac:"audio/aac"};return types[ext]||file.type||"application/octet-stream"}
function addTrack(index){
 const row=document.createElement("article");row.className="track-row";row.dataset.trackRow="";
 row.innerHTML='<div class="track-row-head"><strong>TRACK '+index+'</strong>'+(index>1?'<button class="remove-track" type="button">Remove track</button>':'')+'</div>'+
 '<label>Track title<input data-track-title maxlength="180" required placeholder="Track title"></label>'+
 '<label>Audio file<input data-track-file type="file" accept=".mp3,.m4a,.wav,.flac,.ogg,.aac,audio/mpeg,audio/mp4,audio/wav,audio/flac,audio/ogg,audio/aac" required><small>MP3, M4A, WAV, FLAC, OGG or AAC · maximum 50 MB</small></label>'+
 '<label>Producer(s)<input data-track-producers maxlength="500" required placeholder="Names, separated by commas"><small>List every credited producer.</small></label>'+
 '<label>Composer(s) / songwriter(s)<input data-track-composers maxlength="500" required placeholder="Names, separated by commas"><small>If the same person produced and composed the track, list them in both roles.</small></label>'+
 '<label>Featured artists<input data-track-features maxlength="500" placeholder="Names, separated by commas"></label>'+
 '<label>Record label for this track<input data-track-label maxlength="180" placeholder="Optional if already stated above"></label>'+
 '<label class="full">ISRC <span class="small">(optional)</span><input data-track-isrc maxlength="12" placeholder="International Standard Recording Code"></label>';
 row.querySelector(".remove-track")?.addEventListener("click",()=>{row.remove();renumberTracks();updateLabelRights()});
 trackHost.append(row);
}
function renumberTracks(){[...trackHost.children].forEach((row,i)=>{row.querySelector(".track-row-head strong").textContent="TRACK "+(i+1);const remove=row.querySelector(".remove-track");if(i===0&&remove)remove.remove();else if(i>0&&!remove){const b=document.createElement("button");b.type="button";b.className="remove-track";b.textContent="Remove track";b.addEventListener("click",()=>{row.remove();renumberTracks()});row.querySelector(".track-row-head").append(b)}})}
function resetTracks(){trackHost.innerHTML="";const album=$("#release-type").value==="album";addTrack(1);if(album)addTrack(2);$("#add-track").hidden=!album}
$("#release-type").addEventListener("change",resetTracks);
$("#add-track").addEventListener("click",()=>{if(trackHost.children.length>=30)return say("Albums can contain up to 30 tracks.","error");addTrack(trackHost.children.length+1)});
function updateLabelRights(){
 const hasLabel=!!$("#label-name").value.trim()||[...trackHost.querySelectorAll("[data-track-label]")].some(input=>input.value.trim());
 $("#label-rights-row").hidden=!hasLabel;
 $("#label-rights-row").querySelector("input").required=hasLabel;
}
$("#label-name").addEventListener("input",updateLabelRights);
trackHost.addEventListener("input",event=>{if(event.target.matches("[data-track-label]"))updateLabelRights()});
function setAuthState(user){
 session=user?{user}:null;
 authBox.hidden=!!user;form.hidden=!user;listBox.hidden=!user;
 if(user){formStartedAt=Date.now();$("#form-started-at").value=String(formStartedAt);loadSubmissions()}
}
async function refreshSession(){const {data,error}=await db.auth.getSession();if(error)throw error;setAuthState(data.session?.user||null)}
async function loadSubmissions(){
 const host=$("#submission-list");host.innerHTML="<p>Loading your submissions…</p>";
 const {data:rows,error}=await db.from("music_submissions").select("id,release_type,release_title,primary_artist,status,decision_note,risk_flags,promotion_status,promotion_fee_zmw,created_at,updated_at").order("created_at",{ascending:false}).limit(50);
 if(error){host.innerHTML="<p>Your submissions could not be loaded. Refresh and retry.</p>";return}
 if(!rows?.length){host.innerHTML="<p>You have not submitted music yet.</p>";return}
 const ids=rows.map(x=>x.id);
 const [{data:tracks},{data:appeals}]=await Promise.all([
  db.from("music_submission_tracks").select("submission_id,track_number,title").in("submission_id",ids).order("track_number"),
  db.from("music_submission_appeals").select("id,submission_id,status,appeal_reason,decision_note").in("submission_id",ids).order("created_at",{ascending:false})
 ]);
 host.innerHTML=rows.map(row=>{
  const list=(tracks||[]).filter(t=>t.submission_id===row.id).map(t=>esc(t.track_number)+". "+esc(t.title)).join("<br>");
  const appeal=(appeals||[]).find(a=>a.submission_id===row.id);
  const badge=esc(row.status.replaceAll("_"," "));
  let action="";
  if(row.status==="rejected"&&!appeal)action='<form data-appeal-form data-id="'+esc(row.id)+'"><label>Appeal this decision<textarea name="appeal_reason" minlength="20" maxlength="3000" required placeholder="Explain why you believe the decision should be reconsidered."></textarea></label><button class="submission-button" type="submit">Submit appeal</button></form>';
  else if(row.status==="rejected"&&appeal)action='<p>Appeal status: '+esc(appeal.status.replaceAll("_"," "))+'</p>';
  if(row.status==="needs_changes")action='<p>HTE has requested corrections. Upload a corrected version as a new submission.</p><a class="submission-button" href="#music-submission-form">Submit corrected version</a>';
  if(row.status==="approved"&&row.promotion_status==="not_requested")action='<div class="submission-card-actions"><button class="submission-button gold" data-promotion="'+esc(row.id)+'" type="button">Request promotion · K75</button></div>';
  else if(row.promotion_status&&row.promotion_status!=="not_requested")action='<p>Promotion request: '+esc(row.promotion_status.replaceAll("_"," "))+' · K'+esc(Number(row.promotion_fee_zmw||75).toFixed(2))+'</p>';
  return '<article class="submission-card"><div class="submission-card-head"><div><h3>'+esc(row.release_title)+'</h3><p>'+esc(row.release_type)+' · '+esc(row.primary_artist)+' · '+new Date(row.created_at).toLocaleDateString()+'</p></div><span class="submission-badge">'+badge+'</span></div><p>'+list+'</p>'+(row.decision_note?'<p><strong>HTE review note:</strong> '+esc(row.decision_note)+'</p>':"")+(row.risk_flags?.length?'<p>Additional checks: '+esc(row.risk_flags.join(", ").replaceAll("_"," "))+'</p>':"")+action+'</article>';
 }).join("");
}
form.addEventListener("submit",async event=>{
 event.preventDefault();const button=form.querySelector('[type="submit"]');button.disabled=true;
 let uploadIntentId=null;
 try{
  const user=session?.user;if(!user)throw Error("Sign in before submitting music.");
  const data=new FormData(form),releaseType=String(data.get("release_type")),releaseTitle=String(data.get("release_title")||"").trim(),primaryArtist=String(data.get("primary_artist")||"").trim();
  const artwork=data.get("artwork");
  if(!(artwork instanceof File)||!artwork.size)throw Error("Choose clear release artwork.");
  if(!["image/jpeg","image/png","image/webp"].includes(mimeFor(artwork,"artwork"))||artwork.size>10*1024*1024)throw Error("Artwork must be JPG, PNG or WebP and no larger than 10 MB.");
  const rows=[...trackHost.querySelectorAll("[data-track-row]")];
  if((releaseType==="single"&&rows.length!==1)||(releaseType==="album"&&(rows.length<2||rows.length>30)))throw Error("A single needs one track. An album needs 2–30 tracks.");
  const selectedTracks=rows.map((row,index)=>({
   row,file:row.querySelector("[data-track-file]").files?.[0],title:row.querySelector("[data-track-title]").value.trim(),index
  }));
  if(selectedTracks.some(item=>!item.file||!item.title))throw Error("Add a title and audio file for every track.");
  if(selectedTracks.some(item=>!["mp3","m4a","wav","flac","ogg","aac"].includes(fileExt(item.file))||item.file.size<1||item.file.size>50*1024*1024))throw Error("Each track must be MP3, M4A, WAV, FLAC, OGG or AAC and no larger than 50 MB.");
  const totalBytes=selectedTracks.reduce((sum,item)=>sum+item.file.size,0);
  if(totalBytes>150*1024*1024)throw Error("The combined audio in one release must be 150 MB or smaller.");
  if(data.get("terms_accepted")!=="on")throw Error("Accept the HTE submission terms before continuing.");
  const submissionId=crypto.randomUUID();uploadIntentId=submissionId;
  say("Preparing secure, private upload links…");
  const {data:intent,error:intentError}=await db.functions.invoke("create-music-upload-intent",{body:{
   submission_id:submissionId,release_type:releaseType,
   artwork:{file_name:artwork.name,size_bytes:artwork.size},
   tracks:selectedTracks.map(item=>({file_name:item.file.name,size_bytes:item.file.size}))
  }});
  if(intentError)throw intentError;
  if(!intent?.success||!intent.artwork?.token||!Array.isArray(intent.tracks)||intent.tracks.length!==selectedTracks.length)throw Error(intent?.error||"Could not prepare secure upload links.");
  say("Uploading artwork to private storage…");
  const artPath=intent.artwork.path;
  const {error:artError}=await db.storage.from("hte-submission-artwork").uploadToSignedUrl(artPath,intent.artwork.token,artwork,{contentType:mimeFor(artwork,"artwork")});
  if(artError)throw artError;
  const trackPayload=[];
  for(let i=0;i<selectedTracks.length;i++){
   const item=selectedTracks[i],signed=intent.tracks[i];
   if(!signed?.token||!signed?.path)throw Error("Secure upload link missing for track "+(i+1)+".");
   say("Uploading track "+(i+1)+" of "+selectedTracks.length+" to private storage…");
   const {error:uploadError}=await db.storage.from("hte-music-submissions").uploadToSignedUrl(signed.path,signed.token,item.file,{contentType:mimeFor(item.file,"audio")});
   if(uploadError)throw uploadError;
   trackPayload.push({
    title:item.title,audio_path:signed.path,original_file_name:signed.original_file_name,file_size_bytes:signed.file_size_bytes,
    producer_credits:names(item.row.querySelector("[data-track-producers]").value),
    composer_credits:names(item.row.querySelector("[data-track-composers]").value),
    featured_artists:names(item.row.querySelector("[data-track-features]").value),
    record_label:item.row.querySelector("[data-track-label]").value.trim(),
    isrc:item.row.querySelector("[data-track-isrc]").value.trim()
   });
  }
  const rights={
   master_rights_confirmed:data.get("master_rights_confirmed")==="on",
   composition_rights_confirmed:data.get("composition_rights_confirmed")==="on",
   performer_consents_confirmed:data.get("performer_consents_confirmed")==="on",
   artwork_rights_confirmed:data.get("artwork_rights_confirmed")==="on",
   sample_clearance_confirmed:data.get("sample_clearance_confirmed")==="on",
   label_authorized:!(String(data.get("label_name")||"").trim()||trackPayload.some(track=>String(track.record_label||"").trim()))||data.get("label_authorized")==="on"
  };
  say("Sending your release for private founder review…");
  const {data:result,error:submitError}=await db.functions.invoke("submit-music",{body:{
   submission_id:submissionId,form_started_at:formStartedAt,website:String(data.get("website")||""),terms_accepted:data.get("terms_accepted")==="on",
   release_type:releaseType,release_title:releaseTitle,primary_artist:primaryArtist,
   featured_artists:names(data.get("featured_artists")),label_name:String(data.get("label_name")||"").trim(),
   artwork_path:artPath,rights_declaration:rights,tracks:trackPayload
  }});
  if(submitError)throw submitError;
  if(!result?.success)throw Error(result?.error||"Your submission could not be completed.");
  uploadIntentId=null;
  form.reset();resetTracks();formStartedAt=Date.now();$("#form-started-at").value=String(formStartedAt);$("#label-rights-row").hidden=true;$("#label-rights-row").querySelector("input").required=false;
  say("Submission received. Your music is private and waiting for founder review.","success");
  await loadSubmissions();
 }catch(error){
  if(uploadIntentId){
   const {data:existing}=await db.from("music_submissions").select("id,status").eq("id",uploadIntentId).maybeSingle();
   if(existing){
    uploadIntentId=null;say("Your submission was received. Refreshing your submission list…","success");await loadSubmissions();return;
   }
   const {error:cancelError}=await db.functions.invoke("create-music-upload-intent",{body:{action:"cancel",submission_id:uploadIntentId}});
   if(cancelError)console.warn("HTE private upload cancellation could not be confirmed",cancelError);
  }
  say(error?.message||"Your submission could not be sent. Please retry.","error");
 }finally{button.disabled=false}
});
document.addEventListener("submit",async event=>{
 const appeal=event.target.closest("[data-appeal-form]");if(!appeal)return;event.preventDefault();
 const button=appeal.querySelector('[type="submit"]');button.disabled=true;
 try{const {data,error}=await db.functions.invoke("appeal-music-submission",{body:{submission_id:appeal.dataset.id,appeal_reason:appeal.elements.appeal_reason.value.trim()}});if(error)throw error;if(!data?.success)throw Error(data?.error||"Appeal could not be sent.");await loadSubmissions()}catch(error){say(error?.message||"Appeal could not be sent.","error")}finally{button.disabled=false}
});
document.addEventListener("click",async event=>{
 const button=event.target.closest("[data-promotion]");if(!button)return;button.disabled=true;
 try{const {data,error}=await db.functions.invoke("request-music-promotion",{body:{submission_id:button.dataset.promotion}});if(error)throw error;if(!data?.success)throw Error(data?.error||"Promotion request could not be sent.");say(data.message,"success");await loadSubmissions()}catch(error){say(error?.message||"Promotion request could not be sent.","error")}finally{button.disabled=false}
});
$("#refresh-submissions").addEventListener("click",loadSubmissions);
db.auth.onAuthStateChange((_event,next)=>{setAuthState(next?.user||null)});
refreshSession().catch(error=>say(error?.message||"Could not restore your sign-in session.","error"));
resetTracks();updateLabelRights();
})();