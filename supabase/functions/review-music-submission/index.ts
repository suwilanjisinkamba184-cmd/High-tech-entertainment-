import { createClient } from "npm:@supabase/supabase-js@2.119.0";
const origins = new Set(["https://suwilanjisinkamba184-cmd.github.io","http://localhost:4321","http://127.0.0.1:4321"]);
const headers = (origin: string | null) => ({
  "Access-Control-Allow-Origin": origin && origins.has(origin) ? origin : "https://suwilanjisinkamba184-cmd.github.io",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
});
const reply = (body: unknown,status=200,origin: string|null=null) =>
  new Response(JSON.stringify(body),{status,headers:{...headers(origin),"Content-Type":"application/json","Cache-Control":"no-store"}});
async function clients(req: Request): Promise<any> {
  const origin=req.headers.get("Origin");
  if(origin&&!origins.has(origin)) return {error:reply({error:"Origin not allowed"},403,origin)};
  const url=Deno.env.get("SUPABASE_URL"),service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const anon=Deno.env.get("SUPABASE_ANON_KEY")||Deno.env.get("SUPABASE_PUBLISHABLE_KEY")||"";
  const auth=req.headers.get("Authorization")||"",token=auth.replace(/^Bearer\s+/i,"");
  if(!url||!service||!anon) return {error:reply({error:"Music service is not configured"},503,origin)};
  if(!token||token===auth) return {error:reply({error:"Sign in is required"},401,origin)};
  const admin=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
  const {data,error}=await admin.auth.getUser(token);
  if(error||!data.user) return {error:reply({error:"Your session is invalid. Sign in again."},401,origin)};
  return {admin,user:data.user,origin,authorization:auth,anon,url};
}

