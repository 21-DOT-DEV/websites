# Spec — 017 · Content-hashed asset filenames

Feature 017 · Status lives in [plan.md](./plan.md) · Evidence in
[research.md](./research.md)

## Summary

Files under a generated site's `assets/` directory are renamed to carry the
first 8 lowercase hex characters of their SHA-256 content hash
(`<name>-<hash>.<ext>`), and every HTML reference to them is rewritten to
the hashed name. The pass runs after site generation and Tailwind compilation
and before build verification, as `swift run util assets fingerprint`. A
companion command, `util assets check`, guards the end state: once the
production `_headers` file arms it by marking any `/assets/` path
`immutable`, every in-scope filename must carry a content-matching hash or
the build fails. The pilot
file is `copy.js`; the mechanism is designed for reuse on later assets.

A **fingerprinted filename** is defined once for the whole spec: a basename
of the form `<name>-<8 lowercase hex characters>.<ext>` — or
`<name>-<8 lowercase hex characters>` for a file with no extension — whose
embedded hash equals the SHA-256 of the file's own contents. Files already
in that form are left in place; everything else under `assets/` is renamed
into it.

## User journey

A returning visitor loads a page whose HTML references
`/assets/copy-d5698bd7.js`. When `copy.js` changes, the next build emits a new
hashed filename; the visitor's next normal page load fetches it — no hard
refresh, no `?v=` parameter (21.dev answers query-string asset URLs with a
301 to the plain URL — verified 2026-12-30 — so query-based cache busting
does not work here). With JavaScript unavailable or the script blocked,
copy controls simply stay hidden as before; a stale hashed filename that no
longer exists degrades the same way — the page remains fully readable.

**Independent test:** copy `Websites/21-dev`, run
`swift run util assets fingerprint --path <copy>`, and diff against the
original: only hashed filenames under `assets/` and their `src`/`href`
references may differ. Running it again must change nothing.

## Prioritized user scenarios

1. **P1 fresh asset delivery:** a real `copy.js` edit deployed to production
   reaches returning visitors on their next normal visit.
2. **P1 build safety:** any missed or malformed reference fails the build
   naming the file and value; nothing is written when validation fails.
3. **P1 idempotence:** repeat runs and CI retries are no-ops.
4. **P2 cache payoff:** once production conditions hold, `/assets/*` serves
   `immutable` caching and hashed files are never revalidated unnecessarily.

## Acceptance scenarios

1. **Given** `Websites/21-dev` containing `assets/copy.js` and one HTML
   reference, **when** fingerprint runs, **then** the file becomes
   `copy-<8 hex>.js`, the reference becomes `/assets/copy-<8 hex>.js`, and
   every other byte of every file is identical — covers FR-001, FR-002,
   FR-006.
2. **Given** a page whose code sample displays `src="/assets/copy.js"` as
   visible text, **when** fingerprint runs, **then** that text is untouched —
   covers FR-002, FR-003.
3. **Given** a leftover plain-path reference in any HTML attribute, inside
   an inline `<script>` or `<style>` element body, or in a
   CSS/JS/JSON/XML/webmanifest/`.txt` file — absolute, `./`, `srcset`, or
   query-string form —
   **when** fingerprint runs, **then** it fails naming the file and value
   and writes nothing — covers FR-003, FR-006.
4. **Given** an output tree with no `assets/` directory, **when** fingerprint
   runs, **then** it succeeds with a clear message — covers FR-007.
5. **Given** a headers file marking `/assets/*` `immutable` and an in-scope
   file whose name carries no hash, or whose embedded hash does not match
   its contents, **when** `util assets check` runs, **then** it fails —
   covers FR-008.
6. **Given** a second fingerprint run on already-fingerprinted output,
   **when** it executes, **then** nothing changes and it succeeds — covers
   FR-004.

## Functional requirements

