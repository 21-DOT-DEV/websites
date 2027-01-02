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
  a case-insensitive banned-phrase regression test over generated pages,
  extended to `llms-full.txt` in T032; the maintainer approves or rejects
  audit findings before PR 1b merges.
  The test enforces two spec-quoted lists: FR-015's six phrases (with
  "seamless" matched on its own) and FR-016's "trusted by" (whole-word,
  enforced on every page including P256K). Each page is parsed once with
  SwiftSoup and split into plain-text pieces — visible text, every
  attribute value, and each decoded string in the page's JSON-LD — so a
  phrase split by inline markup still matches while meta and structured
  data stay covered; script bodies and comments are not scanned. The
  lists quote the spec verbatim — adding a phrase later requires a spec
  edit first; everything else stays with the audit (T029, T021). Approved
  exceptions name one page and one exact sentence, never a phrase
  site-wide: the sentence is deleted from a piece before matching, so a
  phrase passes only inside it, and an exception with no reason or
  matching nothing fails the suite. FR-015 exceptions need owner approval
  and evidence recorded here, FR-016 endorsement exceptions need the
  project owner's written approval here, and a neutral use such as "not
  trusted by default" needs only a short reason.
- **App-evidence policy:** the ledger is drafted — four entries recorded
  below; pinned-commit evidence links and the pre-publication recheck are
  pending (tasks.md T019). The section presents text names under
  "Each app lists the package as a dependency in its public source code."
  Factual use requires first-party evidence; endorsement framing,
  testimonials, and non-placeholder logos would additionally require
  written owner approval — none are used. Placeholder icons are not
  shipped. The live page's Bitchat entry was removed in PR 1 (its own
  docs say it stopped using the package). **Maintainer decision
  (2027-01-01): Galaxoid Labs stays on the live page until PR 7
  replaces the section with the evidence-ledgered apps list** — T001's
  "unless the maintainer confirms usage evidence" condition resolved as
  retention; no first-party evidence is on record, so the FR-016 ledger
  below still excludes it.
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

## FR-015/FR-016 claims audit — PR 1b

Audit for T029, run 2027-01-01, covering every page in
`Sources/21-dev/Pages/` plus `Sources/21-dev/SiteGenerator.swift`.
Method: phrase scan over rendered `SiteRoutes.allPages` output (meta
descriptions and JSON-LD included), source review, and upstream
verification against `21-DOT-DEV/swift-secp256k1` tag `0.25.1` (the
latest tag). Both page code samples were compiled and executed against
that tag: ECDSA signs and verifies, but its `try!` is unnecessary because
the `Data` overload is non-throwing (compiler warning); Schnorr is clean.

### Fixed in PR 1b (T027)

- `Homepage.swift` and the `llms-full.txt` homepage block in
  `SiteGenerator.swift`: the three About paragraphs and the
  featured-package description replaced with the maintainer-approved
  wording; the meta description dropped "to ship faster". The
  SiteGenerator edit also fixes the "a organization" typo.
- `PackagesListingPage.swift`: "scalable" dropped from the swift-event
  description — the only violation on that page.

### Deferred to PR 2b (spec slicing)

- The hand-typed P256K FAQ inside `generateLlmsFullTxt` keeps its FR-015
  phrases until T031 single-sources it from `faqItems`; the phrase suite
  extends to `llms-full.txt` as a known issue until PR 7 (T032), with
  FR-016's "trusted by" enforced immediately.

### Deferred to PR 7 — P256K page rewrite (T016/T021)

- All FR-015 phrases on `P256K.swift`: hero "Seamlessly integrate…",
  "widely used" in two FAQ answers ("the widely used libsecp256k1
  library"; "a widely used cryptographic library"), "comprehensive test
  coverage", "seamless integration", "actively maintained and
  extensively tested", "heavily reviewed", "industry-standard
  practices", "Comprehensive API documentation", the "Comprehensive
  documentation, tutorials, and API references" FAQ answer (carried
  over from the prototype), and the unevidenced app descriptions in
  the organizations section (replaced wholesale by the FR-016 ledger
  anyway).