function slug(value:string){return value.toLowerCase().normalize("NFKD").replace(/[\u0300-\u036f]/g,"").replace(/[^a-z0-9]+/g,"-").replace(/^-|-$/g,"").slice(0,60)||"track";}
Deno.serve(async(req)=>{
 const origin=req.headers.get("Origin");
 if(req.method==="OPTIONS")return new Response("ok",{headers:headers(origin)});
 if(req.method!=="POST")return reply({error:"Method not allowed"},405,origin);
 const ctx=await clients(req);if(ctx.error)return ctx.error;
 const {admin,user,authorization,anon}=ctx;
 const userClient=createClient(ctx.url,anon,{auth:{persistSession:false,autoRefreshToken:false},global:{headers:{Authorization:authorization}}});
 const {data:role,error:roleError}=await userClient.rpc("hte_my_role");
 if(roleError||role!=="owner")return reply({error:"Only the founder account can review music submissions."},403,origin);
 const auditFounderAction=async(action:string,entityId:string,details:Record<string,unknown>={})=>{
  try{const {error}=await admin.from("hte_admin_audit_log").insert({actor_id:user.id,action,entity_type:"music_submission",entity_id:entityId,details});if(error)console.warn("HTE founder audit event was not stored",error.message)}catch(error){console.warn("HTE founder audit write failed",error)}
 };
 let body:Record<string,unknown>;try{body=await req.json()}catch{return reply({error:"Invalid review request"},400,origin)}
 const action=String(body.action||"review");
 if(action==="confirm_royalty_terms"){
  const submissionId=String(body.submission_id||""),reference=String(body.agreement_reference||"").trim().slice(0,2000);
  if(!/^[0-9a-f-]{36}$/i.test(submissionId)||reference.length<8||body.artist_agreed!==true)return reply({error:"Record the written royalty split or agreement reference and confirm the artist has agreed."},400,origin);
  const {data:submission,error:lookupError}=await admin.from("music_submissions").select("id,status,promotion_status,royalty_terms_confirmed").eq("id",submissionId).maybeSingle();
  if(lookupError||!submission)return reply({error:"Music submission not found."},404,origin);
  if(submission.status!=="approved"||submission.promotion_status!=="paid")return reply({error:"Confirm royalty terms only after the K75 promotion payment is recorded."},409,origin);
  const {data:updated,error:updateError}=await admin.from("music_submissions").update({
   royalty_terms_confirmed:true,royalty_terms_reference:reference,updated_at:new Date().toISOString()
  }).eq("id",submissionId).eq("promotion_status","paid").select("id,royalty_terms_confirmed,royalty_terms_reference").maybeSingle();
  if(updateError||!updated)return reply({error:"Royalty agreement confirmation could not be saved."},409,origin);
  await admin.from("music_submission_activity").insert({submission_id:submissionId,actor_id:user.id,event_type:"royalty_terms_confirmed",details:{agreement_reference:reference,artist_agreed:true}});
  await auditFounderAction("music_submission.royalty_terms_confirmed",submissionId,{artist_agreed:true});
  return reply({success:true,royalty_terms:updated},200,origin);
 }
 if(action==="promotion_status"){
  const submissionId=String(body.submission_id||""),nextStatus=String(body.promotion_status||""),note=String(body.note||"").trim().slice(0,1000);
  if(!/^[0-9a-f-]{36}$/i.test(submissionId))return reply({error:"Invalid submission identifier"},400,origin);
  const {data:submission,error:lookupError}=await admin.from("music_submissions").select("id,status,promotion_status,royalty_terms_confirmed").eq("id",submissionId).maybeSingle();
  if(lookupError||!submission)return reply({error:"Music submission not found."},404,origin);
  if(submission.status!=="approved")return reply({error:"Promotion is available only for approved releases."},409,origin);
  const allowed:Record<string,string[]>={requested:["awaiting_payment","cancelled"],awaiting_payment:["paid","cancelled"],paid:["scheduled","cancelled"],scheduled:["completed","cancelled"]};
  if(!(allowed[submission.promotion_status]||[]).includes(nextStatus))return reply({error:"This promotion status transition is not allowed."},409,origin);
  if(nextStatus==="scheduled"&&submission.royalty_terms_confirmed!==true)return reply({error:"Confirm the written royalty-sharing agreement with the artist before scheduling this campaign."},409,origin);
  const {data:updated,error:updateError}=await admin.from("music_submissions").update({
   promotion_status:nextStatus,updated_at:new Date().toISOString()
  }).eq("id",submissionId).eq("promotion_status",submission.promotion_status).select("id,promotion_status,promotion_fee_zmw").maybeSingle();
  if(updateError||!updated)return reply({error:"Promotion status could not be updated. Refresh and retry."},409,origin);
  await admin.from("music_submission_activity").insert({submission_id:submissionId,actor_id:user.id,event_type:"promotion_updated",details:{from:submission.promotion_status,to:nextStatus,note}});
  await auditFounderAction("music_submission.promotion_updated",submissionId,{from:submission.promotion_status,to:nextStatus});
  return reply({success:true,promotion:updated},200,origin);
 }
 if(action==="review_appeal"){
  const appealId=String(body.appeal_id||""),decision=String(body.appeal_decision||""),note=String(body.note||"").trim().slice(0,2000);
  if(!/^[0-9a-f-]{36}$/i.test(appealId)||!["reopen","uphold"].includes(decision))return reply({error:"Invalid appeal decision"},400,origin);
  const {data:appeal,error:appealError}=await admin.from("music_submission_appeals").select("id,submission_id,status").eq("id",appealId).maybeSingle();
  if(appealError||!appeal||appeal.status!=="pending")return reply({error:"Pending appeal not found."},404,origin);
  const {error:updateAppealError}=await admin.from("music_submission_appeals").update({
   status:decision==="reopen"?"reopened":"upheld",decision_note:note||null,reviewed_by:user.id,reviewed_at:new Date().toISOString()
  }).eq("id",appealId).eq("status","pending");
  if(updateAppealError)return reply({error:"Appeal decision could not be saved."},500,origin);
  if(decision==="reopen"){
   const {error:reopenError}=await admin.from("music_submissions").update({
    status:"pending_review",decision_note:null,reviewed_by:null,reviewed_at:null,updated_at:new Date().toISOString()
   }).eq("id",appeal.submission_id).eq("status","rejected");
   if(reopenError)return reply({error:"Appeal recorded but the submission could not be reopened."},500,origin);
  }
  await admin.from("music_submission_activity").insert({submission_id:appeal.submission_id,actor_id:user.id,event_type:"appeal_reviewed",details:{appeal_id:appealId,decision,note}});
  await auditFounderAction("music_submission.appeal_reviewed",appeal.submission_id,{appeal_id:appealId,decision});
  return reply({success:true,status:decision},200,origin);
 }
 const submissionId=String(body.submission_id||""),decision=String(body.decision||""),note=String(body.note||"").trim().slice(0,2000);
 if(!/^[0-9a-f-]{36}$/i.test(submissionId)||!["approved","rejected","needs_changes","cancelled"].includes(decision))return reply({error:"Invalid submission decision"},400,origin);
 if(["rejected","needs_changes"].includes(decision)&&note.length<10)return reply({error:"Provide a clear reason or correction request of at least 10 characters."},400,origin);
 const {data:submission,error:submissionError}=await admin.from("music_submissions").select("*").eq("id",submissionId).maybeSingle();
 if(submissionError||!submission)return reply({error:"Music submission not found."},404,origin);
 if(!["pending_review","needs_changes"].includes(submission.status))return reply({error:"This submission has already been decided."},409,origin);
 const {data:tracks,error:tracksError}=await admin.from("music_submission_tracks").select("*").eq("submission_id",submissionId).order("track_number");
 if(tracksError||!tracks?.length)return reply({error:"The submitted track list could not be loaded."},500,origin);
 if(decision!=="approved"){
  const {data:result,error:rpcError}=await admin.rpc("hte_finalize_music_submission",{
   _submission_id:submissionId,_reviewer_id:user.id,_decision:decision,_decision_note:note,_artwork_url:null,_published_tracks:[]
  });
  if(rpcError)return reply({error:rpcError.message||"The review decision could not be saved."},500,origin);
  await auditFounderAction("music_submission."+decision,submissionId,{status:decision,note_provided:!!note});
  return reply({success:true,result},200,origin);
 }
 const uploaded:{bucket:string;path:string}[]=[];
 try{
  const artworkExt=submission.artwork_path.split(".").pop()?.toLowerCase()||"jpg";
  const {data:artBlob,error:artError}=await admin.storage.from("hte-submission-artwork").download(submission.artwork_path);
  if(artError||!artBlob)throw new Error("Private cover artwork is unavailable.");
  const artworkPath="artist-submissions/"+submissionId+"/cover."+artworkExt;
  const artworkMime=artworkExt==="png"?"image/png":artworkExt==="webp"?"image/webp":"image/jpeg";
  const {error:artUploadError}=await admin.storage.from("hte-artwork").upload(artworkPath,artBlob,{contentType:artworkMime,upsert:false});
  if(artUploadError)throw artUploadError;
  uploaded.push({bucket:"hte-artwork",path:artworkPath});
  const artworkUrl=admin.storage.from("hte-artwork").getPublicUrl(artworkPath).data.publicUrl;
  const publishedTracks:Record<string,unknown>[]=[];
  for(const track of tracks){
   const {data:audioBlob,error:audioError}=await admin.storage.from("hte-music-submissions").download(track.audio_path);
   if(audioError||!audioBlob)throw new Error("A private audio file is unavailable.");
   const ext=String(track.original_file_name).split(".").pop()?.toLowerCase()||"mp3";
   const audioPath="artist-submissions/"+submissionId+"/"+String(track.track_number).padStart(2,"0")+"-"+slug(track.title)+"."+ext;
   const {error:audioUploadError}=await admin.storage.from("hte-audio").upload(audioPath,audioBlob,{contentType:track.mime_type,upsert:false});
   if(audioUploadError)throw audioUploadError;
   uploaded.push({bucket:"hte-audio",path:audioPath});
   publishedTracks.push({
    track_number:track.track_number,title:track.title,
    audio_url:admin.storage.from("hte-audio").getPublicUrl(audioPath).data.publicUrl,
    audio_sha256:track.audio_sha256,
    producer_credits:track.producer_credits||[],
    composer_credits:track.composer_credits||[],
    featured_artists:track.featured_artists||[],
    record_label:track.record_label||submission.label_name||null,
    isrc:track.isrc||null
   });
  }
  const {data:result,error:rpcError}=await admin.rpc("hte_finalize_music_submission",{
   _submission_id:submissionId,_reviewer_id:user.id,_decision:"approved",_decision_note:note,
   _artwork_url:artworkUrl,_published_tracks:publishedTracks
  });
  if(rpcError)throw rpcError;
  await auditFounderAction("music_submission.approved",submissionId,{status:"approved",published_track_count:publishedTracks.length});
  return reply({success:true,result},200,origin);
 }catch(error){
  for(const item of uploaded){
   const {error:cleanupError}=await admin.storage.from(item.bucket).remove([item.path]);
   if(cleanupError)console.warn("HTE approved media rollback cleanup failed",cleanupError);
  }
  return reply({error:error instanceof Error?error.message:"The release could not be published. No submission status was changed."},500,origin);
 }
});