- **FR-001** Hashed names follow `<name>-<first 8 lowercase hex characters of
  SHA-256>.<ext>` (e.g. `copy-d5698bd7.js`): the hash is inserted before the
  final extension, so `a.min.js` becomes `a.min-<hash>.js`, and an
  extensionless file takes a bare `-<hash>` suffix (`LICENSE` →
  `LICENSE-d5698bd7`). Subfolders are handled; a non-fingerprinted file
  keeps its full current stem — `copy-deadbeef.js` whose embedded hash
  does not match becomes `copy-deadbeef-<hash>.js`, not `copy-<hash>.js`;
  dotfiles are exempt because
  they are never served (the generator already strips `.DS_Store`-class
  metadata and Cloudflare Pages does not serve dotfiles or dot-directories —
  see the `_redirects` note), and files matching the fingerprinted-filename
  definition (embedded hash equals contents) are left in place. Every other
  file under the output's `assets/` directory is renamed into the
  fingerprinted form; nothing outside `assets/` is touched.
- **FR-002** References are rewritten only where a real HTML tag's `src` or
  `href` attribute value exactly equals the asset's root-relative path.
  Every other byte of the page stays identical: parsing with SwiftSoup to
  locate references is permitted, but the document is never written back
  through a serializing parser (see
  `Development/Handoffs/slipstream/renderer-text-fidelity.md`). The write
  approach of `LinkRewriter`/`CanonicalFixer` is explicitly not reused.
- **FR-003** The build fails, naming the file and value, if a plain asset
  path remains in any HTML attribute or inline `<script>`/`<style>` element
  body, or in any CSS, JS, JSON, XML, webmanifest, or plain-text (`.txt`)
  file — including absolute-URL, `./`-relative, `srcset`, and
  query-string forms. Mentions in visible page text are not failures.
- **FR-004** Repeat runs change nothing and succeed: files already in
  fingerprinted form are skipped before any rename or rewrite is computed.
- **FR-005** When the plain file is present, older hashed copies of it are
  removed. A stale-copy candidate is a file already in fingerprinted form
  whose name minus its `-<8 hex>` segment and extension equals the plain
  file's — `copy-<hash>.js` for `copy.js`, `LICENSE-<hash>` for `LICENSE` —
  whose embedded hash matches its own contents, and which is not the
  fingerprinted name computed for that plain file in this run (a retry
  after a partial run must never delete the asset it just produced). A
  lookalike that fails the hash check is never deleted, and a file
  deliberately crafted to mimic the form is indistinguishable from a real
  hashed copy (accepted). Two assets where one name contains the other
  must both survive correctly.
- **FR-006** Everything is computed and validated before anything is
  written. Write order: hashed asset files, then pages, then removal of the
  plain files.
- **FR-007** A missing `assets/` directory succeeds with a clear message.
- **FR-008** `util assets check --path <output> [--headers <file>]` defaults
  `--headers` to `<output>/_headers` and fails when that file cannot be
  read. The check is armed when the headers file contains any rule whose
  path pattern matches a path under `/assets/` — `/assets/*`, `/*`, or a
  narrower `/assets/copy*` all count — and whose `Cache-Control` value
  contains `immutable`. While armed, every file under `assets/` in
  FR-001's scope — that is, every non-dotfile — must carry the
  fingerprinted form with a matching hash; a plain `copy.js` fails
  exactly like a mismatched hash. When no such rule exists, the check
  passes.
  CI runs it as its own workflow step after `_headers` selection and
  fingerprinting, always against `Resources/<site>/_headers.prod` so pull
  requests are checked against the production policy — including the step-4
  pull request that introduces `immutable`. Removing the fingerprint step
  therefore fails the build once `immutable` is in the production policy.
