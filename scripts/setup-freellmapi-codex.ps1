[CmdletBinding()]
param(
    [string]$GatewayUrl = "http://127.0.0.1:3001"
)

$ErrorActionPreference = "Stop"

if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
    throw "Node.js 24 LTS is required. Install Node 24 LTS, then reopen PowerShell."
}
$nodeVersionText = (& node -p "process.versions.node").Trim()
$nodeVersion = [version]$nodeVersionText
if ($nodeVersion -lt [version]"20.18.0" -or $nodeVersion -ge [version]"25.0.0") {
    throw "FreeLLMAPI requires Node >=20.18.0 and <25.0.0. Detected $nodeVersionText; install Node 24 LTS."
}
if (-not (Get-Command codex -ErrorAction SilentlyContinue)) {
    throw 'Codex CLI is not installed. Install it with: powershell -ExecutionPolicy ByPass -c "irm https://chatgpt.com/codex/install.ps1 | iex"'
}
if ([string]::IsNullOrWhiteSpace($env:FREELLMAPI_API_KEY)) {
    throw "Set FREELLMAPI_API_KEY in this PowerShell session before running setup. Do not commit or share the key."
}

$GatewayUrl = $GatewayUrl.TrimEnd('/')
$env:FREELLMAPI_URL = $GatewayUrl
try {
    $health = Invoke-WebRequest -Uri "$GatewayUrl/livez" -Method Get -TimeoutSec 5
} catch {
    throw "FreeLLMAPI is not reachable at $GatewayUrl. Start its local server and try again."
}
if ($health.StatusCode -ne 200) {
    throw "FreeLLMAPI health check returned HTTP $($health.StatusCode)."
}

Write-Host "FreeLLMAPI is reachable. Configuring Codex with the local gateway..."
npx --yes freellmapi setup-codex
if ($LASTEXITCODE -ne 0) {
    throw "FreeLLMAPI Codex setup failed with exit code $LASTEXITCODE."
}

npx --yes freellmapi doctor
if ($LASTEXITCODE -ne 0) {
    throw "FreeLLMAPI doctor reported a problem. Review its output before launching Codex."
}
Write-Host "Codex is configured. From this repository, run: npx --yes freellmapi launch-codex"
