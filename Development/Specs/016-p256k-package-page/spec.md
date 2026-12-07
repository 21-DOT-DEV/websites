# Spec — 016 · P256K package page conversion

Feature 016 · Status lives in [plan.md](./plan.md) · Evidence in
[research.md](./research.md)

## Summary

The P256K package page becomes a static-first, accessible, responsive page
focused on getting a developer from evaluation to installation and
documentation. Verified package and production facts are the factual
baseline; prototype wording may be used selectively only where it improves
clarity without adding unsupported claims. Its signature point-addition
explorer, tabs, accordion, and copy controls work without client-side application JavaScript; copy buttons
are the only narrow progressive-enhancement exception. Visible content,
structured data, and the facts-reviewed date are generated consistently
rather than hand-duplicated.

## User journey

A Swift developer arrives at `/packages/p256k/`. Without JavaScript they can
read every section, use the four explorer states, switch code/install tabs,
open FAQ answers, select install text, and follow docs. Keyboard users receive
visible focus and logical tab order. On phones nothing clips or widens the
page. In dark scheme text remains legible. With reduced motion constructions
and transitions are already complete or instant. If JavaScript and clipboard
access are available, copy buttons appear and copy exact text under the
existing CSP.

**Independent test:** generate `/packages/p256k/` and run the black-box
static/browser matrix in the plan. Implementation may reuse spec 010/011/013
components when present, but none of those specs is a prerequisite; this
page's contract is tested only against generated output.

## Prioritized user scenarios

1. **P1 static install path:** JavaScript-disabled visitors can read and
   select the repository URL, SPM line, CocoaPods line, and Xcode steps.
2. **P1 keyboard operability:** all explorer choices, tabs, FAQ rows, code
   scroll regions, links, and copy controls are reachable and visibly focused.
3. **P1 correct curve explanation:** the four explorer states show
   mathematically correct chord, tangent/doubling, inverse, and across-axis
   constructions with matching captions.
4. **P2 progressive copy:** supported users copy exact content; unsupported
   users never see a dead button.
5. **P2 responsive/appearance comfort:** page works at required widths in
   light and dark schemes and respects reduced motion.
6. **P2 trustworthy machine data:** visible breadcrumbs, FAQs, dates,
   license, and software source-code data match structured data.

## Acceptance scenarios

1. **Given** JavaScript disabled, **when** the page loads, **then** all
   content and non-copy interactions work and zero copy buttons are visible
   or focusable — covers FR-002, FR-005.
2. **Given** production CSP and clipboard support, **when** Copy is activated
   on the hero install line, **then** clipboard text is exactly one physical
   line even though the display may wrap over multiple visual lines — covers
   FR-005, FR-006.
3. **Given** keyboard focus in the explorer radio group, **when** the
   visitor arrows to the P+P choice or presses Space on it, **then** the
   tangent/doubling construction and matching caption are shown and focus
   remains visible — covers FR-004, FR-007.
4. **Given** reduced motion, **when** any explorer state is selected,
   **then** its construction appears complete without animation — covers
   FR-008.
5. **Given** a 320px viewport, **when** horizontal measurements are taken,
   **then** document width equals viewport width and code scrolls only inside
   its panel — covers FR-011.
6. **Given** generated FAQ JSON-LD, **when** compared with visible FAQ
   answers, **then** every included answer matches exactly in text and link
   meaning — covers FR-010.

7. **Given** the generated page with JavaScript disabled, **when** a visitor
   reads and navigates it, **then** all content except clipboard copying is
   usable, because the page is static HTML/CSS with no client-side
   dependency — covers FR-001, FR-002.
8. **Given** the generated page, **when** landmarks and the heading outline
   are computed, **then** exactly one main landmark exists, no heading level
   is skipped, and every section is reachable — covers FR-003.
9. **Given** a freshness line emitted on the page, **when** the typed facts
   source changes its facts-reviewed date, **then** the rendered machine-
   readable `datetime` and visible date change to match, and regenerating at
   a different build time changes nothing — covers FR-009.
10. **Given** the migrated page source, **when** it is audited for `RawHTML`,
   **then** every use carries a justification tied to a Slipstream
   limitation or does not exist — covers FR-012.

## Functional requirements

- **FR-001** The page is generated static HTML/CSS. It has no client-side
  router, runtime framework, required JavaScript, or unsupported copied
  prototype artifact. Structured Slipstream APIs are used before `RawHTML`.
