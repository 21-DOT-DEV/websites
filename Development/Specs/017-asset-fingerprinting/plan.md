---
feature: 017
title: Content-hashed asset filenames
phase: 3 · Performance & Delivery Optimization
status: In Progress
updated: 2026-12-31
adrs: [0003, 0004, 0005, 0006, 0007]
---

# Content-hashed asset filenames

## Goal

When a file under a generated site's `assets/` directory changes, returning
visitors receive the new version on their next normal page load. The pilot
is `copy.js`; the mechanism is built for reuse on later assets, so
correctness and easy rollback matter more than speed. Requirements:
[spec.md](spec.md); ordered work: [tasks.md](tasks.md); evidence:
[research.md](research.md).

## Approach

1. **Fingerprint engine in `Sources/UtilLib/Assets/`** (ADR 0004): CryptoKit
   SHA-256 truncated to 8 lowercase hex characters; rename every non-
   fingerprinted file under the output's `assets/` to
   `<name>-<hash>.<ext>` (bare `-<hash>` when extensionless; files already
   matching that form with a correct hash are skipped — that predicate is
   what idempotence rests on); rewrite
   only `src`/`href` attribute values inside real HTML tags that exactly
   equal the asset's root-relative path — byte-preserving, never
   `document.html()` (serializer caveat in
   `Development/Handoffs/slipstream/renderer-text-fidelity.md`). SwiftSoup
   exposes no source offsets (verified in the checkout), so it supplies
   the authoritative sets — rewrite candidates (`src`/`href` values equal
   to renamed paths or to the de-hashed names of files already in
   fingerprinted form, which is what lets a retry converge) and FR-003
   failures (every attribute value and
   inline `<script>`/`<style>` body still naming a plain path) — while a
   purpose-built tag scanner tracks byte ranges only to position the
   rewrites; the scanner and SwiftSoup must agree on the candidate set
   or the build fails. A `src="/assets/copy.js"` inside visible `<code>`
   text is byte-identical to a real attribute and must never be
   rewritten (acceptance scenario 2); after writing, each page's visible
   text must compare identical as a guard against scanner
   misclassification. Fail
   naming file and value on any remaining plain-path reference in HTML
   attributes or inline `<script>`/`<style>` bodies, or in
   CSS/JS/JSON/XML/webmanifest/`.txt` files; remove stale hashed copies —
   fingerprinted-form files whose hash-stripped stem and extension match
   the plain file's, excluding the name computed for it this run — only
   when a filename's hash matches its contents; compute and
   validate everything
   before writing hashed files atomically, then
   pages, then stale hashed copies, then plain files — plain files are
   removed last so every interruption leaves them in place and a retry
   converges; missing
   `assets/` succeeds with a clear message.
2. **`util` subcommands** (ADR 0004): `swift run util assets fingerprint
   --path <output> [--dry-run]` and `swift run util assets check --path
   <output> [--headers <file>]` — `--headers` defaults to `<output>/_headers`, a
   missing or unreadable file fails, and the check is armed when any
   headers rule matching a path under `/assets/` sets `immutable`
   (broader `/*` or narrower `/assets/copy*` patterns count), failing when
   any in-scope filename lacks a content-matching hash.
3. **CI wiring**: a fingerprint step and an `assets check` step in
   `build-slipstream.yml` after "Compile Tailwind CSS" and before "Verify
   build output" — the check runs as
   `swift run util assets check --path "Websites/${website}" --headers
   "Resources/${website}/_headers.prod"` on every build, so pull requests
   are always validated against the production header policy (the workflow
   already computes `resources_dir` per site; no preview/production
   branching). `21-DEV.yml` path filters gain `Sources/UtilLib/**` and
   `Sources/util/**` (the docs-21-dev workflow already lists them). Both
   steps self-skip on sites without `assets/`; the check is inert until a
   headers rule matching an `/assets/` path sets `immutable` — before that
   PR, removing the
   fingerprint step still passes everywhere, which is accepted because
   unhashed assets then just mean today's daily caching.
