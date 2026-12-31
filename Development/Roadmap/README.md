# Product Roadmap

**Version:** v1.5.3\
**Last Updated:** 2026-12-31

## Vision & Goals

**Vision**: Transform 21.dev's static site infrastructure into a best-in-class developer platform with exceptional discoverability, performance, and user experience across all devices and subdomains.

**Target Users**:
- Bitcoin/Swift developers discovering tools and documentation
- Search engine crawlers indexing technical content
- Mobile users accessing documentation on-the-go
- AI/LLM systems consuming structured documentation

**Top 3 Outcomes**:
1. **Improved Search Visibility** - Automated sitemap submission and proper indexing across all subdomains increases organic discovery by 50%+
2. **Mobile-First Experience** - Responsive design and accessibility fixes reduce mobile bounce rate by 30%+
3. **Performance Excellence** - Optimized caching and delivery achieves 95+ Lighthouse/PageSpeed scores and key-page improvements against the recorded baseline

---

## Release Plan

### Phases Overview

This roadmap is now split into a **slim index** (this file) and detailed per-phase documents in this directory. Treat this file as the navigation table of contents; all feature descriptions, metrics, and sequencing live in the phase files referenced below.

| Phase | Name / Goal                                | Priority          | Status       | Phase File Path                                                                 |
|-------|--------------------------------------------|-------------------|-------------|-------------------------------------------------------------------------------|
| 1     | Foundation & Discoverability               | High              | Completed   | `phase-1-foundation-discoverability.md`              |
| 2     | Utilities Library Refactoring              | High              | Completed   | `phase-2-utilities-library-refactoring.md`           |
| 3     | Performance & Delivery Optimization        | Medium-High       | In Progress | `phase-3-performance-delivery-optimization.md`       |
| 4     | DesignSystem Foundation & Refactoring      | Medium            | Not Started | `phase-4-designsystem-foundation-refactoring.md`     |
| 5     | Content & Accessibility                    | Medium            | Not Started | `phase-5-content-accessibility.md`                   |
| 6     | Dark Mode & Theme Support                  | Medium            | Not Started | `phase-6-dark-mode-and-theming.md`                   |
| 7     | Advanced Features & Analytics              | Medium            | Not Started | `phase-7-advanced-features-and-analytics.md`         |
| 8     | Advanced DesignSystem & Community          | Low / Future      | Not Started | `phase-8-advanced-designsystem-and-community.md`     |
| 9     | Swift WASM Demos                           | Medium-High       | Not Started | `phase-9-swift-wasm-demos.md`                        |

Detailed feature descriptions, metrics, and sequencing for each phase now live in the corresponding phase files.

## Priority Tiers (authoritative ordering)

Phase numbers are **stable identifiers, not ordering** — files are never
renumbered (the same convention ADRs, RFCs, and `Specs/NNN` folders follow;
`phase:` values in spec frontmatter point at them). Priority ordering lives
here; phase files keep only local dependency notes. Stated product priorities,
in order: **(1) SEO/GEO
(generative-engine optimization — being citable in AI answers) and
AI-crawler optimization, (2) high performance on any device with minimal
overhead, (3) private-by-design server-side analytics, (4) Swift WASM demos,
(5) the DesignSystem.**

Confidence is placement confidence: **High** means direct downstream/code
evidence, **Medium** means codebase or spec verification with implementation
shape still unscoped, and **Low** is a `needs-research` demand signal rather
than a commitment.