- **FR-002** All essential content and interactions except clipboard copying
  work with JavaScript disabled: explorer state selection, code tabs,
  install tabs, FAQ disclosure, links, manual selection, and readable code.
- **FR-003** The document has correct landmarks, one ordered heading outline,
  unique non-empty ids, a concise visible breadcrumb trail in a named
  navigation landmark, named main navigation, sections labelled by headings,
  semantic lists, and valid use of `<figure>`, `<fieldset>`, `<legend>`,
  `<details>`, `<summary>`, `<pre>`, and `<code>`.
- **FR-004** The point-addition explorer provides four keyboard-selectable
  states: chord, doubling/tangent, inverse/vertical, and across-axis. Exactly
  one state is visible at a time; the default chord state is complete on
  initial load. Points, lines, labels, and captions correspond to the same
  numeric construction.
- **FR-005** Copy controls are hidden unless the shared same-origin deferred
  copy script and Clipboard API are available. They are named `type="button"` controls,
  have no inline handlers, use a persistent status region, and operate under
  the existing production CSP with no header relaxation. Without support,
  hints direct visitors to select text manually.
- **FR-006** The SPM dependency line may visually break for readability, but
  its text content, selection, and clipboard representation are one physical
  line. Visual breaks introduced by CSS-generated content are not copied.
  Xcode URL and Podfile text copy exactly as displayed.
- **FR-007** Every interactive element has an accessible name and visible
  focus indicator. Code scroll regions are keyboard focusable and named;
  copy status messages are exposed through `role="status"` without focus
  movement; tab-like radio groups have group names and correct checked
  states.
- **FR-008** With `prefers-reduced-motion: reduce`, explorer constructions,
  rail drawing, tab transitions, card movement, row fades, ripples, and FAQ
  expansion are complete or instant. With motion allowed, motion never
  changes meaning or hides completion state.
- **FR-009** When a freshness line is emitted, its date comes from a typed
  source-controlled facts-reviewed calendar date in the P256K facts
  source. The line renders as a facts-reviewed statement in both machine-readable `datetime` and
  human-readable form. Wall-clock build time and repository commit time are
  not inputs. The date changes only when a human verifies or changes the
  package facts, supported platforms, installation instructions, or
  examples; mechanical refactors and typo fixes do not update it. No
  hard-coded prototype date remains. Repository facts match the verified
  typed facts source used at generation time.
- **FR-010** Breadcrumb, FAQPage, SoftwareSourceCode, license, version,
  platform, and documentation-link structured data are consistent with
  visible content. FAQ questions/answers included in JSON-LD match visible
  text exactly; links may be represented in plain-text form but must preserve
  destination meaning.
- **FR-011** At 320, 375, 768, 1024, and 1440px in light and dark schemes:
  no horizontal page overflow, no clipped essential content, no overlapping
  interactive elements, readable type, visible focus, and functional mobile
  breadcrumb/navigation presentation.
- **FR-012** No `RawHTML` is introduced unless Slipstream cannot express the
  markup and the exact ADR 0002 exception is documented in code. Any such
  exception must escape all dynamic content and cite the upstream limitation;
  prototype-specific duplicate ids, dead classes, and unsupported arbitrary
  patterns are not reproduced.
- **FR-013** Explorer curve geometry satisfies `y² = x³ + 7` within numerical
  tolerance for named points and sampled curve points; chord/tangent slopes,
  intersections, reflection across the x-axis, and point-at-infinity inverse
  state match captions rounded to two decimals. Explanatory copy distinguishes the
  real-plane illustration from the finite-field secp256k1 group and does not
  claim the real cubic has no point at `y = 0`.
- **FR-014** Code samples keep exact whitespace and line breaks in visible
  text and copy payloads. Long lines scroll within their panel rather than
  clipping or widening the page.
- **FR-015** Reusable facts such as version, dependency lines, supported
  platforms, license, repository, and documentation links come from one typed
  facts source. Installation instructions and examples must be executed or
  otherwise verified before publication. Explanatory prose may remain in page
  composition. Prototype wording may be used when clearer. Objective claims
  must be concrete, verifiable, and scoped; vague evaluative phrases such as
  "actively maintained", "extensively tested", "comprehensive test coverage",
  "seamless integration", "heavily reviewed", or "widely used" are omitted
  unless the owner approves both the claim and its documented evidence before
  publication. Unsupported security, performance, popularity,
  production-readiness, or social-proof claims are omitted.
