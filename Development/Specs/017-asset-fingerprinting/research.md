# Research — 017 · Content-hashed asset filenames

Evidence behind the contested choices in [spec.md](./spec.md). Facts marked
"verified" were checked against this repository or production on
2026-12-30; facts marked "external" come from cited sources and cannot be
verified in-repo.

## Decision: hash in the filename, not `?v=`

**Rationale.** Content-hash-in-filename plus `Cache-Control: immutable` is
the industry-standard pattern for immutable static assets (external —
webpack `[contenthash]` documentation; web.dev "Love your cache";
fingerprinted-asset CI guides recommend validating the hash manifest in
the build rather than assuming the pattern fired — which is what
`util assets check` does). On 21.dev,
`?v=` does not work: the site answers query-string asset URLs with a 301
to the plain URL. Verified 2026-12-30 — `curl -sI
"https://21.dev/favicon.ico?v=1"` → `301` → `/favicon.ico`, and
`curl -sI "https://21.dev/static/style.css?v=2"` → `301` →
`/static/style.css`. A filename change needs no cooperation from any cache
layer: a new name is a new URL.

**Alternatives considered.** `?v=` query strings — rejected, non-functional
here (above) and fragile generally. ETag / `Last-Modified` revalidation
alone — keeps correctness but forfeits the `immutable` payoff and still
costs a round-trip per asset. Hashing inside Slipstream — rejected: the
renderer finishes before Tailwind emits `style.css`, and ADRs 0004/0006
place post-generation passes in `util`.

## Decision: post-generation pass over `Websites/` output

**Rationale.** ADR 0006 already establishes post-generation repair passes
(`canonical`, `links check`) over built output; ADR 0004 puts the logic in
`UtilLib` behind a `util` subcommand. Sources stay untouched
(`Resources/21-dev/assets/copy.js`), page code and
`SiteDefaults.copyScriptURL` do not change, and `CodeCopyTests` — which
renders pages directly, un-fingerprinted — keeps passing unchanged.

## Stale-hash window (measured, smaller than first assumed)

An earlier draft bounded the window by an HTML `max-age=300,
must-revalidate` taken from `README.md:19` — which is wrong. Measured
2026-12-30:

- **Production HTML** (`curl -sI https://21.dev/packages/p256k/`):
  `Cache-Control: public, max-age=0, must-revalidate` + `ETag`; no
  `Cache-Control` is set by `_headers.prod`'s `/*` rule (deliberately
  omitted), so Cloudflare Pages' documented default applies and HTML is
  never edge-cached (`cf-cache-status` MISS/DYNAMIC, per Cloudflare Pages
  docs). Every page load revalidates; unchanged HTML returns 304.
- **Preview HTML** (`_headers.dev` `/*` rule): `public, max-age=300,
  stale-while-revalidate=86400` — preview caches *more* aggressively than
  production, the reverse of what the README implies.
- **docs.21.dev HTML** (`/documentation/`): also `max-age=0,
  must-revalidate` — the README's "5-minute cache" claim is wrong there
  too.

Consequence: the window where a returning visitor's cached HTML can
reference a since-removed hash is roughly the page-load interval — HTML is
fetched and revalidated immediately before its subresources. A deploy
landing mid-load can still 404 the script; copy controls stay hidden and
the page remains fully readable. Residual exotic cases (bfcache restores,
in-flight loads during deploy propagation) degrade identically. The
`_headers.prod:91-93` comment calling this "heuristic caching" is also
wrong — `must-revalidate` is stricter — and is corrected under T005.

## Missing files under `/assets/` stay `no-store` (verified)

`curl -sI https://21.dev/assets/does-not-exist-abc12345.js` → `HTTP/2 404`
with `cache-control: no-store` — Cloudflare Pages does not apply
`/assets/*` header rules to 404 responses (only `/.well-known/*` emits
`no-store` explicitly, but misses under other paths also come back
`no-store`). This matters twice: SC-003's expectation is accurate today,
and after step 4 a stale-hash 404 still will not carry `immutable`, so
misses keep self-healing instead of being cached for a year.

## Decision: `assets check` validates against the production policy file

**Rationale.** The guard exists to protect the `immutable` invariant, so
its strictness is coupled to the file that declares that invariant.
`build-slipstream.yml` already computes `resources_dir="Resources/${website}"`
per site and 21-dev is its only caller, so CI can pass
`Resources/${website}/_headers.prod` on every build with no preview/
production branching and no per-site wiring. On main the deployed
`_headers` is a straight copy of `_headers.prod`, so the check validates
exactly what ships. Two consequences, both accepted:

