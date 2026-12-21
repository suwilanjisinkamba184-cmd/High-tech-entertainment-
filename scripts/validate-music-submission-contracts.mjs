import assert from "node:assert/strict";
import { readFileSync, existsSync } from "node:fs";
const read = path => readFileSync(path,"utf8");
const migration=read("supabase/migrations/20261221051316_hte_private_music_submissions.sql");
const submit=read("supabase/functions/submit-music/index.ts");
const uploadIntent=read("supabase/functions/create-music-upload-intent/index.ts");
const review=read("supabase/functions/review-music-submission/index.ts");
const appeal=read("supabase/functions/appeal-music-submission/index.ts");
const promotion=read("supabase/functions/request-music-promotion/index.ts");
const page=read("website/src/pages/submit-music/index.astro");
const client=read("assets/music-submission.js");
const founder=read("assets/founder-music-submissions.js");
const admin=read("admin/index.html");
const home=read("website/src/pages/index.astro");
const nav=read("website/src/components/PublicPageNav.astro");
const layout=read("website/src/layouts/SiteLayout.astro");
const account=read("account/index.html");
const spotlight=read("music-spotlight.html");
const build=read("scripts/build-website.sh");
const sitemap=read("sitemap.xml");
const deployFunctions=read(".github/workflows/deploy-remaining-edge-functions.yml");
const app=read("assets/app.js");
const terms=read("terms-of-service.html");
const privacy=read("privacy-policy.html");
const config=read("supabase/config.toml");
const checks=[
 ["private submission storage is configured",migration.includes("'hte-music-submissions'")&&migration.includes("'hte-submission-artwork'")&&migration.includes("public = false")],
 ["only the uploader and authorized reviewers can read private storage",migration.includes("(storage.foldername(name))[1] = (SELECT auth.uid())::text")&&migration.includes("private.hte_has_role(ARRAY['owner'])")&&!migration.includes("ARRAY['owner','admin']")],
 ["submission tables deny anonymous writes",migration.includes("REVOKE ALL ON public.music_submissions")&&migration.includes("GRANT SELECT ON public.music_submissions")],
 ["private file uploads require short-lived scoped upload intents",migration.includes("music_submission_upload_intents")&&migration.includes("No direct INSERT policy is granted")&&uploadIntent.includes("createSignedUploadUrl")&&uploadIntent.includes("email_confirmed_at")],
 ["orphaned uploads can be cleaned but linked submissions cannot be deleted",migration.includes("hte_can_delete_unsubmitted_music_object")&&migration.includes("NOT EXISTS")&&migration.includes("FOR DELETE TO authenticated")],
 ["expired and cancelled private upload sessions are cleaned up",uploadIntent.includes("expires_at")&&uploadIntent.includes('status:"expired"')&&uploadIntent.includes('.in("status",["uploading","cancelled"])')],
 ["the founder-only SQL publisher verifies the active owner",migration.includes("role = 'owner' AND is_active = true")&&migration.includes("hte_finalize_music_submission")],
 ["single and album track counts are validated",submit.includes('releaseType === "single" && tracks.length !== 1')&&submit.includes('releaseType === "album" && (tracks.length < 2')],
 ["email verification and submission terms are mandatory",submit.includes("email_confirmed_at")&&submit.includes("input.terms_accepted !== true")],
 ["audio file signatures and exact SHA-256 duplicates are checked",submit.includes("validAudio(audioBytes,ext)")&&submit.includes("SHA-256")&&submit.includes("audio_sha256")],
 ["existing HTE catalogue title and artist matches are flagged for founder review",submit.includes('from("tracks").select("title,artist")')&&submit.includes('from("videos").select("title,artist")')&&submit.includes("catalogue_title_artist_match")&&submit.includes("creditedNames")],
 ["submission spam controls are enabled",submit.includes("dailyCount")&&submit.includes("24*60*60*1000")&&submit.includes("input.website")&&submit.includes("Date.now() - startedAt < 3000")],
 ["music upload endpoints enforce trusted-IP rate limits",uploadIntent.includes("cf-connecting-ip")&&uploadIntent.includes("normalizeTrustedClientIp")&&uploadIntent.includes("sha256Text")&&uploadIntent.includes("hte_consume_music_submission_rate_limit")&&submit.includes("cf-connecting-ip")&&submit.includes("normalizeTrustedClientIp")&&submit.includes("hte_consume_music_submission_rate_limit")&&!uploadIntent.includes("x-forwarded-for")&&!submit.includes("x-forwarded-for")],
 ["IP rate-limit hashes are server-only and time-windowed",migration.includes("private.music_submission_rate_limits")&&migration.includes("hte_consume_music_submission_rate_limit")&&migration.includes("GRANT EXECUTE ON FUNCTION public.hte_consume_music_submission_rate_limit")&&migration.includes("interval '7 days'")],

 ["the upload page requires artist, credits, artwork and rights details",page.includes('name="primary_artist"')&&client.includes('data-track-producers')&&client.includes('data-track-composers')&&page.includes('name="artwork"')&&page.includes('master_rights_confirmed')&&page.includes('label_authorized')],
  ["each track requires producer and composer credits in both browser and server validation",client.includes('data-track-producers maxlength="500" required')&&client.includes('data-track-composers maxlength="500" required')&&submit.includes("if (!producerCredits.length || !composerCredits.length)")],
 ["uploads stay private until the submit function records them",client.includes('uploadToSignedUrl')&&client.includes('functions.invoke("create-music-upload-intent"')&&client.includes('functions.invoke("submit-music"')],
 ["only founder approval copies audio to public catalogue buckets",review.includes('role!=="owner"')&&review.includes('action==="review_appeal"')&&review.includes('storage.from("hte-audio").upload')&&review.includes('storage.from("hte-artwork").upload')],
 ["rejection appeals are limited to the submitter's rejected release",appeal.includes('submission.submitted_by!==user.id')&&appeal.includes('submission.status!=="rejected"')],
 ["promotion is K75 and only available after approval", promotion.includes("fee_zmw:75") && migration.includes("DEFAULT 75.00") && promotion.includes("approved")],
 ["founder review supports promotion payment and scheduling states",review.includes('action==="promotion_status"')&&review.includes('promotion_updated')],
 ["campaign scheduling requires an artist-agreed written royalty arrangement",review.includes('action==="confirm_royalty_terms"')&&review.includes('submission.royalty_terms_confirmed!==true')&&migration.includes('royalty_terms_confirmed boolean NOT NULL DEFAULT false')],
 ["Founder Studio music queue is owner-only and uses server review functions",admin.includes('data-tab="submissions" data-owner-only hidden')&&admin.includes('founder-music-submissions.js')&&founder.includes('role!=="owner"')&&founder.includes('functions.invoke("review-music-submission"')],
 ["public Founder Studio links are hidden until role verification succeeds",home.includes('data-founder-studio-link hidden')&&app.includes("el.hidden=!founderAccess")],
 ["the official HTE logo is used across the website and Founder Studio",home.includes("images/brand/hte-universe-official-logo.webp")&&nav.includes("images/brand/hte-universe-official-logo.webp")&&layout.includes("images/brand/hte-universe-official-logo.webp")&&admin.includes("../images/brand/hte-universe-official-logo.webp")&&account.includes("../images/brand/hte-universe-official-logo.webp")&&spotlight.includes("./images/brand/hte-universe-official-logo.webp")],
  ["the exact repository logo is copied into Pages output and retired logo is excluded",existsSync("hte-universe-flutter/assets/brand/hte-universe-official-logo.webp")&&build.includes('cp "$OFFICIAL_Hte_LOGO" website/public/images/brand/hte-universe-official-logo.webp')&&build.includes("rm -f website/public/hte-universe-logo.jpg")&&build.includes("website/public/high-tech-logo.svg")&&!build.includes("cp high-tech-logo.svg website/public/high-tech-logo.svg")],
  ["music submission is discoverable and included in sitemap",nav.includes("submit-music/")&&nav.includes("Submit music")&&sitemap.includes("/submit-music/")],
  ["post-merge workflow deploys all private music submission functions",["create-music-upload-intent","submit-music","review-music-submission","appeal-music-submission","request-music-promotion"].every(name=>deployFunctions.includes("supabase functions deploy "+name))],
 ["the terms describe free submissions, K75 promotion and royalty agreements",terms.includes("Uploading and submitting music for review is free")&&terms.includes("K75 (ZMW)")&&terms.includes("separate written agreement")],
 ["the privacy policy describes private audio handling and integrity checks",privacy.includes("private Supabase Storage buckets")&&privacy.includes("SHA-256")],
 ["all new Edge Functions require JWT verification",["create-music-upload-intent","submit-music","appeal-music-submission","request-music-promotion","review-music-submission"].every(name=>config.includes("[functions."+name+"]\nverify_jwt = true"))],
];
for(const [label,condition] of checks){assert.ok(condition,"Failed: "+label);console.log("PASS "+label)}
for(const path of [
 "supabase/functions/create-music-upload-intent/index.ts",
 "supabase/functions/submit-music/index.ts",
 "supabase/functions/appeal-music-submission/index.ts",
 "supabase/functions/request-music-promotion/index.ts",
 "supabase/functions/review-music-submission/index.ts",
 "assets/music-submission.js",
 "assets/founder-music-submissions.js",
 "assets/founder-music-submissions.css",
 "website/src/pages/submit-music/index.astro",
])assert.ok(existsSync(path),"Missing "+path);
console.log("PASS all music-submission contract checks ("+checks.length+")");
