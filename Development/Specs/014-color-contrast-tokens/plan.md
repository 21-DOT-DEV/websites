---
feature: 014
title: Color tokens and contrast remediation
phase: 4 · DesignSystem Foundation & Refactoring
status: Planned
updated: 2026-12-06
adrs: [0002, 0007]
---

# Color tokens and contrast remediation

## Goal

Text/foreground pairings are named, enumerated, and WCAG-AA-conformant in
light and dark schemes, replacing uncontrolled colour literals and preparing
the token foundation required for dark mode. Requirements: [spec.md](spec.md);
evidence and approved direction: [research.md](research.md).

## Approach

1. Apply the approved color direction: Bitcoin orange is the identity
   accent and a readable blue is the interaction color. Use orange for
   identity moments and controlled fills with dark text; use blue for links,
   focus, active states, and primary actions. Replace small gradient text
   with a conformant solid role. Implementation starts from the ratified
   candidate matrix in [research.md](research.md); values are final only
   after the measured generated-output/browser pair matrix and maintainer
   visual review prove them (FR-002).
2. Define color tokens, surfaces, text/action roles, separate brand tokens,
   and scheme pairs in DesignSystem. Initially emit light-only classes; dark
   variants remain behind an explicit switch until phase 6 (FR-001, FR-002).
3. Enumerate every surface/role pair in tests, including light and dark
   4.5:1 thresholds. State rows for hover/focus must exist before migrating
   components that use them (FR-003).
4. Migrate Foundations first, then Components and site pages in reviewable
   folders. Remove the half-enabled dark classes in `CardGrid` as an early
   independent repair (FR-004).
5. Use the audit from spec 012 as a verification oracle where available, but
   do not make this feature depend on that spec: browser contrast scans and
   pair-enumeration tests are sufficient independently (FR-005).
6. Flip no global dark-mode switch in this feature. Token definitions include
   dark values so phase 6 can enable them deliberately (FR-006).

## Verification

- `nocorrect swift build`
- `nocorrect swift test --filter DesignSystemTests`
- `nocorrect swift test --filter IntegrationTests`
- `nocorrect swift run 21-dev`
- `swift package --disable-sandbox tailwindcss --input Resources/21-dev/static/style.input.css --output Websites/21-dev/static/style.css --config Resources/21-dev/tailwind.config.cjs`
- Browser scan all 8 pages at 320, 375, 768, 1024, and 1440px in light and dark;
  report every contrast failure and confirm no unintended visual change
  outside approved palette decisions.
- Token enumeration test output covering every Surface × ForegroundRole ×
  scheme pair.

## Test summary

Adds contrast-formula reference tests, exhaustive pair tests, dark-emission
switch tests, migration output tests, interactive/brand role-use tests,
hover/state-row tests, and browser-scan fixtures for formerly failing pairs.
Planned delta: approximately +18 tests.

## Tasks

- [ ] Owner: implementation agent — implement token types and exhaustive
  tests without migrating components. Exit: token pair matrix passes.
- [ ] Owner: implementation agent — migrate Foundations/Components/site in
  reviewable slices. Exit: browser contrast scan has zero failures except
  explicitly documented exclusions.
- [ ] Owner: maintainer — approve visual diffs for intentional brand changes.
  Exit: before/after screenshots at 320, 375, and 1440px in light and dark reviewed.

## Stop rules and rollback

Stop if the owner rejects every palette that reaches AA; in that case only
non-brand failures may be fixed and this feature closes as rejected. Do not
enable global dark mode here. Rollback is by migration slice; token-only
addition can remain because it emits no visual change until adopted.
