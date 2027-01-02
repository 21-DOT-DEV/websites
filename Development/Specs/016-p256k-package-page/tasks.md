# Tasks — 016 · P256K package page conversion

Ordered work for [the plan](./plan.md); requirements cited as `FR-NNN` /
`SC-NNN` from [spec.md](./spec.md); evidence and the app ledger in
[research.md](./research.md). The spec ships as ten pull requests, all
targeting `main` — merging deploys to production, so every maintainer gate
completes before the page-rewrite PR merges. PRs are independent unless a
group says otherwise; each captures its byte-comparison baseline when it
starts. PRs 1–4, 1b, and 2b all touch the page, generator, or homepage
files — expect textual overlap and rebase or stack as needed. Inside a
PR, commit order follows group order.

**Prototype reference:** the exploratory prototype is archived at tag
`prototype/p256k` and is never merged to `main`; the spec defines the
behavior and tasks use the tag as their starting point. If the tag is
missing locally: `git fetch origin tag prototype/p256k`. View a file:
`git show prototype/p256k:P256K/page.html`. Extract a model file: from an
empty folder outside the repo, run
`git -C <repo> show prototype/p256k:P256K/design-library-additions-proof/proof.patch | git apply --include='*/CalendarDate*'`,
then hand-port it to the target the task names. If the tag is ever gone,
reimplement from `spec.md`. T026 gates every task that cites the tag.
Never apply `proof.patch` wholesale.

## Prototype archive — prerequisite (no PR)

- [x] T026 [P] Agent builds and tags locally; maintainer reviews and pushes
  the `prototype/p256k` tag on a commit whose tree exposes the prototype at
  `P256K/` — the full
  `Development/One Shots/P256K/` contents including
  `design-library-additions.md` and `site-wide-search-review-handoff.md`;
  content originates from stash commit `30348955` (2026-12-06); the stash
  entries are retained until `git ls-remote --tags origin
  prototype/p256k` resolves · maintainer

**Checkpoint:** `git ls-remote --tags origin prototype/p256k` resolves and
`git show prototype/p256k:P256K/page.html` prints the prototype.

## Live-page claims fix — PR 1

- [x] T001 [P] Remove the Bitchat and Galaxoid Labs entries from
  `organizationsSection` and delete `BitchatPlaceholderIcon` and
  `GalaxoidLabsPlaceholderIcon` — Bitchat is excluded per its own docs
  (stopped using the package); Galaxoid Labs comes out unless the
  maintainer confirms usage evidence before merge — resolved
  2027-01-01: the maintainer retained Galaxoid Labs on the live page
  until PR 7 replaces the section (research.md), so only Bitchat was
  removed and `GalaxoidLabsPlaceholderIcon` stays. The remaining
  entries stay until the redesign replaces the section (FR-016) ·
  `Sources/21-dev/Pages/Packages/P256K.swift`,
  `Sources/DesignSystem/Icons/BitchatPlaceholderIcon.swift`,
  `Sources/DesignSystem/Icons/GalaxoidLabsPlaceholderIcon.swift`

**Checkpoint:** `nocorrect swift run 21-dev` regenerates with only the
retained entries; `grep -rn 'Bitchat' Sources/ Tests/` is empty
(Galaxoid Labs is retained per the maintainer decision recorded in
research.md); `swift test` green.

## Claims copy remediation — PR 1b

- [x] T027 [P] Claims copy fixes — apply the maintainer-approved wording
  below to the homepage and its `llms-full.txt` copy, leaving the P256K
  llms block to PR 2b. `Homepage.swift`: replace the three About strings
  and the featured-package description; drop "to ship faster" from the
  meta description. `SiteGenerator.swift` homepage block only: same three
  About strings and featured-package description (the About 1 replacement
  also fixes the "a organization" typo at line ~171). `PackagesListingPage.swift`:
  apply the same claims pass. Approved wording — About 1: "21.dev is an
  organization that builds open-source tools for Bitcoin developers. We
  publish Swift packages and libraries that make Bitcoin development more
  accessible across multiple platforms." About 2: "Our mission is to
  accelerate Bitcoin adoption by giving developers the tools they need to
  build and maintain Bitcoin applications, from cryptographic primitives to
  high-level APIs." About 3: "All of our work is open source and designed
  with developer experience as the top priority. We believe better tools
  lead to better applications, which benefits the entire Bitcoin
  ecosystem." Featured package: "Add secp256k1 to your Swift Bitcoin apps.
  P256K is a Swift package that wraps libsecp256k1." Also drop "scalable"
  from the swift-event description. If the T029 audit finds further
  violations while PR 1b is open, fix them here; otherwise they get a new
  small PR (FR-015) · `Sources/21-dev/Pages/Homepage.swift`,
  `Sources/21-dev/SiteGenerator.swift`,
  `Sources/21-dev/Pages/Packages/PackagesListingPage.swift`
