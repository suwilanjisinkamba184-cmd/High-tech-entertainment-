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

Deno.serve(async(req)=>{
 const origin=req.headers.get("Origin");
 if(req.method==="OPTIONS")return new Response("ok",{headers:headers(origin)});
 if(req.method!=="POST")return reply({error:"Method not allowed"},405,origin);
 const ctx=await clients(req);if(ctx.error)return ctx.error;
 const {admin,user}=ctx;
 let body:Record<string,unknown>;try{body=await req.json()}catch{return reply({error:"Invalid appeal details"},400,origin)}
 const id=String(body.submission_id||"");
 const reason=String(body.appeal_reason||"").trim().slice(0,3000);
 if(!/^[0-9a-f-]{36}$/i.test(id)||reason.length<20)return reply({error:"Explain why you believe the rejection should be reconsidered (at least 20 characters)."},400,origin);
 const {data:submission,error:lookupError}=await admin.from("music_submissions").select("id,submitted_by,status").eq("id",id).maybeSingle();
 if(lookupError)return reply({error:"Could not load this submission."},500,origin);
 if(!submission||submission.submitted_by!==user.id)return reply({error:"Submission not found."},404,origin);
 if(submission.status!=="rejected")return reply({error:"An appeal is available only after a rejection."},409,origin);
 const {data:existing,error:existingError}=await admin.from("music_submission_appeals").select("id,status").eq("submission_id",id).order("created_at",{ascending:false}).limit(1).maybeSingle();
 if(existingError)return reply({error:"Could not check existing appeals."},500,origin);
 if(existing?.status==="pending")return reply({error:"An appeal is already awaiting founder review."},409,origin);
 if(existing?.status==="upheld")return reply({error:"The founder has already upheld the rejection after an appeal."},409,origin);
 const {data:created,error:createError}=await admin.from("music_submission_appeals").insert({submission_id:id,user_id:user.id,appeal_reason:reason}).select("id,status,created_at").single();
 if(createError)return reply({error:"Your appeal could not be saved. Please retry."},500,origin);
 await admin.from("music_submission_activity").insert({submission_id:id,actor_id:user.id,event_type:"appealed",details:{appeal_id:created.id}});
 return reply({success:true,appeal:created,message:"Your appeal has been sent to the HTE founder for review."},201,origin);
});
