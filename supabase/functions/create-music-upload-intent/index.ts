import { createClient } from "npm:@supabase/supabase-js@2.119.0";
import { normalizeTrustedClientIp } from "../_shared/trusted-client-ip.mjs";
const origins=new Set(["https://suwilanjisinkamba184-cmd.github.io","http://localhost:4321","http://127.0.0.1:4321"]);
const cors=(origin:string|null)=>({"Access-Control-Allow-Origin":origin&&origins.has(origin)?origin:"https://suwilanjisinkamba184-cmd.github.io","Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Access-Control-Allow-Methods":"POST, OPTIONS","Vary":"Origin"});
const reply=(body:unknown,status=200,origin:string|null=null)=>new Response(JSON.stringify(body),{status,headers:{...cors(origin),"Content-Type":"application/json","Cache-Control":"no-store"}});
const clean=(v:unknown,max:number)=>String(v??"").replace(/[\u0000-\u001f\u007f]/g," ").trim().slice(0,max);
async function sha256Text(value:string){const digest=await crypto.subtle.digest("SHA-256",new TextEncoder().encode(value));return [...new Uint8Array(digest)].map(v=>v.toString(16).padStart(2,"0")).join("");}
function filename(value:unknown,kind:"audio"|"artwork"){
 const raw=clean(value,180).split(/[\\/]/).pop()||"upload";
 const ext=raw.split(".").pop()?.toLowerCase()||"";
 const allowed=kind==="artwork"?["jpg","jpeg","png","webp"]:["mp3","m4a","wav","flac","ogg","aac"];
 if(!allowed.includes(ext))throw new Error("Unsupported "+kind+" file format.");
 const stem=raw.slice(0,-ext.length-1).normalize("NFKD").replace(/[\u0300-\u036f]/g,"").replace(/[^a-zA-Z0-9_-]+/g,"-").replace(/^-|-$/g,"").slice(0,80)||kind;
 return stem+"."+ext;
}
Deno.serve(async(req)=>{
 const origin=req.headers.get("Origin");
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors(origin)});
 if(req.method!=="POST")return reply({error:"Method not allowed"},405,origin);
 if(origin&&!origins.has(origin))return reply({error:"Origin not allowed"},403,origin);
 const url=Deno.env.get("SUPABASE_URL"),service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
 const auth=req.headers.get("Authorization")||"",token=auth.replace(/^Bearer\s+/i,"");
 if(!url||!service)return reply({error:"Upload service is not configured"},503,origin);
 if(!token||token===auth)return reply({error:"Sign in before uploading music"},401,origin);
 const admin=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
 const {data:authData,error:authError}=await admin.auth.getUser(token);
 if(authError||!authData.user)return reply({error:"Your session is invalid. Sign in again."},401,origin);
 const user=authData.user;
 let body:Record<string,unknown>;try{body=await req.json()}catch{return reply({error:"Invalid upload request"},400,origin)}
 const action=String(body.action||"create"),submissionId=clean(body.submission_id,36);
 if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(submissionId))return reply({error:"Invalid submission identifier"},400,origin);

 if(action==="create"){
  const clientIp=normalizeTrustedClientIp(req.headers.get("cf-connecting-ip")||"")||((origin==="http://localhost:4321"||origin==="http://127.0.0.1:4321")?"127.0.0.1":null);
  if(!clientIp)return reply({error:"The upload service could not verify this connection."},503,origin);
  const ipHash=await sha256Text(service+":"+clientIp);
  const {data:ipAllowed,error:ipLimitError}=await admin.rpc("hte_consume_music_submission_rate_limit",{_action:"upload_intent",_ip_hash:ipHash,_max_requests:10,_window_seconds:86400});
  if(ipLimitError){console.error("HTE upload IP rate-limit check failed",ipLimitError);return reply({error:"Upload protection is temporarily unavailable. Please retry."},503,origin);}
  if(ipAllowed!==true)return reply({error:"Too many music upload attempts from this connection. Please try again tomorrow."},429,origin);
 }

 if(action==="cancel"){
  const {data:intent,error:intentError}=await admin.from("music_submission_upload_intents").select("*").eq("submission_id",submissionId).eq("user_id",user.id).maybeSingle();
  if(intentError||!intent)return reply({error:"Upload session not found."},404,origin);
  const {data:submission,error:submissionError}=await admin.from("music_submissions").select("id").eq("id",submissionId).eq("submitted_by",user.id).maybeSingle();
  if(submissionError)return reply({error:"Could not verify submission state."},500,origin);
  if(submission){await admin.from("music_submission_upload_intents").update({status:"submitted"}).eq("submission_id",submissionId);return reply({error:"This upload has already been submitted and cannot be cancelled from the upload screen."},409,origin);}
  const paths=[intent.artwork_path,...(Array.isArray(intent.expected_tracks)?intent.expected_tracks.map((t:Record<string,unknown>)=>String(t.audio_path||"")):[])].filter(Boolean);
  const [{error:audioRemoveError},{error:artRemoveError}]=await Promise.all([
   admin.storage.from("hte-music-submissions").remove(paths.filter(x=>x.includes("/audio/"))),
   admin.storage.from("hte-submission-artwork").remove(paths.filter(x=>x.includes("/artwork/")))
  ]);
  if(audioRemoveError||artRemoveError)return reply({error:"Private temporary files could not all be cleaned up. They remain inaccessible to the public."},500,origin);
  const {error:cancelError}=await admin.from("music_submission_upload_intents").update({status:"cancelled"}).eq("submission_id",submissionId);
  if(cancelError)return reply({error:"Upload cancelled but its intent record could not be updated."},500,origin);
  return reply({success:true,status:"cancelled"},200,origin);
 }

 if(user.email_confirmed_at==null)return reply({error:"Verify your email address before uploading music."},403,origin);
 const releaseType=body.release_type==="album"?"album":body.release_type==="single"?"single":"";
 const artwork=body.artwork&&typeof body.artwork==="object"?body.artwork as Record<string,unknown>:{};
 const tracks=Array.isArray(body.tracks)?body.tracks.slice(0,30) as Record<string,unknown>[]:[];
 if(!releaseType||!artwork.file_name||!Number.isFinite(Number(artwork.size_bytes)))return reply({error:"Release type, artwork and track files are required."},400,origin);
 if((releaseType==="single"&&tracks.length!==1)||(releaseType==="album"&&(tracks.length<2||tracks.length>30)))return reply({error:"A single needs one track; an album needs 2–30 tracks."},400,origin);
 const artworkSize=Number(artwork.size_bytes);
 if(artworkSize<1||artworkSize>10*1024*1024)return reply({error:"Artwork must be 10 MB or smaller."},413,origin);
 let totalBytes=0;
 const prepared=[];
 try{
  const artworkName=filename(artwork.file_name,"artwork");
  for(let i=0;i<tracks.length;i++){
   const item=tracks[i],name=filename(item.file_name,"audio"),size=Number(item.size_bytes);
   if(!Number.isFinite(size)||size<1||size>50*1024*1024)throw new Error("Track "+(i+1)+" must be 50 MB or smaller.");
   totalBytes+=size;
   if(totalBytes>150*1024*1024)throw new Error("Combined audio must be 150 MB or smaller.");
   prepared.push({track_number:i+1,original_file_name:name,file_size_bytes:size});
  }
  const expiredCutoff=new Date().toISOString();
  const {data:expiredIntents}=await admin.from("music_submission_upload_intents").select("*").in("status",["uploading","cancelled"]).lt("expires_at",expiredCutoff).limit(100);
  for(const expired of expiredIntents||[]){
   const expiredTracks=Array.isArray(expired.expected_tracks)?expired.expected_tracks as Record<string,unknown>[]:[];
   const audioPaths=expiredTracks.map(item=>String(item.audio_path||"")).filter(Boolean);
   const [{error:audioCleanupError},{error:artCleanupError}]=await Promise.all([
    admin.storage.from("hte-music-submissions").remove(audioPaths),
    admin.storage.from("hte-submission-artwork").remove([String(expired.artwork_path)])
   ]);
   if(!audioCleanupError&&!artCleanupError){
    await admin.from("music_submission_upload_intents").update({status:"expired"}).eq("submission_id",expired.submission_id).in("status",["uploading","cancelled"]);
   }else{
    console.warn("HTE expired private upload cleanup deferred",expired.submission_id);
   }
  }
  const cutoff=new Date(Date.now()-24*60*60*1000).toISOString();
  const {count,error:rateError}=await admin.from("music_submission_upload_intents").select("id",{count:"exact",head:true}).eq("user_id",user.id).gte("created_at",cutoff);
  if(rateError)return reply({error:"Could not check your daily upload limit."},500,origin);
  if((count||0)>=3)return reply({error:"You can start up to three release uploads in a 24-hour period."},429,origin);
  const artworkPath=user.id+"/"+submissionId+"/artwork/cover."+artworkName.split(".").pop();
  const expectedTracks=prepared.map((item)=>({
   ...item,
   audio_path:user.id+"/"+submissionId+"/audio/"+String(item.track_number).padStart(2,"0")+"-"+item.original_file_name
  }));
  const expiresAt=new Date(Date.now()+2*60*60*1000).toISOString();
  const {error:insertError}=await admin.from("music_submission_upload_intents").insert({
   submission_id:submissionId,user_id:user.id,release_type:releaseType,
   artwork_path:artworkPath,artwork_size_bytes:artworkSize,expected_tracks:expectedTracks,status:"uploading",expires_at:expiresAt
  });
  if(insertError)return reply({error:insertError.code==="23505"?"This upload session already exists. Refresh and retry.":"Could not create a private upload session."},409,origin);
  const created:{bucket:string;path:string}[]=[];
  try{
   const {data:artSigned,error:artError}=await admin.storage.from("hte-submission-artwork").createSignedUploadUrl(artworkPath);
   if(artError||!artSigned)throw new Error("Could not prepare a secure artwork upload.");
   created.push({bucket:"hte-submission-artwork",path:artworkPath});
   const signedTracks=[];
   for(const item of expectedTracks){
    const {data:signed,error}=await admin.storage.from("hte-music-submissions").createSignedUploadUrl(item.audio_path);
    if(error||!signed)throw new Error("Could not prepare a secure upload for track "+item.track_number+".");
    created.push({bucket:"hte-music-submissions",path:item.audio_path});
    signedTracks.push({path:item.audio_path,token:signed.token,original_file_name:item.original_file_name,file_size_bytes:item.file_size_bytes});
   }
   return reply({
    success:true,submission_id:submissionId,expires_at:expiresAt,
    artwork:{path:artworkPath,token:artSigned.token},
    tracks:signedTracks
   },201,origin);
  }catch(error){
   for(const item of created)await admin.storage.from(item.bucket).remove([item.path]);
   await admin.from("music_submission_upload_intents").update({status:"cancelled"}).eq("submission_id",submissionId);
   return reply({error:error instanceof Error?error.message:"Could not prepare secure uploads."},500,origin);
  }
 }catch(error){
  return reply({error:error instanceof Error?error.message:"Invalid upload details."},400,origin);
 }
});
