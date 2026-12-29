# Contract — `baseline.json` schema (v2)

The machine-readable evidence record behind `baseline.md`'s human-readable
digest — the digest summarizes medians, coverage, and spread, and links back
here for per-sample evidence. Emitted by `util vitals baseline`
(`--write-pending` emits `status: pending`). Not a `budget.json` — this file holds
**measured values and their evidence**, thresholds are derived later
(Phase 3 F8). Schema v2 replaces v1's single-attempt PSI shape with
repeated-measurement evidence before the first credentialed artifact.

```jsonc
{
  "schemaVersion": 2,
  "generatedAt": "2026-12-10T00:00:00Z",      // null while pending
  "status": "pending | partial | complete",
  "origins": ["https://21.dev", "https://docs.21.dev"],
  "fieldData": {
    "crux": [                                // three per origin: all, phone, desktop
      {
        "origin": "…",
        "formFactor": "all | phone | desktop",
        "status": "insufficient | available | error",
        "p75": { "lcpMs": 0, "inpMs": 0, "cls": 0, "fcpMs": 0, "ttfbMs": 0 } | null,
        "collectionPeriod": { "firstDate": "yyyy-mm-dd", "lastDate": "yyyy-mm-dd" } | null,
        "deviceMix": { "desktop": 0.0, "phone": 0.0, "tablet": 0.0 } | null,
        "detail": "…" | null
      }
    ],
    "edgeTtfb": [                            // one per host
      { "host": "…", "windowDays": 28, "sampleCount": 0,  // windowDays: queried window; < 28 when plan-clamped, 0 when skipped
        "status": "available | unavailable",
        "p50Ms": 0, "p95Ms": 0, "p99Ms": 0,
        "originP50Ms": 0, "originP95Ms": 0, "originP99Ms": 0,
        "detail": "…" }
    ]
  },
  "lab": {
    "observatory": [                         // one per page
      { "url": "…", "testId": "…" | null, "region": "…", "error": null,
        "mobile":  { "metrics": { /* LabMetrics */ }, "error": null,
                     "jsonReportUrl": "…" | null },
        "desktop": { "metrics": { /* LabMetrics */ }, "error": null,
                     "jsonReportUrl": "…" | null } }
    ],
    "pagespeed": [                           // one per page
      { "url": "…",
        "mobile":  { /* PageSpeedFormFactorResult */ },
        "desktop": { /* PageSpeedFormFactorResult */ } }
    ]
  },
  "pageSet": ["…"],                          // resolved URL list actually measured; empty while pending
  "gaps": ["crux", "gsc-cwv", "inp-field"],  // evidence-derived reporting gaps
  "notes": ["…"]                             // maintainer- or machine-authored findings
}
```

`LabMetrics` (all nullable — a failed or unavailable metric yields null,
not a zero):

```jsonc
{ "lcpMs": 1840, "cls": 0.02, "tbtMs": 120, "fcpMs": 910,
  "speedIndexMs": 1450, "ttfbMs": 380, "performanceScore": 92 }
// any field may be null; score is 0–100
```

Observatory's `mobile`/`desktop` entries carry exactly one of `metrics` or
`error` because each form factor is a single vendor report. Observatory's
per-page `error` records test-level failures (trigger refused, poll never
completed); per-report `error` maps the API's `error{code,detail}` when one
form factor fails while the other completes. Both error fields are concise
evidence text — vendor prose is whitespace-collapsed to one line, stripped
of control characters, and capped at 240 characters before it is committed,
and the artifact refuses to encode or decode anything looser. `testId` is
`null` when no trigger was accepted — either Cloudflare refused it or the
availability preflight forbade triggering. Each report's `jsonReportUrl` encodes as
explicit `null`
when Cloudflare omits it; the URL is retained as a vendor reference only,
not treated as a permanent archive.

## PageSpeed repeated-measurement shape

PSI is different: one response is a noisy sample, not the measurement. Each
form factor records structured evidence for distinct retained analyses plus
the aggregate derived from them. “Distinct retained” is a conservative
client-side integrity rule, not proof that Google's measurement backends
were statistically independent:

