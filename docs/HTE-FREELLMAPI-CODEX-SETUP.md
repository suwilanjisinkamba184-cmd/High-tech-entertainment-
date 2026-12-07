# HTE Universe — FreeLLMAPI and Codex development setup

This guide connects a local FreeLLMAPI gateway to Codex CLI for **development work on the HTE repository**. It does not connect FreeLLMAPI to the production Android app or Supabase project.

## Roles

- **FreeLLMAPI:** routes requests to configured model providers through a local OpenAI-compatible API.
- **Codex CLI:** the coding agent that reads and edits the local HTE checkout, runs tests and explains changes.
- **Composio:** the connected integration/action layer used for permitted GitHub and external-service operations.
- **GitHub Actions:** independent build, test and security validation.

FreeLLMAPI is not itself an autonomous app builder. The coding agent uses its model endpoint to perform the engineering work. Not every model in the catalogue supports tool calling or the Responses API; test a selected model before relying on it for coding.

## Host and version requirements

The FreeLLMAPI monorepo declares Node `>=20.18.0 <25.0.0`; Node 24 LTS is the recommended choice. Node 26 is outside the supported range.

For the complete dashboard, use a 64-bit Windows/Linux/macOS development machine. The current Android phone environment is 32-bit ARMv7 (`android / arm`). Its frontend dependency tree requests `lightningcss.android-arm.node`, but the published optional Android binary is ARM64 only. Do not try to install the ARM64 binary into a 32-bit Node runtime.

The Termux server can be tested separately after installing a supported Node LTS version:

```bash
cd ~/freellmapi
npm run dev -w server
```

That starts only the API server; it does not start the Vite dashboard. The full dashboard should be run on the 64-bit development computer.

## Start FreeLLMAPI locally on Windows

1. Install Node 24 LTS and Git. Confirm `node -v` reports `v24.x` and `npm -v` is available.
2. Clone the upstream repository and install its workspaces:

```powershell
git clone https://github.com/tashfeenahmed/freellmapi.git
cd freellmapi
npm install
```

3. Keep the service local. The documented defaults are API `127.0.0.1:3001` and dashboard `127.0.0.1:5173`. Do not set `HOST_BIND=0.0.0.0` or forward the ports to the public internet.
4. Before adding provider credentials, configure a stable encryption key in the FreeLLMAPI `.env` file. Generate a 32-byte key as 64 hexadecimal characters:

```powershell
node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"
```

Put the output in `.env` as `ENCRYPTION_KEY=<64-hex-character-value>` and keep `.env` out of Git. The development fallback can create a local `.encryption-key` file, but do not lose that file after saving provider credentials. Never commit either key file or the SQLite database.

5. Start the server and dashboard:

```powershell
npm run dev
```

Open `http://127.0.0.1:5173` for the dashboard. The API is at `http://127.0.0.1:3001`. Complete the first-run dashboard setup, then add provider keys there. Provider keys, the dashboard session token and the unified FreeLLMAPI API key are different credentials.

6. Create a **unified API key** in the dashboard for coding-agent access. Keep it private; do not paste it into ChatGPT, source code, screenshots or GitHub.

## Install Codex CLI on Windows

Use the official Windows installer:

```powershell
powershell -ExecutionPolicy ByPass -c "irm https://chatgpt.com/codex/install.ps1 | iex"
```

Alternatively, with Node/npm installed:

```powershell
npm install -g @openai/codex
codex --version
```

Codex supports API-key/custom-provider configuration as well as ChatGPT-plan sign-in. For this FreeLLMAPI setup, use the gateway's unified API key through the FreeLLMAPI CLI setup; do not assume a ChatGPT subscription supplies the gateway credentials.

## Connect Codex to FreeLLMAPI

Open PowerShell in the HTE repository checkout. Set the gateway URL and read the unified API key locally (the value is not included in shell command history):

```powershell
$env:FREELLMAPI_URL = "http://127.0.0.1:3001"
$env:FREELLMAPI_API_KEY = Read-Host "FreeLLMAPI unified API key"
```

Preview the generated Codex configuration, then apply it and verify the route:

```powershell
npx --yes freellmapi --dry-run setup-codex
npx --yes freellmapi setup-codex
npx --yes freellmapi doctor
```

The CLI writes the Codex provider configuration and credential file under the local Codex home, and backs up existing configuration. Do not copy those files into this repository.

Launch Codex from the HTE repository so it works in the correct checkout:

```powershell
npx --yes freellmapi launch-codex
```

The optional helper script performs the version, local health and environment checks before running setup:

```powershell
$env:FREELLMAPI_API_KEY = Read-Host "FreeLLMAPI unified API key"
.\scripts\setup-freellmapi-codex.ps1
```

## First Codex task

Ask Codex to:

> Read `AGENTS.md` and `docs/HTE-UNIVERSE-RELEASE-ACCEPTANCE-2026-12-07.md`. Audit the current feature branch and CI results. Work only on the current feature branch. Complete outstanding acceptance items incrementally, run the relevant tests, and report any device-only work as NOT RUN until tested on physical hardware. Do not merge, publish an APK, change the signing identity, alter the Supabase project/schema/RLS/secrets, or replace the Media3 playback engine.

## Important limitations

FreeLLMAPI aggregates third-party provider quotas; it does not guarantee a fixed number of credits, uptime, tool calling or a particular model's availability. Use it for development experiments only. Do not make it the sole inference backend for HTE users or ship provider credentials in the Android app. A production AI provider requires a separate security, provider-terms, reliability and cost review.
