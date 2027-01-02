---
feature: 016
title: P256K package page conversion
phase: null
status: Planned
updated: 2027-01-01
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

1. The prototype is archived at tag `prototype/p256k` and is never merged
   to `main`. The spec defines the behavior; tasks use the tag as their
   starting point. Re-derive the page through Slipstream and DesignSystem
   structured APIs; do not copy prototype HTML wholesale or apply
   `proof.patch` (FR-001, FR-012).
2. Reconcile page content against verified package and production facts.
   Use prototype wording selectively where it improves clarity without adding
   unsupported claims. Introduce a typed facts source for version, dependency
   lines, platforms, license, repository, and documentation links, split by
   consumer: `PackageFacts`/`FactsReview` in SiteIdentity, `CalendarDate` in
   SchemaLib, `BreadcrumbTrail` in DesignSystem — the shape spec 013 will
   reuse site-wide. Keep explanatory prose in page composition. This
   conversion proceeds independently of upstream Slipstream work (FR-010,
   FR-015).
3. Implement static-first sections in the prototype's order: visible
   breadcrumb trail, hero with the explorer inside it, code tabs, apps
   list, feature rail, install tabs with requirements, platforms and
   license, API cards, FAQ, and closing call to action — keeping the
   prototype's alternating section backgrounds. The apps section ships in
   v1 with the four ledger-verified entries recorded in research.md
   (FR-016); the remaining eight entries are excluded with reasons
   recorded there. Radio/`<details>` interactions work without JavaScript
   (FR-002 through FR-007).
4. Implement the explorer as static SVG plus radio state with exact curve
   geometry, complete default state, keyboard/focus access, readable captions,
   and reduced-motion finished states (FR-004, FR-008).
5. Implement copy controls as progressive enhancement under the production
   CSP. Spec 011 has landed: `Resources/21-dev/assets/copy.js` is the shared
   deferred script and `data-code-block`/`data-copy-button`/`role="status"`
   is the contract; this feature extends the script with one `data-state`
   attribute (copied expires, failed persists) for the prototype's button
   visuals and nothing else (FR-005).
6. Emit the typed facts-reviewed date and consistent structured
   data/visible content. The freshness line renders in the Requirements
   panel only when `factsReviewed.version` equals the current version —
   worded "Package facts checked ‹date›, for version ‹x›" — and starts
   `nil` until the maintainer's verification checklist sets it; the date is
   a human-verification claim sourced from the facts model, never wall-clock
   build time or repository commit time, and the line is omitted rather than
   automated when unverified. JSON-LD must describe what is visible; FAQ
   visible text matches structured answers exactly; schema properties use
   `version`/`lastReviewed`, never `softwareVersion`/`dateModified` (FR-009,
   FR-010).
7. Verify static HTML, keyboard, viewport, scheme, reduced-motion, CSP, and
   browser matrix independently of other specifications (FR-011).
8. Deliver as ten pull requests — boundaries and per-slice checkpoints in
   [tasks.md](tasks.md). All target `main` and merging deploys, so every
   maintainer gate completes before the page-rewrite PR merges.

## Verification

- `nocorrect swift build`
- `nocorrect swift test --filter DesignSystemTests`
- `nocorrect swift test --filter IntegrationTests`
- `nocorrect swift run 21-dev`
- `swift package --disable-sandbox tailwindcss --input Resources/21-dev/static/style.input.css --output Websites/21-dev/static/style.css --config Resources/21-dev/tailwind.config.cjs --minify`
- `nocorrect swift run util links check --path Websites/21-dev`
- Static audit of generated output through committed tooling: spec 012's
  `nocorrect swift run util audit Websites/21-dev --verbose` when landed,
  or the structural tests added in this feature until then. The archived
  prototype at tag `prototype/p256k` (pushed by tasks.md T026 before
  porting tasks start) is a reference, not production tooling, and is not
  part of verification.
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
scripts. Planned delta: approximately +55 tests — ≈30 ported from the
archived proof (CalendarDate, PackageFacts, BreadcrumbTrail, Breadcrumb,
FAQ markdown) plus new page-contract, explorer-geometry, copy-contract,
and audit tests.

## Tasks

Delivery is sliced into ten pull requests — ordered work, task IDs, and
per-slice checkpoints live in [tasks.md](tasks.md). Every PR targets `main`
and merging deploys, so the maintainer gates inside PR 7 complete before it
merges.

- [ ] Prototype archive — maintainer pushes tag `prototype/p256k` before
  any porting task starts · owner: maintainer · exit: tasks.md archive
  checkpoint
- [ ] PR 1 — live-page claims fix: Bitchat removed, Galaxoid Labs removed
  unless confirmed, their two placeholder icons deleted · owner: agent ·
  exit: tasks.md group 1 checkpoint
- [ ] PR 1b [P] — claims copy remediation: homepage/llms/site-generator
  wording plus a banned-phrase regression test; maintainer approves the
  audit findings before merge · owner: agent + maintainer · exit:
  tasks.md group 1b checkpoint
- [ ] PR 2 [P] — `PackageFacts`/`FactsReview` (SiteIdentity) +
  `CalendarDate` (SchemaLib) + schema fields, adopted by the current page
  and llms-full.txt byte-identically · owner: agent · exit: tasks.md group
  2 checkpoint
- [ ] PR 2b — `llms-full.txt` FAQ single-sourced from `faqItems` via the
  ported markdown converters; follows PR 2's byte-identical constraint ·
  owner: agent · exit: tasks.md group 2b checkpoint
- [ ] PR 3 [P] — `BreadcrumbTrail` + schema bridge + `Breadcrumb(trail:)`,
  adopted by the current page's JSON-LD byte-identically · owner: agent ·
  exit: tasks.md group 3 checkpoint
- [ ] PR 4 [P] — copyable code panels + `copy.js` `data-state` + contract
  tests, adopted on the current page's five copy surfaces · owner: agent ·
  exit: tasks.md group 4 checkpoint
- [ ] PR 5 [P] — point-addition explorer (structured SVG +
  `AttributeModifier`) with geometry tests · owner: agent · exit: tasks.md
  group 5 checkpoint
- [ ] PR 6 [P] — tabs, feature rail, apps ledger, API cards, accordion
  opening animation, press ripple; splits in two if well over ~300 lines ·
  owner: agent · exit: tasks.md group 6 checkpoint
- [ ] PR 7 — page rewrite with evidence ledger and page tests; all
  maintainer gates pass before merge (ledger recheck and approval, facts
  checklist, new-copy/install verification, browser/accessibility matrix)
  · owner: agent + maintainer · exit: tasks.md group 7 checkpoint
- [ ] PR 8 — orphan cleanup (`IconGallery`, remaining org icons,
  `NostrTVPlaceholderIcon`, `DamusIcon`), spec 015 Slice 5 dropped, icon
  workflow updated, spec status Implemented · owner: agent · exit:
  tasks.md group 8 checkpoint

## Stop rules and rollback

Stop if implementing a behavior requires weakening CSP, adding a framework,
or making static content unavailable without JavaScript. Stop and ask the
owner if factual page content conflicts with current package metadata.
Rollback is restoration of the prior route/page source; reusable components
may remain only when independently tested and not dead code.
