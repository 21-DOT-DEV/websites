# Phase 3 — Performance & Delivery Optimization

**Status:** In Progress
**Priority:** Medium-High
**Last Updated:** 2026-12-29

## Phase Goal

Optimize caching, delivery, and site structure to achieve excellent Core Web Vitals, strong security posture, and reliable content delivery.

## Features

### Feature 1 — Open Graph & Twitter Card Meta Tags
- **Name:** Open Graph & Twitter Card Meta Tags
- **Status:** Completed
- **Purpose & user value:** Control how links appear when shared on social media (LinkedIn, Twitter, Facebook) with proper titles, descriptions, and preview images. Increases click-through rates by 2-3x and creates professional appearance in link previews.
- **Success metrics:**
  - 100% of pages have proper Open Graph tags (og:title, og:description, og:url, og:type)
  - og:image present on all pages (1200x630px recommended size)
  - Twitter Card tags properly configured (twitter:card, fallback to Open Graph)
  - Social media link previews render correctly across all platforms
  - Zero missing meta tag warnings in social media debugger tools
- **Dependencies:** Brand Assets & Favicons (for og:image generation)
- **Notes:** Shipped via `OpenGraphConfig` (DesignSystem) + `SiteDefaults.openGraphConfig` with `summary_large_image` cards and `Resources/21-dev/images/og-image.png` (1200×600).

