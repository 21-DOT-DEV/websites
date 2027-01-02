# Tasks — 017 · Content-hashed asset filenames

Ordered work for [the plan](./plan.md); requirements cited as `FR-NNN` /
`SC-NNN` from [spec.md](./spec.md); evidence in
[research.md](./research.md). Rollout steps 2–4 need maintainer-run deploys;
each stops for review before the next starts.

## Fingerprint engine

- [x] T001 [P] `Sources/UtilLib/Assets/` fingerprint engine — naming,
  fingerprinted-filename predicate and skip rule, byte-range rewrite
  positioning via a tag scanner whose candidate set SwiftSoup supplies
  authoritatively (failures need no offsets), completeness validation
  (HTML attributes and inline `<script>`/`<style>` bodies,
  CSS/JS/JSON/XML/webmanifest/`.txt`), post-write visible-text guard,
  stale-copy
  cleanup (hash-stripped stem match, computed target excluded), write
  ordering, missing-`assets/` path · `Sources/UtilLib/Assets/`
- [x] T002 `util assets fingerprint --path <output> [--dry-run]` and
  `util assets check --path <output> [--headers <file>]` subcommands;
  `--headers` defaults to `<output>/_headers`, missing/unreadable fails,
  enforcement only when a rule matching an `/assets/` path sets
  `immutable` ·
  `Sources/util/Commands/AssetsCommand.swift`, `Sources/util/Util.swift`
- [x] T003 Unit tests through public APIs — naming/stability and skip
  rule, byte-identity, visible-text `src=` untouched, scanner/SwiftSoup
  candidate disagreement fails closed, post-write visible-text guard,
  every FR-003 failure form, idempotence, stale-copy rules including a
  retry-after-partial-run that must not delete the computed target,
  name-containment pairs, edge filenames, missing dir ·
  `Tests/UtilLibTests/Assets/`
- [x] T004 Command tests — happy path on a fixture tree, failure exit
  codes, `assets check` against an immutable-marking headers file
  (including a preview-shaped tree checked against the production policy
  file, and armed-rule edges: `/*` and `/assets/copy*` patterns both
  enforce), default `--headers` resolution, missing/unreadable policy
  file · `Tests/UtilIntegrationTests/`

**Checkpoint:** `swift run util assets fingerprint --path <copy of
Websites/21-dev>` changes only hashed names and their references; a second
run is a no-op; every failure form writes nothing; `swift test` green.

## Documentation truthfulness

- [x] T005 [P] Correct caching claims to measured values — `README.md`'s
  21.dev row in full: HTML prod cell (`max-age=0, must-revalidate`, not
  `max-age=300`), the "Preview: same minus HSTS" claim (preview HTML is
  `max-age=300, stale-while-revalidate=86400` — the reverse), the assets
  cell (`/static/*` `/assets/*` `/images/*` daily-cached, not `immutable`),
  and the "`.json` + `/.well-known/*` `no-store`" claim (no `.json` rule
  exists in the 21-dev headers); the docs row's "5-minute cache" HTML
  claim; `Development/Specs/003-cloudflare-headers/quickstart.md`'s stale
  curl expectations (`max-age=300` HTML, `immutable` `style.css`); the
  stale caching comments in `Resources/21-dev/_headers.prod` ("heuristic
  caching" + ETag misattributed to `functions/_middleware.ts`, which
  computes no ETags — Pages auto-emits them; actual: `must-revalidate`)
  and its `?v=` cache-busting comment (query busting 301s — verified),
  the matching `?v=` comment in `Resources/21-dev/_headers.dev`, the same
  stale comment block and self-contradictory catch-all claim in
  `Resources/docs-21-dev/_headers.prod`; correct roadmap/backlog `?v=` +
  `immutable` plans; bring root `AGENTS.md`'s util subcommand list fully
  current (add `assets` and the already-missing `vitals`); regenerate the
  spec index · `README.md`,
  `Development/Specs/003-cloudflare-headers/quickstart.md`,
  `Resources/21-dev/_headers.prod`, `Resources/21-dev/_headers.dev`,
  `Resources/docs-21-dev/_headers.prod`, `Development/Roadmap/README.md`,
  `Development/Roadmap/backlog.md`, `AGENTS.md`,
  `Development/Specs/README.md`

**Checkpoint:** docs describe shipped behavior; `plans --check` and `vale`
clean.

## CI wiring — rollout step 2

- [x] T006 [P] Fingerprint step in `build-slipstream.yml` after "Compile
  Tailwind CSS", before "Verify build output" ·
  `.github/workflows/build-slipstream.yml`
- [x] T007 `assets check` as its own step right after fingerprinting,
  invoked `swift run util assets check --path "Websites/${website}"
  --headers "Resources/${website}/_headers.prod"` on every build — inert
  until a headers rule matching an `/assets/` path sets `immutable` ·
  `.github/workflows/build-slipstream.yml`
- [x] T008 [P] Add `Sources/UtilLib/**` and `Sources/util/**` to `21-DEV.yml`
  path filters · `.github/workflows/21-DEV.yml`

**Checkpoint:** preview artifact contains the hashed script and the check
step runs against the production policy file; maintainer confirms the
script loads and copying works (plan.md Tasks item 1).

## Production proof — rollout step 3

- [ ] T009 Real `copy.js` edit, redeployed to production; maintainer
  confirms a returning browser gets the new hashed script on its next
  normal visit (SC-001) · maintainer-performed

**Checkpoint:** SC-001 observed — the spec's goal is met; spec may close
here if step 4 is declined.

## Immutable caching — rollout step 4, conditional

Gate: SC-001–SC-004 all hold in production (SC-004 is already satisfied —
the check has run against `_headers.prod` since step 2). If any fails
because of hashing itself, fix that first; if the maintainer declines step
4, move it to `Development/Roadmap/backlog.md` and mark the spec
Implemented.

- [ ] T010 `_headers.prod`: `/assets/*` → `public, max-age=31536000,
  immutable`; update the "daily caching until filenames are hashed" comment
  so it no longer covers `/assets/*`; leave `/static/*`, `/images/*`, and
  `_headers.dev` alone · `Resources/21-dev/_headers.prod`
- [ ] T011 Update only the `/assets/*` portion of the header-policy table ·
  `README.md`

**Checkpoint:** production serves `immutable` on `/assets/*` only, and
SC-002–SC-004 verified — spec Implemented.
