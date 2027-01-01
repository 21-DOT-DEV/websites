# Backlog

Ideas not yet assigned to a roadmap phase. When one is picked up, write the
plan first (copy `../Specs/_template/` to `../Specs/NNN-slug/`) and set its
`phase` in frontmatter.

## Follow-ups with owners

- **Promote `development-docs.yml` to a required check** — needs an
  always-running wrapper job that decides "did docs change?" inside itself
  and reports success/skipped/failure accordingly. A path-filtered workflow
  cannot be required (skipped required checks stay "Pending" and block
  unrelated PRs). Advisory while the system beds in.
- **CWV baseline dashboard operations** (`Specs/009` chores, deliberately
  manual): paste the PSI key into Ahrefs Site Audit crawl settings for both
  projects and enable scheduled crawls, then record the date in
  `Specs/009-cwv-baseline/baseline.md`'s maintainer table; and record the
  Search Console CWV report status for both properties in the same table
  (dashboard-only, no API — its substance is CrUX data the baseline already
  collects, so the reading is confirmatory). Ahrefs results become
  machine-checkable afterwards through the read-only v3 `site-audit`
  endpoints.
- **Observatory recurring schedules** (optional `Specs/009` follow-up):
  the maintainer evaluates after the first live baseline; create schedules
  for key pages only if recurring synthetic measurements justify the plan quota.
- **Resumable vitals measurement cache** (optional `Specs/009` follow-up):
  preserve source-level evidence from an interrupted or failed multi-hour
  live run so a retry can resume without re-spending Observatory/PageSpeed
  quota. Deferred until after the first live baseline because cache
  invalidation, partial-artifact provenance, and concurrent-run safety need
  their own design.
- **Edge-TTFB fallback fields** (optional `Specs/009` follow-up): the first
  live baseline recorded edge TTFB `unavailable` — the free plan does not
  expose `edgeTimeToFirstByteMs` percentiles. Evaluate whether the timing
  fields the plan does report (`avg_originResponseDurationMs` and friends)
  can stand in, or whether the reading waits on a plan upgrade.
- **Artifact-boundary credential scrub** (`Specs/009` follow-up): zone-ID
  redaction currently composes at each GraphQL edge-path site, but the
  Observatory REST API embeds the zone ID in request URLs
  (`/zones/{zone}/speed_api/...`), so vendor errors quoting the request
  could carry it into notes or cell errors unscrubbed. Rather than
  extending per-site scrubbing (whack-a-mole), evaluate a single
  artifact-write chokepoint that scrubs configured credential values from
  every string before encoding.
- **Redirecting root URL in the measured page set** (`Specs/009` follow-up):
  the first live baseline measured `https://docs.21.dev`, which redirects
  to `/documentation/` — the lab tools follow the redirect and measure the
  target page, but the recorded timings carry the redirect chain's cost,
  so the row is not cleanly comparable with direct pages. Decide whether
  the measured set should use the redirect target instead, and whether the
  root redirect itself should be re-evaluated as site design.
- **Header policy post-ship enhancements** (left over from
  `Specs/003-cloudflare-headers`): annotate `_headers.dev`/`_headers.prod`
  sources with inline guidance for extending CSP allowlists; emit structured
  deploy logs of applied header patterns; add `curl -I` smoke-test steps to
  deployment workflows.
- **`util headers validate` in CI for every `_headers` source** — no
  workflow runs the validator today: 21.dev's `_headers.prod` is covered
  only indirectly (the `assets check` arming evaluation plus one
  integration test), while `_headers.dev` and both docs.21.dev files are
  unchecked. Add a step running `util headers validate --site <site>
  --env <env>` (or equivalent) for all four files so parse-level
  regressions fail before deploy.
- **PR-comment validation** (left over from `Specs/005-pr-deployment-comments`):
  exercise `util comment` on a real deployment PR — now covered by normal PR
  flow, remove when observed working.
- **`util links check --external`** (follow-up to the shipped `util links
  check` — see Phase 3 Feature 9): scheduled, non-blocking external-link
  scan. Needs bot-handling before it can report honestly — contact-bearing
  user agent, HEAD→GET fallback, retries, and severity grading (only
  404/410/DNX are errors; 403/429/5xx are warnings). Never a required check;
  weekly cron at most.
- **Plausible (contingent fallback)** — self-hosted beacon analytics,
  activated only if a concrete need for custom-event/funnel measurement
  appears that edge analytics can't answer. Demoted from Phase 7 Feature 1
  when analytics was rescoped to server-side edge collection (2026-11-05);
  see `phase-7-advanced-features-and-analytics.md`.
- **21.dev asset hashing → `immutable` caching** — **Superseded by
  `Specs/017` (Now 5)** for `assets/`: `?v=` query strings 301 to the plain
  URL on 21.dev, so the spec fingerprints filenames instead of extending
  query busting. Still open from the original item: `style.css`, `images/`,
  and SVG hashing, which 017 lists as non-goals pending the ADR 0003
  relative-stylesheet reconciliation and Slipstream ordering.
- **`assets/` orphan sweep** (follow-up to `Specs/017`): fingerprinted-form
  files whose plain counterpart is gone are kept forever — FR-005 deletes
  stale copies only when the plain file is present, and generators do not
  clean `Websites/`. If orphans accumulate, add a sweep that removes
  fingerprinted files nothing references; deciding "referenced" needs the
  same HTML/swept-file analysis fingerprint already performs.
- **PGP-sign `security.txt`** (left over from `Specs/008-security-txt`):
  clearsign both site copies with a published, verifiable 21.dev OpenPGP key
  and add an `Encryption:` field pointing at it. Unsigned ships now — RFC 9116
  recommends but doesn't require a signature, and a signature only helps once
  the key is distributed somewhere researchers already trust.
