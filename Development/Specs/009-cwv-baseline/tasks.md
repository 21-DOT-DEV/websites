# Tasks — 009 · Core Web Vitals baseline (synthetic + edge)

Ordered work for [the plan](./plan.md); requirements cited as `FR-NNN` from
[spec.md](./spec.md); rationale in [research.md](./research.md).

Format: `- [ ] TNNN [P?] what lands · files`. Groups are review slices — the
section of diff a reviewer reads in one pass. An old draft implementation
remains in the git stash list, but it predates the corrected credential,
Observatory-result, and repeated-measurement contracts; it is historical
reference material only and must not be restored wholesale. A second stash —
"009-cwv-baseline: convention + guide edits (held for separate commit)" —
holds four unrelated guide edits for a separate maintainer commit. Reference
stashes by name via `git stash list` — indices shift as new stashes land.
Tests ride with their code (red → green per constitution II).

## The spec itself — ships as one coherent doc set

- [x] T001 [P] This spec + companions + regenerated specs index ·
  `Development/Specs/009-cwv-baseline/{plan,spec,research,tasks}.md`,
  `contracts/{api,baseline-schema}.md`, `baseline.{json,md}`,
  `Development/Specs/README.md`
- [x] T002 [P] Convention alignment this spec adopts — `tasks.md` template
  (lands in this doc set); the `Development/AGENTS.md` review-slice rule and
  `constitution.md` §II Design-Diagrams / spec-review-gate edits live in the
  conventions stash named above, held for a separate commit ·
  `Development/Specs/_template/tasks.md`

**Checkpoint:** `swift run --package-path Development/Tools plans --check`
green; spec approved by maintainer. (Doc-set exemption: one coherent
document set lands together — named in the PR description.)

## The artifact model — ~250 authored lines

- [x] T003 [P] Vitals artifact models — `LabMetrics` / `FormFactorResult` /
  `PageLabResult` / `ObservatoryPageResult` / `CruxOriginResult` /
  `EdgeTtfbResult` / `VitalsBaseline` Codable types matching
  `contracts/baseline-schema.md` (FR-006); `null` for failed metrics,
  never zero; Observatory carries per-form-factor `{metrics, error}` so a
  failed call/report is attributable, while PSI's richer repeated-measurement
  shape lands with T010 ·
  `Sources/UtilLib/Vitals/Models/` (one file per type)
- [x] T004 [P] `SitemapPageSet` — `<loc>` extractor for the top-N page
  set (FR-008; same regex approach as `SitemapValidator`) ·
  `Sources/UtilLib/Vitals/SitemapPageSet.swift`
- [x] T005 Extractor tests — sitemap `<loc>` order and cap (model
  suites landed with T003 under `Tests/UtilLibTests/Vitals/`) ·
  `Tests/UtilLibTests/Vitals/SitemapPageSetTests.swift`

**Checkpoint:** `nocorrect swift test --filter Vitals` green; the committed
`baseline.json` placeholder round-trips through the model.

## The credential store — ~260 authored lines

- [x] T006 [P] `CredentialStore` — `resolve()` chain explicit-file → env →
  Keychain → file store (FR-005, order re-derived: the `security(1)`
  subprocess backend makes Keychain reads prompt-free from unsigned
  binaries, retiring the file-first rationale);
  `~/.config/util/credentials.json` with 0600 enforced (containing
  directory 0700) and
  insecure-permission refusal — refused on read; the containing directory
  self-heals on store (a loose file itself still refuses);
  `KeychainBackend` protocol seam (read/store/delete/exists) backed by
  `security(1)` generic-password CRUD under `#if os(macOS)` — writes via
  `security -i` stdin so secrets never enter argv; `notFound` error names
  the provisioning path · `Sources/UtilLib/Vitals/CredentialStore.swift`,
  `Sources/UtilLib/Vitals/KeychainBackend.swift`,
  `Sources/UtilLib/Vitals/SecurityCLIKeychainBackend.swift`