- [x] T028 Banned-phrase regression test — render every page through
  `SiteRoutes.allPages`, parse each once with SwiftSoup, and fail on any
  FR-015 or FR-016 listed phrase case-insensitively across the page's
  plain-text pieces — visible text, every attribute value, and each
  decoded string in the page's structured data — with whitespace collapsed
  first: FR-015's six phrases matched as substrings, "seamless" on its
  own so "Seamlessly" is caught too, and FR-016's "trusted by" matched
  on whole words so "entrusted by" passes. Wrap only the P256K page's
  FR-015 check in `withKnownIssue` — it starts failing once PR 7 cleans
  the page, and PR 7 removes the wrapper; "trusted by" is enforced on
  every page including P256K. Approved exceptions name one page and one
  exact sentence, never a phrase site-wide — the sentence is deleted from
  a piece before matching, so a phrase passes only inside it, and an
  exception with no reason or matching nothing fails the suite. FR-015
  exceptions need owner approval and evidence in research.md, FR-016
  endorsement exceptions need the project owner's written approval there,
  and a neutral use needs only a short reason · `Tests/IntegrationTests/`
- [x] T029 Maintainer — approve or reject the FR-015 audit findings before
  PR 1b merges, recorded in research.md; the audit covers every page in
  `Sources/21-dev/Pages/` plus `Sources/21-dev/SiteGenerator.swift`
  (banned phrases replaced or individually justified as documented
  exceptions; install instructions and examples executed or otherwise
  verified) · maintainer, `research.md`

**Checkpoint:** no FR-015 or FR-016 listed phrase remains on non-P256K
pages or in the homepage llms copy; the regression test is green with
only the P256K known-issue; audit outcome recorded.

## Typed facts — PR 2

- [ ] T002 [P] `CalendarDate` in SchemaLib — date-only model hand-ported
  from `CalendarDate.swift` and `CalendarDateTests.swift` (new files in
  `proof.patch` at tag `prototype/p256k`); strict validation rejects
  malformed dates — spec 013's direction, no pass-through — plus tests ·
  `Sources/SchemaLib/`, `Tests/SchemaLibTests/`
- [ ] T003 `PackageFacts` + `FactsReview` (checked `CalendarDate` +
  version) and the `p256k` instance in SiteIdentity, hand-ported from
  `PackageFacts.swift` and `PackageFactsTests.swift` at the tag — fields
  cover FR-015's list (version, dependency lines, platforms, license,
  repository, documentation links including the docs link the patch
  lacked); `factsReviewed` starts `nil`; verify version, platforms,
  license, and minimum Swift against the current swift-secp256k1 release
  before setting values · `Sources/SiteIdentity/`,
  `Tests/SiteIdentityTests/`
- [ ] T004 Adopt the facts in the current P256K page and llms-full.txt —
  replace the `"0.25.1"` literals, platform list, license URL, and
  repo/docs URLs with facts references; generated output byte-identical
  to the pre-change baseline (FR-015, SC-008) ·
  `Sources/21-dev/Pages/Packages/P256K.swift`,
  `Sources/21-dev/SiteGenerator.swift`
- [ ] T005 [P] Schema fields the page will need, both byte-neutral at
  `nil`: optional `version` on `SoftwareSourceCodeSchema` emitting the
  `version` key — never `softwareVersion`, which schema.org does not
  define on this type (see the existing comment in `P256K.swift`) — and
  optional `lastReviewed` on `WebPageSchema` for the freshness claim;
  verify both property names against schema.org at implementation (FR-009,
  FR-010) · `Sources/SchemaLib/SoftwareSourceCodeSchema.swift`,
  `Sources/SchemaLib/WebPageSchema.swift`, `Tests/SchemaLibTests/`