- **FR-009** Never hash the share image, favicons, web manifest,
  `robots.txt`, `llms.txt`, or `well-known/` files. `style.css`,
  `images/`, and `svg/` remain out of scope for this spec (see
  [Non-goals](#non-goals)).

## Measurable outcomes

- **SC-001** After a real `copy.js` edit is deployed to production, a
  browser that loaded the page before the edit receives the new hashed
  script on its next normal visit — no forced refresh. Preview does not
  count: preview HTML carries `max-age=300, stale-while-revalidate=86400`
  (`_headers.dev`), so a returning-visitor test there would not exercise
  production's revalidate-every-load behavior.
- **SC-002** Two builds of identical content produce identical hashed
  filenames.
- **SC-003** A made-up hashed name under `/assets/` returns 404 with
  `no-store`, matching existing missing-file behavior — verified
  2026-12-30: Cloudflare Pages does not apply `/assets/*` header rules to
  404 responses, so the `immutable` policy never reaches a missing file
  and stale-hash misses keep self-healing.
- **SC-004** `util assets check` runs in CI as a separate step after
  fingerprinting, invoked with
  `--headers Resources/<site>/_headers.prod` on every build.
- **SC-005** Step 4 (immutable `/assets/*`) ships only when SC-001 through
  SC-004 all hold in production; otherwise it moves to the roadmap backlog
  and the spec closes at step 3's goal.

## Edge cases

- **Stale-hash window:** production HTML is served
  `Cache-Control: public, max-age=0, must-revalidate` with a per-page ETag
  (Cloudflare Pages' default — `_headers.prod` deliberately omits
  `Cache-Control` on `/*`), so a returning visitor revalidates HTML on every
  load and the window where cached HTML can reference a since-removed hash
  is roughly the page-load interval, not minutes. A deploy landing
  mid-load can still 404 the script; copy controls stay hidden and the page
  remains fully readable — accepted, documented in research.md. Preview
  HTML is the opposite (`max-age=300` + `stale-while-revalidate`), which is
  why SC-001 is production-only.
- **Pre-`immutable` enforcement gap:** until a pull request sets
  `immutable` in `_headers.prod`, `assets check` is inert on every build —
  including one that removes the fingerprint step, which then just returns
  assets to today's daily caching. Accepted: the guard exists to protect
  the `immutable` invariant, and its strictness stays coupled to it so
  rollback stays a two-step revert.
- **Dotfiles vs `immutable`:** FR-001's dotfile exemption is safe under the
  `/assets/*` `immutable` wildcard because exempt files are never served —
  the generator strips `.DS_Store`-class metadata and Cloudflare Pages does
  not serve dotfiles or dot-directories (and 404s get `no-store` per
  SC-003), so the policy cannot reach them in practice.
- **`?v=` query strings:** rejected as a mechanism — 21.dev answers them
  with a 301 to the plain URL (verified 2026-12-30 for `/favicon.ico?v=1`
  and `/static/style.css?v=2`), so they provide no cache busting; favicon
  `?v=` params are a known dead pattern left for follow-up.
- **Name collisions in cleanup:** `copy-abc12345.js` and
  `copy-abc12345.min.js`, or `app-<hash>.js` vs `app-<hash>2.js`, must not
  confuse stale-copy detection; the hash must match contents, not just
  shape.
- **Reference forms:** `srcset` candidates, protocol-relative URLs, and
  uppercase-escaped paths are covered by the FR-003 failure sweep rather
  than rewritten.

## Non-goals

- `style.css` — requires stable component-CSS ordering
  (`style-collection-propagation.md` handoff), a workflow that stops
  requiring `static/style.css` by name, and reconciliation with the
  relative-stylesheet rule (ADR 0003) first.
- `built-with-slipstream.svg` — designated the next spec's pilot despite
  living under `svg/`; the `svg/` exclusion below binds this spec only.
- `images/`, remaining `svg/` files, favicons, share image, web manifest,
  `robots.txt`, `llms.txt`, `well-known/` — never hashed.
- Removing the dead `?v=` favicon parameters — follow-up only.
- Changes to Slipstream — the pass is post-generation, per ADR 0006's
  precedent and the settled build-order constraint.

## Independent verification

- `swift test` — unit tests in `Tests/UtilLibTests/Assets/` and command
  tests in `Tests/UtilIntegrationTests/` through public APIs only (no
  `@testable` in new files, ADR 0007).
- Generate → fingerprint a copy → diff: only hashed names and their
  references change; rerun is a no-op; `util links check` passes on the
  fingerprinted tree.
- `plans --check`, `vale`, and the local nginx view per the plan.
- Production gates SC-001–SC-004 are maintainer-performed after deploys.