- [x] T007 Store tests — each layer wins over the next, env override
  injection, file permissions refused (file 0600 and directory 0700),
  malformed file, missing key error text (SC-004); the `KeychainBackend`
  protocol lets unit tests fake a hit and prove Keychain-over-file
  precedence plus couldn't-answer degradation (the env-gated
  `liveKeychainRoundTrip` check covers the `security(1)` subprocess path
  against a throwaway keychain — run with
  `RUN_LIVE_KEYCHAIN_CHECK=1 nocorrect swift test --filter liveKeychainRoundTrip`;
  verified: store→exists→read→delete→exists all pass; a failed `add`
  inside `security -i` can't be trusted to report its status, which is
  why `store` verifies post-write) ·
  `Tests/UtilLibTests/Vitals/CredentialStore/`

**Checkpoint:** precedence proven layer by layer; no secret ever logged;
non-0600 file refused.

## Cloudflare services — ~930 authored lines

- [x] T008 `ObservatoryService` — availabilities / start-test / poll
  request builders, test-result and error-envelope parsers, GraphQL
  `httpRequestsAdaptiveGroups` edge-TTFB query + parse with graceful
  `unavailable` on plan-gated datasets; per-report `jsonReportUrl`
  provenance is preserved without treating it as an archive (FR-001,
  FR-004) ·
  `Sources/UtilLib/Vitals/ObservatoryService.swift` +
  `ObservatoryService+EdgeAnalytics.swift`
- [x] T009 Service tests — builders emit the wire shapes pinned in
  `contracts/api.md`; parse success / `FAILED` / error-envelope /
  plan-gated fixtures; zero network ·
  `Tests/UtilLibTests/Vitals/Observatory/`

**Checkpoint:** every built request matches `contracts/api.md`; FAILED
tests surface as per-page errors, not thrown failures.

## Google services — corrective repeated-measurement slice

- [x] T010 `PageSpeedService` + `CruxService` +
  `PageSpeedMeasurementCoordinator` + `CruxMeasurementCoordinator` —
  one-shot PSI parsing with structured evidence and transient/permanent
  classification; CrUX all/phone/desktop requests with canonical-404
  recognition, collection-period provenance, and aggregate device mix;
  repeated-sampling artifact models; coordinator cache spacing,
  duplicate-timestamp and exact-evidence replacement, bounded retries, per-metric
  upper-median aggregation, and CrUX transient-only lookup retries
  (FR-002, FR-003). **Completion evidence: authorized live access proved
  distinct PSI analysis timestamps without exposing credentials** (SC-003).
  The skipped-by-default proof
  harness is `RUN_LIVE_GOOGLE_CHECK=1 nocorrect swift test --filter
  VitalsGoogleLiveVerificationTests` after provisioning a key ·
  `Sources/UtilLib/Vitals/GoogleVitalsServices.swift`,
  `Sources/UtilLib/Vitals/PageSpeedMeasurementCoordinator.swift`,
  `Sources/UtilLib/Vitals/CruxMeasurementCoordinator.swift`,
  `Sources/UtilLib/Vitals/MeasurementSupport.swift`,
  `Sources/UtilLib/Vitals/ISO8601Validation.swift`,
  `Sources/UtilLib/Vitals/Models/`
- [x] T011 Tests — PSI provenance/metric/error parsing, zero-coverage
  acceptance, runtime-error invalidation, timeout/cache policy; CrUX
  available / canonical-insufficient / malformed-404 / error paths;
  aggregation coverage and artifact invariant decoding; coordinator dedupe,
  spacing, retry, cancellation ·
  `Tests/UtilLibTests/Vitals/GoogleVitalsServicesTests.swift`,
  `Tests/UtilLibTests/Vitals/GoogleVitalsEvidenceTests.swift`,
  `Tests/UtilLibTests/Vitals/GoogleVitalsRequestTests.swift`,
  `Tests/UtilLibTests/Vitals/GoogleVitalsCruxTests.swift`,
  `Tests/UtilLibTests/Vitals/GoogleVitalsTimestampTests.swift`,
  `Tests/UtilLibTests/Vitals/GoogleVitalsRuntimeErrorTests.swift`,
  `Tests/UtilLibTests/Vitals/PageSpeedMeasurementCoordinatorTests.swift`,
  `Tests/UtilLibTests/Vitals/PageSpeedMeasurementCoordinatorConcurrencyTests.swift`,
  `Tests/UtilLibTests/Vitals/CruxMeasurementCoordinatorTests.swift`,
  `Tests/UtilLibTests/Vitals/VitalsPageSpeedSamplingTests.swift`,
  `Tests/UtilLibTests/Vitals/VitalsCruxOriginResultTests.swift`,
  `Tests/UtilLibTests/Vitals/VitalsBaselineTests.swift`;
  the real-network proof harness (skipped by default) lives in
  `Tests/UtilLibTests/Vitals/GoogleVitalsLiveVerificationTests.swift`

