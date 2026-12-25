(()=>{
"use strict";
const $=s=>document.querySelector(s),db=window.HTE_SUPABASE_CLIENT;
const host=$("#music-submissions-queue"),status=$("#music-submissions-status");
if(!host||!db)return;
const esc=value=>String(value??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
const say=(message,type="")=>{if(status){status.textContent=message;status.className="status "+type;status.setAttribute("role",type==="error"?"alert":"status");status.setAttribute("aria-live",type==="error"?"assertive":"polite")}};
async function verifyFounder(){
 const {data:sessionData,error:sessionError}=await db.auth.getSession();
 if(sessionError)throw sessionError;
 if(!sessionData.session?.user)throw Error("Founder sign-in is required.");
 const {data:role,error}=await db.rpc("hte_my_role");
 if(error||role!=="owner")throw Error("Only the verified founder account can review music submissions.");
 return sessionData.session.user;
}
async function signed(bucket,path){
 const {data,error}=await db.storage.from(bucket).createSignedUrl(path,900);
 if(error)throw error;
 return data.signedUrl;
}
function rightsHtml(rights){
 const labels=[
  ["master_rights_confirmed","Master recording rights"],
  ["composition_rights_confirmed","Composition and lyrics"],
  ["performer_consents_confirmed","Performer permissions"],
  ["artwork_rights_confirmed","Artwork rights"],
  ["sample_clearance_confirmed","Samples cleared / none"],
  ["label_authorized","Label authorization"],
 ];
 return '<div class="hte-submission-rights">'+labels.map(([key,label])=>'<span class="'+(rights?.[key]===true?"yes":"")+'">'+(rights?.[key]===true?"✓ ":"✕ ")+esc(label)+'</span>').join("")+'</div>';
}
async function renderCard(row,tracks,appeals){
 const cover=await signed("hte-submission-artwork",row.artwork_path).catch(()=>null);
 const trackRows=await Promise.all(tracks.map(async track=>{
  const audio=await signed("hte-music-submissions",track.audio_path).catch(()=>null);
  return '<article class="hte-submission-track"><strong>'+esc(track.track_number)+'. '+esc(track.title)+'</strong><p class="hte-submission-credits">Producer: '+esc((track.producer_credits||[]).join(", ")||"Not supplied")+' · Composer: '+esc((track.composer_credits||[]).join(", ")||"Not supplied")+' · Label: '+esc(track.record_label||row.label_name||"Not supplied")+'</p>'+(audio?'<audio controls preload="none" src="'+esc(audio)+'">Audio preview unavailable.</audio>':'<p>Private audio preview unavailable. Refresh the queue.</p>')+'</article>';
 }));
 const appeal=appeals.find(a=>a.submission_id===row.id&&a.status==="pending");
 const flags=(row.risk_flags||[]).map(x=>x.replaceAll("_"," ")).join(", ");
 const actions=row.status==="pending_review"||row.status==="needs_changes"
  ?'<div class="hte-submission-review"><label>Founder decision note<textarea data-review-note placeholder="Required for rejection or correction request; optional for approval."></textarea></label><div class="hte-submission-actions"><button class="btn gold" data-review="approved" data-id="'+esc(row.id)+'">Approve & publish</button><button class="btn" data-review="needs_changes" data-id="'+esc(row.id)+'">Request changes</button><button class="btn danger" data-review="rejected" data-id="'+esc(row.id)+'">Reject</button><button class="btn danger" data-review="cancelled" data-id="'+esc(row.id)+'">Cancel submission</button></div></div>'
  :"";
 const promotionNext={
  requested:[["awaiting_payment","Payment instructions sent"],["cancelled","Cancel promotion"]],
  awaiting_payment:[["paid","Mark K75 received"],["cancelled","Cancel promotion"]],
  paid:[["scheduled","Schedule campaign"],["cancelled","Cancel promotion"]],
  scheduled:[["completed","Mark campaign completed"]]
 };
 const nextPromotionActions=(promotionNext[row.promotion_status]||[]).filter(([next])=>next!=="scheduled"||row.royalty_terms_confirmed===true);
 const royaltyConfirmation=row.status==="approved"&&row.promotion_status==="paid"&&!row.royalty_terms_confirmed
  ?'<div class="hte-submission-review"><label>Written royalty split / agreement reference<textarea data-royalty-reference placeholder="Record the agreed artist, producer, composer, label and HTE royalty split or the signed agreement reference."></textarea></label><label><input type="checkbox" data-artist-agreed> I confirm the artist has agreed to this written royalty arrangement.</label><div class="hte-submission-actions"><button class="btn gold" data-confirm-royalty data-id="'+esc(row.id)+'">Confirm royalty agreement</button></div></div>'
  :"";
 const royaltyConfirmed=row.royalty_terms_confirmed?'<p>Written royalty terms confirmed: '+esc(row.royalty_terms_reference||"Agreement recorded")+'</p>':"";
 const promotionActions=row.status==="approved"&&row.promotion_status!=="not_requested"
  ?'<div class="hte-submission-appeal"><strong>Promotion request · K'+esc(Number(row.promotion_fee_zmw||75).toFixed(2))+'</strong><p>Current status: '+esc(row.promotion_status.replaceAll("_"," "))+'</p>'+royaltyConfirmed+royaltyConfirmation+'<div class="hte-submission-actions">'+nextPromotionActions.map(([next,label])=>'<button class="btn" data-promotion-status="'+esc(next)+'" data-id="'+esc(row.id)+'">'+esc(label)+'</button>').join("")+'</div></div>'
  :"";
 const appealHtml=appeal?'<div class="hte-submission-appeal"><strong>Appeal awaiting review</strong><p>'+esc(appeal.appeal_reason)+'</p><label>Appeal decision note<textarea data-appeal-note placeholder="Explain your appeal decision."></textarea></label><div class="hte-submission-actions"><button class="btn gold" data-appeal-decision="reopen" data-appeal-id="'+esc(appeal.id)+'">Reopen for review</button><button class="btn danger" data-appeal-decision="uphold" data-appeal-id="'+esc(appeal.id)+'">Uphold rejection</button></div></div>':"";
 return '<article class="hte-submission-card"><div class="hte-submission-card-head"><div><h3>'+esc(row.release_title)+'</h3><p>'+esc(row.release_type)+' · '+esc(row.primary_artist)+(row.featured_artists?.length?' feat. '+esc(row.featured_artists.join(", ")):"")+'</p><p class="hte-submission-meta">Submitted '+new Date(row.created_at).toLocaleString()+' · Account '+esc(row.submitted_by.slice(0,8))+' · '+esc(row.label_name||"Independent")+'</p></div><span class="hte-submission-state">'+esc(row.status.replaceAll("_"," "))+'</span></div><div class="hte-submission-content">'+(cover?'<img class="hte-submission-art" src="'+esc(cover)+'" alt="Private submission artwork">':'<div class="hte-submission-art"></div>')+'<div class="hte-submission-tracks">'+trackRows.join("")+'</div></div>'+rightsHtml(row.rights_declaration)+(flags?'<div class="hte-submission-risk">Automated review flags (not a copyright finding): '+esc(flags)+' · Risk score '+esc(row.risk_score)+'/100</div>': '<p>No duplicate metadata flags. Rights still require founder review.</p>')+(row.decision_note?'<p><strong>Previous review note:</strong> '+esc(row.decision_note)+'</p>':"")+actions+promotionActions+appealHtml+'</article>';
}
async function loadQueue(){
 try{
  await verifyFounder();
  say("Loading private music submissions…");
  host.innerHTML='<div class="hte-submission-queue-empty">Loading review queue…</div>';
  const {data:rows,error}=await db.from("music_submissions").select("*").order("risk_score",{ascending:false}).order("created_at",{ascending:true}).limit(100);
  if(error)throw error;
  if(!rows?.length){host.innerHTML='<div class="hte-submission-queue-empty">No artist submissions have been received yet.</div>';say("Review queue is clear.","success");return}
  const ids=rows.map(x=>x.id);
  const [{data:tracks,error:trackError},{data:appeals,error:appealError}]=await Promise.all([
   db.from("music_submission_tracks").select("*").in("submission_id",ids).order("track_number"),
   db.from("music_submission_appeals").select("*").in("submission_id",ids).order("created_at",{ascending:false})
  ]);
  if(trackError)throw trackError;if(appealError)throw appealError;
  const cards=await Promise.all(rows.map(row=>renderCard(row,(tracks||[]).filter(t=>t.submission_id===row.id),appeals||[])));
  host.innerHTML=cards.join("");
  say(rows.length+" submission(s) loaded. Pending and appealed items are shown first.","success");
 }catch(error){
  host.innerHTML='<div class="hte-submission-queue-empty">'+esc(error.message||"Could not load the music review queue.")+'</div>';
  say(error.message||"Could not load the music review queue.","error");
 }
}
async function review(button){
 const id=button.dataset.id,decision=button.dataset.review;
 const card=button.closest(".hte-submission-card"),note=card?.querySelector("[data-review-note]")?.value.trim()||"";
 if(["rejected","needs_changes"].includes(decision)&&note.length<10){say("Add a clear reason of at least 10 characters before rejecting or requesting changes.","error");return}
 if(decision==="approved"&&!confirm("Approve this release and copy its audio and artwork into the public HTE catalogue?"))return;
 if(decision==="cancelled"&&!confirm("Cancel this music submission? It will not be published."))return;
 button.disabled=true;
 try{
  const {data,error}=await db.functions.invoke("review-music-submission",{body:{submission_id:id,decision,note}});
  if(error)throw error;if(!data?.success)throw Error(data?.error||"Review action failed.");
  say(decision==="approved"?"Release approved and published to the HTE catalogue.":"Submission updated: "+decision.replaceAll("_"," ")+".","success");
  await loadQueue();
 }catch(error){say(error.message||"Review action failed.","error");button.disabled=false}
}
async function confirmRoyalty(button){
 const id=button.dataset.id,card=button.closest(".hte-submission-card");
 const reference=card?.querySelector("[data-royalty-reference]")?.value.trim()||"";
 const agreed=card?.querySelector("[data-artist-agreed]")?.checked===true;
 if(reference.length<8){say("Enter the written royalty split or signed agreement reference.","error");return}
 if(!agreed){say("Confirm that the artist has agreed to the written royalty arrangement.","error");return}
 button.disabled=true;
 try{
  const {data,error}=await db.functions.invoke("review-music-submission",{body:{action:"confirm_royalty_terms",submission_id:id,agreement_reference:reference,artist_agreed:true}});
  if(error)throw error;if(!data?.success)throw Error(data?.error||"Royalty agreement could not be confirmed.");
  say("Written royalty agreement recorded. The campaign can now be scheduled.","success");await loadQueue();
 }catch(error){say(error.message||"Royalty agreement could not be confirmed.","error");button.disabled=false}
}
async function updatePromotion(button){
 const next=button.dataset.promotionStatus,id=button.dataset.id;
 if(!confirm("Update the promotion request to "+next.replaceAll("_"," ")+"?"))return;
 button.disabled=true;
 try{
  const {data,error}=await db.functions.invoke("review-music-submission",{body:{action:"promotion_status",submission_id:id,promotion_status:next}});
  if(error)throw error;if(!data?.success)throw Error(data?.error||"Promotion status update failed.");
  say("Promotion request updated: "+next.replaceAll("_"," ")+".","success");await loadQueue();
 }catch(error){say(error.message||"Promotion status update failed.","error");button.disabled=false}
}
async function reviewAppeal(button){
 const id=button.dataset.appealId,decision=button.dataset.appealDecision;
 const card=button.closest(".hte-submission-card"),note=card?.querySelector("[data-appeal-note]")?.value.trim()||"";
 if(note.length<5){say("Add a short explanation for the appeal decision.","error");return}
 if(decision==="reopen"&&!confirm("Reopen this submission for another founder review?"))return;
 button.disabled=true;
 try{
  const {data,error}=await db.functions.invoke("review-music-submission",{body:{action:"review_appeal",appeal_id:id,appeal_decision:decision,note}});
  if(error)throw error;if(!data?.success)throw Error(data?.error||"Appeal decision failed.");
  say(decision==="reopen"?"Appeal accepted. Submission returned to the review queue.":"Appeal reviewed. The original rejection remains in place.","success");
  await loadQueue();
 }catch(error){say(error.message||"Appeal decision failed.","error");button.disabled=false}
}
document.addEventListener("click",event=>{
 const tab=event.target.closest('[data-tab="submissions"]');if(tab){loadQueue();return}
 const refresh=event.target.closest("#refresh-music-submissions");if(refresh){loadQueue();return}
 const action=event.target.closest("[data-review]");if(action){review(action);return}
 const royalty=event.target.closest("[data-confirm-royalty]");if(royalty){confirmRoyalty(royalty);return}
 const promotion=event.target.closest("[data-promotion-status]");if(promotion){updatePromotion(promotion);return}
 const appeal=event.target.closest("[data-appeal-decision]");if(appeal)reviewAppeal(appeal);
});
})();
