---
feature: 011
title: Accessible code samples and copy progression
phase: 5 · Content & Accessibility
status: In Progress
updated: 2026-12-31
adrs: [0002, 0007]
---

# Accessible code samples and copy progression

## Goal

Visitors can read complete, valid code samples at phone widths, scroll them
from the keyboard, and copy their exact text when the browser permits
clipboard access. Without JavaScript the samples remain fully readable and
selectable and no dead button appears. Requirements: [spec.md](spec.md).

## Approach

Spec 010 already removed the three inline-`onclick` copy implementations, so
this feature adds working controls rather than replacing them.

1. One reusable `CodeBlock` component (`Sources/DesignSystem/Components/`)
   renders every code panel as `<pre><code>` with a hidden copy strip — an
   empty `role="status"` region plus a `type="button"` control marked
   `data-copy-button`, all inside a class-free `hidden` wrapper so nothing
   shows or takes focus without JavaScript (FR-001, FR-002). A closed
   two-case `Appearance` enum owns panel behavior: `.sample` is the dark
   syntax-highlighted panel (horizontal scroll; the `<pre>` is a named,
   keyboard-focusable `role="region"` with a high-contrast ring), and
   `.command` is the light install-command panel (`white-space: pre-wrap` +
   `overflow-wrap: anywhere`, no scroll-region semantics) (FR-004, FR-005,
   FR-006).
2. Copying reads the `<code>` element's `textContent` at click time — the
   "copy payload" defined in spec 011 — so the clipboard text is
   byte-identical to the visible sample by construction, including inside
   `display:none` tab panels (FR-006, FR-007).
3. Exactly one small same-origin deferred script,
   `Resources/21-dev/assets/copy.js` (a directory the generator verifiably
   copies — never the excluded `static/`), serves all controls on a page.
   Pages opt in through a new `BasePage(scripts:)` parameter; the path lives
   in `Sources/21-dev/Shared/SiteDefaults.swift` as
   `SiteDefaults.copyScriptURL`, and only the P256K page passes it this
   increment (FR-003, FR-008). The production CSP is unchanged; no
   framework, third-party origin, inline handler, or runtime dependency is
   added. The hero sponsor row also gains `flex-wrap` — its minimum width
   (~322px) overflows the 288px column at a 320px viewport, which SC-002's
   page-width criterion covers (a page-level outcome, not a code-panel
   concern).
4. Syntax highlighting is whole-word (boundary checks apply only where the
   highlight's own edge is an identifier character, so `let` never matches
   inside `wallet` while `.utf8` may sit against word characters) and
   lossless: highlights are placed
   greedily left to right so a word first seen inside an already-claimed
   span cannot fix a later match's position, emitted text always comes from
   the matched slice of the source line (canonical-equivalent needles emit
   the author's bytes, not the needle's), and unmatched or overlapping
   highlights degrade to the base style (FR-007).
5. ADR 0002 `RawHTML` exception, justified in code: the pinned Slipstream
   serializer collapses whitespace inside inline elements — verified
   empirically — so structured spans cannot preserve indentation, repeated
   spaces, tabs, or blank lines inside `<pre>`. `.sample` content is
   therefore emitted by `CodeSampleHTML` as escaped generated markup; the
   `.command` appearance stays fully structured. See
   `Development/Handoffs/slipstream/renderer-text-fidelity.md`.

## Verification

- `nocorrect swift build`
- `nocorrect swift test --filter DesignSystemTests`
- `nocorrect swift test --filter IntegrationTests`
- `nocorrect swift run 21-dev`
- `nocorrect swift package --disable-sandbox tailwindcss --input Resources/21-dev/static/style.input.css --output Websites/21-dev/static/style.css --config Resources/21-dev/tailwind.config.cjs`
- `test -f Websites/21-dev/assets/copy.js`; measure its raw/compressed
  size and execution time against the SC-004 budget, and verify pages
  without copy controls emit no script reference (FR-008, SC-004)
- Browser copy matrix under the production CSP copied from
  `Resources/21-dev/_headers.prod`: Clipboard API available, permission
  denied, JavaScript disabled, keyboard Enter/Space, 320px, 375px, and
  1440px.
- `nocorrect swift run util links check --path Websites/21-dev`

## Test summary

Adds `CodeBlockTests` (21 tests: panel structure for both appearances,
hidden-control contract, accessible name, `pre>code` validity, whitespace/
Unicode round-trip, whole-word ordering/underscore/punctuation-edge/
hostile-text highlighting, duplicate-word and in-string placement,
canonical-encoding fidelity, command whitespace, copy-payload fidelity) and
`CodeCopyTests` (6 tests: controls⟺script sweep in both directions, deferred
same-origin reference, P256K panel counts, `pre` validity, per-control hidden
invariants, `copy.js` size and contract), plus 2 `BasePage`
script-parameter tests. Delta: +29 tests.

## Tasks

- [ ] Owner: maintainer — re-measure P256K layout shift after deploy.
  Exit: CLS ≤ 0.1 on mobile and desktop; otherwise reserve the strip's
  space with a `@media (scripting: enabled)` rule. Verify with a narrowed
  run against a scratch directory — `swift run util vitals baseline --url
  https://21.dev/packages/p256k/ --out-dir <scratch>` (a no-flag run would
  overwrite the committed 009 baseline).

## Stop rules and rollback

Stop and remove copy controls instead if the owner withdraws the script
exception. Stop if implementation requires a CSP relaxation, third-party
script, framework, or runtime dependency. Rollback is deletion of the script
tag and copy controls; static code samples must remain intact.