- **`util headers validate`: reject multi-splat patterns** (left over from
  `Specs/008-security-txt`): Cloudflare Pages allows one `*` per `_headers`
  pattern — `/**/*.json` and `/**/*.md` shipped as rules that silently
  matched nothing. The test-side guard lives in
  `SecurityTxtTests.headerPatternsStaySingleSplat`; the validator should
  reject multi-splat patterns at `headers validate` time too. The
  `HeadersValidatorTests` fixture at :213 (`/data/documentation/**/*.md`,
  expected `isValid`) must be updated when the check lands. Emit it as an
  **error**, not a warning — `HeadersCommand` only gates on `ValidationError`.
- **FR/SC citation checks in `Development/Tools`**: port the sibling repos'
  cross-reference validation — every `FR-NNN` a `spec.md` defines cited in
  `plan.md`/`tasks.md`, every `SC-NNN` cited in the plan's Verification, no
  dangling cites. Today `spec.md` is an unchecked companion (Specs/006 and
  007 are the first); the format's accuracy rests on writer discipline.
- **Flip squash-merge message source to the PR body** — the repository's
  GitHub setting `squash_merge_commit_message` is `COMMIT_MESSAGES`, so
  squash-merge bodies repeat commit subjects instead of the reviewed pull
  request body (observed on #86, #89, #91; evidence in
  `Guides/pull-request-description-validation.md`). Flipping the setting to
  `PR_BODY` in repository settings makes the reviewed body the default merge
  text, still editable at each merge. The pull-request description guide
  imposes no permanent-record writing duties either way.
- **`@testable` policy reconciliation** (deferred from `Specs/011`): ADR
  0007 forbids `@testable` outright, but `CodeCopyTests` legitimately needs
  it for page internals (`SiteRoutes`, route structure). The intended
  resolution is a new ADR superseding 0007 — "public API by default;
  `@testable` only when a test names an internal symbol, with a comment
  saying which" — plus matching updates to `Tests/TestUtils/AGENTS.md`,
  `.jury/policy.toml` (two rules),
  `Development/Workflows/43-component-full-cycle.md`, and
  `Specs/004-utilities-cli/quickstart.md` (its SC-001 check *requires*
  `@testable import UtilLib` — it encodes the practice ADR 0007 forbids,
  the reverse of a ban assertion). Then remove the `@testable` imports
  that a compiler pass verified unnecessary — 59 test files carry one
  today; roughly 41 may not need it. Do the removals compiler-verified on
  the then-current tree.

## Unphased ideas (industry-practice survey)

Based on static site infrastructure analysis, here are additional features to consider for future phases:

**Security & Trust**:
- **Content Security Policy (CSP)** headers to prevent XSS attacks
- **Subresource Integrity (SRI)** hashes for any CDN resources

**Developer Experience**:
- **humans.txt** file crediting contributors and tools used
- **Changelog page** (separate from blog) for package version updates
- **Status page** or uptime badge showing service availability

**SEO Advanced**:
- **Breadcrumb structured data** for documentation navigation
- **FAQ structured data** for common questions pages
- **Video/Article structured data** if adding multimedia content
- **Image sitemaps** if significant visual content exists
- **News sitemap** if publishing news-worthy content frequently

**Performance Advanced**:
- **Resource hints** (preconnect, dns-prefetch, preload) for critical assets
- **Critical CSS inlining** for above-the-fold content
- **WebP/AVIF image formats** with fallbacks
- **Brotli compression** for text assets (Cloudflare serves it automatically — verify, don't build)
- **103 Early Hints** via `rel=preload`/`rel=preconnect` Link headers on `/*` — the `_headers.prod` Link infrastructure already exists but currently emits no preload or preconnect relations; choose and emit the critical resource hints, then enable and verify Early Hints in the Cloudflare dashboard. (Replaces HTTP/2 Server Push — removed from Chrome 106 / Firefox 132 and deprecated by Cloudflare itself.)

**Content Discovery**:
- **Related posts algorithm** based on tags or content similarity
- **21.dev-scoped search** — Pagefind index + search box for the main site only (~a dozen pages; genuinely low effort). Rescoped 2026-11-04: docs.21.dev's catalog search is already covered by DocC's built-in index, and unified cross-site search was deliberately skipped (see `phase-5-content-accessibility.md` Feature 3).
- **Table of contents** auto-generation for long-form content
- **Reading progress indicator** for blog posts

**Analytics & Monitoring**:
- **Error tracking** (client-side JavaScript errors)
- **Uptime monitoring** via external service (e.g., UptimeRobot)
- **Core Web Vitals dashboard** in analytics

**Social & Community**:
- **Newsletter signup** (via privacy-friendly service)
- **GitHub Discussions integration** for community Q&A
- **Social proof widgets** (GitHub stars, package downloads)
- **Testimonials/case studies** from swift-secp256k1 users

**Accessibility Beyond WCAG**:
- **Dark mode** support (prefers-color-scheme)
- **Reduced motion** support (prefers-reduced-motion)
- **Focus indicators** enhancement (beyond default browser styles)
- **Skip navigation links** for keyboard users

Priority for these additional features should be determined based on:
1. **User feedback and requests** (community-driven prioritization)
2. **Traffic/usage patterns** (data-driven decisions via analytics)
3. **Competitive analysis** (what do similar developer tool sites offer?)
4. **Maintenance burden** (stick to zero-dependency philosophy)

## Selection criteria

Ideas above graduate to the roadmap based on user feedback, traffic/usage data, competitive analysis, and maintenance burden (consistent with the zero-dependency philosophy).