- The step-4 pull request — the riskiest change in the rollout, since it
  introduces `immutable` — is itself checked against the policy it
  introduces, before merge.
- Until some PR sets `immutable` in `_headers.prod`, the check is inert on
  every build: a PR removing the fingerprint step would still pass, merely
  returning assets to today's daily caching. Rollback stays clean —
  reverting the header turns the check off, then the build steps can be
  removed.

A stricter always-on variant (every `assets/` file must be hashed
regardless of headers) was rejected: it would catch fingerprint removal
during the pre-`immutable` window, but that window's failure mode is just
today's status quo, and the coupling would force rollback to remove both
CI steps together.

## Decision: stale hashed copies are removed (re-confirmed 2026-12-31)

**Rationale.** When `copy.js` changes, the build emits `copy-<newhash>.js`
and removes `copy-<oldhash>.js` (FR-005). Keeping old hashed copies
forever was reconsidered — every fingerprinted-form file passes
`assets check`, and a kept copy would let a visitor's cached pre-deploy
HTML keep working instead of 404ing the script — and rejected: every
deployment and every local `Websites/` tree would carry all historical
versions of every asset, unbounded growth that starts mattering once
large binary assets arrive (Phase 9 WASM demos), for a stale window
already measured at roughly one page load whose failure mode is hidden
copy controls on an otherwise readable page. Deletion also keeps output
reflecting current sources, and FR-005's content-hash verification makes
it safe against name collisions and retries.

**Industry practice (checked 2026-12-31).** Bundlers default to clean
output per build — Vite `build.emptyOutDir: true`, webpack
`output.clean`, Hugo warns that `public/` accumulates stale files
without `cleanDestinationDir` — and on atomic-deploy hosts such as
Cloudflare Pages each deployment serves only its own files, so previous
hashed assets 404 on the production domain. Retention is the documented
upgrade path only where stale exposure is real: in-place sync deploys
(S3-style) never delete hashed assets and sweep them later, and
managed-host guides recommend carrying the previous deployment's assets
forward bounded by age (about seven days) — aimed at SPAs whose open
tabs keep requesting old chunks. This site's pointer file is HTML
served `must-revalidate` — revalidated on every load — so the window is
roughly one page load and degrades to hidden copy controls; bounded
retention (which needs a deploy-time manifest) is unjustified at this
exposure level.

## Verified facts (2026-12-30)

- `/assets/*`, `/static/*`, `/images/*` cache at `public, max-age=86400`
  in both `_headers.prod` and `_headers.dev`; production HTML serves
  `max-age=0, must-revalidate` (Pages default + ETag), preview HTML
  `max-age=300, stale-while-revalidate=86400`; `README.md`'s caching
  claims are stale in both rows.
- `copy.js` is the only file in `Resources/21-dev/assets/`; exactly one
  generated page (`packages/p256k/index.html`) references it, once.
- `docs-21-dev` has no `assets/` directory; `21-DEV.yml` path filters lack
  `Sources/UtilLib/**` and `Sources/util/**` while `DOCS-21-DEV.yml`
  already lists them.
- `CanonicalFixer` and `LinkRewriter` write via `document.html()` — the
  serializer the fingerprint pass must not use.
- Missing files under `/assets/` return 404 + `no-store` (Pages does not
  apply path header rules to misses).
- `?v=` query strings 301 to the plain URL (favicon and stylesheet
  verified).
- Dotfiles cannot reach the `/assets/*` `immutable` wildcard: the
  generator's `excludedPatterns` already strips `.DS_Store`-class metadata
  (`Sources/21-dev/SiteGenerator.swift`), `_redirects` notes Cloudflare
  Pages does not serve dot-directories, and dotfile misses would 404 with
  `no-store` anyway — FR-001's exemption is safe under step 4.
- Spec 011's `copy.js` work merged to `main` as PR #105 (`e6d03e7`,
  2026-12-31 — verified 2026-12-31); spec 017 builds on `main`.
- `Websites/21-dev` is not cleaned between local generations — the
  generator rewrites pages and re-copies resources but never removes
  stale files, so FR-005's cleanup is load-bearing locally even though
  CI builds start from an empty directory (verified 2026-12-31).
