# Research — CWV baseline design

Evidence behind the decisions in `plan.md`. Each entry: Decision / Rationale
/ Alternatives considered.

## The field-data finding (drives everything)

- **CrUX has no data for either origin.** The Chrome UX Report only includes
  "publicly discoverable, sufficiently popular" origins (undisclosed
  threshold). Verified 2026-11-18 via Treo (reads the public CrUX dataset):
  `21.dev` and `docs.21.dev` render completely empty. The CrUX API will
  return insufficient-data; Search Console's CWV report — which reads the
  same dataset — shows "No data available."
- **Search Console CWV is dashboard-only.** Google's docs confirm no API
  surface exposes it. The roadmap's "CrUX + Search Console + PSI" trio
  therefore has two APIs — PSI queried as a lab instrument, CrUX probed
  directly — and one dashboard reading.
- **PSI API field data is being deprecated.** Google announced the CrUX
  (`loadingExperience`) sections will be removed; the CrUX API is the
  replacement. The command queries CrUX directly and treats PSI purely as a
  lab instrument.

## Decisions

### D1 — Synthetic instruments: Observatory + PSI (side-by-side), no new first-party JS

- **Rationale:** First-party RUM is ruled out — the maintainer permits no
  new client JS (SC-005; the sites still serve DocC's own bundle and a
  platform-injected Cloudflare beacon — see D2). CrUX is Chrome's own
  telemetry, which needs no page JS, but excludes both origins at current
  traffic. Field CWV is therefore unobtainable *today*, so the baseline is
  what the industry calls *synthetic monitoring*: controlled-lab tests,
  designed for exactly this case (sites below CrUX eligibility).
  Cloudflare Observatory is in open beta — runs real Lighthouse in ~21
  regions on a schedule, has a documented REST API, and uses the vendor
  already in the stack; a beta surface can change under the
  implementation, which the PSI cross-check absorbs. PSI is the second
  instrument — the same API Ahrefs Site Audit consumes — giving
  side-by-side comparison against the Ahrefs crawls the maintainer already
  runs.
- **Alternatives:** WebPageTest API (the depth upgrade — scripted
  interactions yield a *real* INP value, filmstrips, custom throttling;
  kept as the documented escape hatch), paid suites (DebugBear/SpeedCurve/
  Calibre — subscription dashboards, oversized), self-hosted
  `web-vitals` RUM (still client JS — rejected on the same grounds),
  keep-the-beacon (also client JS).

### D2 — Record the Cloudflare beacon history? No (documented option)

- **Rationale:** A Cloudflare Web Analytics RUM beacon was auto-enabled
  (CSP allowlists `static.cloudflareinsights.com`; Phase 7 F1 notes its
  removal path). Its already-collected history is readable once via GraphQL
  `rumWebVitalsEventsAdaptiveGroups` — real field data, injects nothing.
  The maintainer declined; recorded here so the option stays visible.
- **Honest note:** removing the beacon destroys the only channel that can
  measure field CWV *at current traffic* — the quarterly CrUX probe
  re-opens the channel if eligibility arrives (edge servers can't observe
  browser rendering); the privacy objection targeted *tracking* beacons —
  CF WA keeps no client state and discards IPs. Phase 7 F1 owns that
  decision; this spec changes nothing about it.

### D3 — `util` command + committed snapshot, not a dashboard transcription

- **Rationale:** The baseline's purpose is re-measurement with an identical
  method during optimization (the standard baseline→budget ratchet:
  measure → derive thresholds + headroom → tighten-only). A hand-recorded
  snapshot can't re-measure; a command can. Repo rule: behavior lives in
  `util` subcommands (ADR 0004). `--write-pending` keeps an offline-verifiable
  slice.
- **Alternatives:** snapshot doc only (cheap, no ratchet path); scheduled
  CI refresh (belongs to the budgets feature, not a point-in-time baseline).

### D4 — Credentials: flag → env → Keychain → file (0600)