| Tier | Work item (ordered within tier) | Confidence | Evidence / dependency check |
|---|---|---|---|
| **Now 1** | `Specs/013` — deterministic content facts and structured-data consistency | High | Explicitly independent in `Specs/013-content-facts-consistency/spec.md` (“No other feature spec must land first”); measured duplication/drift is mapped in `Research/p256k-design-library-decomposition.md` (CalendarDate, PackageFacts, FAQ feed, BreadcrumbTrail rows). |
| **Now 2** | `Specs/011` — accessible code samples and copy progression | High | Explicitly independent in `Specs/011-accessible-code-copy/spec.md`; its shared implementation is the reusable input `Specs/016` may consume, but 016 is not blocked by it. |
| **Now 3** | `Specs/016` — P256K package-page structural conversion | High | Explicitly independent in `Specs/016-p256k-package-page/spec.md`; 011/013 are reuse/consolidation inputs, not prerequisites. Editorial, evidence-ledger, VoiceOver, and paste gates are maintainer items below, not agent blockers. |
| **Now 4** | `Specs/012` — generated-output audit, **report-only implementation only** | High | Tooling is explicitly independent in `Specs/012-generated-output-audits/spec.md`; blocking activation is not part of this Now item because it requires zero findings after 011+016. |
| **Now 5** | `Specs/017` — content-hashed asset filenames (`assets/` pilot on `copy.js`) | Medium | `Resources/21-dev/_headers.prod` marks `/static/*`, `/assets/*`, and `/images/*` as “daily caching until filenames are hashed”; the spec fingerprints `assets/` only — `style.css`, `images/`, and `svg/` stay out of scope pending Slipstream ordering and the ADR 0003 relative-stylesheet reconciliation. |
| **Now 6** | AI/GEO readiness verification | Medium | `util agent-directive audit` is already registered in `Sources/util/Util.swift` and run by `generate-docc.yml`; Phase 3 F11 defines the remaining verification extension. Cloudflare AI Crawl Control review is maintainer-gated. |
| **Now 7** | Performance budgets (`util build verify` scope) | Medium | The input dependency is satisfied: the first live baseline is recorded in `Specs/009-cwv-baseline/baseline.json` (Implemented), and `Specs/009-cwv-baseline/plan.md` makes those artifacts the input to the follow-on budget file. Requires a new spec before implementation. |
| **Next 1** | `Specs/014` — color tokens and contrast remediation | High | Explicitly independent in `Specs/014-color-contrast-tokens/spec.md`; hard downstream edge: 012’s contrast gate activates only after this migration. Maintainer visual approval is a gate, not an implementation blocker. |
| **Next 2** | `Specs/015` — behavior-preserving DesignSystem consolidation | Medium | `Specs/015-designsystem-consolidation/tasks.md` says no slice depends on incomplete feature specs; downstream demand is narrow (upstream `sm:` ordering and maintainability), so it follows the user-facing specs. |
| **Next 3** | Core Web Vitals optimization | Medium | Contingent on budget thresholds derived from the recorded 009 baseline; the evidence-first measurement prerequisite in `Specs/009-cwv-baseline/plan.md` is satisfied — what remains is the budget file (Now 7). |
| **Next 4** | Privacy policy and legal pages | Medium | Phase 7 F2 must precede edge analytics because the policy must describe edge collection; content is maintainer/editorial-gated. |
| **Next 5** | Server-side edge analytics | Medium | Phase 7 F1 depends on the privacy policy and Cloudflare dashboard access; no client beacon is permitted by the rescoped design. |
| **Next 6** | WASM demo build pipeline | Medium | Phase 9 F1 is independent but needs a spec for the scoped toolchain exception, artifact layout, CI pinning, and CSP shape. |
| **Next 7** | P256K in-browser WASM demo | Medium | Phase 9 F2 depends on the pipeline ordered immediately before it. |
| **Next 8** | 103 Early Hints | Medium | The `Link` header infrastructure already exists in `Resources/21-dev/_headers.prod`, but it has no preload/preconnect relations; add the appropriate resource hints, then enable and verify Early Hints in the Cloudflare dashboard (maintainer-gated). |
| **Next 9** | `util links check --external` scheduled scan | Medium | Extends the shipped internal checker; `backlog.md` records the bot-handling requirements and the never-required-check constraint. |
| **Next 10** | FR/SC citation checks in `Development/Tools` | Medium | The checker package and advisory workflow exist; `backlog.md` identifies the missing cross-reference validation. |
| **Next 11** | actionlint workflow validation | Medium | Independent infrastructure improvement in Phase 7 F7; low effort, but below user-facing evidence work. |
| **Next 12** | `development-docs.yml` required-check wrapper | Medium | The advisory workflow is green and wired; `.github/workflows/development-docs.yml` itself documents the always-running wrapper prerequisite. Maintainer branch-protection change follows. |
| **Next 13** | 21.dev Pagefind search | Low | Residual demand is real but small after the DocC-search descope in Phase 5 F3; CSP/WASM interaction needs a spec. |
| **Next 14** | Mobile-usability audit | Low | Phase 5 F4 records that the original premise is unverified because the responsive hamburger menu already shipped; first step is a Search Console reading, not implementation. |
| **Next 15** | Uptime and client-error monitoring | Low | Useful operations visibility, but external-service selection and privacy review are unscoped; below the stated product priorities. |
| **Later** | Full token system and layout library beyond 014/015 | Medium | Phase 4 remains the DesignSystem foundation track; the broader token/layout system is intentionally behind the evidence-backed slices. |
| **Later** | Dark mode | Medium | Phase 6 is blocked on color tokens; 014 creates values but does not enable the global switch. |
| **Later** | Full accessibility audit + axe CI | Medium | The deterministic audit and structural remediation specs come first; browser axe and manual screen-reader expansion remain complementary, not replacements. |
| **Later** | RSS feed | Low | Independent content feature in Phase 5 F1; useful but below current SEO/GEO and performance evidence work. |
| **Later** | Changelog and release notes | Low | Independent content feature in Phase 5 F5; no blocking dependency. |
| **Later** | Blog tags and filtering | Low | Blog corpus is still too small for this to outrank infrastructure and flagship-content work. |
| **Later** | Documentation versioning | Low | Phase 7 F3 remains contingent on multiple major versions. |
| **Later** | Internationalization foundation | Low | English-only product at present; no demonstrated demand. |
| **Later** | Sitemap index generation | Low | Per-subdomain sitemaps already ship; marginal at current scale. |
| **Later** | Social proof metrics | Low | Phase 3 F10 depends on evidence quality and editorial claims discipline; below trust-critical correctness work. |
| **Later** | Phase 8 components and community features | Low | Contributor/community demand gates these features; token and DesignSystem maturity are incomplete. |
| **Later** | Plausible contingent fallback | Low | Kept only as the recorded fallback if edge analytics cannot answer a concrete measurement need; not active work. |