```jsonc
{
  "metrics": { /* LabMetrics medians */ } | null,
  "error": "…" | null,
  "sampling": {
    "method": "upper-median-per-metric",
    "targetSampleCount": 5,
    "sampleCount": 4,
    "rejectedAttemptCount": 2,
    "coverage": {
      "lcpMs":            { "sampleCount": 4, "min": 1700, "max": 2200 },
      "cls":              { "sampleCount": 4, "min": 0.01, "max": 0.03 },
      "tbtMs":            { "sampleCount": 3, "min": 100,  "max": 240 },
      "fcpMs":            { "sampleCount": 4, "min": 800,  "max": 980 },
      "speedIndexMs":     { "sampleCount": 4, "min": 1300, "max": 1600 },
      "ttfbMs":           { "sampleCount": 4, "min": 300,  "max": 420 },
      "performanceScore": { "sampleCount": 4, "min": 84,   "max": 93 }
    }
  },
  "samples": [
    {
      "analysisTimestamp": "2026-12-10T12:00:00Z",
      "lighthouseVersion": "13.0.0",
      "finalDisplayedUrl": "https://21.dev/…",
      "userAgent": "…",
      "benchmarkIndex": 2100,
      "warnings": ["Lighthouse warning text, verbatim"],
      "metrics": { /* LabMetrics for this one analysis */ },
      "metricErrors": { "tbtMs": "concise audit error text" }
    }
  ],
  "rejectedAttempts": [
    {
      "kind": "duplicate | invalid | failed",
      "analysisTimestamp": "2026-12-10T12:00:00Z" | null,
      "detail": "…"
    }
  ]
}
```

Rules specific to this shape:

- `targetSampleCount` is the number of logical distinct-retained-analysis
  slots requested — five at the default scale. A terminal failed attempt or a
  permanent invalid Lighthouse analysis consumes a slot; transient
  infrastructure failures may be retried as replacements within a slot.
- `samples` contains only distinct, non-fatal analyses. Timestamp
  distinctness uses PSI's `analysisUTCTimestamp` (Lighthouse `fetchTime`
  is the compatibility fallback), retained as a parseable ISO8601 string.
  It compares the denoted instant rather than the ISO8601 spelling, so
  `.000Z` and `Z` forms of one instant are duplicates. A repeated timestamp
  is `rejectedAttempts[].kind: "duplicate"` and never counts as a new
  sample. A new timestamp is still insufficient when every other retained
  evidence field exactly matches an earlier sample — all seven metric
  values and their missingness, metric errors, warnings, final URL,
  Lighthouse version, browser agent, and benchmark index. Because a
  timestamp-changing cache replay cannot be ruled out, that exact match is
  also `kind: "duplicate"`; its detail names the matched analysis's
  timestamp. The evidence comparison is skipped when both analyses have no
  timing values at all — two empty results do not prove a replay.
  Duplicate responses are replaced within their logical slot up to a
  bounded cap; reaching that cap settles the slot with reduced coverage
  instead of retrying forever.
- `sampleCount` always equals `samples.count`; it is not a claim that every
  metric has that many values. Counts, coverage, and medians are derived
  evidence rather than independent facts: readers may reject a payload whose
  summary disagrees with the retained samples as corrupt.
- `coverage.<metric>.sampleCount` is the count of finite values actually
  contributing to that metric's median. `min`/`max` are null when the count
  is zero. This prevents a 2-of-5 median from looking like a 5-of-5 median.
- `metrics` contains independently computed upper medians — the ordinary
  middle value for five samples, and the upper observed middle value if a
  partial coverage set has an even count. Missing inputs never become zero.
- `error` is non-null only when no distinct retained non-fatal analysis was
  retained. Partial samples plus failures are represented by `samples`,
  `coverage`, and `rejectedAttempts`, not by pretending the whole cell
  failed.
- `warnings` are preserved verbatim as warning flags; they do not
  automatically invalidate an analysis. A top-level Lighthouse
  `runtimeError` other than the legacy `NO_ERROR` sentinel does invalidate
  that analysis (`kind: "invalid"`).
