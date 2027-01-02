# P256K evidence decomposition

Originally written Dec 2, 2026; decision outcomes reflect owner review on
Dec 5, 2026. This is the traceability record used to turn the exploratory evidence
archived at tag `prototype/p256k` — content rooted at `P256K/` at the tag,
originating from author-local `Development/One Shots/P256K/` files that were
deliberately uncommitted; the tag is never merged to `main` — into durable
specifications. It is not approval to implement the proof patch.

## Evidence inventory

- `page.html`, `base.css`, `copy.js`, `NOTES.md`: the second P256K page
  prototype, its CSS, its clipboard enhancement, and the author's digest.
  Treated as evidence, not as implementation source.
- `design-library-additions.md`: a Dec 1 digest of twenty compiled design
  library additions plus rows 21-23, reviews, measurements, and upstream
  notes. Treated as a secondary digest; important claims were checked against
  the raw patches, current source, results, `Package.resolved`, and pinned
  Slipstream source.
- `design-library-additions-proof/proof.patch`: 110 files, +5,040/-1,037,
  45 new files and 8 deleted files. Not applied.
- `steps/0001`-`0015`: the same proof as fifteen ordered patches. They
  separate the original eight-item snapshot, twelve expansion/fix steps, and
  review fixes; they do not isolate every per-item byte comparison.
- `scripts/`: source/HTML auditors, deterministic-output helpers, browser
  probes for axe, layout, keyboard, names, motion, copy, overflow, headers,
  resizing, colour swatches, and step/mutation harnesses. Browser evidence is
  Chromium-only.
- `results/`: baseline/proof axe summaries, browser probes, audit output,
  determinism, mutation checks, and step diffs. They support the counts cited
  in the specifications but are not a substitute for implementation-time
  verification.
- `site-wide-search-review-handoff.md`: a research brief with unanswered
  measurement questions. It is preserved as research, not converted into
  implementation work.

## Decision outcomes after owner review

Owner review on Dec 5, 2026 resolved six cross-cutting questions that were
open when the evidence was first decomposed:

- Copy enhancement: exactly one small shared copy script, constrained by
  spec 011's same-origin, CSP, no-inline-handler, no-framework, and
  no-runtime-dependency guards.
- P256K text: verified facts, instructions, and examples plus selective
  prototype wording; unsupported or evaluative claims are omitted or
  separately approved before publication.
- Color direction: Bitcoin orange is the identity accent and readable blue
  is the interaction role; exact shades remain measured implementation-time
  choices.
- Breadcrumbs: concise visible trails appear wherever breadcrumb structured
  data exists, with the same entries, order, destinations, and meaning across
  narrow and wide presentations.
- Narrow widths: 320 and 375 CSS pixels are both required regression widths.
- Content architecture: structured reusable facts plus composed prose;
  implementation proceeds after the specification merge independently of the
  upstream Slipstream handoffs.

A second review round the same day resolved the remaining owner decisions
after industry-practice research:

- Malformed blog dates: fail-fast. Invalid input fails generation with the
  source file and offending literal; nothing is normalized or passed
  through (spec 013 FR-001).
- P256K freshness date: a typed source-controlled facts-reviewed date, never
  wall-clock build time or repository commit time. It changes only on human
  verification of facts, platforms, instructions, or examples; without that
  review discipline the line is omitted (spec 016 FR-009).
- New-tab behavior: external links open in the current tab by default;
  externality alone never justifies `target="_blank"`. Documented exceptions
  carry `noopener` plus the same visible-and-audible advance warning;
  hidden-only announcement is rejected (spec 010 FR-010).
- Mobile gutter: the target end-state is 16px below the small breakpoint,
  24px up to large, 32px from large. The consolidation first preserves the
  observed 24px, the upstream `sm:` adoption must then be output-neutral,
  and the 16px move is a separate explicit visual slice (spec 015).
- Upstream `sm:` fix: approved in principle, sequenced strictly after the
  layout migration in an isolated dependency-pin update (spec 015 and the
  responsive-small-breakpoint handoff).
- P256K apps and claims: the apps/organizations section is omitted at
  initial publication unless a documented evidence ledger supports entries;
  factual use requires first-party evidence, endorsement framing and logos
  require written approval. Vague evaluative claims are omitted unless the
  owner approves claim and evidence (spec 016 FR-015, FR-016).