**Tier rules:** Now items must be executable by an agent: every hard
dependency is either Implemented or ordered earlier within Now, and
maintainer-only gates are called out separately rather than hidden in agent
scope. Items move between tiers by editing this table (that's the
cheap part); a feature that no longer earns its place gets demoted or marked
Won't-Do in its phase file, not silently carried. When an item is picked up it
gets a `Specs/NNN` plan before implementation. Completed work leaves the
ordering table rather than being carried as pending: `Specs/006` and
`Specs/008` are implemented, `Specs/001`/`Specs/007` are verified
implemented, and `Specs/010` shipped in #104 (2026-12-30).

### Demand fingerprint for unimplemented specs

Counts are explicit cross-references in the specs/phase files, not transitive
value judgments. “Hard” means the downstream item cannot honestly complete or
activate without the upstream item; “soft” means reuse, verification, or a
documented conditional consumer.

| Spec | Hard unblocks | Soft downstream demand | Evidence |
|---|---:|---:|---|
| 011 — code/copy | 1 | 1 | Hard: 012 blocking activation. Soft: 016 reuses the shared copy implementation when present. |
| 012 — generated-output audit | 0 | 2 | Hard: none — report-only tooling is independent. Soft: 014 uses it as a verification oracle where available; 016 uses it when landed. |
| 013 — facts/consistency | 0 | 1 | Hard: none — 016 may start page-local. Soft: 016 consolidates the typed facts source. |
| 014 — color tokens | 1 | 1 | Hard: 012 contrast activation. Soft: Phase 6 dark-mode readiness. |
| 015 — consolidation | 0 | 0 | Hard: none across specs or phase features. Its documented ordering constraint is internal/upstream only: layout migration → `sm:` adoption → compact gutter in `Specs/015-designsystem-consolidation/tasks.md`. |
| 016 — P256K page | 1 | 1 | Hard: 012 blocking activation. Soft: Phase 9 links the future WASM demo from the package page. |
| 017 — asset fingerprinting | 0 | 0 | Hard: none — post-generation `util` tooling is self-contained. Soft: none recorded. |

The dependency DAG is acyclic. The only apparent mutual reference,
013↔016, is explicitly ordering-independent rather than cyclic: whichever
spec lands second consolidates the single typed facts model (`Specs/013`
FR-002). Topological completion order for the gated work is: 009 → performance
budgets → CWV optimization; 011/016 in any order → 012 structural
activation; 014 → 012 contrast activation. 015’s only ordering constraint is
internal: layout migration → upstream `sm:` adoption → compact-gutter slice.

### Maintainer-gated work kept out of the agent implementation queue

- 009: configure the Ahrefs Site Audit crawls with the PSI key and record
  the Search Console readings — dashboard-only chores tracked in
  `backlog.md`; the credentialed baseline itself is recorded (Implemented).
- 016: editorial claims review, apps/organizations evidence ledger,
  VoiceOver/Safari, and real paste checks before public release.
- 011: post-deploy CLS re-measure at its documented gate (paste check,
  page-width, and VoiceOver/Safari passed 2026-12-30; 010 is Implemented).
- 014/015: visual-diff approval; 015 additionally requires the upstream `sm:`
  confirmation after layout migration.
- 008: OpenPGP key publication and signing remain deferred backlog work.
  Private vulnerability reporting is enabled (`gh api
  repos/21-DOT-DEV/websites/private-vulnerability-reporting` returned
  `{"enabled":true}` on 2026-12-08), production headers were verified, and
  independent RFC 9116 validation passed for both canonical URLs.
- Platform dashboards: Cloudflare AI Crawl Control review, 103 Early Hints,
  Search Console mobile/CWV readings, analytics/privacy review, and required
  branch-protection changes.

**Recommended implementation sequence for the next three specs:** 013 →
011 → 016. Start 012’s report-only tooling in parallel if capacity
allows; it has no blocking dependency, but its activation remains
sequenced after 011+016.