- **Rationale:** Mirrors Apple's own precedent — `notarytool`'s
  `store-credentials` → `--keychain-profile`, and `swift package-registry
  login` (SE-0378): OS credential store by default, `~/.netrc` kept for
  automation where prompts are impossible. The encrypted store outranks
  the plaintext one — the ordering python-keyring (priority 5 vs 0.5),
  Docker (`credsStore` → `auths`), and `gh` (secure storage by default,
  `--insecure-storage` to opt out) all take —
  for encryption at rest and OS bookkeeping, not tamper resistance: items
  the `security(1)` backend writes trust `/usr/bin/security`, so any
  same-UID process can read or overwrite them just as it could a 0600
  file (per-app isolation is what this backend trades away for
  prompt-free reads). A Keychain that can't *answer* —
  locked on a headless run — degrades to the file layer (Fastlane's
  rescue-and-continue pattern), so unattended runs still reach their
  provisioned file. Secrets never as CLI arguments (shell history/`ps`);
  never printed (masked).
- **Backend — `security(1)`, not `SecItem*`:** `SecItemAdd` binds an
  item's ACL to the creating binary's cdhash, and the `swift run` binary
  is ad-hoc-signed — every rebuild would re-prompt on read. That wart was
  the original reason the file outranked the Keychain; shelling to
  `/usr/bin/security` removes it, because items written by `security(1)`
  trust the stable Apple-signed binary, not our rebuildable one — reads
  are prompt-free from any parent process. Writes ride `security -i`'s
  stdin command stream since `add-generic-password -w` is argv-visible
  (RubyGems' `Gem::CredentialStore::MacOSBackend` technique; Fastlane
  wraps the same CLI; `nova-workspace` already shells
  `find-generic-password`). The file store keeps the SE-0378 fallback
  role: non-macOS environments and couldn't-answer degradations.
- **Backend edge semantics — verified against `security(1)`
  implementations:**
  - *Delete:* `delete-generic-password` removes only the FIRST matching
    item, so delete loops until the item-not-found exit. Same mechanism as RubyGems'
    `MacOSBackend.delete_all` (`lib/rubygems/credential_store/native/
    macos.rb` — "security deletes one entry per call") and
    zalando/go-keyring's `DeleteAll`. Framework-based helpers
    (docker-credential-osxkeychain, aws-vault via 99designs/keyring)
    skip the loop — `SecItemDelete` removes all matches at once. Within
    one keychain a `-a`/`-s` pair is unique (`add-generic-password`
    answers with the `errSecDuplicateItem` error — 8-bit exit 45,
    verified), so duplicates arise only across the default search list
    — the case the loop exists for.
  - *Can't-answer classification:* a missing keychain file answers with
    the item-not-found exit status and the *item* not-found phrase
    (verified), indistinguishable from an absent item downstream —
    go-keyring's broad `"could not be found"` substring and RubyGems'
    exit-44-alone check share the same misclassification. The
    `requireKeychainFile` pre-check exceeds the cited precedent.
    aws-vault surfaces raw `OSStatus` (-25300) rather than reporting
    "not set" — the same typed-error direction as `exists` throwing on
    can't-answer.
  - *Write transport:* RubyGems' backend documents both constraints
    verbatim — a newline "would start a second command in the
    `security -i` batch" and `-w` "prints any non-printable byte back as
    a hex string" — and refuses non-transportable secrets at `set`,
    falling back to file: the `--target file` remedy. Every `-i`
    argument (secret, service, keychain path) takes the ASCII guard;
    the cited backends take no keychain path at all — nothing to copy.
  - *File store:* RubyGems' `check_credentials_permissions` requires
    exactly `0600` and aborts; its write is a plain truncating
    `File.open(path, "w", 0600 & ~umask)` — no atomic rename, no lock.
    The `.atomic` write plus post-write mode re-assert already exceeds
    it, and no credential store consulted locks its file — the
    recorded no-`flock` gap has precedent.
  - *Symlinks:* `pass` supports symlinked stores (upstream added
    `find -L`; v1.5 notes "properly follow symlinks"), and a broken
    store link fails loudly rather than reporting absent — the
    resolve-then-check posture plus can't-answer on a dangling link.