- `metricErrors` records concise audit-level error text by artifact metric
  key: whitespace is collapsed to one line, control characters are
  stripped, and values are capped at 240 characters with an ellipsis rather
  than copying a diagnostic blob. Raw PSI/Lighthouse JSON payloads are
  deliberately not committed. Failure and unavailability `detail` strings
  follow the same rule — vendor error prose is whitespace-collapsed and
  bounded before it is committed, so a pathological diagnostic cannot turn
  the baseline into a raw-report archive.
- Optional provenance fields encode as explicit `null` when absent.

## General rules

- `pageSet` is the URL list actually measured. A pending artifact measures
  nothing, so pending requires an empty `pageSet`; a nonempty list there is
  corruption rather than a plan. A partial or complete artifact comes from a
  real measurement scope, so its `origins` and `pageSet` must both be
  nonempty — an empty measured scope cannot claim coverage vacuously. Page
  URLs carry no fragment: fragments are client-local input and cannot be
  represented as measured baseline evidence. Equivalent spellings of one
  page are duplicate rows, not two measurements: authority case and
  default-port spelling normalize away, and the empty-path and `/` root
  spellings collapse; other path and query spellings remain meaningful.
- `generatedAt` is null exactly in the pending placeholder; `partial` and
  `complete` artifacts carry the whole-second UTC time at which collection
  completed, not when a potentially hours-long run started.
- `status` is `complete` only when every declared page and origin has full
  row coverage in every requested section, no row carries a measurement
  error, and each section either has data or a recorded unavailability
  reason; `partial` when any measurement row errored. Completeness is
  judged against this artifact's declared `pageSet` — narrowing it does not
  make an artifact evidence about pages it never measured.
- Missing/absent metrics are `null`, never `0` — zero is a measurement.
  Durations, percentile timings, and layout-shift values are finite and
  nonnegative; negative or non-finite wire values are malformed input and
  remain absent rather than becoming impossible evidence.
- CrUX `formFactor` values are artifact vocabulary: `all` means the API's
  omitted-form-factor aggregate, not a wire enum sent to Google. An
  `available` record carries a `p75` object; `insufficient` and `error`
  records carry no measurement or collection-provenance blocks. `deviceMix`
  is valid only on the `all` record because it is the aggregate's device
  decomposition; tablet traffic remains visible there rather than being
  forced into phone or desktop. Fractions are CrUX's reported four-decimal
  values, so a sum marginally above one from rounding is valid while
  materially overlapping fractions are corruption.
- CrUX `collectionPeriod` is the API's inclusive rolling collection window.
  Its dates are provenance and must not be replaced by local run dates.
- `gaps` uses stable ids — `crux` (every queried population proves
  insufficient), `edge-ttfb` (no host produced a usable edge measurement),
  `gsc-cwv` (Search Console still has no CWV API), and
  `inp-field` (no usable field INP value was returned) today; new ids are
  added as new gaps are recorded. Pending artifacts carry only `gsc-cwv`.
  Absence of an id does not prove the gap closed: an errored or
  unattempted query makes the answer unknown, and partial-artifact readers
  must inspect row statuses. When at least one origin has usable CrUX data,
  notes name each origin that has none, distinguishing canonical
  insufficiency from availability left unknown by errored or missing rows.
  An id is lowercase ASCII alphanumeric segments
  joined by single hyphens — the digest renders ids verbatim in code spans,
  so they carry no whitespace, markup, or case noise.
- `notes` are maintainer- or machine-authored findings: unique, nonempty,
  free of leading or trailing whitespace. Machine-authored notes derived
  from run scope, availability preflight, vendor text, or coordinator text
  carry a source label such as `Scope:`, `Observatory:`, `PageSpeed:`, or
  `CrUX:` and apply the same concise-evidence cap after the label is
  added. Interior line breaks are legitimate multi-line prose; the digest
  indents continuation lines so they cannot escape the bullet.
- Concise evidence text answers operator-facing diagnostics too — the
  pipeline keeps one copy of each vendor message, so the same collapse,
  strip, and truncation bound what the CLI prints, not only what the
  artifact commits.
- New fields may be added; `schemaVersion` bumps only on breaking change.