**Audit provenance (rerunnable evidence):** implementation tests run locally
on 2026-12-08 were `swift test --filter Vitals` (153 tests/17 suites),
`swift test --filter InternalLinkCheckerTests` (69),
`swift test --filter LinksCheckCLITests` (8),
`swift test --filter RedirectsVerifierTests` (39),
`swift test --filter RedirectsVerifyCLITests` (26), and
`swift test --filter SecurityTxtTests` (10). Live-gate evidence is
reproducible with `gh run view 43692520121 --log` and
`gh run view 43692520122 --log` (redirect verification),
`gh run view 42527675778 --log` and `gh run view 42527675877 --log` (link
checking), and `gh run list --workflow development-docs.yml` (the green 001
runs). Production security.txt evidence is reproducible with
`curl -I https://21.dev/.well-known/security.txt` and the corresponding
`docs.21.dev` URL; private vulnerability reporting with
`gh api repos/21-DOT-DEV/websites/private-vulnerability-reporting`; and
external RFC 9116 validation by posting JSON (`{"url":"<canonical URL>"}`)
to `https://securitytxts.com/api/validate`. File references in the table are the
dependency evidence; they are not implementation claims unless the row says
so.

## Feature Areas (capability map)

- **Build Infrastructure** - **Utilities library + CLI**, sitemap generation utilities, state file management, workflow automation, type-safe CI/CD tooling
- **Search & Discovery** - Sitemaps, robots.txt, automated submissions, meta tags, structured data, **site search (21.dev-scoped)**, changelog
- **Performance & Delivery** - Caching headers, Core Web Vitals, edge optimizations, asset delivery, **performance budgets**, broken link detection
- **Security & Trust** - **CSP headers**, **security.txt**, vulnerability disclosure, XSS prevention
- **Mobile & Accessibility** - Responsive design, WCAG compliance, keyboard navigation, screen reader support, dark mode, **automated a11y testing**
- **Content Management** - Blog infrastructure, RSS feeds, tag filtering, metadata, changelog, **editorial workflow**
- **Brand & Identity** - Favicons, app icons, Open Graph images, theme colors, **social proof metrics**
- **DesignSystem Foundation** - Token system, layout components, theme support, component refactoring, **usage analytics**
- **Advanced Components** - Forms, feedback, media, style guide, visual regression testing, local dev docs
- **Analytics & Insights** - Server-side edge analytics, AI-crawl visibility, **privacy policy**, Plausible (contingent)
- **Infrastructure** - Redirects, headers, CI/CD automation, build optimization
- **Community & Open Source** - **Comments system**, contributor docs, editorial guidelines, local dev setup
- **Interactive Demos** - Swift→WASM build pipeline, **P256K in-browser demo**
- **Future-Proofing** - i18n scaffolding, sitemap enhancements, **documentation versioning**

---

## Dependencies & Sequencing

**Critical Path** (Phase 1):
1. Sitemap Infrastructure Overhaul → robots.txt Standardization → Search Engine Submission Automation

**Architectural Refactoring Track** (Phase 2 — completed):
1. Sitemap Infrastructure (Phase 1) → Utilities Library Extraction (sitemap utilities exist to extract)
2. Utilities Library Extraction → Workflow Migration to Utilities CLI (library must exist first)

**Performance & Security Track** (Phase 3):
1. Brand Assets → HTML `<head>` Hygiene (OG images needed) → Social Proof Metrics
2. Phase 1 Cloudflare `_headers` baseline → Core Web Vitals Optimization; CSP & Security Headers shipped from the same configuration surface but do not gate measurement
3. ~~[INVESTIGATE] DocC CSS/JS content-based hashes~~ — **Resolved 2026-11-04.** Confirmed: DocC emits content-hashed filenames for all `/css/*` and `/js/*` assets (verified in generated output). `_headers.prod` already caches them for 1 year (`max-age=31536000, immutable`).
4. ~~21.dev asset hashing — extend the `?v=` cache-busting pattern~~ — **Superseded by `Specs/017` (Now 5):** `?v=` query strings 301 to the plain URL on 21.dev, so the spec fingerprints `assets/` filenames instead; `style.css`, `images/`, and `svg/` stay out of scope pending the ADR 0003 reconciliation
5. ~~Specs/009 CWV baseline~~ — **Recorded 2026-12-29** (first live baseline committed; CrUX field data available for both origins) → Performance Budgets → Core Web Vitals optimization work
6. Phase 1 Cloudflare `_redirects` baseline (independent)
7. security.txt (independent)
8. Broken Link Detection (independent, CI integration)
9. AI/GEO Readiness Verification (independent; `agent-directive audit` exists to extend)
10. 103 Early Hints via `rel=preload`/`rel=preconnect` Link headers (independent; replaces the retired HTTP/2 Server Push idea)

**DesignSystem Track** (Phase 4 — tokens gate Phase 6 dark mode and Phase 8 components):
1. Token System Expansion → Layout Component Library (spacing tokens needed)
2. Token System Expansion → Dark Mode Support (Phase 6 — color tokens with dark variants required)

**Content & Accessibility Track** (Phase 5):
1. RSS Feed Implementation (independent)
2. Blog Tags & Filtering (independent)
3. ~~**Search Functionality**~~ — rescoped 2026-11-04: DocC ships catalog search on docs.21.dev; only a 21.dev-scoped Pagefind search remains (backlog)
4. Changelog & Release Notes (independent)
5. Mobile-usability audit (Search Console first — hamburger menu already shipped) → Accessibility Audit → Automated Accessibility Testing (CI integration)

