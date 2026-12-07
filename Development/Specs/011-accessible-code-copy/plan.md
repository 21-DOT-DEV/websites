---
feature: 011
title: Accessible code samples and copy progression
phase: 5 · Content & Accessibility
status: Planned
updated: 2026-12-06
adrs: [0002, 0007]
---

# Accessible code samples and copy progression

## Goal

Visitors can read complete, valid code samples at phone widths, scroll them
from the keyboard, and copy their exact text when the browser permits
clipboard access. Without JavaScript the samples remain fully readable and
selectable and no dead button appears. Requirements: [spec.md](spec.md).

## Approach

1. Replace the three inline-event copy implementations with one reusable
   progressive-enhancement component. The static HTML carries a hidden,
   named `type="button"` control plus an empty `role="status"` region and a
   safely encoded copy payload (FR-001, FR-002).
2. Apply the approved narrow exception: exactly one small shared same-site
   deferred script serves all copy controls on a page. Serve it from the
   intended new location `Resources/21-dev/assets/copy.js` — a directory
   the generator verifiably copies — never the excluded `static/` directory.
   The production CSP remains unchanged and no framework, third-party origin,
   inline handler, or runtime dependency is added (FR-003).
3. Consolidate the duplicated code panels into one code-block renderer that
   emits `<pre><code>` with exact whitespace, real line breaks, escaped
   segments, whole-word highlighting, horizontal overflow inside the panel,
   a stable copy control, and keyboard-focusable scroll region (FR-004,
   FR-005, FR-006).
4. Load the script only on pages that render copy controls. In the initial
   increment this is the P256K page; other pages continue to load no script
   (FR-008).
5. Document any remaining `RawHTML` use per ADR 0002. If the renderer cannot
   preserve whitespace through structured Slipstream at the pinned revision,
   the exception is allowed only for escaped generated markup and must cite
   the upstream renderer-fidelity handoff.

## Verification

- `nocorrect swift build`
- `nocorrect swift test --filter DesignSystemTests`
- `nocorrect swift test --filter IntegrationTests`
- `nocorrect swift run 21-dev`
- `swift package --disable-sandbox tailwindcss --input Resources/21-dev/static/style.input.css --output Websites/21-dev/static/style.css --config Resources/21-dev/tailwind.config.cjs`
- `test -f Websites/21-dev/assets/copy.js`; measure its raw/compressed
  size and execution time against the SC-004 budget, and verify pages
  without copy controls emit no script reference (FR-008, SC-004)
- Browser copy matrix under the production CSP copied from
  `Resources/21-dev/_headers.prod`: Clipboard API available, permission
  denied, JavaScript disabled, keyboard Enter/Space, 320px, 375px, and
  1440px.
- `nocorrect swift run util links check --path Websites/21-dev`

## Test summary

Adds tests for hidden/named buttons, status-region presence, hostile payload
escaping, exact plain-text extraction, whitespace preservation, whole-word
highlighting, horizontal scrolling/focus markup, consumer migration, and
absence of inline handlers. Planned delta: approximately +18 tests.

## Tasks

- [ ] Owner: implementation agent — implement FR-001 through FR-008. Exit:
  all Verification commands pass and browser evidence covers both success
  and refusal states.
- [ ] Owner: maintainer — run a real-browser paste check on the deployed
  preview. Exit: pasted clipboard content matches expected text byte-for-byte.

## Stop rules and rollback

Stop and remove copy controls instead if the owner withdraws the script
exception. Stop if implementation requires a CSP relaxation, third-party
script, framework, or runtime dependency. Rollback is deletion of the script
tag and copy controls; static code samples must remain intact.