- **Repo note:** `GoogleAuthService` (the Search Console service-account
  flow) already establishes explicit-argument → env precedence; this chain
  keeps that order and adds the two persistent stores beneath it.
- **Alternatives:** Security-framework `SecItem*` calls (right for
  stable-signature binaries — git's osxkeychain helper, SwiftPM,
  notarytool; ours is rebuilt per commit), file-first precedence
  (superseded — it only existed to dodge the rebuild re-prompt), warn-only
  on loose permissions (gpg's directory posture; the file rule already
  chose ssh-style refusal).

### D5 — Artifact: dated observation in the spec dir, NOT `budget.json`

- **Rationale:** Industry convention separates *measurements* (transient —
  LHCI's `.lighthouseci/` is wiped each run; results live in
  tool/server history) from *budgets* (committed thresholds at repo root).
  `budget.json` semantics are thresholds — naming a measurements file
  `budget.json` misleads tools and readers. The baseline is a dated
  observation: belongs beside its spec like every other earned companion;
  the budgets feature derives the real root-level file later.
- **Alternatives:** root `budget.json` (misuses the format); markdown only
  (nothing machine-readable for re-measurement diffs).

### D6 — PSI targets five distinct retained analyses, not one response or five response counts

- **Rationale:** Lighthouse's own variability guidance treats one lab run as
  a sample from a distribution; its documentation notes that a median of
  five runs is materially more stable than a single run. A baseline that is
  later ratcheted into budgets therefore needs repeated measurement. The
  catch is that PageSpeed Insights can serve an identical repeated request
  from a server-side cache for roughly one minute — Googler guidance is to
  request repeated analyses more than one minute apart. Varying the measured
  URL with cache-busting query strings was rejected because it changes the
  thing being measured. Google's guidance does not pin the cache window's
  precise clock anchor, so the coordinator conservatively waits at least 61
  seconds after a cacheable Lighthouse response completes before requesting
  the same cell again; other cells use that wait through the concurrency
  pool. Cacheable includes invalid LHRs, exact Lighthouse error envelopes,
  and error responses carrying an analysis timestamp — not merely successful
  timestamped analyses — because Google describes a response cache rather
  than a successful-response cache. It accepts
  distinctness only from `analysisUTCTimestamp` (`fetchTime` as compatibility
  fallback). Those two timestamps describe the same analysis time and are
  identical in Google's response example. Because ISO8601 can spell one
  instant more than one way, equality is semantic rather than string-based;
  a genuine instant conflict invalidates the response rather than guessing
  which clock keys the cache.

  A later operational report showed a second, rarer cache shape: one URL's
  replayed analysis allegedly returned with a new timestamp while repeating
  First Contentful Paint to thirteen decimal places. That report is a single
  observed pair rather than a Google guarantee, but the failure direction is
  asymmetric. Exact equality across all retained evidence apart from the
  timestamp — the seven timing/score values and their missingness, metric
  errors, warnings, final URL, Lighthouse version, user agent, and benchmark
  index — is therefore counted once because a timestamp-changing replay
  cannot be ruled out. The duplicate detail names the analysis it matched so
  a maintainer can recount under timestamp-only rules later. Two analyses
  with no timing values are not compared: emptiness is not measurement
  evidence. A genuinely stable page can lose a real repeat, which understates
  confidence rather than inflating it.
- **Alternatives:** one run per form factor (cheap but too noisy for a
  baseline); five immediate HTTP responses (can be five copies of one cached
  analysis); cache-busting query parameters (defeats cache but measures a
  different URL); timestamp-only deduplication (simple but vulnerable to a
  timestamp-changing replay); exact-match deduplication without replacement
  (saves requests but sacrifices already budgeted coverage);
  `computeMedianRun`-style selection of one representative
  report (useful for dashboards, but discards independent metric evidence).

### D7 — Store structured run-level evidence, not raw vendor payloads