**Theme Track** (Phase 6):
1. Token System Expansion (Phase 4) → Dark Mode Support (blocked until color tokens exist)

**Analytics & Platform Track** (Phase 7):
1. Privacy Policy → Server-Side Edge Analytics (policy must describe edge collection before launch)
2. Documentation Versioning (when multiple major versions exist)
3. HTML `<head>` Hygiene → i18n Foundation (lang attributes prerequisite)
4. ~~Sitemap Priority Optimization~~ — likely Won't-Do: Google ignores `<changefreq>`/`<priority>` (see phase file F6 note)
5. actionlint workflow validation (independent)

**Demos Track** (Phase 9):
1. WASM Demo Build Pipeline → P256K In-Browser Demo (pipeline first, demo rides it)

**Advanced Components & Community Track** (Phase 8 - LOW, feature-dependent):
1. Token System → Form Components (when newsletter/contact form added)
2. Token System → Feedback Components (when interactive features added)
3. Core Web Vitals → Media Components (when multi-author blog or video content added)
4. Component maturity → Living Style Guide (when external contributors join)
5. Style Guide → Visual Regression Testing (when DesignSystem stabilizes)
6. Blog traffic → Comments System (when community engagement grows)
7. Multiple contributors → Editorial Workflow & Content Guidelines (documentation)
8. External contributors → Local Development Documentation
9. DesignSystem maturity (50+ components) → Component Usage Analytics

**Critical Cross-Phase Dependencies**:
- **Sitemap Infrastructure (Phase 1) → Utilities Library (Phase 2)** — completed infrastructure chain.
- **Specs/006 → Specs/007** — completed: the link checker's `_redirects` parser shipped first and the verifier consumed it.
- **Specs/009 → Performance Budgets (Phase 3 F8) → Core Web Vitals optimization (Phase 3 F3)** — measurement first; WASM artifact-size discipline consumes the budget surface.
- **Specs/011 + 016 → Specs/012 blocking activation** — the audit implementation is independent, but activation is honest only after those structural findings are gone.
- **Specs/014 → Specs/012 contrast activation** — contrast remains report-only until measured token migration completes.
- **Specs/013 ↔ Specs/016 is not a cycle** — whichever lands second consolidates the single typed facts model (Specs/013 FR-002).
- **Token System Expansion (Phase 4) BLOCKS Dark Mode (Phase 6) and most of Phase 8** — 014 is the first evidence-backed slice, not the whole token system.
- **Privacy Policy (Phase 7) BLOCKS Edge Analytics (Phase 7)** — the policy must describe edge collection before launch.
- **Accessibility Audit (Phase 5) → Automated Accessibility Testing (Phase 5)** — baseline needed; specs 010–012 are the first remediation/measurement slices.
- **WASM Pipeline (Phase 9) → P256K Demo (Phase 9)** — the demo rides the pipeline.
- Mobile Usability audit should precede broad Accessibility Audit scope expansion (reduces duplicate effort).
- Token System enables ALL Phase 8 components (foundational requirement).
- Living Style Guide enables Visual Regression Testing (test fixtures needed).
- Living Style Guide enables Local Dev Documentation (doc hub needed).

---

## Metrics & Success Criteria (product-level)

**Search & Discoverability**:
- Organic search traffic increases 50%+ within 90 days of Phase 1 completion
- Google Search Console indexed pages reaches 95%+ coverage
- Zero sitemap submission errors across all subdomains
- ~~30%+ of docs visitors use search within 90 days~~ — superseded: DocC ships catalog search; the residual item is a 21.dev-scoped search (`backlog.md`)
- Zero broken internal links across all subdomains in generated output (Phase 3 - Link Detection)

**Performance**:
- Core Web Vitals baseline recorded for key pages on both sites (Specs/009)
- LCP/INP/CLS improve against that recorded baseline toward "Good" thresholds, with missing field data explicit
- Lighthouse/PageSpeed Insights Performance score ≥ 95 on measured key pages
- **Performance budgets enforced in CI** with explicit artifact thresholds and baseline-derived CWV thresholds
- **Zero performance regressions merged** (Phase 3 - Performance Budgets)

**Security & Trust**:
- **Zero XSS vulnerabilities reported** (Phase 3 - CSP Headers)
- **CSP headers deployed in strict mode** (Phase 3)
- **security.txt passes external RFC 9116 validation** (Phase 3)
- **Vulnerability disclosure process documented** (Phase 3)
- **Conversion rate improves 10%+ after social proof metrics added** (Phase 3)

**User Experience**:
- Mobile bounce rate decreases by 30%+
- Pages per session increases by 20%+ (better navigation/discoverability)
- Zero mobile usability errors in Search Console

**Accessibility**:
- Lighthouse Accessibility score ≥ 95 on all pages
- Zero WCAG AA violations
- Keyboard navigation works for 100% of interactive elements
- **Zero new accessibility violations merged to main** (Phase 5 - Automated Testing)
- **Automated a11y checks in CI** (Phase 5)