**Checkpoint:** `swift build` + `swift test` green; `swift run 21-dev`
output is byte-identical to the baseline captured at slice start,
including `llms-full.txt`; no current-version literal remains outside the
facts definition.

## llms-full.txt FAQ single-sourcing — PR 2b

- [ ] T030 [P] Port `FAQItem.markdownAnswer(pageURL:)`,
  `Array<FAQItem>.markdown(pageURL:)`, and `FAQMarkdownTests` — new file
  `FAQMarkdownTests.swift` in `proof.patch` at the tag; read the
  `FAQModels.swift` and `SiteGenerator.swift` edits there for the proven
  shapes · `Sources/DesignSystem/`, `Tests/`
- [ ] T031 Replace the hand-typed P256K FAQ in `SiteGenerator.swift` with
  Markdown generated from `P256KPage.faqItems` — all 11 questions, no
  `includeInJSONLD` filter (JSON-LD keeps its current 8); move
  `llms-full.txt` generation into an internal string-returning function
  so tests can read it without writing files. Expected diff: the ZKP
  answer's raw URL becomes a Markdown link — surrounding words may shift
  to fit link syntax (the "the … guide" phrasing around "Migrating to
  P256K") — and three questions are added; anything else is a bug ·
  `Sources/21-dev/SiteGenerator.swift`
- [ ] T032 llms content tests — every `faqItems` question appears once and
  in order; no answer is empty (converters return empty on render
  failure); each Markdown answer with links reduced to their text equals
  `answer`; links are absolute. Extend the PR 1b banned-phrase suite to
  `llms-full.txt` via the new function — FR-015 phrases are a known
  issue until PR 7, FR-016 "trusted by" is enforced immediately ·
  `Tests/`
- [ ] T033 Record in spec 013 that the P256K part of its FR-003 is
  delivered by 016 PR 2b; general Markdown escaping, other pages' llms
  content, the duplicated homepage copy, and docs.21.dev's llms files
  remain spec 013 scope · `Development/Specs/013-content-facts-consistency/`

**Checkpoint:** `llms-full.txt` diff matches the expected change exactly;
content and phrase tests green (llms phrase check known-issue); spec 013
note landed.

## Breadcrumb trail — PR 3

- [ ] T006 [P] `BreadcrumbTrail` model, `Breadcrumb(trail:)` init, and
  `BreadcrumbListSchema(trail:baseURL:)` bridge in DesignSystem — new
  files `BreadcrumbTrail.swift`,
  `BreadcrumbListSchema+BreadcrumbTrail.swift`, and
  `BreadcrumbTrailTests.swift` in `proof.patch` at the tag — plus the
  patch's structured `Breadcrumb` body: `Navigation` holding an ordered
  `List`/`ListItem` with `aria-current="page"` on the last item, hidden
  entirely for trails under two items, `init(levels:label:)` retained,
  replacing `renderItems()`/`RawHTML` outright (the unescaped-interpolation
  concern disappears with it). Port the `Breadcrumb.swift` and
  `BreadcrumbTests.swift` edits too. The archived `BreadcrumbTrailTests`
  holds eleven tests — port all but the two relying on unlanded helpers
  (`PageAudit`, spec 012; `ContentWidth`, patch-introduced), noted as
  portable if those land first; adapt patch-only helpers to current APIs
  (`.ariaLabel` exists; `List`/`ListItem` are Slipstream). The bridge emits
  no `BreadcrumbList`
  for trails under two items (Google's minimum; spec 013's direction) ·
  `Sources/DesignSystem/Models/`,
  `Sources/DesignSystem/Components/Breadcrumb.swift`,
  `Tests/DesignSystemTests/`
- [ ] T007 Adopt the trail on the current P256K page's JSON-LD — replace
  the literal `BreadcrumbListSchema(items:)` with the trail-driven bridge;
  serialized JSON-LD byte-identical to baseline (FR-010) ·
  `Sources/21-dev/Pages/Packages/P256K.swift`

**Checkpoint:** page JSON-LD byte-identical; trail and bridge tests green;
`Breadcrumb(trail:)` renders the ordered list with `aria-current` and no
`RawHTML` remains in `Breadcrumb.swift`.

## Copyable code panels — PR 4

- [ ] T008 [P] Copyable-panel component(s) emitting the production
  contract — a `data-code-block` wrapper whose first `<code>` is the copy
  payload, a class-free `div hidden` around the `data-copy-button` control
  and `role="status"` region (the shape `CodeCopyTests` pins), prototype
  visuals throughout (reference `P256K/page.html`, `P256K/base.css`,
  `P256K/copy.js` at tag `prototype/p256k`): floating icon button,
  copy→check swap driven by `data-state`, manual-selection hints hidden
  via `:has([data-copy-button]:not([hidden]))`, status visible when the
  state is failed; page-context test through TestUtils (FR-005, FR-006) ·
  `Sources/DesignSystem/Components/`, `Tests/DesignSystemTests/`
- [ ] T009 [P] `copy.js` `data-state` — a `report(state, message)` helper
  sets `button.dataset.state`; `copied` auto-expires after ~2s, `failed`
  persists until the next attempt; both clipboard callbacks route through
  it; trim comments to stay inside the 2KB cap (draft ≈1,927B vs 1,965B
  today) · `Resources/21-dev/assets/copy.js`, contract tests
- [ ] T010 Adopt the panels on the current page's five copy surfaces so
  nothing lands dead — interim visuals follow the approved prototype
  direction and the whole page is replaced in PR 7 anyway;
  `CodeCopyTests` contract sweep updated for the new markup, button count
  stays 5 · `Sources/21-dev/Pages/Packages/P256K.swift`,
  `Sources/DesignSystem/`, `Tests/`

**Checkpoint:** contract tests green — controls hidden until the script
reveals them, payloads byte-exact, status region persistent, script under
the cap; JS-off output shows hints and zero buttons; `swift test` green.

## Point-addition explorer — PR 5

- [ ] T011 [P] Explorer component — structured Slipstream SVG
  (`SVG`/`SVGGroup`/`SVGPath`/`SVGCircle`/`SVGText`) with
  `AttributeModifier` carrying class/`pathLength`/`offset-path`/dash/ARIA
  hooks (no `RawHTML` — `AttributeModifier` expresses the markup; any gap
  found becomes a `Development/Handoffs/slipstream/` brief); four
  keyboard-selectable radio states with group name and checked semantics,
  matching captions, and reduced-motion finished states; geometry fixtures
  validated at full precision — residuals below 1e-9, captions rounded to
  two decimals, slope/intersection/reflection/infinity relations; geometry
  reference `P256K/page.html` at tag `prototype/p256k` (FR-004, FR-013,
  SC-007); page-context test · `Sources/21-dev/Pages/Packages/`,
  `Tests/`

**Checkpoint:** geometry tests green; all four states present in markup
with correct radio semantics, group naming, and CSS state hooks in a
page-context test — actual switching is covered by the browser matrix;
RawHTML audit clean for the component.

## Tabs, rail, app list, cards, disclosure, ripple — PR 6

- [ ] T012 [P] Radio tab groups — sliding indicator, panel fade-in,
  `:has()`/radio-driven state, group naming, instant under reduced motion;
  serves the code tabs and install tabs (prototype reference
  `P256K/page.html`, `P256K/base.css` at the tag) (FR-002, FR-008) ·
  `Sources/DesignSystem/Components/`
- [ ] T013 [P] Feature rail — scroll-driven draw progression behind
  `@supports`, fully-drawn fallback without it, suppressed under
  `prefers-reduced-motion` (FR-008 and the no-support edge case) ·
  `Sources/DesignSystem/Components/` or `Sources/DesignSystem/Foundations/`
- [ ] T014 [P] Apps ledger rows — app name + site link text rows with the
  row-tint fade on hover and keyboard focus (FR-016 presentation) ·
  `Sources/DesignSystem/Components/`
- [ ] T015 [P] API cards — lift (grow + shadow) on hover and
  `focus-visible`, no growth under reduced motion (FR-008) ·
  `Sources/DesignSystem/Components/`
- [ ] T034 [P] Accordion opening animation — extend the shared
  `Accordion` in place (P256K is its only consumer, so no other page
  changes; a sibling variant would leave it dead code): add class
  `accordion-item` to `<details>`, wrap the answer in
  `<div class="accordion-panel">` keeping padding on the inner div;
  CSS scoped to the class — `::details-content` grid-rows 0fr→1fr,
  `.accordion-panel { min-height: 0; overflow: hidden; }`, transition
  only inside `@media (prefers-reduced-motion: no-preference)` at 250ms
  `cubic-bezier(.16, 1, .3, 1)` with `content-visibility` `allow-discrete`;
  Safari closes instantly — accepted; no `interpolate-size` or JavaScript
  (the prototype's `@starting-style` method is rejected — it animates only
  the first open in Chrome and Firefox). Tests: classes and wrapper render
  in `AccordionTests`; a new `CSSCollectionTests` case renders a page
  containing the FAQ and asserts the generated `style.input.css` contains
  the `.accordion-item::details-content`,
  `.accordion-item[open]::details-content`, and `.accordion-panel` rules,
  the page HTML carries `accordion-item`/`accordion-panel` (without them
  Tailwind drops the rules), and the transition appears only inside the
  `prefers-reduced-motion: no-preference` block (FR-008) ·
  `Sources/DesignSystem/Components/Accordion.swift`,
  `Tests/DesignSystemTests/`, `Tests/IntegrationTests/CSSCollectionTests.swift`
- [ ] T035 [P] Press ripple — port the prototype's `.ripple` CSS as a
  small opt-in link component used only on the two "Read the P256K docs"
  buttons; not added to `CTAButtonView` (the homepage uses it). The
  component that supplies the CSS must contain the `Link`, not sit inside
  it, or Slipstream drops the CSS. Decoration only — keep the prototype's
  `active:translate-y-px` and the focus ring (FR-008) ·
  `Sources/DesignSystem/Components/`, `P256K/page.html` +
  `P256K/base.css` at tag `prototype/p256k`

**Checkpoint:** every component has a page-context test through TestUtils;
reduced-motion and no-scroll-driven fallbacks verified; `swift test`
green. On the PR's preview deployment before merge:
`curl -s <preview-url>/static/style.css | grep -o '::details-content' |
wc -l` returns 3 (not `grep -c` — the minified file is one line), and one
FAQ opens and closes twice in Chrome, Firefox and Safari with reduced
motion on and off (Safari's instant close is expected). This group splits
into two PRs if the diff runs well over ~300 lines.

## Page rewrite — PR 7

- [ ] T016 Rewrite `P256KPage` to the prototype's section order —
  breadcrumb trail, hero with the explorer inside it, code tabs, apps
  list, feature rail, install tabs with requirements (the CocoaPods tab
  stays with an upstream-retirement deprecation warning per the
  research.md audit), platforms and
  license, API cards, FAQ, closing call to action — keeping the
  prototype's alternating backgrounds (grey: code tabs, features, API
  cards; white: apps, install, FAQ; dark: closing). Visible breadcrumb
  trail with the same entries at every width (the prototype's parent-only
  mobile trail is rejected by the approved decision); hero with
  facts-driven copy panel and the version-gated freshness line in the
  Requirements panel ("Package facts checked ‹date›, for version ‹x›",
  rendered only when `factsReviewed.version` equals the current version);
  code tabs (ECDSA/Schnorr samples on copy panels, `.code-br` visual
  breaks on the SPM line); apps ledger — four entries under "Apps using
  swift-secp256k1" / "Each app lists the package as a dependency in its
  public source code." on `grid-cols-2 lg:grid-cols-4` (the prototype's
  three-column step would leave one app alone on a row) with
  `contain-intrinsic-size` re-measured for four entries; API cards with
  intro "The reference on docs.21.dev covers every type. Start with these
  three pages." (the prototype's "where most apps start" is an
  unevidenced usage claim — FR-015); policy-clean FAQ feeding JSON-LD
  from the same items; restyle `Accordion` to the prototype look —
  divider rows, plus icon rotating 45°, questions as `h3`, at least 4px
  of side padding inside `.accordion-panel` so focus rings aren't
  clipped, updating the `rotate(90deg)` assertion in `AccordionTests`;
  schemas derive from facts, trail, and FAQ items — `version` never
  `softwareVersion`, freshness via `lastReviewed` never `dateModified`.
  Rewriting `faqItems` also updates `llms-full.txt` via PR 2b. Prototype
  reference `P256K/page.html`, `P256K/base.css` at tag `prototype/p256k`
  (FR-001 through FR-016) · `Sources/21-dev/Pages/Packages/P256K.swift`,
  `Sources/DesignSystem/Components/Accordion.swift`
