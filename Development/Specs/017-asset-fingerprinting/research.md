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