**Content Quality**:
- RSS feed subscribers reach 20%+ of regular blog readers within 90 days
- Blog tag filtering increases pages-per-session by 30%+
- **Users can quickly understand what changed between versions** (Phase 5 - Changelog)
- **Changelog RSS feed separate from blog** (Phase 5)

**Engagement & Conversion**:
- Conversion rate on "Get Started" CTA improves by 15%+ (measured via edge pageview ratios — no client beacon)
- **Social proof metrics visible** (GitHub stars, download counts) (Phase 3)
- **10%+ of blog posts receive community comments** (Phase 8 - Comments System)

**Infrastructure**:
- Browser cache hit rate reaches 80%+
- Zero manual intervention required for sitemap submissions
- All redirects execute in < 10ms at edge

**Brand Recognition**:
- Social media shares include proper Open Graph previews (100% success rate)
- iOS users can add site to home screen with proper icons
- Favicon appears correctly in all browsers

**DesignSystem Quality**:
- Token adoption reaches 100% across all components (zero hardcoded values)
- ClassModifier usage reduces by 80%+ after Layout Component Library
- Dark mode adoption reaches 40%+ of users within 30 days of launch
- Component development velocity increases 50%+ (measured by time to build new pages)
- Zero visual regressions caught in production (Phase 8 goal)
- **Component usage tracked** for data-driven refactoring (Phase 8)
- **New contributor onboarding time < 15 minutes** (Phase 8 - Local Dev Docs)
- P256K demo page runs real crypto client-side via WASM (Phase 9)

**Privacy & Compliance**:
- **Privacy policy deployed before analytics launch** (Phase 7 - GDPR requirement)
- **Zero GDPR consent popups required** (no client-side identifiers — edge collection)
- **Zero client-side analytics JavaScript** (Phase 7 - server-side only)
- **Data retention policy documented** (Phase 7)

---

## Risks & Assumptions

**Assumptions**:
- Current Cloudflare Pages deployment process remains stable
- DocC documentation generation for docs.21.dev doesn't require breaking changes
- Slipstream SSG supports all required meta tag generation
- Cloudflare edge analytics suffices for traffic trends; Specs/009's first live baseline recorded CrUX field data available for both origins (edge-TTFB percentiles are not exposed on the free plan and are recorded as a gap), and Plausible becomes contingent-only (if custom events are ever needed)
- WASM demo builds can use the swift.org toolchain + WASM SDK as a scoped exception to the Xcode-toolchain rule (demo package lives outside the main build)
- Blog publishing cadence will be bi-weekly to monthly (manageable for solo developer)
- Token System refactor won't require breaking changes to existing components (or migration path is manageable)
- Dark mode can be implemented without performance penalties (< 200ms transition)

**Risks & Mitigations**:
- **Risk**: Sitemap automation may require complex CI/CD changes → **Mitigation**: Start with simple curl/wget submissions; enhance later if needed
- **Risk**: Mobile usability fixes may uncover deeper responsive design issues → **Mitigation**: Conduct thorough audit before starting; may extend timeline
- **Risk**: docs.21.dev performance issues may stem from DocC output (out of our control) → **Mitigation**: Focus on caching and delivery optimization first; escalate DocC issues to Apple if needed
- **Risk**: Brand asset creation (favicons, OG images) may require designer → **Mitigation**: Start with simple programmatic generation; enhance with professional design later
- **Risk**: Accessibility audit may reveal systematic issues requiring DesignSystem refactor → **Mitigation**: Phase fixes incrementally; prioritize by severity (WCAG A → AA → AAA)
- **Risk**: Edge analytics' sampling and ~6-month retention may prove insufficient → **Mitigation**: Plausible stays a recorded contingent fallback; Worker-side event collection is the intermediate step
- **Risk**: WASM toolchain adds a second toolchain + SDK to CI → **Mitigation**: standalone demo package outside the main build; pin toolchain/SDK versions in the spec; artifact can be prebuilt and vendored if CI proves flaky
- **Risk**: Token System refactor may break existing components → **Mitigation**: Start with new ColorTokens/SpacingTokens files; migrate components incrementally with tests; use feature flags if needed
- **Risk**: Dark mode may reveal color contrast issues in existing components → **Mitigation**: Run automated contrast checks during token creation; fix violations before dark mode launch
- **Risk**: Layout Component Library may conflict with Slipstream Grid API timeline → **Mitigation**: Build Container/Stack components first (independent); add Grid wrapper when Slipstream API ships

---

## Change Log

