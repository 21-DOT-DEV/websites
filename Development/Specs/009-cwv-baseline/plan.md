---
feature: 009
title: Core Web Vitals baseline via synthetic + edge measurement
phase: 3 · Performance & Delivery Optimization
status: In Progress
updated: 2026-12-15
adrs: [0004]
---

# Core Web Vitals baseline via synthetic + edge measurement

## Goal

Produce a recorded, reproducible performance baseline for `21.dev` and
`docs.21.dev` before CWV optimization work (Phase 3 Feature 3) and CI
performance budgets (Feature 8). This is the roadmap's Priority Tiers Now 1
item. It originated as the "CWV field baseline" candidate ranked #4 in
`Development/Research/roadmap-prioritization-2026-11.md`, and is rescoped on
measured reality: neither origin qualifies for CrUX field data
(traffic below the unpublished eligibility threshold — verified against the
public dataset, which renders both origins empty), Search Console's CWV
report has no API, and first-party/RUM JavaScript is ruled out (SC-005 —
the sites still serve DocC's JS bundle and a platform-injected Cloudflare
beacon today; `research.md` D2). The baseline therefore records
**synthetic (controlled-lab) measurements plus edge-measured timing**,
with the missing field data recorded as a first-class finding rather than
assumed.

## Approach

1. `util vitals baseline` collects, per site:
   - **Cloudflare Observatory** — trigger + poll `speed_api/pages/{url}/tests`
     per key page; reports Lighthouse lab metrics (LCP, CLS, FCP, SI, TBT,
     TTFB, performance score) for mobile and desktop in one test.
   - **PageSpeed Insights API** — five timestamp-distinct `runPagespeed`
     analyses per URL × mobile/desktop; the same lab metrics from a second
     instrument (the same API Ahrefs Site Audit reads), aggregated
     independently per metric with explicit coverage. A measurement
     coordinator — not the one-shot API client — owns cache-aware spacing,
     duplicate-timestamp replacement, bounded transient retries, and a
     round-robin concurrency pool that lets other pages use one cell's
     cache-spacing wait.
   - **CrUX API** — `records:queryRecord` per origin for the all-device
     aggregate plus explicit phone and desktop populations. Only CrUX's
     canonical machine-readable 404 is the insufficient-data finding;
     successful records keep collection-period provenance and aggregate
     device mix. A lookup coordinator retries only transient transport or
     service failure because same-day content cannot freshen within a run.
   - **Edge TTFB** — `httpRequestsAdaptiveGroups` GraphQL
     (`edgeTimeToFirstByteMs` + `originResponseDurationMs` quantiles, 28-day
     window clamped to the dataset's plan limits) per host; the one
     vitals-adjacent metric observable at the edge. Degrades gracefully where the plan doesn't expose timing fields.
2. Credentials resolve flag → env → macOS Keychain → file
   (`~/.config/util/credentials.json` — file 0600, containing directory
   0700); `util vitals credentials store|show|delete`
   manages both stores. Secrets are never accepted as command-line values
   (shell history/process listing leak) — store reads from `--from-file`,
   piped stdin, or an interactive prompt.
3. Emits `baseline.json` (machine-readable, `schemaVersion`-stamped — schema
   in `contracts/`) and `baseline.md` (human-readable) into this spec
   directory: a dated observation, not a `budget.json`. The budgets feature
   (Phase 3 F8) derives the CWV/edge portion of the real threshold file from
   it later; artifact-size thresholds are ratified in that feature's own spec.
4. `--dry-run` emits the pending-structure artifacts with no network calls
   and refuses to overwrite a non-pending baseline — the CI-verifiable
   slice; the credentialed run is the maintainer step.
5. Page set: origin root + top sitemap URLs per site in document order
   (default 10 total, `--max-pages`, `--url` overrides, `--site` restricts;
   an unusable sitemap falls back to the root alone). Observatory one-off
   quota is plan-limited — N is deliberately small.

## Design

This spec handles secret material, so the diagram that exposes its real
risk is the credential data-flow — which paths a secret may take in, which
order it resolves out, and the sinks it must never reach:

```mermaid
flowchart TD
    subgraph stores["Persistent stores — inside the trust boundary"]
        F["~/.config/util/credentials.json<br/>mode 0600 enforced"]
        K["macOS Keychain<br/>service dev.21.websites.util"]
    end

    IN["<code>credentials store</code><br/>stdin pipe · --from-file · prompt<br/>— never a CLI argument"]
        -->|"secret value"| F
    IN -->|"secret value"| K

    FLAG["--…-file flag"] -->|"secret value (file contents)"| R["<code>resolve()</code><br/>flag → env → Keychain → file"]
    ENV["env vars<br/>CLOUDFLARE_API_TOKEN · GOOGLE_API_KEY · CLOUDFLARE_ZONE_ID"] -->|"secret value"| R
    F -->|"secret value"| R
    K -->|"secret value"| R

    R -->|"secret value"| AUTH["Authorization: Bearer (Cloudflare)<br/>X-Goog-Api-Key (Google)"]
    AUTH -->|"credentials in headers over TLS"| APIS["api.cloudflare.com<br/>googleapis.com · chromeuxreport"]

    R -.->|"must never flow to"| NEVER["argv · stdout/logs<br/>baseline.json / baseline.md"]
```

The collection flow (CrUX probe → edge TTFB → Observatory + repeated PSI
per page → artifacts) is prose-reviewable in `contracts/api.md`. Two
invariants govern it: every source degrades to a *recorded* gap rather than
a failure, and measurement evidence must not be stronger than the underlying
samples — cached PSI responses, partial metric coverage, and rejected
attempts remain visible instead of being compressed into a single score.

## Verification

- `nocorrect swift build` and `nocorrect swift test --filter Vitals` green.
- `nocorrect swift run util vitals baseline --dry-run` writes valid pending
  artifacts offline.
- Authorized Google proof (maintainer, after key provisioning):
  `RUN_LIVE_GOOGLE_CHECK=1 nocorrect swift test --filter
  VitalsGoogleLiveVerificationTests` demonstrates immediate PSI cache replay,
  spaced distinct analysis timestamps, live CrUX population parsing, and the
  canonical no-data shape without printing the key.
- Credentialed run (maintainer): `nocorrect swift run util vitals baseline`
  produces complete `baseline.json` + `baseline.md` for both sites, with
  distinct PSI analysis timestamps demonstrated in the recorded samples.

## Test summary

- +~300 tests covering: request builders (Observatory REST, GraphQL, PSI,
  CrUX), response parsers (success + error + insufficient-data paths),
  credential resolution precedence (flag → env → Keychain → file), file
  store permission enforcement, repeated-measurement deduplication/retry/
  aggregation behavior, and JSON/markdown report rendering.

## Tasks

- [ ] **Maintainer** — provision a Cloudflare API token (**Zone →
  Settings → Write** + **Zone → Analytics → Read** for the `21.dev` zone —
  `httpRequestsAdaptiveGroups` is zone-scoped, so Account-level Analytics
  does not cover it) and a Google API key (PageSpeed Insights API +
  Chrome UX Report API enabled). Exit: `nocorrect swift run util vitals
  credentials store` per secret, then `credentials show` reports all three
  keys as set (values masked).
- [ ] **Maintainer** — first live baseline run. The Google proof half is
  already green — `RUN_LIVE_GOOGLE_CHECK=1 nocorrect swift test --filter
  VitalsGoogleLiveVerificationTests` passed against the live service with
  the provisioned key, proving spaced distinct PSI timestamps and CrUX's
  canonical no-data shape. Exit: `nocorrect swift run util vitals baseline`
  exits 0; `baseline.json` shows `status: complete|partial` covering both
  sites; retained PSI samples prove distinct analysis timestamps or record
  reduced coverage; commit the generated artifacts.
- [ ] **Maintainer** — paste the PSI key into Ahrefs Site Audit crawl
  settings for both projects and enable scheduled crawls. Exit: the date
  is recorded in `baseline.md`'s maintainer table.
- [ ] **Maintainer** — record the Search Console CWV report status for
  both properties in `baseline.md` (dashboard check, no API). Exit:
  `baseline.md`'s GSC rows are ticked with a date; quarterly recheck noted.

## Companion files

- `spec.md` — numbered requirements (FR-NNN) and success criteria (SC-NNN).
- `research.md` — the evidence behind the synthetic + edge design.
- `contracts/api.md` — the four external API surfaces and their auth.
- `contracts/baseline-schema.md` — the `baseline.json` shape.
- `baseline.md` / `baseline.json` — the recorded observation (pending until
  the first credentialed run).