4. **Documentation truthfulness**: `README.md`'s header-policy table
   corrected to actual values (21.dev HTML serves `max-age=0,
   must-revalidate`, not the claimed `max-age=300`; `/static/*`,
   `/assets/*`, `/images/*` are daily-cached, not `immutable`; the docs
   row's "5-minute cache" HTML claim is likewise `must-revalidate`),
   `Development/Specs/003-cloudflare-headers/quickstart.md`'s stale curl
   expectations, and the `_headers.prod` comment that misdescribes HTML
   caching as "heuristic" (it is `must-revalidate`). Roadmap/backlog
   entries that plan `?v=` + `immutable` corrected (query busting 301s on
   21.dev — verified). Root `AGENTS.md` util subcommand list; generated
   spec index via the `plans` tool, never by hand.
5. **Rollout** (deploys are maintainer-run): step 1 command+tests; step 2
   CI wiring → preview check; step 3 real `copy.js` edit → returning-
   visitor proof (SC-001, the spec's goal); step 4 conditional — only when
   SC-001 through SC-004 hold in production, `/assets/*` becomes
   `public, max-age=31536000, immutable` in `_headers.prod` alone, the
   stale comment is corrected, and the README's `/assets/*` row is
   updated. The `assets check` guard is already in CI since step 2, so the
   step-4 pull request is itself checked against the `immutable` policy it
   introduces. Rollback: revert the cache header first (the check goes
   inert), then remove the build steps.

## Verification

- `nocorrect swift build` and `nocorrect swift test`
- `nocorrect swift run 21-dev`, then the Tailwind command from `AGENTS.md`;
  copy `Websites/21-dev` to a scratch path, run
  `nocorrect swift run util assets fingerprint --path <copy>`, diff (only
  hashed names + references differ), rerun on the copy (no changes), then
  `nocorrect swift run util links check --path <copy>` — the link check
  must target the fingerprinted tree, not the untouched original
- `nocorrect swift run util assets check --path <copy> --headers
  Resources/21-dev/_headers.prod` — inert pass today (no `immutable`
  marker); repeat against a scratch headers file that marks `/assets/*`
  `immutable` to see it pass on the fingerprinted copy and fail on the
  untouched original
- Local viewing: serve the fingerprinted copy itself —
  `docker run --rm -d -p 8080:80 -v "<copy>:/usr/share/nginx/html"
  nginx:alpine` — and browse `http://localhost:8080`, so the browser
  exercises the hashed `src`, not the untouched tree
- `vale Development/ADRs Development/Specs`;
  `nocorrect swift run --package-path Development/Tools plans --check`
- Maintainer gates after each deploy: preview loads the hashed script and
  copying works (`curl -s` the page and inspect the body for the hashed
  `src`; `curl -sI` the hashed asset itself for its headers); returning
  visitor receives the new script after a real `copy.js` edit; the four
  step-4 production conditions; `assets check` confirmed running as its
  own CI step

## Test summary

Adds `Tests/UtilLibTests/Assets/` unit tests (naming/hash-stability and
skip rule, byte-identical pages apart from references, visible-text
`src=` untouched, scanner/SwiftSoup candidate disagreement fails
closed, post-write visible-text guard, every FR-003 failure form
including inline `<script>`/`<style>` bodies writing nothing,
idempotence, stale-copy
removal including hash-mismatch keep, name-containment pairs,
subfolder/`a.min.js`/extensionless/dotfile handling, missing `assets/`
message, fingerprinted-filename predicate edges, interrupted-run
convergence states, a real page-write failure leaving plain files in
place, HTML under `assets/` banned in every form (self-contained,
nested `index.html`, already-hashed name, `.HTM`), percent-encoded
and `\/`-escaped references detected including fully-encoded URLs,
non-ASCII boundaries, post-write guard branches reached through
entity-decoding/parser divergences) and
`Tests/UtilIntegrationTests/` command tests (happy path, failure exit
codes, `assets check` against a headers file marking `/assets/*`
immutable — including a preview-shaped tree checked against the
production policy file, an `https://` absolute-URL rule, a narrow
`/assets/copy*` rule, and repeated `Cache-Control` lines joined as
Pages joins them — default
`--headers` resolution, missing or
unreadable policy file failing, relative `--path`, plan lines
suppressed on failure).

## Tasks

- [ ] Owner: maintainer — after step-2 deploy, confirm the preview loads
  the hashed script and copying works. Exit: P256K copy buttons function
  against `/assets/copy-<hash>.js`; verify with `curl -s` on the preview
  URL showing the hashed `src` in the response body.
- [ ] Owner: maintainer — after a real `copy.js` edit deploys to
  production, confirm a returning browser receives the new hashed script
  on its next normal visit (SC-001). Exit: observed fetch of the new
  hashed filename without forced refresh.
- [ ] Owner: maintainer — evaluate the four step-4 production conditions
  (SC-001–SC-004; SC-004 is already satisfied by the step-2 CI step
  running against `_headers.prod`). Exit: all hold → ship step 4; any
  fails → move step 4 to `Development/Roadmap/backlog.md` and mark this
  spec Implemented.

## Companion files

- `spec.md` — FR-001–FR-009 requirements, SC-001–SC-005 outcomes,
  acceptance scenarios, edge cases, non-goals.
- `tasks.md` — ordered rollout work in review-slice groups.
- `research.md` — evidence behind hash-in-filename over `?v=`, the
  measured stale-hash window, the check-guard design, and the
  pre-`immutable` enforcement gap.