- Color values: the standard-Tailwind candidate matrix in spec 014's
  research (`blue-600`/`blue-400` interaction, `orange-500` identity) is the
  ratified implementation start, final only after measured browser evidence
  and visual review.

## Traceability matrix

Evidence quality key: **M** measured in the proof, **R** read in current or
pinned source, **I** inferred, **S** stale or not reproducible in isolation,
**U** unverifiable here.

| Candidate capability or change | Observable outcome and actor | Evidence | Owner decision | Ownership and coupling | Independent acceptance test | Artifact decision |
|---|---|---|---|---|---|---|
| Accessibility modifiers | Screen-reader and keyboard users receive correct names, roles, current state, and focus rings | M/R: 304 axe link-name hits; `accessibilityLabel` writes `alt` | None | DesignSystem interim; upstream typed API may replace | Rendered HTML uses `aria-*`, no `alt` on links, focus-visible rings | Spec 010 |
| Keyboard navigation menu | Mobile keyboard users can open and use navigation; current page exposed | M/R: checkbox `display:none`; menu tree/focus measured | None | DesignSystem; upstream style propagation affects implementation only | At 320/375px Tab reaches Menu, Enter opens, links reachable, no focus obscured | Spec 010 |
| Icon roles | Decorative SVGs hidden; meaningful icons named once | M/R: 63 unnamed SVGs | None | DesignSystem or upstream SVG design; migration needed | Every SVG is hidden or has one accessible name | Spec 010 |
| PageShell landmarks/skip link | Keyboard users bypass header; landmarks exist | M/R: no `<main>`/`<footer>`; skip target measured | None | DesignSystem `BasePage` and pages | First Tab shows skip link; Enter focuses main; one main landmark | Spec 010 |
| Reduced-motion rule | Visitors requesting reduced motion get instant state changes | M: 157/157 animated before; 0 after | None | DesignSystem `BasePage` contributes global CSS | Reduced-motion scan reports no >0.01ms transition/animation | Spec 010 |
| InlineText | Links in sentences are perceivable without colour and have no stray spaces | M/R: 0/6 underlined; 3 stray spaces | Resolved: links use the readable blue interactive role | DesignSystem while sentences live in Swift | Six links underlined; punctuation adjacent; unsafe schemes plain | Spec 010 |
| ExternalLink | Ordinary external links open in the current tab; rare justified new-tab exceptions use `rel` and warn all users | M/R: 65 without `rel`; hint tree-verified | Resolved: same-tab default, externality alone never justifies `_blank`; exceptions carry visible-and-audible warning | DesignSystem; upstream `rel` preferred | No undocumented `_blank`; every exception has `noopener` plus visible and audible warning | Spec 010 |
| Navigation focus and overflow repairs | Mobile visitors can reach all content without horizontal overflow | M: 2 pages overflow; repairs measured | None | DesignSystem small repairs coupled to chrome work | No page wider than viewport at 320/375/768px | Spec 010 |
| CopyButton progressive enhancement | Visitors can copy code when JS is available; no dead buttons otherwise | M/R: production CSP blocks inline handlers; proof copies under CSP | Resolved: one small shared copy script under strict guards | DesignSystem + page loading; no CSP change | With JS, clipboard exact; with JS off, no button and content selectable | Spec 011 |
| CodeBlock | Phone and keyboard users can read/scroll/copy complete valid code samples | M/R: clipped at 320px, invalid `<p>` in `<pre>`, substring highlighting | None | DesignSystem; depends on CopyButton behavior but spec testable as one outcome | 320/375px horizontal scrolling inside panel, keyboard reachable, exact plain text | Spec 011 |
| PageAudit | Maintainers get deterministic structural failures before output ships | M/R: 213 baseline findings; proof gate exits before write | None | UtilLib implementation behind the `util` CLI, evaluated in-process by site generators; upstream render hook optional | Seeded violation exits non-zero and writes no file; clean output passes | Spec 012 |
| ClassAudit | Maintainers learn when HTML uses class names absent from compiled CSS | M/R: 4 dead classes; audit 0.6s | None | `util` audit command run after Tailwind | Fixture dead class exits non-zero; real output zero | Spec 012 |
| ContrastAudit | Maintainers get build-time contrast reports without a browser | M: matches 8 axe pairs + dark pair + gradient caveat | Resolved direction; gate after measured token migration | `util` audit command; report first, gate after migration | Known fixture reports expected ratio; real output report generated | Spec 012 |
| ColorToken/Surface/ForegroundRole | Visitors receive WCAG-AA text contrast in both schemes; dark mode unblocked | M/R: 9 light pairs, 10 dark; 40 proposed pairs pass | Resolved: Bitcoin orange identity accent, blue interaction; ratified Tailwind candidate matrix (`blue-600`/`blue-400`, `orange-500` identity) starts implementation, final after browser evidence and visual review | DesignSystem tokens; independent of audit implementation but gate sequencing coupled | Every enumerated token pair >=4.5:1; migrated output axe contrast zero except documented exclusions | Spec 014 |
| CalendarDate | Maintainers get byte-stable dates independent of build machine | M/R: timestamp varies by zone/language; fixed in proof | Resolved: malformed dates fail generation with file and literal | SchemaLib model (split by spec 016); Slipstream locale fix remains upstream | UTC/LA/Kiritimati/German outputs byte-identical; Arabic gap documented | Spec 013 |
| PackageFacts | Maintainers update one version/platform fact source | M/R: version typed 4 times; byte-identical proof | None | Site model, not runtime fetch | One literal source; install strings and `llms` agree | Spec 013 |
| FAQ Markdown feed | `llms-full.txt` answers do not drift from visible/structured answers | M/R: 8 retyped answers; one edited | Resolved: one FAQ model feeds visible, JSON-LD, and llms output | Schema/model consumer chain | Visible FAQ, JSON-LD, and llms text derive from one list | Spec 013 (P256K portion delivered by spec 016 PR 2b) |
| BreadcrumbTrail model/bridge | One value feeds visible trail and structured data | M/R: 4 pages data-only; JSON unchanged when shown | Resolved: concise visible trail wherever structured data exists; same entries/order across widths | DesignSystem + pages; visible part coordinated with spec 010 shell | JSON-LD names/order match visible trail; invalid paths fail | Spec 013; visibility decision recorded |
| PageSection migration | Maintainers use one section/column primitive without visual drift | M/R: 10 copies; base `px-4` dead because `sm:` missing | Resolved: migration preserves observed 24px; approved 16px end-state lands as a separate explicit visual slice after upstream adoption | DesignSystem refactor; must precede upstream `sm:` fix | Output identical except approved SectionIntro movement; screenshot matrix | Plan-only spec 015 |
| Card migration | Six card implementations consolidated with unchanged output | M/R: byte equality after class sorting | None | DesignSystem refactor | Generated output identical after canonical class ordering | Plan-only spec 015 |
| TextStyle migration | Repeated size/weight pairs named without output change | M/R: 22/50 migrated byte-identical | Names for remaining unmatched pairs; stop for design review if more than three new styles | DesignSystem refactor | Migrated files byte-identical; remaining pairs explicit | Plan-only spec 015 |
| WordmarkIcon migration | Eight duplicate placeholder icon files become one with unchanged output | M/R: 328 lines to one parameterized implementation | Whether real logos are imminent | DesignSystem refactor | Generated output byte-identical | Plan-only spec 015 |
| PageSection upstream `sm:` ordering | Responsive breakpoint means what source says | R: pinned `Condition.swift` omits `sm` for `.small` | Resolved: approved in principle, adopted after migration in an isolated pin update that must be output-neutral; the 16px move is a separate downstream slice | Slipstream upstream; must follow gutter migration | `startingAt:.small` emits `sm:`; downstream visual snapshot unchanged after migration | Slipstream handoff |
| Locale-free numeric formatting | HTML numeric values stable in every locale | M/R: Arabic build changes viewport digit; pinned formatter has no locale | None | Slipstream only | Arabic/English builds produce ASCII numeric viewport/size values | Slipstream handoff |
| ARIA/rel/button semantics upstream | Slipstream emits correct semantic HTML primitives | R: exact pinned lines confirmed | Whether icon role belongs upstream is API design decision | Slipstream; reduces but does not eliminate websites migration | Upstream render oracle emits `aria-*`, `rel`, `type`; downstream wrappers shrink | Slipstream handoff |
| Renderer whitespace/serialization fidelity | Inline spacing and pre whitespace match authored content; class selectors survive | M/R: stray spaces; collapsed pre indentation; `&` escaped to `&amp;` | None | Slipstream rendering; byte-level breaking change needs isolated release | Golden upstream HTML oracle; downstream fresh byte baseline | Slipstream handoff |
| Style collection propagation | Component CSS survives links, buttons, environment | M/R: measured loss; pinned render/style path inspected | None | Slipstream; simplifies nav/color implementation | Component CSS collected in all three hosts | Slipstream handoff |
| Custom Color values | Code-panel hex colors become tokens | R/I: pinned palette fixed; evidence not enough for need | API shape upstream | Slipstream optional; not blocking any accepted spec | Not required for current increments | Deferred; no artifact |
| Render-before-write hook | Audit can inspect once-rendered pages efficiently | R/I: half-day inference | API shape upstream | Slipstream optional optimization | Audit correctness does not depend on it | Deferred; no artifact |
| P256K redesigned package page | Visitors get a clearer static-first package page with explorer, install paths, FAQ, docs routes | M/R/U: prototype reviewed in Chromium; content partly rewritten; duplicate `id` in prototype | Resolved: facts/copy architecture, breadcrumbs, facts-reviewed date, app-evidence ledger policy, and claims policy; visual design and per-entry evidence review remain | 21.dev page; must not depend on incomplete specs; can use/shape reusable parts as needed | Black-box generated-page tests and browser matrix in spec 016 | Full spec 016 |
| Site-wide search and AI-answer review | Owner gets measured answers and ranked recommendations | U/R: questions only; several time-sensitive claims | Cloudflare dashboard check; comparison-page decision | Research ownership outside implementation specs | Eight questions answered with dated measurements or explicit blockage | Research brief only |
| Markdown blocks row 22 | Future blog code/images/tables render correctly | R: missing renderer cases; no current post affected | None yet | 21-dev renderer/DesignSystem later | No present user-visible defect | Deferred; no artifact |
| VerifiedSample row 23 | Code samples compile/run in tests | R/I: requires dependency and constitutional review | New dependency approval | Future design-system feature | Not justified by current evidence | Rejected for now |
| Email reversal removal | Screen readers receive readable email text | M/R: visible text reversed; href plaintext defeats protection | Owner privacy/spam trade-off | Site footer content decision | Not enough owner direction | Open decision; no spec |
| SectionIntro headings | Section titles join heading outline | M/R: titles are paragraphs | None | Small repair within spec 010 acceptance | Correct heading order/no skipped levels | Spec 010 repair |
| BasePage raw meta escaping | Hostile author/tag values cannot break head HTML | R: unescaped `RawHTML` | None | DesignSystem hardening repair | Injection fixture escaped; RawHTML audit documents remaining uses | Spec 012 hardening scope |
| Site-specific icon relocation | DesignSystem stays site-agnostic | R: sponsor/user logos in shared icons | Ownership policy confirmation | DesignSystem/site refactor | No behavior change; not urgent | Deferred to consolidation implementation discretion |