### Feature 2 — Theme Color Meta Tag
- **Name:** Theme Color Meta Tag
- **Status:** Completed
- **Purpose & user value:** Enables mobile browser UI theming to match site branding. Improves mobile UX by coloring browser chrome with brand color (#f97316 orange).
- **Success metrics:**
  - Theme color meta tag present on all pages
  - Mobile browsers (Chrome, Safari, Edge) display correct brand color in UI
  - Consistent brand experience across desktop and mobile
- **Dependencies:** None
- **Notes:** Simple one-line addition to BasePage. Uses existing brand color from Tailwind palette.

### Feature 3 — Core Web Vitals Optimization
- **Name:** Core Web Vitals Optimization
- **Status:** Not Started
- **Purpose & user value:** Systematically improve Largest Contentful Paint (LCP), Interaction to Next Paint (INP), and Cumulative Layout Shift (CLS) to provide faster, smoother user experiences and improve search rankings.
- **Success metrics:**
  - Optimization targets derive from the recorded Specs/009 baseline rather than legacy unattributed numbers
  - Measured key pages reach or maintain "Good" LCP (< 2.5s) and CLS (< 0.1) thresholds in synthetic verification
  - INP is assessed only where a valid measurement source exists; missing field data is recorded explicitly rather than assumed
  - Lighthouse/PageSpeed Insights performance score ≥ 95 for measured key pages
- **Dependencies:** Cloudflare _headers Optimization (caching needed for LCP improvement); Specs/009 — CWV baseline; Performance Budgets & CI Enforcement (Feature 8).
- **Notes:** Specs/009 supplies the baseline measurements for this work; the first live baseline recorded CrUX field data available for both origins, so real-user populations exist alongside the synthetic rows. Where a metric lacks a valid measurement source the gap is recorded explicitly rather than filled in with assumptions.

### Feature 4 — HTML `<head>` Hygiene & SEO
- **Name:** HTML `<head>` Hygiene & SEO
- **Status:** Completed
- **Purpose & user value:** Implement comprehensive meta tags, structured data, and proper head elements to maximize search visibility and discoverability.
- **Success metrics:**
  - ✅ All pages have unique meta descriptions (140-160 chars)
  - ✅ Language tag (lang="en") on HTML element
  - ✅ Article metadata (published_time, author, tags) for blog posts
  - ✅ Schema.org JSON-LD structured data for Organization, Website, BlogPosting
  - ✅ Canonical URLs prevent duplicate content issues
- **Dependencies:** Open Graph & Twitter Cards (Features 1-2 handle social meta tags).
- **Completed:**
  - Meta descriptions on all pages (Homepage, P256K, Blog listing, Blog posts)
  - Article metadata using BlogMetadata with adapter pattern
  - Language attribute for accessibility and SEO
  - Schema.org JSON-LD via the `SchemaLib` target (Organization, WebSite, WebPage, BlogPosting, TechArticle, BreadcrumbList, FAQ, SoftwareApplication)

### Feature 5 — Brand Assets & Favicons
- **Name:** Brand Assets & Favicons
- **Status:** Completed
- **Purpose & user value:** Provide professional favicon suite, app icons, and Open Graph images to improve brand recognition, mobile home screen experience, and social media presence.
- **Success metrics:**
  - Favicons present in all required formats (16x16, 32x32, ico, svg)
  - Apple Touch Icons (180x180) for iOS home screen
  - Open Graph images (1200x630) for social previews
  - Web app manifest with PWA icons (192x192, 512x512)
  - Theme color meta tag for mobile browsers
- **Dependencies:** None (can use placeholder assets initially).
- **Notes:** Shipped — `favicon.ico`, `favicon-96x96.png`, `apple-touch-icon.png`, `site.webmanifest` with 192/512 icons, and `og-image.png` all live in `Resources/21-dev/`; `FaviconConfig` emits the tags with `?v=` version query strings (query-string URLs 301 to the plain URL — observed live; the site's middleware only redirects hostnames — so they do not bust cache; see `Development/Specs/017-asset-fingerprinting/`).

### Feature 6 — Content Security Policy (CSP) & Security Headers
- **Name:** Content Security Policy (CSP) & Security Headers
- **Status:** Completed
- **Purpose & user value:** Implement strict Content Security Policy headers to prevent XSS attacks and other injection vulnerabilities, protecting users and maintaining trust in the platform.
- **Success metrics:**
  - CSP headers deployed via _headers file
  - Report-only mode passes validation (zero legitimate violations)
  - Strict CSP mode enabled after monitoring period
  - Zero XSS vulnerabilities reported
  - Security headers present (X-Frame-Options, X-Content-Type-Options, Referrer-Policy)
- **Dependencies:** Cloudflare _headers Optimization (shares same file).
- **Notes:** Shipped in `_headers.prod`/`.dev` for both sites and verified via Google CSP Evaluator (Phase 1 Feature 3 notes).

### Feature 7 — security.txt & Vulnerability Disclosure
- **Name:** security.txt & Vulnerability Disclosure
- **Status:** Completed
- **Purpose & user value:** Provide RFC 9116 compliant security.txt file for responsible vulnerability disclosure, enabling security researchers to report issues properly.
- **Success metrics:**
  - security.txt deployed at /.well-known/security.txt
  - Contact email, disclosure policy, and expiration date present
  - File passes external RFC 9116 validation
  - Security researchers can find disclosure process easily
  - File renewed annually (expires field updated)
- **Dependencies:** None.
- **Notes:** Shipped via `Specs/008-security-txt` — `well-known/security.txt` on both sites, `SECURITY.md` at the repo root, `/security.txt` legacy-path redirect, `no-store` caching, and `SecurityTxtTests` enforcing the annual `Expires` renewal in CI. Private vulnerability reporting is enabled and both deployed files passed independent RFC 9116 validation on 2026-12-08. PGP signing deferred to `backlog.md`.

### Feature 8 — Performance Budgets & CI Enforcement
- **Name:** Performance Budgets & CI Enforcement
- **Status:** Not Started
- **Purpose & user value:** Establish and enforce performance budgets in CI to prevent regressions, ensuring fast load times remain consistent across all deployments.
- **Success metrics:**
  - `util build verify` evaluates performance budgets in CI
  - HTML/CSS/JS artifact budgets are measured in generated output, with initial thresholds ratified in the Feature 8 spec
  - CWV and edge-timing budgets derive from the recorded Specs/009 baseline with explicit headroom
  - Bundle size tracking prevents regressions
  - CI fails if performance budgets exceeded
  - Budget thresholds and measurement sources are recorded, with no client-beacon prerequisite
- **Dependencies:** Specs/009 — CWV baseline (baseline metrics needed).
- **Notes:** Ongoing monitoring, not one-time optimization; prevents performance decay.

### Feature 9 — Broken Link Detection & Monitoring
- **Name:** Broken Link Detection & Monitoring
- **Status:** Completed (internal-link gate shipped — Specs/006; external monitoring deferred)
- **Purpose & user value:** Automatically prevent broken internal links through CI checks, maintaining documentation quality and user trust at deploy time.
- **Success metrics:**
  - CI blocks PRs when broken internal links are detected in generated output
  - Zero broken internal links across all subdomains in generated output
  - Link check runs in < 2 minutes
- **Dependencies:** None.
- **Notes:** Shipped via Specs/006 — `util links check` resolves internal references against generated output on disk at build time (no HTTP), matching the DocC warnings-as-errors and Docusaurus `onBrokenLinks: 'throw'` model, and both site workflows run it as the final pre-upload gate. The deferred external scope — weekly scheduled scans, zero broken external links, and automated decay alerts — belongs to the `util links check --external` backlog item; external probes need bot-handling (UA, 429/403 grading, retries) that has no place in a blocking gate.

### Feature 10 — Social Proof & Metrics Display
- **Name:** Social Proof & Metrics Display
- **Status:** Not Started
- **Purpose & user value:** Display GitHub stars, download counts, and usage statistics to build trust and social proof, increasing package adoption through visible community validation.
- **Success metrics:**
  - GitHub stars badge displayed on package page
  - "Used by X projects" count with sources cited
  - Metrics update automatically (daily or weekly)
  - Conversion rate improves by 10%+ after metrics added
  - Trust signals visible without JavaScript fallback
- **Dependencies:** Brand Assets & Favicons (badges are visual elements).
- **Notes:** Use shields.io or static snapshots; npm, PyPI, crates.io all show download counts.

### Feature 11 — AI/GEO Readiness Verification & Gap Closure
- **Name:** AI/GEO Readiness Verification & Gap Closure
- **Status:** Not Started
- **Purpose & user value:** Verify the shipped AI-readiness surface can't regress and close the remaining known gaps, so search and citation agents (Googlebot, OAI-SearchBot, PerplexityBot, ClaudeBot-class crawlers) can reliably reach, parse, and cite the sites. "GEO" here means generative-engine optimization — being citable in AI answers, not keyword SEO.
- **Success metrics:**
  - `util agent-directive audit` extended with GEO assertions: robots.txt declares an explicit retrieval-vs-training crawler policy, `llms.txt` links resolve, JSON-LD present on indexable pages, freshness signals (visible dates / accurate `lastmod`) verified
  - GEO assertions run in CI so the shipped surface can't silently regress
  - Documented Cloudflare AI Crawl Control dashboard review (covers the CDN-layer case file checks can't see: a WAF rule can deny AI bots even when `robots.txt` allows them)
  - `robots.txt` on all sites explicitly allows retrieval/search agents and declares a training-crawler policy (allow or disallow — the decision is recorded, not implicit)
- **Dependencies:** None (`agent-directive` command already exists).
- **Notes:** Verify-first, extensible by design — newly established conventions (Content Signals, future AI-agent formats) land as added assertions/items here rather than new features. Honest framing: the shipped `llms.txt`/`context7.json`/content-negotiation work is cheap deployed optionality (independent studies show platforms rarely fetch it yet); the proven surface is crawler access + semantic HTML + JSON-LD + speed, which is what the checks emphasize. Schema types worth extracting (HowTo, Review) are gap items, not prerequisites.

## Phase Dependencies & Sequencing

- Brand Assets & Favicons (Feature 5) → Open Graph & Twitter Cards (Feature 1) → Social Proof & Metrics Display (Feature 10).
- Theme Color (Feature 2) can proceed independently (no dependencies).
- Cloudflare `_headers` Optimization (Phase 1) → Core Web Vitals Optimization (Feature 3); Content Security Policy (CSP) & Security Headers (Feature 6) is already shipped and does not gate measurement.
- Performance Budgets & CI Enforcement (Feature 8) builds on the Specs/009 baseline; Core Web Vitals Optimization (Feature 3) then uses those enforced budgets as regression guardrails.
- security.txt (Feature 7) and Broken Link Detection & Monitoring (Feature 9) can proceed independently.
- HTML `<head>` Hygiene (Feature 4) is complete; its JSON-LD work shipped after Open Graph implementation.
- AI/GEO Readiness Verification (Feature 11) is independent — verification builds on the already-shipped `agent-directive` command; gap items land as they're established.

## Phase Metrics

This phase primarily contributes to product-level metrics for **Performance**, **Security & Trust**, **Infrastructure**, and **Brand Recognition**, especially:
- Key-page LCP and edge-TTFB improvements against the recorded baseline; Lighthouse/PageSpeed Insights ≥ 95.
- Browser cache hit rate reaches 80%+.
- Zero XSS vulnerabilities reported; strict CSP deployed.
- Zero broken internal links across subdomains in generated output.
- Social media shares include correct previews; favicons and icons present on all platforms.
