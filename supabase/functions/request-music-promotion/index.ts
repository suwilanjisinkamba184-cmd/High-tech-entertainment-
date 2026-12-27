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
 let body:Record<string,unknown>;try{body=await req.json()}catch{return reply({error:"Invalid request"},400,origin)}
 const id=String(body.submission_id||"");
 if(!/^[0-9a-f-]{36}$/i.test(id))return reply({error:"Invalid submission identifier"},400,origin);
 const {data:submission,error:lookupError}=await admin.from("music_submissions")
  .select("id,submitted_by,status,promotion_status,promotion_fee_zmw").eq("id",id).maybeSingle();
 if(lookupError)return reply({error:"Could not load this release."},500,origin);
 if(!submission||submission.submitted_by!==user.id)return reply({error:"Release not found."},404,origin);
 if(submission.status!=="approved")return reply({error:"Only an approved release can be submitted for promotion."},409,origin);
 if(submission.promotion_status!=="not_requested")return reply({error:"A promotion request already exists for this release."},409,origin);
 const {data:updated,error:updateError}=await admin.from("music_submissions")
  .update({promotion_status:"requested",promotion_requested_at:new Date().toISOString(),updated_at:new Date().toISOString()})
  .eq("id",id).eq("submitted_by",user.id).eq("status","approved").eq("promotion_status","not_requested")
  .select("id,promotion_status,promotion_fee_zmw").maybeSingle();
 if(updateError||!updated)return reply({error:"The promotion request could not be confirmed. Refresh and retry."},409,origin);
 await admin.from("music_submission_activity").insert({submission_id:id,actor_id:user.id,event_type:"promotion_requested",details:{fee_zmw:75,currency:"ZMW"}});
 return reply({success:true,promotion:updated,message:"Promotion request received. The HTE team will confirm the K75 payment instructions and written royalty terms before scheduling. No payment has been taken."},201,origin);
});
