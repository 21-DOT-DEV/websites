# Spec — 012 · Generated-output accessibility and stylesheet audits

Feature 012 · Status lives in [plan.md](./plan.md)

## Summary

The maintainer can audit generated HTML as data. Structural accessibility,
HTML validity, inline event handlers, duplicate/empty ids, incorrect alt use,
unnamed controls, missing landmark structure, unsafe new-tab links, and dead
class names become deterministic findings. The same command produces a static
contrast report in both color schemes. The audit ships in report-only mode
first; blocking activates in one explicit step once output is clean, after
which any finding fails generation and every new page must be born clean.

## User journey

A maintainer generates a site and compiles Tailwind, then runs
`swift run util audit Websites/21-dev --verbose`. The command inspects the
same tree that will deploy, prints counts and details, and — once activated —
exits non-zero on any finding. CI runs it after generation and
post-processing. A wrong path or missing stylesheet cannot silently pass.

**Independent test:** point the command at any generated fixture directory.
The audit tooling itself does not require specs 010, 011, 013, 014, 015, or
016 to be implemented. However, activation of the blocking gate is sequenced:
because today's structural defects come from shared templates, every new page
would inherit them, so blocking cannot honestly activate until the fixes in
specs 010, 011, and 016 have shrunk the findings to zero. Until then the
audit runs report-only in generation and CI.

## Prioritized scenarios

1. **P1 regression prevention:** once activated, a named-link or
   inline-handler regression fails before output is written or deployed.
2. **P1 dead CSS detection:** a class absent from compiled CSS is reported
   with the pages using it.
3. **P2 operator diagnosis:** verbose output names rule, file, element, and
   reason sufficiently for a maintainer to fix the source.
4. **P2 contrast evidence:** maintainers receive reproducible light/dark
   contrast findings without launching a browser.

## Acceptance scenarios

1. **Given** a fully clean baseline state (activation complete), and source
   that would render an inline `onclick`, **when** generation runs, **then**
   the in-generator audit reports `inlineEventHandler`, exits non-zero, and
   writes no page — covers FR-001, FR-002.
2. **Given** activation complete and already-written HTML containing an
   inline `onclick`, **when** the standalone post-generation audit runs,
   **then** it reports `inlineEventHandler` and exits non-zero; it cannot
   un-write the page, so its role is detection, not prevention — covers
   FR-001, FR-002.
3. **Given** the audit not yet activated (the initial report-only phase),
   **when** generation or CI runs with any findings present, **then** all
   findings are reported and neither generation nor CI fails — covers
   FR-002.
4. **Given** a class absent from compiled CSS, **when** audit runs after
   Tailwind, **then** the sorted report names that class and each page using
   it — covers FR-003.
5. **Given** an empty directory or one without `static/style.css`, **when**
   audit runs, **then** it exits non-zero — covers FR-005.
6. **Given** text with a known 2.80:1 pair, **when** contrast audit runs,
   **then** it reports text/background, measured ratio, required ratio,
   count, and sample — covers FR-004.

7. **Given** author or tag metadata containing quotes and markup, **when**
   a page renders, **then** the `<head>` output escapes it as inert text,
   and every remaining `RawHTML` use in source carries a justification
   comment — covers FR-007.

## Functional requirements

- **FR-001** `PageAudit` checks at least: one main landmark, one H1,
  heading order, link names, button names, image alt, SVG icon semantics,
  alt on non-images, inline event handlers, unique/non-empty ids, and `rel`
  containing `noopener` on new-tab links. It distinguishes page-only rules
  from component rules.
- **FR-002** Generator integration evaluates rendered pages before writing
  them. Findings are tracked against a committed baseline file of known
  findings: a finding's identity is its rule and page, the baseline stores
  counts per rule-and-page pair, element selectors and positions are
  reported for diagnosis but are not part of identity, and the resulting
  count-level masking of one-for-one defect swaps is an accepted property
  of count-level identity, not a flaw. The baseline may only shrink — entries
  are removed as specs 010, 011, and 016 fix the underlying defects — and
  regression findings that appear during the report-only phase are visible
  in every report and must be cleaned before activation. The audit operates
  in two phases. *Report-only phase:* while any finding remains, generation
  and CI report all findings without failing; this phase exists because
  template-inherited defects would otherwise make every new page impossible
  to publish. *Activated phase:* once a full audit of generated output is
  clean, the baseline file is empty and deleted, and blocking switches on
  in a single explicit step — from then on, any finding fails generation
  and CI, and every new page must be born clean, which is feasible because
  the templates no longer carry the defects. During the report-only phase
  the baseline is informational only: nothing tool-enforced prevents a
  count from growing, so the shrink-only discipline is review-enforced
  process, and activation is the first tool-enforced gate.
- **FR-003** `ClassAudit` extracts class names from HTML and exact class
  selectors from compiled CSS, handling CSS escapes and ignoring comments,
  strings, declaration values, and documented hook classes. Prefix matching
  is allowed only for explicitly allowed prefixes such as script hooks. A
  class whose only rule uses a pseudo-element (e.g.
  `.accordion-item::details-content`) counts as present.
- **FR-004** `ContrastAudit` resolves Tailwind text/background classes,
  inheritance, large text, dark variants, gradients, gradient text, hidden
  or disabled content, and unresolvable colours conservatively. It never
  substitutes an inherited colour for one it cannot resolve.
- **FR-005** CLI syntax is `swift run util audit [folder] [--verbose]
  [--contrast]`; default folder is the generator output. It fails closed
  when no HTML or no compiled stylesheet exists. Per ADR 0004 the audit
  implementation lives in UtilLib with a `util` subcommand as the operator
  and CI surface; site executables evaluate pages in-process before writing
  using the same implementation rather than growing their own subcommands.
- **FR-006** CI executes post-generation audit after Tailwind and all HTML
  post-processing and before upload/deploy. During the report-only phase CI
  surfaces findings without failing; after activation any structural or
  class finding fails the workflow. Contrast blocks only after spec 014
  migration is complete.
- **FR-007** Author/tag metadata rendered into `<head>` is escaped. Every
  remaining `RawHTML` use carries a justification comment or is removed.

## Measurable outcomes

- **SC-001** Audit of clean generated output completes in under 2 seconds
  locally and exits zero.
- **SC-002** Seeded fixtures for every blocking rule produce non-zero exit
  and at least one detailed finding each when evaluated against a clean
  (activated-semantics) baseline.
- **SC-003** Empty-directory and missing-stylesheet invocations both exit
  non-zero.
- **SC-004** Live CI logs show the audit after Tailwind/post-processing and
  before upload, and the activation step is visible in the workflow history
  as a single deliberate change.

## Edge cases

- HTML that cannot be parsed is reported, never silently skipped.
- Classes introduced only by runtime JavaScript are outside scope; copy.js
  uses an explicit allowlisted prefix if needed.
- CSS using native nesting, `@scope`, or `@starting-style` may require
  parser expansion; until supported, findings are documented rather than
  silently ignored.
- The audit cannot compute rendering, focus order, colour from stylesheet
  rules, images, opacity composites, hover states, or actual visibility.
- Axe remains necessary for rendered-browser checks.

## Non-goals

- External network crawling or runtime accessibility monitoring.
- Replacing axe-core, browser testing, or screen-reader testing.
- Fixing the underlying color palette (spec 014) or visitor-facing defects
  (specs 010 and 011).
- A general-purpose public audit product outside this repository.

## Independent verification

Run [plan.md](./plan.md)'s command matrix against clean and seeded fixture
trees. The contract is generated-output behavior and exit status, not the
Swift type names used internally.