- **Rationale:** Benchmark tools keep raw *measurements* plus provenance:
  hyperfine stores per-run values and summary statistics, criterion.rs
  stores samples and estimates, and WebPageTest exposes individual runs
  beside medians. They do not need to commit a half-megabyte vendor blob for
  every sample. PSI gets the same treatment: each accepted analysis keeps
  timestamp, Lighthouse version, final displayed URL, user agent,
  benchmark index, verbatim warnings, concise audit-error state, and the
  seven metric values; each aggregate keeps target/retained counts,
  aggregation method, per-metric coverage, medians, and spread. Rejected
  duplicate/invalid/failed attempts stay accounted for. Full PSI/Lighthouse
  JSON is excluded because five samples per page/form factor would turn a
  reviewable baseline into hundreds of megabytes of redundant payloads.
- **Alternatives:** medians only (compact but unauditable); raw JSON for
  every run (complete but unreviewable and mostly duplicated boilerplate);
  vendor report URLs as evidence (Cloudflare's URL is a reference, not
  proven permanent archive semantics).

### D8 — CrUX records all/phone/desktop, and only canonical JSON 404 means insufficient data

- **Rationale:** CrUX defines omission of `formFactor` as the all-device
  aggregate, while phone and desktop are the populations PSI measures in
  lab. Recording all three makes field/lab comparison honest; tablet share
  remains visible through the aggregate `form_factors` fractions instead of
  being silently folded away. Google's documented no-data response is a
  JSON error with `code: 404` and `status: NOT_FOUND`, but a bare HTTP 404
  is not unique to that condition — probing the endpoint with GET returns
  Google's generic HTML 404 page. Chrome DevTools' own CrUX client also
  recognizes only parseable `NOT_FOUND` JSON. The human message is evidence
  but not part of classification because prose can be reworded.
- **Alternatives:** one aggregate record (simple but hides device
  differences); all four explicit populations including tablet (more quota
  and complexity without a matching lab tablet measurement); any 404 means
  insufficient (can turn client defects into false measurement facts);
  exact-message matching (brittle without adding correctness).

### D9 — Accept PSI metrics independently, with explicit coverage

- **Rationale:** Lighthouse CI's own statistic implementation filters
  missing/non-finite values independently per metric rather than discarding
  the whole report. Commercial synthetic monitoring makes the same split:
  fatal page/test failure is a failed measurement, while missing TBT or a
  missing performance score is a gap in that metric — common on mobile and
  JavaScript-heavy pages. Requiring complete metric sets would selectively
  exclude exactly the pathological pages a performance baseline most needs
  to describe. A genuine top-level `runtimeError` remains fatal to that
  analysis; `runWarnings` are unstructured prose and are preserved verbatim
  as flags, not parsed into invented severity rules. One malformed audit or
  CrUX metric entry is localized to that metric rather than poisoning
  unrelated valid values. Missingness is never
  zero, and each metric carries its contributing sample count plus min/max
  spread so a 2-of-5 median cannot masquerade as 5-of-5. The upper median
  uniformly follows Lighthouse CI even though it is conservative for latency
  metrics and less conservative for the higher-is-better score; spread is
  therefore essential evidence beside the score.
- **Alternatives:** any-metric success without coverage (too lenient and
  hides bias); core-complete FCP/LCP/CLS/TBT only (discards valid unrelated
  evidence and biases against heavy pages); pristine-only runs (brittle
  because benign warnings and diagnostic-audit errors would prevent any
  baseline).

### D10 — One-shot API clients plus a measurement coordinator