## Contradictions reconciled

1. `NOTES.md` says "eight full specifications" because it describes the first
   design-library iteration. `design-library-additions.md` supersedes that
   digest with twenty built additions plus rows 21-23. These specifications
   use the twenty-addition evidence but do not adopt a one-spec-per-row
   decomposition.
2. `copy.js` and `NOTES.md` propose `Resources/21-dev/static/copy.js`; the
   proof uses `Resources/21-dev/assets/copy.js` because `SiteGenerator` excludes
   `static` from resource copying. The durable requirement is `assets/` or
   another directory that is verifiably copied, never `static/` under the
   current pipeline.
3. The constitutional baseline is static-first/zero-JS. Copy buttons are a
   deliberate progressive-enhancement exception. The initial prototype
   recorded owner approval on Nov 30, 2026, and owner review on Dec 5
   confirmed exactly one small shared script. The exception remains narrow:
   no copy button exists without JavaScript, all content remains selectable,
   and spec 011 forbids CSP weakening, inline handlers, third-party origins,
   frameworks, and runtime dependencies.
4. The upstream `sm:` prefix is genuinely missing and is a one-line upstream
   bug. Fixing it today would alter the existing mobile gutter from the
   observed 24px to 16px because current source chains `px-4` with an
   unprefixed `px-6`. Owner review approved the 16px compact end-state but
   staged it: `PageSection` first encodes the observed 24px, the upstream
   fix is then adopted in an isolated pin update that must be
   output-neutral, and the move to `px-4 sm:px-6 lg:px-8` is a separate
   explicit visual slice — never a side effect of the refactor or the pin.
