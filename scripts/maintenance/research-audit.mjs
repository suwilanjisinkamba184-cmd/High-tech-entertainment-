#!/usr/bin/env node
import fs from "node:fs/promises";
import path from "node:path";

// Read-only audit: first-party Markdown links + reachability of official documentation.\n// Vendored .github/skills bundles are excluded because their upstream-relative references\n// may target companion files intentionally not included in this repository.
const root = process.cwd();
const reportDir = process.env.HTE_REPORT_DIR || "maintenance-reports";
const markdownRoots = ["docs", ".github"];
const rootMarkdown = ["README.md", "SUPABASE-CONNECTION.md"];
const officialSources = [
  ["GitHub Actions events and schedules", "https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows"],
  ["GitHub Actions workflow syntax", "https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax"],
  ["GitHub Actions security hardening", "https://docs.github.com/en/actions/security-for-github-actions/security-guides/security-hardening-for-github-actions"],
  ["Flutter documentation", "https://docs.flutter.dev/"],
  ["Android developer documentation", "https://developer.android.com/docs"],
  ["Supabase documentation", "https://supabase.com/docs"]
];
const findings = [];
const sourceChecks = [];

async function exists(file) {
  try { await fs.access(file); return true; } catch { return false; }
}
async function collectMarkdown(dir, output = []) {
  if (!(await exists(dir))) return output;
  for (const entry of await fs.readdir(dir, { withFileTypes: true })) {
    if (entry.name === "node_modules" || entry.name === ".git" || (dir.endsWith(path.join(".github")) && entry.name === "skills")) continue;
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) await collectMarkdown(full, output);
    else if (entry.isFile() && entry.name.toLowerCase().endsWith(".md")) output.push(full);
  }
  return output;
}

const markdownFiles = [];
for (const dir of markdownRoots) await collectMarkdown(path.join(root, dir), markdownFiles);
for (const file of rootMarkdown) if (await exists(path.join(root, file))) markdownFiles.push(path.join(root, file));

for (const file of markdownFiles) {
  const content = await fs.readFile(file, "utf8");
  const linkPattern = /!?\[[^\]]*\]\(([^)\s]+)(?:\s+"[^"]*")?\)/g;
  let match;
  while ((match = linkPattern.exec(content)) !== null) {
    const raw = match[1].replace(/^<|>$/g, "");
    if (/^(?:https?:|mailto:|tel:|data:|#)/i.test(raw)) continue;
    const clean = decodeURIComponent(raw.split("#")[0].split("?")[0]);
    if (!clean) continue;
    const target = path.resolve(path.dirname(file), clean);
    if (!(await exists(target))) findings.push({
      severity: "error", type: "broken-local-markdown-link",
      file: path.relative(root, file), target: raw
    });
  }
}

for (const [label, url] of officialSources) {
  const started = Date.now();
  try {
    const response = await fetch(url, {
      method: "GET", redirect: "follow", signal: AbortSignal.timeout(15000),
      headers: { "user-agent": "HTE-Universe-Maintenance-Audit/1.0" }
    });
    sourceChecks.push({
      label, url, status: response.status, ok: response.ok,
      finalUrl: response.url, elapsedMs: Date.now() - started
    });
    if (!response.ok) findings.push({
      severity: "warning", type: "official-doc-source-unavailable",
      label, url, status: response.status
    });
    await response.body?.cancel();
  } catch (error) {
    sourceChecks.push({ label, url, ok: false, error: String(error), elapsedMs: Date.now() - started });
    findings.push({
      severity: "warning", type: "official-doc-source-check-failed",
      label, url, detail: String(error)
    });
  }
}

const report = {
  generatedAt: new Date().toISOString(),
  scope: "Read-only documentation link and official-source availability audit",
  markdownFilesScanned: markdownFiles.map(file => path.relative(root, file)),
  sourceChecks, findings,
  summary: {
    errors: findings.filter(item => item.severity === "error").length,
    warnings: findings.filter(item => item.severity === "warning").length
  }
};
await fs.mkdir(path.join(root, reportDir), { recursive: true });
await fs.writeFile(path.join(root, reportDir, "research-audit.json"), JSON.stringify(report, null, 2) + "\n");

const lines = [
  "# HTE maintenance research audit", "",
  "Generated: " + report.generatedAt, "",
  "Markdown files scanned: " + markdownFiles.length,
  "Errors: " + report.summary.errors,
  "Warnings: " + report.summary.warnings, "",
  "## Official documentation sources",
  ...sourceChecks.map(item => "- " + (item.ok ? "PASS" : "CHECK") + " — " + item.label + " — " + (item.status || item.error || "unknown") + " (" + item.url + ")"),
  "", "## Findings",
  ...(findings.length ? findings.map(item => "- " + item.severity.toUpperCase() + " " + item.type + ": " + (item.file || item.label || "") + " " + (item.target || item.url || "") + " " + (item.detail || "")) : ["- No broken local Markdown links or unavailable official sources detected."]),
  "", "## Automation boundary",
  "This audit is read-only. It does not edit source, merge pull requests, deploy, publish, sign APKs, or mutate production data.",
  "AI-generated research synthesis and source-code repair are not enabled by this workflow."
];
await fs.writeFile(path.join(root, reportDir, "research-audit.md"), lines.join("\n") + "\n");
console.log(JSON.stringify(report.summary));
if (report.summary.errors > 0) process.exitCode = 1;
