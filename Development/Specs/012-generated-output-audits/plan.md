---
feature: 012
title: Generated-output accessibility and stylesheet audits
phase: 5 · Content & Accessibility
status: Planned
updated: 2026-12-06
adrs: [0002, 0004, 0007]
---

# Generated-output accessibility and stylesheet audits

## Goal

Maintainers get deterministic build-time failures for structural
accessibility defects, inline handlers, broken HTML invariants, and class
names absent from compiled CSS, plus a reproducible contrast report. The
audit checks the exact generated output after Tailwind and before deploy.
Requirements: [spec.md](spec.md).

## Approach

1. Implement `PageAudit` in UtilLib over generated HTML with explicit
   rules and stable findings. Site generators evaluate pages in-process
   before writing; a `util` subcommand provides the post-generation audit
   of the exact deployed tree, per ADR 0004. Findings are tracked against a
   committed baseline of known findings seeded once from measured output,
   shrink-only. The audit ships in report-only mode: because today's
   defects are template-inherited, new pages cannot be born clean yet, so
   blocking would make publishing impossible. Blocking activates in one
   explicit step once output is fully clean — which requires the structural
   fixes in specs 010, 011, and 016 — after which any finding fails
   generation and CI (FR-001, FR-002).
2. Implement `ClassAudit` comparing class attributes in generated HTML with
   exact selectors in compiled `static/style.css`, with a minimal hook-class
   allowlist (FR-003).
3. Implement `ContrastAudit` over Tailwind class colours in light and dark
   schemes. It reports findings but does not become a blocking gate until
   spec 014's measured token migration is complete (FR-004).
4. Add `swift run util audit [folder] [--verbose] [--contrast]` as the
   operator surface. Empty folders and missing stylesheets fail closed
   (FR-005).
5. Wire the post-Tailwind audit step into the site workflow after the
   existing generation, CSS compilation, and HTML post-processing, before
   upload/deploy — report-only until activation, then blocking. Contrast
   initially reports unless the palette migration has landed (FR-006).
6. Harden raw metadata escaping in `BasePage` and document every remaining
   `RawHTML` use per ADR 0002; no unsupported new use is introduced.

## Verification

- `nocorrect swift build`
- `nocorrect swift test --filter DesignSystemTests`
- `nocorrect swift test --filter UtilLibTests`
- `nocorrect swift run 21-dev`
- `swift package --disable-sandbox tailwindcss --input Resources/21-dev/static/style.input.css --output Websites/21-dev/static/style.css --config Resources/21-dev/tailwind.config.cjs`
- `nocorrect swift run util audit Websites/21-dev --verbose`
- Seeded-fixture matrix: one finding per rule exits non-zero; clean fixture
  exits zero; empty input and missing stylesheet exit non-zero. This is the
  audit CLI's exit contract; whether generation and CI treat findings as
  failures is the phase gate of FR-002, so during the report-only phase CI
  surfaces the non-zero result without failing the build.
- Hostile-metadata fixture: rendered `<head>` escapes quotes/markup as inert
  text; `grep -rn "RawHTML(" Sources/` confirms every use carries a
  justification comment (FR-007).
- A live CI run proves workflow ordering before this is marked Implemented.

## Test summary

Adds rule-fixture, false-positive, CSS-selector parsing, contrast-formula,
gradient/dark/hidden-state, fail-closed CLI, generator-gate, and hostile
metadata escaping tests. Planned delta: approximately +25 tests.

## Tasks

- [ ] Owner: implementation agent — implement FR-001 through FR-007 with
  tests. Exit: local Verification matrix passes.
- [ ] Owner: maintainer — confirm a live CI run executes the audit after
  Tailwind and post-processing and before upload. Exit: workflow log linked
  in the PR.
- [ ] Owner: maintainer — once a full audit of generated output is clean
  (which requires the structural fixes in specs 010, 011, and 016), delete
  the empty baseline and activate blocking in one deliberate change. Exit:
  the activation commit shows report-only output before and a seeded
  finding failing generation after.
- [ ] Owner: maintainer — after spec 014 migration is complete, enable
  `--contrast` as a blocking gate. Exit: a seeded contrast failure fails CI.

## Stop rules and rollback

Stop if a browser-based axe gate is already scheduled and blocking in the
same CI stage; this audit is the no-browser deterministic baseline, not a
replacement for axe. Rollback may remove workflow invocation while retaining
tests, but must not leave an audit that passes empty input.