5. Brand orange/contrast was owner-controlled. Evidence shows white on
   `orange-500` is 2.80:1 and `orange-500` text on white is 2.80:1, both
   below AA. Owner review resolved the direction: Bitcoin orange remains an
   identity accent while readable blue carries interaction. The standard-
   Tailwind candidate matrix in spec 014's research is the ratified
   implementation start; values are final only after measured browser
   evidence and visual review.
6. Visible breadcrumbs were owner-controlled. The proof shows they can
   match structured data byte-for-byte. Owner review approved concise visible
   trails wherever breadcrumb structured data exists, with identical entries,
   order, destinations, and meaning across narrow and wide presentations.
   Search ranking or AI-citation improvement remains a non-goal.
7. New-tab behavior was owner-controlled. Owner review resolved it as a
   root-cause fix rather than an announcement choice: ordinary external
   links open in the current tab, externality alone never justifies
   `target="_blank"`, and any documented workflow exception carries
   `noopener` plus the same advance warning to sighted users and assistive
   technology. Hidden-only announcement is rejected as the site policy;
   `rel` containing `noopener` remains mandatory on every surviving
   exception.

## Verification gaps not hidden

- Browser evidence is headless Chromium only. Safari and Firefox behavior,
  including `<details>` marker rendering, focus targeting, radio/label
  behavior, and scroll-driven animations, is unverified.
