from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")

def require(label: str, condition: bool) -> None:
    if not condition:
        raise SystemExit(f"FAIL: {label}")
    print(f"PASS: {label}")

app = read("assets/app.js")
admin = read("admin/index.html")
admin_ui = read("assets/admin-ui.js")
operations = read("assets/founder-studio-operations.js")
video = read("assets/admin-video.js")
upload = read("assets/admin-upload.js")
enhancements = read("assets/admin-enhancements.js")
ai_ad = read("assets/ai-ad-studio.js")
ai_marketing = read("assets/ai-marketing-agent.js")
preview = read("assets/founder-media-preview.js")
artist_route = read("website/src/pages/artists/[id]-[slug].astro")

require("dashboard sections settle independently", "Promise.allSettled([" in app and "HTE account downloads panel failed" in app)
require("Founder Studio access is checked against server-verified Supabase roles", "db.rpc('hte_my_role')" in app and "founderAccess=founderRole==='owner'||founderRole==='admin'" in app)
require("Access Management is visible only to the owner role", "data-owner-only" in app and "founderRole!=='owner'" in app)
require("Access Management route cannot be selected by delegated admins", "if(t==='access'&&founderRole!=='owner')t='overview'" in app)
require("only the owner can grant delegated Studio access", "hte_assign_role_by_email" in app and "_role:'admin'" in app and "founderRole!=='owner'" in app)
require("only the owner can revoke delegated Studio access", "hte_assign_role" in app and "updateFounderStudioAccess" in app)
require("access controls do not overwrite unrelated HTE roles", "existing.role!=='admin'" in app and "row.role==='admin'" in app)
require("delegated access controls are present in Founder Studio", "data-tab=\"access\"" in admin and "id=\"founder-access-form\"" in admin)
require("unapproved Founder Studio sessions are locally signed out", "db.auth.signOut({scope:'local'})" in app and "This account has not been approved by the founder" in app)
require("Founder Studio permission-check failures deny access", "Access is denied until the check succeeds" in app)
require("Founder Studio login explains explicit founder approval", "accounts explicitly approved by the founder" in admin)
require("public artists use the published-only catalogue filter", "targets.map(target=>rows(target[0],target[2],true))" in app)
require("shared table search reuses existing controls", "document.querySelector('[data-table-search=" in operations)
require("table filtering excludes action-column text consistently", "dataCols=headers.length" in admin_ui and "headers[headers.length-1].innerText.trim()" in admin_ui)
require("video deletion removes the record before its storage object", video.index("db.from('videos').delete()") < video.index("db.storage.from('hte-video').remove([path])"))
require("video upload cleans up a late upload after timeout", "remove([latePath])" in video and "onLateResolve" in video)
require("video insert outcome is verified before storage cleanup", "eq('video_url',url)" in video and "The video save result could not be verified" in video)
require("track upload cleans up a late upload after timeout", "remove([latePath])" in upload and "onLateResolve" in upload)
require("track database insert is not raced against a timeout", "await client.from('tracks').insert({" in upload and "withTimeout(client.from('tracks').insert(" not in upload)
require("track cleanup verifies the database reference first", "eq('audio_url',audioUrl)" in upload and "outcomeUnknown=true" in upload)
require("artist artwork cleanup verifies the database reference first", "eq('image_url',imageUrl)" in enhancements and "keepUploaded=true" in enhancements)
require("jingle cleanup verifies active settings before removal", "current?.jingle_url!==jingleUrl" in enhancements and "The jingle settings save result could not be verified" in enhancements)
require("metrics load independently", "Promise.allSettled(queries.map" in enhancements)
require("AI Ad Studio enables only when eligible voices exist", "voiceSelect.disabled=freeVoices.length===0" in ai_ad)
require("campaign list survives delivery-status lookup failures", "catch(jobsError)" in ai_marketing and "Campaigns loaded; delivery status is temporarily unavailable." in ai_marketing)
require("campaign insert is not prematurely timed out", "await client.from('hte_marketing_campaigns').insert(payload)" in ai_marketing and "withTimeout(client.from('hte_marketing_campaigns').insert(payload)" not in ai_marketing)
require("media previews survive back-forward cache restoration", "if(!event.persisted)reset()" in preview)
require("artist video route prefers stable artist IDs and keeps a legacy text fallback", "String(video.artist_id||'')===String(artist.id)" in artist_route and "(!video.artist_id" in artist_route)
require("all changed scripts have cache-busted versions", all(token in admin for token in ["admin-upload.js?v=20261216-founder-recovery7", "admin-enhancements.js?v=20261216-founder-recovery7", "ai-marketing-agent.js?v=20261216-founder-recovery7", "founder-media-preview.js?v=20261216-founder-recovery5", "admin-ui.js?v=20261216-founder-recovery4"]))
print("Founder Studio reliability contracts: all passed")