- **FR-016** The apps/organizations section is omitted from initial
  publication unless entries are supported by a documented evidence ledger —
  recorded in this feature's committed research documentation — before
  content freeze. Each ledger row records display name, destination,
  evidence URL or approval reference, evidence type, and
  retrieval/confirmation date. Factual-use entries require first-party
  evidence — a dependency manifest or lockfile, public documentation, a
  release note, an engineering post, or a repository reference — and are
  presented as text names under precise publicly-documented-use language;
  stars, forks, popularity, third-party lists, and inference are not
  evidence. Endorsement framing such as "trusted by" language, testimonials,
  or non-placeholder logos additionally requires written approval from the
  project owner. Placeholder icons are not shipped, descriptions of what
  each project does are verified rather than inferred from names, and
  entries are removed at the listed
  project owner's request.

## Measurable outcomes

- **SC-001** Static scan of generated page: zero duplicate/empty ids, zero
  inline event handlers, zero `<p>`/`<br>`/`<div>` inside `<pre>`, exactly
  one H1, no skipped heading levels, all required landmarks present, the
  semantic elements of FR-003 used validly, and every interactive element
  accessibly named per FR-007.
- **SC-002** JavaScript-disabled browser pass completes all non-copy user
  scenarios with zero visible/focusable copy buttons.
- **SC-003** Production-CSP browser pass copies hero SPM, Xcode URL, Podfile,
  ECDSA, and Schnorr payloads byte-for-byte; zero CSP console violations.
- **SC-004** Required viewport/scheme matrix records zero horizontal overflow
  and zero fully obscured focus stops.
- **SC-005** Reduced-motion scan records no transition/animation longer than
  0.01ms affecting page components.
- **SC-006** Parsed visible/JSON-LD comparison has zero mismatches for
  breadcrumbs and all FAQ entries included in structured data.
- **SC-007** Curve fixture validation reports maximum residual below 1e-9
  for evaluated points/samples computed at full precision before display
  rounding — caption text is rounded to two decimals only for display —
  and correct slope/intersection relationships within test tolerance.
- **SC-008** Mutating the typed facts fixture in tests produces the matching
  visible install, platform, license, and structured-data output, with no
  independent current-version literal outside the typed facts definition.

- **SC-009** The facts-reviewed line's visible date and `datetime` attribute
  equal the typed source value exactly, and two generations at different
  build times produce byte-identical freshness output.

## Edge cases

- Clipboard unavailable/denied: no misleading success; failure or hidden
  control behavior follows spec 011's contract.
- Narrow/mobile breadcrumb layout may compress visually, but the same
  entries, order, destinations, and meaning remain visible and consistent
  with structured data.
- Hidden tab panels and closed FAQ rows remain in DOM but are not exposed as
  active visible panels; exactly selected radio state governs display.
- A fifth x-axis tangent case is intentionally absent from the cryptographic
  explanation because the finite-field secp256k1 group has odd order and no
  nonzero point of order two. The copy must still acknowledge that the
  real-plane illustration itself has a cubic root at `y = 0`; it must not
  make a false geometric claim.
- Long repository/application names wrap without overflowing.
- The pre-1.0 version rule and XCFramework toolchain requirements must not
  contradict current package facts.
- CSS-generated line breaks must not create extra copied newlines.
- Browser without support for scroll-driven animations receives the fully
  drawn rail fallback.
- The facts-reviewed date claims human verification, not mere modification;
  if the maintainer does not want that review discipline, the freshness
  line is omitted entirely rather than derived from build or commit time.

## Non-goals

- A WASM or executable in-browser crypto demo; roadmap phase 9 owns that.
- Search/AI ranking changes or measurement.
- Real app logos or social-proof metrics not supplied with evidence.
- Dragging points on the curve; radio presets are the static-first contract.
- Global dark-mode implementation beyond ensuring this page's schemes are
  legible.
- Copying exploratory files verbatim into production.

## Independent verification

Use [plan.md](./plan.md)'s commands and matrix. This spec is independently
testable because it defines generated-page behavior only. If shared
DesignSystem features are absent, the page implementation still must satisfy
the same output contract; if they are present, duplicate page-local behavior
must be removed in favor of the shared implementation without weakening the
contract.
