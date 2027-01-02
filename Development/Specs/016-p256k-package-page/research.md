# Research — 016 · P256K package page conversion

Evidence and approved direction for [the plan](./plan.md); requirements in
[spec.md](./spec.md).

## Evidence used

The prototype is archived at tag `prototype/p256k` — content rooted at
`P256K/` at the tag, originating from stash commit `30348955` (2026-12-06);
the tag's commit hash `aff1c36b7378fe2d1052e56634240a51815f2a05` was
recorded when the maintainer pushed it, and the stash entries are retained
until the tag resolves on origin. The tag
is never merged to `main`; the spec defines the behavior and tasks use the
tag as their starting point. It was reviewed at 360, 640,
768, and 1280px by its author. It reports contrast passes, one-line copy
behavior in Chromium, script-off fallback, reduced-motion behavior, and a
curve geometry check with residuals below 1e-9. Those are useful design
measurements but not production proof: the run was Chromium-centered, no
screen reader was used, and axe-core was not run for this prototype
iteration.

The prototype's `page.html` itself contains a duplicate `id="installation"`,
so it must not be copied as-is. The copy-script question is resolved: specs
011/017 landed `Resources/21-dev/assets/copy.js` — content-hashed, deferred,
and driven by the `data-code-block`/`data-copy-button`/`role="status"`
contract. The prototype's separate `copy.js` proposal is superseded; this
feature extends the shared script with one `data-state` attribute only.

The design-library proof separately verifies copy buttons under the
production CSP, exact copy/status behavior, keyboard scrolling in code
panels, reduced-motion suppression, breadcrumb/structured-data equality, and
browser layout behavior. That evidence also is Chromium-only.

## Approved decisions

- **Text baseline:** verified package and production facts are authoritative.
  Prototype wording may be used selectively when it improves clarity without
  adding unsupported claims. Instructions and examples must be executed or
  otherwise verified before publication.
- **Breadcrumbs:** a concise visible trail ships wherever breadcrumb
  structured data exists. Narrow and wide presentations use the same entries,
  order, destinations, and meaning.
- **Narrow viewports:** both 320px and 375px are required regression widths;
  320px is the accessibility floor and 375px is a known-failure device-width
  sample.
- **Copy enhancement:** exactly one small shared same-site deferred copy
  script is approved under the existing CSP — landed as
  `Resources/21-dev/assets/copy.js` via specs 011/017. This feature extends
  it with a single `data-state` attribute on the button (`copied` expires
  after ~2s, `failed` persists until the next attempt); no ready-flag and
  no second script. Panels emit `data-code-block` around the first `<code>`
  payload plus a class-free `div hidden` holding the `data-copy-button`
  control and `role="status"` region; manual-selection hints hide via
  `:has([data-copy-button]:not([hidden]))`; the status region is
  screen-reader-only except when the state is failed; hints appear on all
  six panels; `.code-br` visual breaks stay out of the copied text
  (FR-005, FR-006).
- **Content architecture and timing:** reusable facts live in one typed
  source split by consumer — `PackageFacts`/`FactsReview` in SiteIdentity,
  `CalendarDate` in SchemaLib, `BreadcrumbTrail` in DesignSystem — while
  explanatory prose remains in page composition; spec 013 reuses the same
  models site-wide. The P256K part of `llms-full.txt`'s FAQ is
  single-sourced from the same `faqItems` in PR 2b — all 11 questions,
  while JSON-LD keeps its 8 — and spec 013 keeps the site-wide parts.
  Implementation proceeds in ten follow-up pull
  requests ([tasks.md](./tasks.md)); upstream Slipstream handoffs are
  complementary, not blocking.
- **Facts-reviewed date:** `PackageFacts.factsReviewed` is an optional
  `FactsReview` holding a `CalendarDate` plus the version checked. The
  Requirements-panel line — "Package facts checked ‹date›, for version
  ‹x›" — renders only when the reviewed version equals the current version,
  so a version bump hides it rather than letting it lie; it starts `nil`
  and the maintainer sets it only after the verification checklist, with
  evidence recorded here. The date is a human-verification claim, never
  wall-clock build time or repository commit time (FR-009, SC-009).
- **Claims policy:** objective claims must be concrete, verifiable, and
  scoped. Vague evaluative phrases such as "actively maintained",
  "extensively tested", "comprehensive test coverage", "seamless
  integration", "heavily reviewed", or "widely used" are omitted unless the
  owner approves both the claim and its documented evidence. Remediation
  of existing violations ships as PR 1b — maintainer-approved wording plus
  a case-insensitive banned-phrase regression test over generated pages
  and `llms-full.txt`; the maintainer approves or rejects audit findings
  before PR 1b merges.