- v1.5.3 (2026-12-31): **Specs/011 merged as #105; 017 planning docs moved to their own branch.** The accessible-code-copy implementation shipped (`e6d03e7`); the spec stays In Progress and in the Now tier on its maintainer CLS gate. The asset-fingerprinting planning docs left the 011 branch for `017-ASSET-FINGERPRINTING`, cut from `main` after the merge. — **PATCH** (factual status update, no feature changes)
- v1.5.2 (2026-12-30): **Specs/010 Implemented — accessible site chrome shipped in #104.** Item removed from the Now tier and the remaining rows renumbered; `Specs/017` enters Now 5 as the asset-fingerprinting pilot (content-hashed `assets/` filenames on `copy.js`, `immutable` caching conditional on production gates). Spec-011's branch also carries the 017 planning docs (later moved to their own branch — see v1.5.3). 012's blocking-activation gate narrows to 011+016. — **PATCH** (factual status update, no feature changes)
- v1.5.1 (2026-12-29): **Specs/009 Implemented — first credentialed CWV baseline recorded.** The live run measured 14 pages across both origins with spaced PSI analyses, Observatory lab data, and — contrary to the design premise — available CrUX field data for both origins; edge TTFB is recorded `unavailable` (the free plan does not expose the percentile fields) with a recorded gap. Item removed from the Now tier and the remaining rows renumbered; performance budgets (Now 8) are the unblocked downstream consumer. — **PATCH** (factual status update, no feature changes)
- v1.5.0 (2026-12-08): **Evidence-audited re-tiering; specs 010–016 enter the ordering.** Audited the spec index, phase files, tier table, source tree, tests, workflow wiring, git activity, and unchecked tasks. Closed two contradicted In Progress specs: 001 is Implemented (the `development-docs` pull_request run 41876056614 and push run 41894321928 went green on 2026-11-04; ongoing AGENTS.md observation is standing maintenance in `Development/AGENTS.md`) and 007 is Implemented (preview runs 43692520121/43692520122 verified 3 and 15 redirect rules in about 14 and 16 seconds). Confirmed 006/008 as implemented and removed their stale pending presence from Now; 008's intake question is closed by GitHub's enabled private-vulnerability-reporting endpoint and both files pass independent RFC 9116 validation, with only optional PGP signing left in backlog. Corrected Phase 3 F9 to Completed for the shipped internal-link gate while external-link scanning remains in backlog, and made legacy unattributed CWV/budget targets baseline-relative rather than inventing precision. Verified 009 as genuinely In Progress — 153 Vitals tests pass, but `VitalsCommand` is still unregistered and agent slices T010–T016 remain unchecked; T017's roadmap/backlog pointer annotations are now complete — and confirmed 010–016 as Planned because their contract-specific implementation work has not landed. Rebuilt the tiers around verified dependencies and downstream demand: 009 → 013 → 010 → 011 → 016 is the recommended five-spec sequence, with 012 report-only tooling allowed in parallel and activation gated on 010+011+016; 014 gates only contrast activation, and 015 drops behind user-facing work. Maintainer-only editorial, accessibility, credential, dashboard, and legal gates are separated from agent-executable implementation. — **MINOR** (substantial reprioritization; seven planned specs enter the tiers for the first time, plus factual status corrections)
- v1.4.1 (2026-11-14): **Phase 2 Completed.** `util redirects verify` shipped and `deploy-cloudflare.yml` migrated off the hardcoded curl list (Specs/007 T008), completing Feature 2 (Workflow Migration to Utilities CLI) — all four Phase 2 features are now done, with Feature 2's live preview-deploy checkpoint (Specs/007 SC-003) still open on the maintainer. Item removed from the Now tier and Candidates; Phase 2 status flipped to Completed. — **PATCH** (factual status update, no feature changes)
- v1.4.0 (2026-11-05): **Priority-tier ordering + three structural changes.** Added the Priority Tiers table — phase numbers are now explicitly stable identifiers (never renumbered, ADR/RFC convention); this file is the authoritative ordering, tiered by the five stated priorities (SEO/GEO → performance → server-side analytics → WASM demos → DesignSystem). Added **Phase 9 — Swift WASM Demos** (pipeline → P256K in-browser demo). Rescoped **Phase 7 Feature 1** from Plausible migration to Server-Side Edge Analytics (Plausible demoted to contingent fallback; Feature 6 annotated as likely Won't-Do — Google ignores sitemap `changefreq`/`priority`). Added **Phase 3 Feature 11 — AI/GEO Readiness Verification** (verify-first via `agent-directive audit` + Cloudflare AI Crawl Control runbook). Repaired stale pre-v1.3.2 phase numbering throughout Dependencies, Metrics, and Candidates (3.5/4/4.5/5/6 → 4/5/6/7/8). Backlog refreshed: Plausible contingent record, 103 Early Hints, CWV field baseline, 21.dev asset hashing. — **MINOR** (ordering layer + one new phase + one rescoped feature + one new feature)
- v1.3.6 (2026-11-04): **Status reconciliation to shipped reality.** Phase 1 marked Completed (Feature 4 `_redirects` shipped and verified in `deploy-cloudflare.yml`). Phase 2 Feature 4 (architecture alignment) marked Complete; Feature 2 reduced to one scoped command (`util redirects verify`, Specs/007) with `headers select`/`build verify`/LFS decisions recorded. Phase 3 moved to In Progress: OG/Twitter cards, theme-color, brand assets, JSON-LD head hygiene, and CSP all marked Completed; DocC asset-hash [INVESTIGATE] resolved (confirmed hashed, already cached immutable). Phase 5 Feature 3 (Search) rescoped — DocC ships catalog search on docs.21.dev; 21.dev-scoped search moved to backlog. — **PATCH** (factual status corrections, no feature changes)
- v1.3.5 (2025-12-29): **Phase 2 Feature 3 Added** — Canonical URL Management feature added to Phase 2. Provides `util canonical check` and `util canonical fix` commands for SEO validation and remediation across all generated HTML output. Site-agnostic design works on any subdomain post-generation. — **PATCH** (new feature in existing phase)
- v1.3.4 (2025-12-17): **Phase 2 Feature 1 Complete** — Utilities Library Extraction finished (specs/004-utilities-library). Created `Utilities` library target + `util` CLI executable with sitemap, headers, and state subcommands. Migrated sitemap generation in generate-docc.yml. Feature 2 (full workflow migration) remains in progress — additional commands needed for redirect verification, sitemap submission, header selection, build verification. — **PATCH** (feature 1 completion, phase continues)
- v1.3.3 (2025-12-12): Added **[INVESTIGATE]** item for DocC CSS/JS content-based hashes in Performance & Security Track. If DocC assets use content hashes, enables 1-year cache policy for `/css/*` and `/js/*` in docs.21.dev headers. — **PATCH** (investigation item, potential quick win for cache performance)
- v1.3.2 (2025-11-20): Refactored roadmap into multi-file structure with a slim index and per-phase documents in this directory. Renumbered phases for clarity (DesignSystem foundation promoted to Phase 4) without changing feature intent or priorities. — **PATCH** (structural documentation reorganization)
- v1.3.1 (2025-11-20): Removed duplicate **Phase 5 Feature 4 (Swift-Based Sitemap Generator Utility)** - fully covered by Phase 2 Feature 1 (Utilities Library Extraction). Consolidated unique success metrics (type-safe models, unified lastmod logic, < 2s generation time) into Phase 2. Renumbered Phase 5 features. — **PATCH** (duplicate removal, no new features)
- v1.3.0 (2025-11-20): Added **Phase 2 - Utilities Library Refactoring** as next priority feature after Phase 1 completion. Extracts sitemap utilities and workflow logic from DesignSystem into dedicated `Utilities` library + `util` CLI executable, following industry-standard pattern (matches subtree architecture). Reduces code duplication across GitHub Actions workflows, enables type-safe CLI tooling for CI/CD. Renumbered all subsequent phases (old Phase 2 → Phase 3, old Phase 2.5 → Phase 3.5, etc.). — **MINOR** (new architectural refactoring phase, cross-cutting infrastructure improvement extracted from 001-sitemap-infrastructure T057)
- v1.2.0 (2025-11-13): Added 15 critical missing features based on industry best practices: **Search Functionality** (Phase 3 - CRITICAL for docs), Security features (CSP, security.txt, broken link detection - Phase 2), Changelog & Automated Accessibility Testing (Phase 3), Privacy Policy & Documentation Versioning (Phase 4), Comments System & Editorial Workflow (Phase 5). Elevates security, content quality, and community engagement. — **MINOR** (substantial feature additions, security focus, search capability)
- v1.1.0 (2025-11-13): Added DesignSystem improvements (Token System, Layout Components, Dark Mode) as Phase 2.5/3.5 (MEDIUM priority) and advanced components as Phase 5 (LOW priority, feature-dependent). Reflects focus on foundation refactoring before feature expansion. — **MINOR** (expanded scope, DesignSystem focus)
- v1.0.0 (2025-11-13): Initial roadmap covering search discoverability, performance optimization, mobile experience, accessibility, and analytics migration. Organized into 4 phases prioritized by user impact and current pain points. — **MINOR** (new product roadmap, comprehensive feature planning)

---

## Next Steps for Individual Features

To start a feature, copy `../Specs/_template/` to `../Specs/NNN-slug/` with the
next free number and write the plan (conventions in `../Specs/README.md`).
Unphased ideas live in `backlog.md`.

Candidates, in tier order (see Priority Tiers above):

- **Now specs:** 013 → 011 → 016; 012 report-only tooling may run in
  parallel. Now platform items are `Specs/017` asset fingerprinting
  (piloted on `copy.js`), AI/GEO readiness verification, and performance
  budgets on the recorded 009 baseline.
- **Next:** 014 and 015; CWV optimization after the baseline and budgets;
  privacy policy → server-side edge analytics; WASM pipeline → P256K demo;
  the scoped quick infrastructure items in the Next rows above.
- **Later:** the remaining Phase 3–8 feature areas exactly as grouped in the
  Later rows above. Shipped work (including Specs/001, 006, 007, and 008) is
  not a candidate merely because operational maintainer follow-ups remain.
