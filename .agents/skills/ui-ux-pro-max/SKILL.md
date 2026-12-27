---
name: ui-ux-pro-max
description: Apply UI UX Pro Max design-system reasoning, UI style selection, typography, colour, layout, responsive patterns, accessibility, and UX anti-pattern checks when designing or reviewing HTE Universe web and app interfaces.
---

# UI UX Pro Max — HTE Universe

This project uses the upstream **UI UX Pro Max** skill by [nextlevelbuilder](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill).

## Upstream source and canonical installation

- Repository: https://github.com/nextlevelbuilder/ui-ux-pro-max-skill
- Upstream README and release notes: https://github.com/nextlevelbuilder/ui-ux-pro-max-skill#readme
- The upstream project provides searchable design-system guidance, UI styles, typography pairings, colour palettes, UX patterns, anti-patterns, and accessibility guidance.
- For the full generated rule/data bundle, use the upstream CLI in the target development environment:
  `npm install -g ui-ux-pro-max-cli`
  `uipro init --ai codex`
- For other supported agents, use the upstream CLI's documented `--ai` target. Do not copy generated files between agent formats without checking the upstream instructions.

## HTE-specific design constraints

Apply the upstream guidance without overriding established HTE Universe product decisions:

- Brand: **HTE Universe — The Pride of Africa**.
- Visual identity: black, brushed gold (`#C5A45A`), silver (`#BFC3C7`), white, and restrained greys.
- Typography: Montserrat for brand/display use and Inter for interface/body use where available.
- Preserve the official globe-and-headphones HTE logo. Never invent a substitute, revive the retired wordmark, or use placeholder-looking icons.
- Keep the experience responsive and accessible, with clear focus states, readable contrast, keyboard support, and practical touch targets.
- Prefer coherent design systems and reusable tokens/components over one-off styling.
- Keep Flutter as the rendered Android UI layer; do not reintroduce a legacy native Compose UI.
- Do not change package identity, signing configuration, Supabase identity, authentication, or backend behaviour as part of visual design work.
- Respect existing product permissions and founder-review workflows; visual changes must not expose private/unapproved uploads or restricted media actions.

## Required workflow

1. Inspect the existing screen, route, component system, and relevant design tokens before proposing changes.
2. Define the design direction and component-level rules before implementation.
3. Check mobile, tablet, and desktop layouts where applicable.
4. Validate contrast, typography hierarchy, focus visibility, touch targets, loading/empty/error states, and reduced-motion behaviour.
5. Reuse existing project components and tokens; avoid broad unrelated refactors.
6. Run the relevant lint, type, build, and UI tests after changes. Report any checks that could not be run.

## Upstream maintenance

Treat the upstream repository as the source of truth for the skill engine and its searchable datasets. When updating this local integration, review upstream release notes and installation instructions first. Do not claim the complete upstream data bundle is vendored in this repository unless the generated CLI output has actually been committed.
