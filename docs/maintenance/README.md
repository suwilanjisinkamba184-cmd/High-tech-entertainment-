# HTE automated maintenance: scope and safety

## Intended operation

The maintenance system is split into two independent layers:

1. **Scheduled validation** (PR #270): website and Android build/test checks at the twelve CAT checkpoints.
2. **Research and documentation audit** (this change): checks local Markdown links and verifies reachability of a curated set of official technical documentation sources. It stores JSON and Markdown reports as workflow artifacts.

## Source-of-truth policy

When research or documentation conflicts arise, use this precedence:

1. Current implementation and executable tests for what the software actually does.
2. Approved architecture and product decisions recorded in the repository.
3. Official vendor documentation for platform/API behavior.
4. External articles and community posts as secondary context only.

External sources must never override HTE-specific product decisions, legal approvals, production identity, signing identity, or access-control rules.

## Repair boundaries

The research audit is read-only. It does not automatically change repository files. Future automated repairs must:
- operate on a dedicated maintenance branch, never directly on \`main\`;
- produce a pull request for review rather than merge or deploy;
- include source links, a clear rationale, a minimal diff, and before/after test results;
- stop on security-sensitive, legal, payment, royalty, identity, signing, authentication, authorization, or production-data changes;
- never publish music or social content, deploy the website, sign/release an APK, or mutate production Supabase data;
- preserve \`com.hightechentertainment.app\`, its production signing identity, the official HTE logo, and the Flutter-only UI architecture.

## AI agent enablement is deliberately gated

A true AI research-and-code-repair agent needs an approved model provider, an API credential stored as a repository secret, an explicit spending limit, and a constrained patch/PR workflow. No credential or budget has been assumed, and no paid API call is made by this audit.

Until those are explicitly configured, the workflow performs deterministic documentation checks and official-source availability research only. It must not claim to have autonomously repaired code.

## Reporting

Each run uploads:
- \`research-audit.md\`: readable summary and findings.
- \`research-audit.json\`: machine-readable timestamps, source checks, and findings.

GitHub Actions scheduled events are best-effort and may be delayed or dropped during platform load. The configured times are targets, not an exact-minute service guarantee.