- CocoaPods install path: upstream retired CocoaPods distribution on
  2026-12-06 (swift-secp256k1 ADR 0010); `0.25.1` is the last version ever
  published to the registry and the podspec is deleted at HEAD. ADR 0010
  ends CocoaPods support absolutely at `0.25.1` — no future versions,
  including security fixes; consumers must migrate. It also schedules
  `pod trunk deprecate` for every published version after migration
  documentation merges, a write the upstream operator gate can reject;
  verified 2027-01-01 against the CDN podspec JSONs (0.20.0, 0.23.2,
  0.24.0, 0.25.0, 0.25.1) that no published spec currently carries a
  `deprecated`/`deprecation_message` marker. `P256K.xcframework.zip`
  remains the supported binary path alongside SPM. **Maintainer decision
  (2027-01-01): keep the CocoaPods tab with an upstream-retirement
  deprecation warning — apps that have not migrated to SPM still need
  it.** The warning must say distribution ended at `0.25.1` with no
  further updates or security fixes and point to SPM or the XCFramework;
  "deprecated" alone would understate ADR 0010. Lands with the PR 7
  install tabs; the prototype's CocoaPods tab needs the same warning.
- "commonly used" in the "What is P256K?" and "What cryptographic
  operations does P256K support?" FAQ answers — added to T021's review;
  suggested rewording for the first: "secp256k1, the elliptic curve
  Bitcoin uses for its signatures".
- The ECDSA sample's unnecessary `try!` — verified by compiling against
  tag `0.25.1`; warning-level, fixed with the PR 7 samples.
- Platform-support wording: the FAQ answer "is tested on iOS, macOS,
  watchOS, tvOS, and Linux" (`P256K.swift`, mirrored in the
  `llms-full.txt` P256K block in `SiteGenerator.swift`) overstates
  upstream CI at `0.25.1` — `swift test` genuinely runs on macOS
  (Bitrise, XCFramework consumer leg) and Linux (release `Dockerfile`),
  iOS tests run via Bitrise Tuist, while tvOS/watchOS/visionOS are
  compile-checked only (`apple-builds.yml` `xcodebuild build`,
  `build-for-testing` at release). `Package.swift` declares no
  `platforms:` parameter, so there is no manifest list to match; PR 7
  copy must reflect the workflow evidence (and note visionOS is built
  but unmentioned) or soften to what is verified.
- Performance and ease claims beyond the listed phrases: hero
  "Efficient SECP256K1 for Swift" (`P256K.swift`), the "utilize the
  efficiency" section heading, and the "simplicity and efficiency"
  feature card are unevidenced evaluative claims under the claims
  policy; T021 already flags the prototype hero's "An efficient
  library" — the rewrite must not carry either over without evidence.

### Verified clean

- Blog content (`hello-world.md`), all three 404 pages, `SiteChrome`
  header/footer, `SiteIdentity.orgDescription`, `Resources/21-dev/
  llms.txt`, and every non-P256K page after T027.
- Install facts: repository URL resolves, `0.25.1` is the latest tag,
  default package traits (`ecdh`, `musig`, `recovery`, `schnorrsig`)
  cover the listing page's ECDSA/Schnorr/ECDH/MuSig2 claims, the
  `swift-tools-version: 6.1` floor matches the Swift 6.1+ claim
  (`Package.swift` declares no `platforms:` parameter — platform
  wording is tracked in the PR 7 list above), Xcode and SPM steps are
  accurate, and both code samples compile and run.

### Exceptions

None approved — the test's exception list starts empty.

Note for PR 2: spec 013 FR-002's "SPM and CocoaPods lines" stays valid —
CocoaPods remains a frozen install path: it resolves `0.25.1` today but
upstream ships no further updates or security fixes there (ADR 0010), so
PR 7's tab must carry that warning plainly.

## Alternatives considered

- **Copy the prototype directly.** Rejected: it bypasses the Swift/Slipstream
  generation model, carries at least one invalid duplicate id, and would
  freeze hard-coded facts/dates.
- **Wait for all design-system specs.** Rejected: spec independence is a
  constitutional requirement. Shared implementations may be used when
  available, but output behavior defines this conversion.
- **No copy buttons at all.** Viable if the owner withdraws the exception;
  static selection remains required either way.