- Generated HTML contains exactly one asset reference —
  `<script src="/assets/copy.js" defer>` in `packages/p256k/index.html`
  — five inline `<script type="application/ld+json">` blocks (swept by
  FR-003 as inline script bodies), and no `<style>` elements; no
  non-HTML file references `/assets/` (verified 2026-12-31).
- SwiftSoup exposes no source-offset API in the pinned checkout — byte
  ranges for rewrites must come from a purpose-built scanner; failures
  need no offsets because they report file and value only (verified
  2026-12-31).
- `_headers` path patterns: `*` is a greedy splat crossing `/`,
  `:placeholder` segments act as wildcards in path and hostname alike
  (the docs' own examples are `https://:project.pages.dev/*` and
  `https://:version.:project.pages.dev/*`), and absolute-URL patterns
  are allowed (Cloudflare Pages docs); `assets check` arming evaluates
  the pattern's literal prefix and errs toward armed (verified
  2026-12-31). Cloudflare's own parser trims each line before
  classifying — indentation carries no meaning; only `https://`
  absolute patterns (no port) are valid rules, `http://` and
  port-bearing URLs are rejected, and unindented `Name: value` lines
  are headers (workers-sdk source, verified 2026-12-31).
  `HeadersValidator` approximates that grammar rather than mirroring
  it: a header line before the first path rule is rejected (Cloudflare's
  parser records "Path should come before header", drops just that
  line, and deploys the rest — a silently lost header, which for a
  security header would be the only warning), while Cloudflare's parser
  additionally drops header names containing spaces, empty values,
  paths with more than one `*`, and rules carrying no headers — all of
  which the validator still accepts (verified 2026-12-31). Repeated
  header names are joined with `", "`
  rather than kept last — verified live: the four `Link:` lines under
  `/*` in `_headers.prod` are served by production as one joined
  header; the parser now joins repeats within a rule, keeping the
  first spelling as the key. Still a logged gap: `!` remove-header
  lines are not honored — `Resources/21-dev/_headers.dev` already
  documents that Pages ignores `!` detaches, and the live check for
  repeated names did not exercise detach semantics.
- Pages serves HTML at extensionless and folder URLs — `/contact.html`
  redirects to `/contact`, `/about/index.html` to `/about/` — with no
  exemption for `assets/` subdirectories, and production 404s (rather
  than falling through) on missing `/assets/` paths (serving-pages
  docs + live check, verified 2026-12-31). This is why FR-001 rejects
  HTML under `assets/` outright: a fingerprinted page's inbound
  extensionless links would break on every content change.
- SwiftSoup decodes character references in attribute values
  (`&#46;` → `.`) while `AssetTagScanner` compares raw bytes, and the
  HTML5 parser drops or recontextualizes markup differently than a
  byte scan (`<a>` inside `<select>`, `<![CDATA[` sections) — so the
  two can agree on a reference *count* while disagreeing on *which*
  reference was found. The post-write visible-text/plain-reference
  check in `HTMLAssetAnalyzer` is what catches those swaps (verified
  2026-12-31).
- Sibling-relative asset references (`./helper.js`, `url(font.woff2)`,
  `../img/a.png`, `new URL('module.wasm', import.meta.url)`) contain no
  `assets/` component and escaped the FR-003 sweep; the sweep now adds
  per-file relative needles for swept files under `assets/` via
  `AssetPlainPathMatcher.relativeNeedles`, with self, extensionless,
  and `.txt` exemptions per spec (verified 2026-12-31).
- Symbolic links under `assets/` whose targets are not regular files
  (directory links, broken links) never reach enumeration — the pass
  sees only regular files — so they are invisible to both fingerprinting
  and `assets check`; no such links exist in generated output today
  (accepted gap, verified 2026-12-31).
- CryptoKit was not previously imported anywhere in `Sources/`;
  `AssetNaming` now imports it for SHA-256 with no `Package.swift`
  change (verified 2026-12-31). Linux portability is unaffected:
  `Package.swift` declares `platforms: [.macOS("15")]`, so the package
  never targets Linux (the `canImport(FoundationNetworking)` guards
  elsewhere are defensive, not a supported platform).
- docs-21-dev builds via `generate-docc.yml`, not
  `build-slipstream.yml`, and has no `assets/` — the fingerprint and
  check steps are 21-dev-only today (verified 2026-12-31).