- [ ] T017 Page contract tests — landmarks, single H1, heading order
  including `h2` section order matching the prototype sequence, unique
  ids; radio states; exact copy payloads (hero SPM one physical
  line, Xcode URL, Podfile, ECDSA, Schnorr); freshness `datetime` equals
  visible date and is build-time independent (SC-009); JSON-LD matches
  visible breadcrumbs and the FAQ items included in structured data
  (SC-006); the P256K `llms-full.txt` block contains no FR-015 or FR-016
  listed banned phrase; mutating the facts fixture propagates with no
  independent
  current-version literal (SC-008); responsive overflow hooks (SC-001,
  SC-004) · `Tests/IntegrationTests/`
- [ ] T018 Update `CodeCopyTests` — pinned button count 5→6 and contract
  sweep for the new markup (FR-005, FR-006) · `Tests/`
- [ ] T019 [P] Maintainer — finalize the FR-016 ledger before content
  freeze: pinned-commit links for each entry's `project.pbxproj` and
  `Package.resolved` recorded in research.md, all four rechecked, Nos's
  continued activity confirmed, final list approved · `research.md`
- [ ] T020 [P] Maintainer — facts checklist: verify version, platforms,
  license, and links against upstream, then set `factsReviewed` to the
  verification `CalendarDate` + version with evidence recorded in
  research.md — or leave `nil` and the line never renders · maintainer
