---
feature: 013
title: Deterministic content facts and structured-data consistency
phase: null
status: Planned
updated: 2026-12-06
adrs: [0002, 0007]
---

# Deterministic content facts and structured-data consistency

## Goal

Generated output is deterministic across build machines for calendar dates,
current package facts live in one source, and visible FAQ/breadcrumb content
cannot drift from structured data or AI-facing text. Requirements:
[spec.md](spec.md).

## Approach

1. Introduce a timezone- and locale-independent calendar-date value for
   day-precision blog metadata. The owner-approved policy is fail-fast:
   malformed, impossible, whitespace-padded, or non-zero-padded input fails
   generation with the source file and offending literal in the error, and
   no malformed date is normalized or passed through (FR-001).
2. Introduce one typed package-facts value for P256K's version, minimum
   Swift, platforms, repository, and license; derive install lines and
   platform prose from it rather than fetching anything at build time. Keep
   explanatory prose in page composition rather than forcing it into the
   facts model (FR-002).
3. Derive the FAQ portion of `llms-full.txt` from the same FAQ models that
   feed visible content and JSON-LD, serializing links as Markdown and
   making site-relative links absolute when a page URL is available (FR-003).
4. Introduce one breadcrumb-trail value per page that feeds both the visible
   trail and `BreadcrumbList` JSON-LD. Validate site-relative paths and fail
   the build on invalid values (FR-004).
5. Apply the approved breadcrumb direction: wherever breadcrumb structured
   data exists, expose a concise visible trail using the same entries. Narrow
   and wide presentation may differ in layout, but not in entries, order, or
   meaning (FR-005).
6. Add deterministic-build verification across at least UTC, Los Angeles,
   Kiritimati, and German. Arabic remains blocked by the upstream
   locale-formatting handoff and must be documented until fixed (FR-006).

## Verification

- `nocorrect swift build`
- `nocorrect swift test --filter DesignSystemTests`
- `nocorrect swift test --filter IntegrationTests`
- `nocorrect env TZ=Pacific/Kiritimati swift test --filter IntegrationTests`
- Precondition — same-environment determinism: before comparing across
  environments, generate repeatedly in one unchanged environment and
  confirm byte-identical output — including
  `Resources/21-dev/static/style.input.css`, the generated component
  stylesheet written outside `Websites/`, since that is exactly where the
  ordering nondeterminism appears. At the pinned Slipstream revision,
  full-sitemap stylesheet collection iterates a dictionary in per-process
  order (the style-collection handoff documents this), so cross-process
  byte-identity can fail for reasons unrelated to locale or timezone. If
  this precondition fails, stop and either land the upstream stable-ordering
  fix first or record `SWIFT_DETERMINISTIC_HASHING=1` as a documented
  temporary workaround; do not diagnose cross-environment diffs until the
  precondition passes.
- Per-environment hash manifests, because each generation overwrites
  `Websites/21-dev`:
  `for z in UTC America/Los_Angeles Pacific/Kiritimati; do nocorrect env TZ=$z swift run 21-dev && swift package --disable-sandbox tailwindcss --input Resources/21-dev/static/style.input.css --output Websites/21-dev/static/style.css --config Resources/21-dev/tailwind.config.cjs && (cd Websites/21-dev && find . -type f | sort | xargs shasum -a 256) > /tmp/21dev-${z//\//_}.sha && shasum -a 256 Resources/21-dev/static/style.input.css >> /tmp/21dev-${z//\//_}.sha; done`
  then `diff` the three manifests — they must be identical. The Tailwind
  recompile inside the loop is required, not optional: without it the
  hashed `style.css` is stale, and omitting `style.input.css` from the
  manifest would let component-CSS reordering pass undetected.
- German-locale case: on macOS `LANG` does not influence Foundation's
  `Locale.current`, so run this probe on Linux (CI job or container) —
  `TZ=UTC LANG=de_DE.UTF-8 swift run 21-dev` then compare a hash manifest
  against a UTC baseline captured on the same Linux host — cross-platform
  comparison against the macOS UTC manifest would conflate platform
  differences in Foundation with locale behavior — or cover it with an
  integration test that injects
  a German locale explicitly. Pinning `TZ=UTC` isolates locale behavior
  from timezone behavior when diagnosing failures.
- JSON parse check that visible breadcrumb/FAQ text and structured data are
  drawn from the same ordered source.
- No-network check (FR-007): generate in a network-disabled environment —
  a CI job or `unshare -n` on Linux — and confirm output is unchanged.
- Version-literal grep (SC-002): the *current* version string, taken from
  the typed facts value at review time, appears nowhere else in
  `Sources/21-dev` — review `grep -rnF "<current-version>" Sources/21-dev`
  in the PR, substituting the actual current version string for the
  placeholder (the command matches nothing as written). Historical release references and pre-1.0 dependency versions
  are legitimate and out of scope; the broad
  `grep -rnE '[0-9]+\.[0-9]+\.[0-9]+' Sources/21-dev` is a review aid
  whose hits are triaged, not a failing check.
- `nocorrect swift run util links check --path Websites/21-dev`

## Test summary

Adds calendar parsing/ordering/leap-year, version validation, derived install
line, platform-phrase, FAQ Markdown escaping/absolutizing, breadcrumb schema
equivalence, invalid-path, hostile-input, and deterministic output tests.
Planned delta: approximately +22 tests.

## Tasks

- [ ] Owner: implementation agent — implement FR-001 through FR-007. Exit:
  all Verification commands pass and byte comparisons are recorded in the PR.

## Stop rules and rollback

Do not fetch versions or dates from the network; that would make output
depend on when or where it was built. Do not claim full locale determinism
until the upstream numeric-formatting fix lands. Rollback of visible trails
must not remove the one-source schema bridge if it remains useful.