**Checkpoint:** only CrUX's canonical JSON 404 produces the recorded
finding; timestamped partial PSI analyses contribute independently per
metric; repeated timestamps and failed attempts remain visible in evidence.

## The report writer — ~400 authored lines

- [x] T012 `BaselineReportWriter` — deterministic JSON (sorted keys,
  ISO8601 date) and the `baseline.md` generated-section body, spliced
  below the marker — a column-one line starting with `<!-- GENERATED`
  plus a space and ending with `-->`; exactly one required, zero or
  several are errors — preserving everything through the marker line
  byte for byte (FR-006, FR-007); pending body when no data; pure
  strings in/out with the seed template as a constant, file handling
  deferred to T014's separate type ·
  `Sources/UtilLib/Vitals/BaselineReportWriter.swift`
- [x] T013 Writer tests — deterministic output across runs, populated
  tables, pending body, marker splicing preserves the maintainer top ·
  `Tests/UtilLibTests/Vitals/BaselineReportWriterTests.swift`,
  `Tests/UtilLibTests/Vitals/BaselineReportWriterSpliceTests.swift`,
  `Tests/UtilLibTests/Vitals/BaselineReportWriterTestSupport.swift`

**Checkpoint:** rendered output reproduces `contracts/baseline-schema.md`;
maintainer-maintained `baseline.md` fields survive regeneration.

## The command — four implementation slices, then credentials and validation

- [x] T014 `VitalsCommand` (`baseline` subcommand) + `Util.swift`
  registration - `--site`/`--url`/`--max-pages`/`--region`/`--out-dir`/
  `--…-file`/`--write-pending`/`--json`; credential values resolve through
  explicit files, the environment, and persistent stores — never positional
  arguments (FR-005–FR-008). Land in four ordered review slices,
  each with its tests: (1) `ObservatoryMeasurementCoordinator` - start and
  post-PageSpeed collection phases, bounded backoff, simultaneous-start
  deferral, terminal-state compatibility, and live-check seams; (2)
  `BaselineScope` + `BaselineCollector` — validated site/URL scope,
  exact-evidence PSI duplicate hardening, availability preflight (certain
  insufficiency and unanswered-preflight stops for authoritative output;
  other destinations continue, preserving other evidence without triggering
  Observatory tests, leaving recorded per-page errors; missing-field
  sufficiency warnings do not suppress starts, narrowed-scope warnings/notes),
  ordered source orchestration, status/gap/note derivation; (3)
  `BaselineArtifactFiles` — output-folder existence check (a missing folder
  is an error), seeding a missing `baseline.md` in an existing folder from
  `BaselineReportWriter.seedTemplate` with a printed notice,
  `--write-pending` refusal to overwrite non-pending artifacts plus refusal
  when the existing `baseline.json` can't be decoded, atomic writes —
  `baseline.json` first, then `baseline.md`, reporting `baseline.md` as
  out of date if the second write fails — complete-artifact protection,
  and `partial/` quarantine; every file check runs before credentials or
  any network call; (4) the thin command and registration. Error and note
  composition follows the schema's concise-evidence rule: page-level
  Observatory errors pass through `conciseDetail` *after* any prefix is
  added — the composite is re-capped, tested with a 240-character vendor
  message — and any note built from vendor text passes through
  `conciseDetail` · `Sources/UtilLib/Vitals/ObservatoryMeasurementCoordinator.swift`,
  `Sources/UtilLib/Vitals/BaselineScope.swift`,
  `Sources/UtilLib/Vitals/BaselineCollector.swift`,
  `Sources/UtilLib/Vitals/BaselineArtifactFiles.swift`,
  `Sources/util/Commands/VitalsCommand.swift`,
  `Sources/util/Util.swift`