- **App-evidence policy:** the ledger is drafted — four entries recorded
  below; pinned-commit evidence links and the pre-publication recheck are
  pending (tasks.md T019). The section presents text names under
  "Each app lists the package as a dependency in its public source code."
  Factual use requires first-party evidence; endorsement framing,
  testimonials, and non-placeholder logos would additionally require
  written owner approval — none are used. Placeholder icons are not
  shipped. The live page's Bitchat and Galaxoid Labs entries are removed in
  PR 1 (Bitchat's own docs say it stopped using the package; Galaxoid has
  no evidence).
- **Prototype fidelity:** the approved prototype is reproduced in full —
  every motion FR-008 names ships, in the prototype's section order with
  its alternating section backgrounds; the apps grid uses four columns
  for the four shipped entries (the prototype's three-column step would
  strand one) — built as reusable DesignSystem
  components following the Accordion/FAQ/Tabs pattern; existing components
  are not migrated, except `Accordion`, which is extended in place because
  the P256K page is its only consumer and a sibling variant would leave it
  dead code. The prototype's `@starting-style` open animation is rejected —
  it animates only the first open in Chrome and Firefox — so the
  `::details-content` grid-rows transition inside
  `prefers-reduced-motion: no-preference` is used instead. The
  point-addition explorer is the one page-specific
  piece and renders as structured Slipstream SVG with `AttributeModifier`
  hooks — no `RawHTML` precedent; any Slipstream gap found is written up as
  a `Development/Handoffs/slipstream/` brief.
- **Breadcrumb trail:** the visible trail ships the same entries, order,
  destinations, and meaning at every width — the prototype's parent-only
  mobile presentation is rejected; `BreadcrumbList` structured data emits
  nothing for trails under two items.

## Remaining publication decisions and evidence gaps

- Spec 010 owns the cross-site tab policy: external links open in the
  current tab by default, and any documented exception carries a visible
  and audible warning. This page must apply that policy to its external
  links.
- The app ledger's pinned-commit evidence links (`project.pbxproj` +
  `Package.resolved` per repo) and the pre-publication recheck are still
  open — tasks.md T019; Nos's repo was last updated July 2025, so its
  continued activity is reconfirmed there.
- Individual security, performance, popularity, production-readiness, or
  social-proof claims require owner review against the claims policy before
  public release, but that editorial gate does not block structural
  implementation.

## App evidence ledger

FR-016 ledger for the apps section shipping in v1. Entries were checked on
2027-01-01 against each project's public source; pinned-commit links to the
evidence files and the pre-publication recheck land before content freeze
(tasks.md T019). The section heading is "Apps using swift-secp256k1" and
the intro is "Each app lists the package as a dependency in its public
source code." — precise publicly-documented-use language, no descriptions,
no logos.

| Display name | Destination | Package version observed | Evidence | Evidence type | Checked |
|---|---|---|---|---|---|
| Fully Noded | https://fullynoded.app | 0.23.2 | `Fonta1n3/FullyNoded` — `project.pbxproj` + `Package.resolved` at pinned commit (pending) | first-party dependency manifest | 2027-01-01 |
| Bitkit (by Synonym) | https://synonym.to | 0.25.1 | `synonymdev/bitkit-ios` — same files at pinned commit (pending) | first-party dependency manifest | 2027-01-01 |
| Nos | https://nos.social | 0.17.0 | `planetary-social/nos` — same files at pinned commit (pending); repo last updated 2025-07, activity reconfirmed at recheck | first-party dependency manifest | 2027-01-01 |
| Nostur | https://nostur.com | 0.12.2 | `nostur-com/nostur-ios-public` — same files at pinned commit (pending) | first-party dependency manifest | 2027-01-01 |

Excluded from v1: Bittr, Damus, Gordian Seed Tool, and Olas use a fork or
copy rather than the official repo; Macadamia and Primal only list the
package in a lockfile; Galaxoid Labs has no evidence; Bitchat's own docs
say it stopped using the package. Display names, destinations, and versions
above are verified facts, not endorsement.

## Alternatives considered

- **Copy the prototype directly.** Rejected: it bypasses the Swift/Slipstream
  generation model, carries at least one invalid duplicate id, and would
  freeze hard-coded facts/dates.
- **Wait for all design-system specs.** Rejected: spec independence is a
  constitutional requirement. Shared implementations may be used when
  available, but output behavior defines this conversion.
- **No copy buttons at all.** Viable if the owner withdraws the exception;
  static selection remains required either way.
