# Spec — Core Web Vitals baseline (synthetic + edge)

Defines WHAT the feature delivers. Mechanism lives in `plan.md`; evidence in
`research.md`; wire formats in `contracts/`.

## Requirements

- **FR-001 — Observatory collection.** `util vitals baseline` checks
  `availabilities` for remaining quota and allowed regions before other
  measurement. When that answer certainly cannot cover the requested scope
  — too few remaining tests, or a nonempty region list omitting the
  requested region — a run writing the authoritative output stops before
  consuming any measurement; a run writing any other destination warns and
  continues without triggering Observatory tests so other sources still
  produce evidence.
  The region error lists the allowed
  regions. A failed availability check is retried briefly; if it still
  cannot answer, a run writing the authoritative output stops before any
  measurement and a run writing any other destination warns and continues
  without triggering Observatory tests. When a successful answer omits
  optional quota or region fields, the run warns and records that
  sufficiency could not be proved, but missing fields are uncertainty
  rather than proof of failure; they neither stop measurement nor suppress
  Observatory starts. Observatory
  tests are triggered before the repeated PageSpeed phase and collected
  after it; starts refused for simultaneous-test capacity may be retried
  once after PageSpeed. Collection polls with jittered backoff and a
  bounded deadline, honors a rate-limit `Retry-After` within that deadline,
  accepts both `COMPLETE` and the older `COMPLETED` spelling, and records
  mobile + desktop lab metrics: LCP, CLS, FCP, Speed Index, TBT (the lab
  proxy for INP), TTFB, and the Lighthouse performance score. Failed or
  unreachable tests record an error entry — they never silently drop.
- **FR-002 — PSI collection (second instrument).** For every page and
  form factor, the command targets five distinct retained PageSpeed
  Insights analyses, with terminal failures recorded as reduced coverage
  rather than padded into success. A retained analysis must carry a new
  analysis timestamp and must not exactly repeat another retained sample's
  evidence apart from that timestamp: PSI can serve a repeated exact
  request from its server-side cache, and timestamp rewriting cannot be
  ruled out. Exact evidence matches count once, name the analysis they
  matched, and receive bounded replacement attempts; the check is skipped
  when no timing values exist to compare. Metrics are accepted
  independently: fatal runtime/page-load failures invalidate an analysis,
  warnings and audit-level errors are preserved as evidence, and each
  metric's median is computed only from its finite contributing values.
  Structured per-run
  evidence (timestamps, Lighthouse version, final URL, warnings, audit
  errors, seven metric values) plus per-metric coverage and spread is
  recorded; bulky raw PSI/Lighthouse JSON is not committed.
- **FR-003 — CrUX eligibility probe.** The command queries the CrUX API
  per origin for three device populations: the all-device aggregate (with
  `form_factors` device mix) plus explicit phone and desktop records. Only
  CrUX's canonical machine-readable `404 NOT_FOUND` JSON error is recorded
  as the insufficient-data finding; malformed, HTML, or otherwise
  unrecognized 404 responses are measurement errors. A successful response
  records origin p75 values for LCP, INP, CLS, FCP, and TTFB plus the
  collection-period dates as provenance.
- **FR-004 — Edge TTFB (server-side field data).** Per host, the command
  queries Cloudflare's GraphQL Analytics API for `edgeTimeToFirstByteMs` and
  `originResponseDurationMs` quantiles over a trailing 28-day window,
  clamped to the dataset's per-plan `maxDuration`/`notOlderThan` limits
  (`windowDays` records the window actually used). If the plan or token
  scope doesn't expose the fields, the section records `unavailable` with
  the reason — never a hard failure.
- **FR-005 — Credential resolution.** Secrets resolve in order: explicit
  `--…-file` flag (e.g., `--cloudflare-api-token-file`) → environment
  variable → macOS Keychain
  (`dev.21.websites.util` service) → file store
  (`~/.config/util/credentials.json` — file enforced mode 0600, containing
  directory enforced mode 0700). The encrypted store outranks the
  plaintext one; a Keychain that can't answer — locked on a headless run —
  degrades to the file layer rather than failing. `util vitals credentials
  store|show|delete` manages both stores; secret values are never accepted
  as command-line arguments (stdin/`--from-file`/prompt only) and never
  printed. `show` reports presence only. Deletion defaults to both stores;
  choosing one store warns when the remaining copy will still resolve, and
  storing to the file store warns when an existing Keychain copy would
  shadow it.
  Diagnostics follow one echo rule: credential inputs, unexpected
  arguments to `baseline` and the credentials subcommands, and
  fixed-choice or numeric option values never repeat the
  rejected value — a mistakenly pasted secret can take any of those
  shapes, and hiding output is only a backstop, since a secret typed as
  an argument is already visible in process listings and shell history.
  An unrecognized subcommand name at the `util`, `vitals`, or
  `credentials` level uses ArgumentParser's standard message, which
  repeats it: intercepting it there would swallow the subcommand dispatch
  itself, and the value carries the same exposure either way.
  Path, URL, and region errors may repeat the value, because the
  operator needs it to fix the mistake; URL userinfo is always redacted.
  A flag given a value it does not accept uses ArgumentParser's standard
  message.