- [ ] T021 Maintainer — in PR 7 check the new P256K copy and that the
  install steps work; replace the prototype hero's "An efficient
  library" phrasing unless there is evidence for it. Also review
  "commonly used" in the "What is P256K?" and "What cryptographic
  operations does P256K support?" FAQ answers — reword it or record
  evidence; suggested wording for the first: "secp256k1, the elliptic
  curve Bitcoin uses for its signatures". Also review "Comprehensive
  documentation, tutorials, and API references" in the "Where can I
  find documentation and examples?" FAQ answer — an unevidenced
  evaluative claim carried over from the prototype; reword it or record
  evidence. If a later audit
  finds more FR-015 violations, the agent fixes them in PR 1b while it is
  open, otherwise in a new small PR — only P256K page copy goes in PR 7 ·
  maintainer
- [ ] T022 Maintainer — full verification on a preview before merge:
  320/375/768/1024/1440px × light/dark × reduced-motion on/off × JS
  on/off, keyboard-only pass, production CSP console-clean, VoiceOver +
  Safari and real paste checks; open and close the same FAQ at least
  twice in Chrome, Firefox, and Safari with reduced motion on and off;
  press the ripple buttons on a real iPhone and record whether the ripple
  shows (does not block merge); confirm the CSS for the tabs, rail, app
  rows, cards and ripple is present in the preview's `style.css` —
  Tailwind leaves those rules out until a page uses them, so they can only
  be checked once this PR's page uses the components; merging deploys, so
  defects block merge · maintainer