- [x] T015 `credentials store|show|delete` subcommands — separate file,
  `show` reports presence without values; deleting one store leaves any
  copy in the other still resolving, and storing to the file is shadowed by
  a stale Keychain item — surface both (all-stores delete and/or a shadowed
  warning) · `Sources/util/Commands/VitalsCredentialsCommand.swift`
- [x] T016 CLI validation tests — invalid site/keys, `--url` conflicts,
  malformed/duplicate/out-of-zone URLs, narrowed-run output refusal,
  missing-credential error names `credentials store` (resolution-layer
  coverage in T007 because a CLI subprocess cannot isolate the maintainer's
  real Keychain), `--write-pending`
  writes schema-valid pending artifacts entirely offline and refuses to
  overwrite a non-pending baseline, legacy `--dry-run` exits 64 and writes
  nothing, `--json` stdout bytes match the artifact exactly on success,
  non-JSON success prints a concise human summary, and stdout is empty on
  refusal (SC-002, SC-004, FR-006, FR-008) ·
  `Tests/UtilIntegrationTests/VitalsCommandTests.swift` (command tests
  live with the other `util` CLI suites there)

**Checkpoint:** `nocorrect swift run util vitals baseline --write-pending
--out-dir <existing-empty-directory>` emits valid pending artifacts;
`credentials show` prints no values. The retired single ~250-line estimate
becomes four review slices rather than compressed command glue; T015 still
lands separately under the ~300-line ceiling.

## Gates & annotations — the live slice

- [x] T017 Roadmap/backlog pointer annotations — backlog row + phase-3
  Feature-3 note pointing at spec 009 (minimal, per convention) ·
  `Development/Roadmap/backlog.md`,
  `Development/Roadmap/phase-3-performance-delivery-optimization.md`
- [x] T018 **Maintainer** — provision CF token + Google key →
  `util vitals credentials store` → `util vitals baseline` → review +
  commit generated artifacts. T010's env-gated Google proof previously
  ran green — spaced PSI samples carried distinct analysis timestamps and
  CrUX's canonical no-data shape was verified against the live service,
  without exposing credentials. The proof now also reports exact-evidence
  fingerprint comparisons, so rerun
  `RUN_LIVE_GOOGLE_CHECK=1 nocorrect swift test --filter
  VitalsGoogleLiveVerificationTests` after provisioning and record whether
  the spaced evidence matched. Before the full run, compare the
  dashboard's real Observatory quota with the resolved page count and run
  the opt-in two-test Observatory proof to verify state spelling, duration,
  overlap behavior, and quota consumption. The writer owns everything
  below the GENERATED marker, including the status line; the obsolete
  "(not yet in the tree)" note has already been removed above it (SC-003) ·
  `baseline.json`, `baseline.md`

**Checkpoint (owner: maintainer):** first live baseline executed
2026-12-29 — both live proofs rerun green immediately beforehand (Google:
spaced distinct timestamps with distinct evidence fingerprints;
Observatory: `COMPLETE` state spelling, ~37s tests, simultaneous starts
accepted, exactly 2 quota consumed for 2 tests). The first full run
measured 14 pages cleanly, but artifact review caught presigned report
URLs and vendor-quoted zone IDs committed into the evidence — credential
material the spec's data-flow rule forbids — so those artifacts were never
committed. The generator was fixed (scrub-before-cap at every composition
point, unsigned report references, the `edge-ttfb` gap id) and the
measurement re-run: the first re-run quarantined as `partial` when three
Observatory form-factor cells hit terminal vendor `UNKNOWN` collection
errors, and the second re-run completed clean — 28/28 PSI cells with five
distinct retained analyses each (zero duplicates), all 28 Observatory
form-factor cells measured across the 14 pages,
CrUX `available` for both origins across all three device populations,
edge TTFB recorded `unavailable` (the free plan does not expose the
percentile fields). Artifacts committed with `status: complete`; the
remaining dashboard operations (Ahrefs PSI key, Search Console readings)
moved to `Roadmap/backlog.md`; `vale` and `plans --check` green.
