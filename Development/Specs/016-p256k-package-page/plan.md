---
feature: 016
title: P256K package page conversion
phase: null
status: Planned
updated: 2026-12-06
adrs: [0002, 0007]
---

# P256K package page conversion

## Goal

Convert the exploratory P256K prototype into a production-quality,
static-first package page whose copy install path, interactive-but-scriptless
point-addition explorer, accessible code samples, visible/structured content,
keyboard behavior, responsive layout, and reduced-motion behavior are
verifiable as black-box output. Requirements: [spec.md](spec.md); evidence,
approved direction, and remaining publication decisions:
[research.md](research.md).

## Approach

1. Treat `Development/One Shots/P256K/page.html` and `base.css` as a visual
   and behavioral reference only. These are author-local exploratory files,
   deliberately uncommitted; the specification is self-contained and they
   are not required inputs. Re-derive the page through Slipstream and
   DesignSystem structured APIs; do not copy prototype HTML wholesale or
   apply `proof.patch` (FR-001, FR-012).
2. Reconcile page content against verified package and production facts.
   Use prototype wording selectively where it improves clarity without adding
   unsupported claims. Introduce a typed facts source for version, dependency
   lines, platforms, license, repository, and documentation links; if spec
   013 has not landed, this may begin as a page-local typed source with tests
   and later consolidate. Keep explanatory prose in page composition. This
   conversion proceeds independently of upstream Slipstream work (FR-010,
   FR-015).
3. Implement static-first sections: breadcrumbs, hero, explorer, code tabs,
   feature rail, install tabs/requirements, API cards, FAQ, and final call
   to action. The apps/organizations section is omitted at initial
   publication unless evidence-ledger entries exist before content freeze
   (FR-016). Radio/`<details>` interactions work without JavaScript (FR-002
   through FR-007).
4. Implement the explorer as static SVG plus radio state with exact curve
   geometry, complete default state, keyboard/focus access, readable captions,
   and reduced-motion finished states (FR-004, FR-008).
5. Implement copy controls as progressive enhancement under the production
   CSP. If spec 011 has landed, use its shared implementation; otherwise
   implement the same shared same-site script architecture with P256K as its
   first consumer rather than creating a page-local one-off. In either case
   the output must satisfy the same black-box contract without blocking on
   spec 011 (FR-005).
6. Emit the typed facts-reviewed date and consistent structured
   data/visible content. The date is a human-verification claim sourced
   from the facts model, never wall-clock build time or repository commit
   time; if the maintainer does not want that review discipline, the
   freshness line is omitted rather than automated. JSON-LD must describe
   what is visible; FAQ visible text matches structured answers exactly
   (FR-009, FR-010).
7. Verify static HTML, keyboard, viewport, scheme, reduced-motion, CSP, and
   browser matrix independently of other specifications (FR-011).

## Verification

- `nocorrect swift build`
- `nocorrect swift test --filter DesignSystemTests`
- `nocorrect swift test --filter IntegrationTests`
- `nocorrect swift run 21-dev`
- `swift package --disable-sandbox tailwindcss --input Resources/21-dev/static/style.input.css --output Websites/21-dev/static/style.css --config Resources/21-dev/tailwind.config.cjs`
- `nocorrect swift run util links check --path Websites/21-dev`
- Static audit of generated output through committed tooling: spec 012's
  `nocorrect swift run util audit Websites/21-dev --verbose` when landed,
  or the structural tests added in this feature until then. Exploratory
  `Development/One Shots/` scripts are author-local references, not
  production tooling, and are not part of verification.
- `grep -rn 'RawHTML(' Sources/21-dev/ Sources/DesignSystem/` audit:
  every hit carries an ADR 0002 justification citing the upstream
  limitation, and dynamic content interpolated into any surviving use is
  demonstrably escaped (FR-012).
- Browser matrix: 320, 375, 768, 1024, and 1440px; light/dark; reduced
  motion on/off; JavaScript on/off; keyboard-only explorer/tabs/FAQ/copy;
  production CSP copied from `Resources/21-dev/_headers.prod`.
- Parse generated JSON-LD and compare breadcrumb/FAQ/software source-code
  data with visible text.
- VoiceOver/Safari pass before completion; Chromium-only evidence is not
  sufficient.

## Test summary

Adds generated-page contract tests for sections/landmarks/headings/ids,
radio states, curve numeric fixtures, exact install/code copy payloads,
reduced-motion CSS, JSON-LD consistency, typed facts-reviewed date shape
and independence from build/commit time, responsive overflow regression
coverage, typed-facts derivation, and absence of unsupported inline
scripts. Planned delta: approximately +25 tests.

## Tasks

- [ ] Owner: maintainer — apply the FR-015 claims policy before public
  release: audit existing visible copy across every shipping page in
  `Sources/21-dev/Pages/` and `Sources/21-dev/SiteGenerator.swift` as well
  as new page copy — claims discipline is a site-wide invariant, not a
  page property. Phrases the policy forbids already present in current
  source — such as "actively maintained", "extensively tested",
  "comprehensive test coverage", and "seamless" claims (the homepage's
  "seamless secp256k1 integration" is a known existing instance) — are
  replaced or individually justified as documented exceptions; pages
  authored after this feature are born clean.
  Any retained objective claim is concrete, verifiable, scoped, and
  recorded with its evidence in research.md. Installation instructions and
  examples are executed or otherwise verified before publication (FR-015). Exit: approved or rejected
  claims recorded in research.md. Structural implementation may proceed
  before this editorial gate.
- [ ] Owner: maintainer — apply the FR-016 evidence policy to the
  apps/organizations list. Exit: the section ships only with documented
  ledger entries distinguishing factual use from approved endorsement;
  otherwise it remains omitted at initial publication.
- [ ] Owner: implementation agent — implement FR-001 through FR-016. Exit:
  all Verification commands and browser matrix pass; evidence linked in PR.
- [ ] Owner: maintainer — complete VoiceOver/Safari and real paste checks on
  a preview. Exit: defects resolved or explicitly deferred with rationale.

## Stop rules and rollback

Stop if implementing a behavior requires weakening CSP, adding a framework,
or making static content unavailable without JavaScript. Stop and ask the
owner if factual page content conflicts with current package metadata.
Rollback is restoration of the prior route/page source; reusable components
may remain only when independently tested and not dead code.