- **Rationale:** PSI's server-side maximum analysis time is 120 seconds,
  while `URLSession`'s default request timeout is 60 seconds, so endpoint-
  aware timeouts belong in the clients. But PSI retries are measurement
  policy: they consume quota and time, create extra attempts, affect
  distinctness, and must remain visible in evidence. The clients therefore
  perform one attempt and return typed transient/permanent outcomes. The
  coordinator owns exponential backoff with jitter, bounded `Retry-After`,
  duplicate replacement, same-cell cache spacing, cancellation, and bounded
  logical sample slots. Because PSI describes a response cache rather than a
  successful-response cache, exact Lighthouse failure envelopes and invalid
  LHRs start the same conservative spacing window even when they omit a
  timestamp, as does an error response carrying analysis-timestamp evidence;
  generic transport/quota failures without Lighthouse evidence do not.
  Different cells run as
  a round-robin pool bounded by
  simultaneous HTTP analyses, so one cell's cache-spacing sleep does not
  waste the run's network/quota concurrency. This follows Google's retry
  guidance without hiding attempts inside transport primitives.

  Permanent input/credential/page failures are recorded rather than retried
  within their logical slot; transient transport, 408/425/429/other 5xx
  statuses, and browser/trace/screenshot/protocol runtime errors get bounded
  replacement attempts. Lighthouse's canonical runtime-error proto separates
  browser/trace/screenshot collection failures from document, security,
  content-type, DNS, and hung-page failures; maintainers also note that
  integrations commonly rerun missing-screenshot failures up to three times.
  Some collection codes can occasionally describe a genuinely blank or
  hung page too, so retries stay bounded and rejected attempts remain
  evidence. The page/input failures remain permanent even when they can
  occasionally be flaky because they are direct measurements of the page's
  response.

  PSI reports many Lighthouse failures as HTTP 500 with Google's nested
  `lighthouseError` reason. Google's PHP client excludes that reason from
  generic 5xx retries because many are 4xx-like page/input failures, but the
  envelope message embeds the canonical Lighthouse code. This design
  therefore suppresses generic overload retries while still applying the
  finer taxonomy: instrumentation codes receive bounded replacement attempts,
  while page/input codes and uncoded Lighthouse failures are permanent.

  CrUX uses a parallel transient-only lookup coordinator: because its data
  updates daily, successful and canonically insufficient records are final
  for the run, while transport/service failure can receive bounded backoff
  without changing measurement content.

- **Alternatives:** no retries (transparent but fragile across a long
  baseline); retries hidden inside services (simple call sites but poor
  evidence and policy coupling); full sample collection inside services
  (prevents cross-page scheduling and mixes API transport with measurement
  design).

### D11 — Orchestrate measurement as evidence phases, not independent service calls

- **Rationale:** The collector first checks Observatory availability against
  the total requested page count across both sites because they share one
  Cloudflare zone. Only an explicit insufficient count or a nonempty
  allowed-region list omitting the region is certain insufficiency; the
  region error lists the allowed regions. Certain insufficiency stops a
  run bound for the authoritative output before consuming any measurement,
  while a run writing anywhere else warns and continues without triggering
  Observatory tests so Google and edge evidence remain
  available to experimenters. An availability endpoint that still cannot
  answer after a brief retry also stops an authoritative-output run because
  the required preflight cannot succeed; other destinations warn and
  continue,
  again without triggering Observatory tests, and every page carries a
  recorded Observatory error instead of disappearing from the artifact.
  Missing optional quota or region fields are different: they cannot prove
  sufficiency, so they produce operator and artifact warnings, but they are
  uncertainty rather than proof of failure; they neither stop measurement
  nor suppress Observatory starts.
  CrUX and edge probes finish before any lab traffic so synthetic requests
  cannot contaminate the edge measurement
  window. Observatory starts then happen before the long PSI phase, their
  IDs are retained, and collection begins after PSI finishes. Cloudflare
  runs the browser tests server-side, so there is no reason to occupy this
  client in a polling loop for the same minutes that PSI needs. Starts
  refused for simultaneous-test capacity defer until after PSI; collection
  uses jittered backoff no faster than five seconds with a five-minute
  whole-step deadline, and a collection 429 honors `Retry-After` inside that
  deadline rather than discarding an otherwise finished test. Both
  `COMPLETE` and the older documented `COMPLETED`
  spelling are accepted until the live two-test proof verifies the wire.