- **FR-006 — Artifacts.** The command writes `baseline.json`
  (`schemaVersion`-stamped) and `baseline.md` to `--out-dir` (default: this
  spec folder). The default destination is the committed spec folder of the
  enclosing checkout, anchored by its `Package.swift`; outside a checkout
  the default is unavailable and `--out-dir` is required. `--write-pending`
  writes deterministic pending-structure
  artifacts instead of measuring: zero network or credential access, an
  empty `pageSet`, refusal to overwrite non-pending or undecodable
  artifacts, and a terminal-only page preview on stderr. A narrowed run —
  `--site`, `--url`, or a `--max-pages` value other than 10 — requires an
  explicitly supplied `--out-dir`, warns before measurement, and records a
  fixed scope note that it does not update the authoritative baseline; it
  may not target the authoritative output directory at all, however that
  directory is spelled, and strictness follows the resolved output
  location rather than the flag's presence. An
  existing complete baseline is never
  replaced by a partial one; late partial evidence is written beneath the
  output folder's `partial/` directory instead and the command exits
  nonzero. Writes replace `baseline.json` first and `baseline.md` second;
  failure of the second write is reported as a stale Markdown artifact.
  `--json` prints exactly the written JSON bytes to stdout, and only when
  the command exits zero. Without `--json`, successful publication instead
  prints a concise human result summary to stdout. Finished measurements
  and phase boundaries emit plain progress lines to stderr; previews,
  warnings, and errors go to stderr.
- **FR-007 — Manual readings recorded, not automated.** Search Console's CWV
  report status and the Ahrefs Site Audit configuration state are recorded
  in `baseline.md` as maintainer-maintained fields. The CWV report exposes
  no API; its substance is CrUX data, which FR-003 already collects
  directly — for these data-poor origins the dashboard reading is
  confirmatory, and the report's URL-group classification is the part no
  API or probe reproduces. Ahrefs Site Audit
  results are machine-readable through the read-only v3 `site-audit`
  endpoints, but installing the PSI key and enabling scheduled crawls are
  dashboard write operations with no API surface — automating verification
  of the configured state is a possible follow-up, not part of this
  feature.
- **FR-008 — Page set.** The default page set per site is the origin root
  followed by the local generated sitemap's remaining URLs in document
  order, capped at `--max-pages` (default 10) per site — the root is
  promoted because it must always be measured in discovery mode and
  sitemaps need not list it. A live run writing the authoritative output
  treats an absent, unreadable, or entry-less sitemap as an error; a run
  writing any other destination falls back to the origin root alone.
  Sitemap input follows the output's anchor: an authoritative run reads
  sitemaps from the checkout that owns the destination — never from the
  process working directory — because `swift run --package-path`
  legitimately runs one checkout's tool from anywhere, so input and
  output must never silently anchor in different trees; a strict-gate
  failure names the path where the sitemap was sought. `--url` supplies
  one exact global replacement list in input order, infers the covered
  origins from those URLs, does not add roots automatically, and conflicts
  with both `--site` and `--max-pages`. Every explicit URL must belong to
  `https://21.dev` or `https://docs.21.dev`; userinfo, fragments,
  duplicates, and the root-with/without-slash duplicate pair are invalid,
  while query strings remain meaningful. `--site` restricts discovery to
  one site. `--write-pending` validates the same inputs and may read
  existing local sitemap files solely for its terminal-only preview; it
  never saves the previewed pages.

## Success criteria

- **SC-001** — `nocorrect swift build` and `nocorrect swift test` pass.
- **SC-002** — `nocorrect swift run util vitals baseline --write-pending
  --out-dir <existing-empty-directory>` writes a `baseline.json` that
  validates against `contracts/baseline-schema.md` and a `baseline.md`
  showing the pending state — entirely offline and without credentials.
- **SC-003** — A credentialed run produces complete artifacts: both sites,
  every selected page with both instruments, five distinct retained PSI
  analyses per page/form factor (or recorded reduced coverage), the CrUX
  findings by device population, and edge TTFB or its unavailability
  reason; committed to the repo. The first authorized live verification
  must prove that repeated PSI responses carry distinct analysis timestamps
  and report whether their retained evidence fingerprints match.
- **SC-004** — Credential precedence is proven in tests: each layer wins
  over the one below it — the Keychain read sits behind an injectable
  seam so unit tests fake it (a manual real-Keychain check covers what a
  fake can't) — and a missing value produces the documented "how to
  provision" error.
- **SC-005** — No client-side JavaScript is added to either site; nothing in
  the feature touches `Resources/` site content.