**Checkpoint:** all gates pass; the PR description justifies the size;
merge deploys the page.

## Orphan cleanup — PR 8

- [ ] T023 Delete `IconGallery`, the ten remaining org icons,
  `NostrTVPlaceholderIcon`, and `DamusIcon` if the grep confirms it unused
  — grep `Sources/` and `Tests/` for remaining uses first (none expected;
  none has tests); keep `ContentItem`; report any other component the
  rewrite orphaned rather than deleting it ·
  `Sources/DesignSystem/Components/IconGallery.swift`,
  `Sources/DesignSystem/Icons/`
- [ ] T024 Drop spec 015 Slice 5 (wordmark consolidation — its P256K
  consumer no longer exists) from 015's tasks.md and plan references;
  remove "## 4. Add to IconGallery" from the icon workflow ·
  `Development/Specs/015-designsystem-consolidation/`,
  `Development/Workflows/48-icon-creation-workflow.md`
- [ ] T025 Flip this spec to Implemented — tick tasks.md, reconcile
  plan.md's `## Tasks`, bump `updated` ·
  `Development/Specs/016-p256k-package-page/`

**Checkpoint:** `grep -rn 'IconGallery' Sources/ Tests/ Development/` finds
only historical spec text; `plans --check` and `vale` clean; spec status
Implemented.