- **Alternatives:** trigger and immediately poll each test (simple but
  serializes an hour-scale run); collect PSI before starting Observatory
  (avoids overlap but wastes server-side parallelism); skip the availability
  gate (turns known-impossible authoritative-output runs into guaranteed
  partials);
  fail the whole run on any missing source (hides usable evidence).

### D12 — Protect the authoritative artifact and give output streams one meaning

- **Rationale:** Artifact completeness is judged only against the artifact's
  own declared page set, so a narrowed artifact can validly be `complete`
  while covering less than the authoritative two-site baseline. Narrowed
  runs therefore require explicit `--out-dir`, warn before measurement, and
  carry a fixed artifact note that they do not update the authoritative
  baseline. Because a narrowed `complete` artifact must never masquerade as
  the authoritative one, strictness follows the resolved output location
  rather than the flag's presence: a narrowed run may not target the
  authoritative directory however it is spelled, and an explicit spelling
  of it keeps every authoritative gate. A live authoritative-output run
  also treats a missing or unusable generated sitemap as an error rather
  than silently becoming a root-only artifact. A partial result may replace
  pending or partial evidence but never a complete artifact — even when the
  cause is ordinary Google quota exhaustion — because replacing complete
  evidence would convert a temporary collection problem into permanent
  evidence loss. Because a measurement run can take hours, publication
  revalidates the current artifacts instead of trusting the preflight
  snapshot: a complete artifact that appears during the run still protects
  the main paths, a measured artifact that appears before a pending write
  still blocks it, and maintainer Markdown edits made during measurement
  are preserved. Late partial output is quarantined as `partial/baseline.*`
  so its relative evidence link still resolves to the partial JSON.

  The offline placeholder mode is `--write-pending`, not `--dry-run`: it
  writes deterministic pending artifacts with an empty `pageSet`, validates
  inputs and files, uses no network or credentials, and prints a sitemap
  page preview only to the terminal. `--dry-run` remains free for a future
  true no-write preview. With `--json`, stdout carries exactly the written
  JSON bytes only when the command exits zero; without it, successful
  publication prints a concise human result summary instead. Finished
  measurements and phase boundaries emit plain progress lines to stderr;
  warnings, previews, and errors are stderr too. This preserves piping and
  redirection semantics while making the exit code answer one question —
  whether the requested artifact was published. Two ordinary shell traps
  remain documented rather than hidden: redirecting stdout directly over an
  input `baseline.json`
  truncates that file before preflight reads it, so redirection belongs in a
  temporary file followed by an explicit move; and a downstream pipe that
  closes early can terminate the process with `SIGPIPE` after the guarded
  files were written, so a broken consumer pipeline is not evidence about
  whether publication already happened.
- **Alternatives:** allow narrowed default writes (simple but corrupts the
  authoritative baseline's meaning); overwrite a complete artifact with a
  partial one (keeps latest output but loses stronger evidence); call the
  placeholder mode `--dry-run` (familiar but violates the repository's
  no-write meaning); wrap JSON in an envelope (machine-uniform but no
  longer byte-identical to `baseline.json`); progress on stdout (human
  convenient but corrupts pipes and can be hidden by full buffering).

## Recorded gaps (by design, not failure)

| Gap | Why | Recheck |
|---|---|---|
| CrUX eligibility (`crux`) | Every queried population canonically reports insufficient data; errored or unattempted queries are unknown, not proof of either state | Quarterly, via `util vitals baseline` CrUX probe |
| Field INP (`inp-field`) | Available CrUX rows returned no usable INP value; absence of this id in a partial artifact does not prove the gap closed | Same probe; inspect row errors before reading the id list |
| INP is a TBT proxy in lab | Passive lab can't measure interaction | WebPageTest scripted run if a page becomes interactive |
| Search Console CWV (`gsc-cwv`) | No API; this structural gap is present even in pending artifacts | Maintainer quarterly dashboard check |
| Edge TTFB | Timing fields are Pro+ only; the data query's own refusal is the verdict (no field-list gate) | Verify on first credentialed run |