- No screen-reader pass exists. "Tree-verified" means Chromium's computed
  accessibility tree, not VoiceOver/NVDA/JAWS speech.
- axe-core was not run for the P256K prototype iteration in `page.html`; the
  prototype notes say so. axe evidence applies to the design-library proof,
  not the redesigned prototype.
- Several proof byte comparisons cannot be rerun per item because steps share
  commits; only total or separately stepped comparisons are reproducible.
- The live-site CSP/copy evidence was measured Dec 1, 2026 and should be
  re-verified before implementation.
- Search/AI claims in the handoff are time-sensitive research leads, not
  measurements of 21.dev.
- The prototype has a duplicate `id="installation"` in `page.html`; the
  conversion spec forbids reproducing it.
- The proof's `.never` navigation layout is unfinished and is excluded.
- No evidence measures real visitors, search ranking movement, Safari,
  Firefox, 200% zoom, text-spacing overrides, or actual screen-reader speech.

## Decomposition alternatives evaluated

| Alternative | Result |
|---|---|
| One large design-system spec | Rejected. It mixes unrelated owner decisions, refactors, visitor behavior, maintainer gates, deterministic output, and upstream ownership; not independently testable. |
| One spec per component/addition | Rejected. Twenty-plus shallow artifacts would duplicate shared evidence and confuse implementation convenience with behavioral boundaries. |
| Original three-way split | Rejected as assumed input. It does not separate behavior-preserving migration, deterministic/data consistency, upstream ownership, or the P256K page cleanly enough. |
| Coherent capability clusters | Accepted. Boundaries follow independently observable visitor, maintainer, data, migration, page, or upstream outcomes. |

## Resulting boundary

Seven website feature artifacts are the minimum sufficient set:

1. **010 accessible site chrome** — one visitor-operability outcome.
2. **011 accessible code/copy** — one code-consumption outcome kept separate
   because progressive enhancement, clipboard behavior, reflow, and exact
   sample text form a distinct deployable increment.
3. **012 generated-output audits** — one maintainer-facing gate outcome.
4. **013 content facts consistency** — one deterministic-output and
   visible/structured-data consistency outcome.
5. **014 color contrast tokens** — one palette/accessibility outcome that
   blocks dark mode and carries measured brand/token trade-offs.
6. **015 behavior-preserving consolidation** — one maintainer refactoring
   migration with output-equivalence as its contract; no `spec.md` under an
   explicit owner-approved constitutional deviation recorded in the plan,
   because behavior is preserved except for two itemized owner-approved
   visual changes — the SectionIntro wide-screen narrowing intrinsic to the
   layout migration and the compact-gutter slice sequenced as the final
   isolated visual step rather than a side effect of refactoring.
7. **016 P256K package page** — one black-box page conversion outcome.

Upstream Slipstream work is outside the websites specs and is split into five
independently reviewable handoff briefs. The search/AI review remains a
research brief. Rows 22 and 23, custom colors, render hooks, and the email
reversal receive no implementation artifact.
