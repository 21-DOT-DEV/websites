# Contracts — external APIs

The four surfaces `util vitals` touches. Auth details live in
`CredentialStore` / `VitalsCommand`; this file pins the wire shapes.

Credential rule that applies to every surface: secrets travel in request
**headers**, never URL query strings — recorded error text lands in
committed `baseline.*` artifacts, and a `?key=` parameter inside a logged
URL would leak it. The Google header shape is verified behavior, not just
preference: invalid-key probes against both Google endpoints produce the
same API-key rejection whether the deliberately invalid key travels in
`X-Goog-Api-Key` or `key=`.
Measured page URLs must be absolute HTTP(S) URLs without userinfo. CrUX
origins use the same scheme/host(/port) boundary plus only the optional root
path — never a deeper path, query, or fragment. Credential-bearing or
malformed inputs fail request construction before they can consume quota or
leak into an artifact.

## Cloudflare REST (Observatory, open beta) — `https://api.cloudflare.com/client/v4`

Auth: `Authorization: Bearer <CLOUDFLARE_API_TOKEN>` (token needs
**Zone → Settings → Write** to trigger tests and **Zone → Analytics → Read**
for the GraphQL query below — `httpRequestsAdaptiveGroups` is zone-scoped,
so Account-level Analytics Read does not cover it).

| Call | Purpose |
|---|---|
| `GET /zones/{zone}/speed_api/availabilities` | Plan quota + allowed regions |
| `POST /zones/{zone}/speed_api/pages/{url}/tests` body `{"region": "<region>"}` | Start a test; `{url}` is the full page URL percent-encoded into the path. Returns `result.id` |
| `GET /zones/{zone}/speed_api/pages/{url}/tests/{id}` | Poll until `desktopReport.state` and `mobileReport.state` are `COMPLETE`/`COMPLETED`/`FAILED` |
| `POST /zones/{zone}/speed_api/schedule/{url}` | (Optional) create a recurring schedule — dashboard equivalent |

Envelope: `{"success": bool, "result": …, "errors": [{"code", "message"}]}`.
`COMPLETE` is the spelling shown by Cloudflare's current docs, while older
examples use `COMPLETED`; both are terminal success spellings. A collection
poll that reaches its deadline reports the last-seen report states rather
than inventing failure text without evidence.

Observatory orchestration is two-phase. Availability is checked first and
compared with the total page count across both sites because both hosts
share one zone. An answer explicitly below the needed count, or a nonempty
allowed-region list omitting the requested region, is certain insufficiency;
the region failure lists the allowed regions. Certain insufficiency stops a
run writing the authoritative output before the expensive measurement
phase, while output to any other destination warns and continues without
triggering Observatory tests so Google and edge evidence can
still be collected. An availability endpoint that still cannot answer after
a brief retry also stops an authoritative-output run before any measurement;
output to any other destination warns and continues without triggering
Observatory tests.
An answer that omits optional
quota or region fields cannot prove sufficiency, so the run warns and
records that uncertainty in the notes, but missing optional fields are not
proof of failure; they neither stop measurement nor suppress Observatory
starts. CrUX and edge probes finish
before lab traffic starts; tests are then triggered together, PageSpeed's
long repeated phase runs while Cloudflare measures, and Observatory
collection begins only after PageSpeed finishes. Trigger network timeouts
are terminal evidence; 429 responses are retried after `Retry-After` within
a narrow bound, and refusals caused by simultaneous-test capacity defer the
affected starts until after PageSpeed. Collection polls no faster than every
five seconds with jittered backoff up to fifteen seconds and a five-minute
deadline for the whole collection step; a 429 during collection honors
`Retry-After` within that same deadline, while other transport failures are
terminal evidence. Most completed tests should need only one request.

## Cloudflare GraphQL — `POST https://api.cloudflare.com/client/v4/graphql`

Plan limits are read first via the `settings` node — zone-scoped, once
per host's data query — since `maxDuration`/`notOlderThan` are plan- and
token-relative and no static table exists; `availableFields` is fetched
in the same call but only as diagnostics:

```graphql
query($zone: string!) {
  viewer { zones(filter: {zoneTag: $zone}) {
    settings { httpRequestsAdaptiveGroups {
      enabled availableFields maxDuration notOlderThan
    } }
  } }
}
```

Three outcomes skip the data query with `unavailable`: a requested
window below one day (guarded before the probe), `enabled: false`,
or a plan window below one day (`date_geq` can't express sub-day
windows). `availableFields` is recorded for diagnostics but never
gates — a plan lacking the timing fields still sends the query and
records Cloudflare's own refusal in `detail`, trailed only by the
report's timing-field names ("none" when it reports none). A settings
call that can't answer likewise proceeds at the requested window and
records the probe failure in `detail`.

Edge field timing, zone-scoped, per host, trailing window:

```graphql
query($zone: string!, $since: Date!, $host: string!) {
  viewer { zones(filter: {zoneTag: $zone}) {
    httpRequestsAdaptiveGroups(limit: 1, filter: {
      date_geq: $since,
      clientRequestHTTPHost_in: [$host],
      edgeResponseContentTypeName: "html",
      requestSource: "eyeball"
    }) {
      count
      quantiles {
        edgeTimeToFirstByteMsP50 edgeTimeToFirstByteMsP95 edgeTimeToFirstByteMsP99
        originResponseDurationMsP50 originResponseDurationMsP95 originResponseDurationMsP99
      }
    }
  } }
}
```

Timing fields are plan-gated; absent permission/plan → recorded
`unavailable` with the error text, never a hard failure. The 28-day
window clamps to the dataset's per-plan `maxDuration`/`notOlderThan`
limits — the artifact's `windowDays` records the window actually queried
(`0` when the settings gate meant no data query was sent). A caller-supplied
window beyond 28 days is rejected before any query is sent — thrown from
both public entry points as `windowDaysExceedsMaximum`, distinct from the
malformed-host error — because the artifact can never store the result:
a configuration defect known in advance, not a measurement outcome. The
bounds are deliberately asymmetric: a sub-day window is recorded as
`unavailable` rather than thrown, because plan clamping can legitimately
produce it, while nothing legitimate produces 29.
Under a one-day plan window the UTC-aligned `since` is today's midnight,
so a run just after midnight measures only the elapsed minutes — a small
honest window, not a missing one.

## PageSpeed Insights — `GET https://pagespeedonline.googleapis.com/pagespeedonline/v5/runPagespeed`

Auth: `X-Goog-Api-Key: <GOOGLE_API_KEY>` header (key effectively required —
keyless quota is shared-IP and 429-prone).

Query: `url`, `strategy=MOBILE|DESKTOP`, `category=PERFORMANCE`. The measured
URL is embedded as one query value with strict RFC 3986 percent-encoding so a
literal `+` is not decoded as a space. `www.googleapis.com` appears in
Google's getting-started examples; the canonical service endpoint and
uppercase enum values above are the wire shape the client emits. No
cache-busting query parameter is added to the measured URL — varying that
URL would change what is measured.

PSI is a synchronous Lighthouse service whose documented maximum server-side
analysis time is 120 seconds. The client's request/resource ceiling is 150
seconds; client-local URL caching is disabled. Google's service cache can
return the same analysis for a repeated exact request within about one
minute, so HTTP success alone is not proof of a distinct measurement. The
measurement coordinator waits at least 61 seconds after one cacheable
Lighthouse response completes before requesting the same page/form-factor
cell again. Cacheable means a successful or invalid LHR, an exact
`lighthouseError` envelope signaling a Lighthouse-level failure even though
no timestamp was returned, or an error response carrying an analysis
timestamp field; generic transport, quota, and service-overload
failures do not by themselves start this window. The completion anchor is
deliberately conservative because Google's public guidance does not specify
whether its response-cache lifetime starts at request start or response
generation. Distinctness begins with
`analysisUTCTimestamp` (`lighthouseResult.fetchTime` is the compatibility
fallback). Timestamps must be parseable ISO8601 values. When both are present
they are expected to denote the same instant — ISO8601 spelling differences
such as `.000Z` versus `Z` are not a conflict. Different instants invalidate
the response because timestamp distinctness is ambiguous. Malformed timestamps
and responses without either timestamp cannot count as samples.

Timestamp distinctness is necessary but not sufficient evidence of a new
analysis. A response whose retained evidence exactly matches an accepted
sample for the same page/form-factor cell apart from the timestamp is treated
as a cache replay: all seven metric values and their missingness, metric
errors, warnings, final URL, Lighthouse version, browser agent, and benchmark
index must match exactly, with no numeric tolerance. The duplicate detail
names the matched analysis timestamp so the artifact can later be recounted
under the older timestamp-only rule. The check is skipped when there are no
timing values to compare — two empty results do not prove a replay. Exact
evidence duplicates use the same bounded replacement attempts and reduced-
coverage outcome as repeated timestamps. This rule is deliberately
conservative: a genuinely stable page can lose one real measurement, which
understates confidence rather than presenting one replay as several
measurements.

Reads per accepted analysis:

- top-level `analysisUTCTimestamp`;
- `lighthouseResult.lighthouseVersion`, `fetchTime`, `finalUrl` /
  `finalDisplayedUrl`, `userAgent`, `environment.benchmarkIndex`, and
  verbatim `runWarnings`;
- `lighthouseResult.categories.performance.score`, scaled from PSI's
  documented 0–1 input to the artifact's nearest integer 0–100 (out-of-range
  input is null, never reinterpreted);
- `audits.{largest-contentful-paint, cumulative-layout-shift,
  total-blocking-time, first-contentful-paint, speed-index,
  server-response-time}.numericValue` whenever the audit carries a present,
  finite value — the number is the unscored measurement regardless of how
  Lighthouse labels the audit's *score* presentation. Only the exact-case
  modes `error`, `notApplicable`, and `manual` — the modes meaning no
  measurement happened — plus a malformed non-string mode field reject a
  present value; `numeric`, `binary`, `metricSavings`, `informative`, an
  absent mode, and unknown future labels all accept it. Upstream has renamed
  this taxonomy repeatedly — `server-response-time` alone has been `binary`,
  `metricSavings`, and `informative` across versions, and Lighthouse 13.8.0
  ships real TTFB numbers under `informative` — so accepting only
  allowlisted labels silently drops real measurements on the next vendor
  rename. Mode matching is exact-case, an assumption: no upstream evidence
  shows miscased labels in use, and a future miscased no-measurement label
  would be accepted rather than dropped. Negative and non-finite wire
  values are never measurement evidence;
- concise audit error text for any of those audits whose
  `scoreDisplayMode` is `error` — whitespace-collapsed to one line and
  capped at 240 characters rather than copied as a raw diagnostic blob —
  plus a short reason whenever a present number is rejected by its display
  mode, so a real measurement never disappears from every analysis without
  explanation.

A top-level Lighthouse `runtimeError` other than the legacy `NO_ERROR`
sentinel invalidates that analysis. Sentinel matching is exact-case — an
assumption, like the display-mode matching above: no upstream evidence
documents a lowercase or mixed-case sentinel, and treating one as an error
is the failure direction that surfaces in the artifact rather than silently
dropping a measurement. Otherwise metrics are accepted
independently: an errored, malformed, or absent audit affects only that
metric, warnings are evidence rather than automatic failure, and a timestamped
analysis with no metric values is zero-coverage evidence rather than a fake
zero. `loadingExperience` sections are parse-tolerant but ignored — CrUX is
queried directly. Raw PSI/Lighthouse JSON is not committed to the baseline.

The service performs one HTTP attempt and classifies it as transient or
permanent. A PSI HTTP 500 whose nested Google error reason is
`lighthouseError` is never generic service overload. When its message
embeds one of the instrumentation runtime codes below it receives the same
bounded replacement attempt; a page/input code or an uncoded Lighthouse
failure is permanent. Google's PHP API client conservatively excludes the
reason from generic 5xx retries because many such failures are 4xx-like
page/input failures; this implementation applies the finer canonical-code
taxonomy instead of treating every Lighthouse failure as either overload
or permanent. The measurement coordinator owns bounded retries:
exponential backoff with jitter for transient transport failures,
408/425/429/other 5xx responses, and infrastructure-like Lighthouse runtime
errors; `Retry-After` is honored up to a 120-second run budget; permanent
input, credential, and page failures are recorded rather than retried.
Attempts classified as rate limiting — HTTP 429 or a Google
`RESOURCE_EXHAUSTED` status — pace on their own slower schedule
(30 seconds then 60, jittered) rather than the transport schedule's
sub-second start: quota windows operate on the order of a minute or longer
while transport and overload failures recover in seconds. The cumulative
wait before exhaustion — about 90 seconds — is deliberately longer than the
60-second quota window Google's documentation implies; both that window's
exact granularity and whether Google sends `Retry-After` on real 429
responses are unverified assumptions, recorded here rather than stated as
fact.

Quota exhaustion stops the run. The first terminal rate-limit signal — an
over-budget `Retry-After`, or a rate-limit failure that outlasted the long
retry window — closes a shared flag both coordinator implementations check
before every new attempt, including after waking from the concurrency
queue. Requests already in flight finish and count; attempts never sent are
never sent. Cells or populations that never started record an explicit
`not attempted — quota exhausted` error with empty attempt lists so the
artifact shows the gap rather than hiding it, and everything collected
before the stop is kept at its reduced coverage. The stop is not a
cancellation: sibling cells measuring normally during one cell's backoff
are unaffected. Each coordinator returns the first exhaustion cause
alongside its results so the baseline writer can surface one line in the
root notes instead of burying it in per-page rows. Brief throttling is a
realistic case — the same key can be pasted into third-party scheduled
crawls — so the stop triggers only on terminal signals, never on a single
retryable 429.
Here infrastructure-like means the measurement-instrumentation failures
`UNKNOWN_ERROR`, `NO_SPEEDLINE_FRAMES`, `SPEEDINDEX_OF_ZERO`,
`NO_SCREENSHOTS`, `INVALID_SPEEDLINE`, `NO_TRACING_STARTED`,
`NO_RESOURCE_REQUEST`, `NO_NAVSTART`, `NO_FCP`, `NO_DCL`,
`TRACING_ALREADY_STARTED`, `PARSING_PROBLEM`, `READ_FAILED`,
`PROTOCOL_TIMEOUT`, `CRI_TIMEOUT`, and `TARGET_CRASHED`. Those failures
are treated as collection/instrumentation problems because upstream evidence
shows browser, trace, and screenshot flakiness; Lighthouse maintainers note
that integrations commonly rerun screenshot failures up to three times.
Retries remain bounded and every rejected attempt stays visible. Document,
security, content-type,
DNS, hung-page, and unknown-future runtime codes remain permanent for that
logical slot — even when they might occasionally be flaky — because they
are page/input evidence rather than pure collection failure. Cancellation
always propagates and never becomes a fabricated measurement gap.

## Chrome UX Report — `POST https://chromeuxreport.googleapis.com/v1/records:queryRecord`

Auth: `X-Goog-Api-Key: <GOOGLE_API_KEY>` header (same Google key as PSI;
enable both APIs on the one project).

Three records are queried per origin:

```jsonc
// all-device aggregate — formFactor key deliberately omitted
{"origin": "<origin>", "metrics": ["largest_contentful_paint",
"interaction_to_next_paint", "cumulative_layout_shift",
"first_contentful_paint", "experimental_time_to_first_byte",
"form_factors"]}

// phone population
{"origin": "<origin>", "formFactor": "PHONE", "metrics": [
"largest_contentful_paint", "interaction_to_next_paint",
"cumulative_layout_shift", "first_contentful_paint",
"experimental_time_to_first_byte"]}

// desktop population — same metrics with "formFactor": "DESKTOP"
```

Use the non-prefixed `interaction_to_next_paint` name. The API discovery
document's prose still names deprecated experimental spellings for some
fields, while Chrome's current CrUX documentation says the non-prefixed INP
schema should be used going forward. `form_factors` is requested only for
the aggregate so tablet share remains visible without a separate tablet
record being mistaken for the phone/desktop populations.

Successful records read `record.metrics.<metric>.percentiles.p75` per
metric, `record.collectionPeriod.firstDate/lastDate` as provenance, and
`record.metrics.form_factors.fractions.{desktop,phone,tablet}` on the
aggregate. Missing or malformed metric percentiles stay null without
poisoning unrelated metrics; a record with no usable p75 metric is a
measurement error. Malformed optional provenance (an invalid
collection date or impossible device fraction) is omitted as null rather
than copied into a corrupt artifact.

Only CrUX's canonical machine-readable no-data error means `insufficient`:

```json
{"error": {"code": 404, "status": "NOT_FOUND", "message": "chrome ux report data not found"}}
```

The human-readable `message` is preserved when present but not used for
classification. Any other 404 — Google's generic HTML 404 page, malformed
JSON, or JSON whose `code`/`status` shape differs — is a recorded
measurement error, because bare HTTP 404 can also mean a wrong method,
wrong endpoint, or intermediary routing failure.

The service performs one HTTP attempt and classifies quota/transport/5xx
failures for the measurement layer, distinguishing rate limiting from
other transient failure exactly as PSI does. The CrUX coordinator retries
only transient transport/service failure with the same bounded backoff,
`Retry-After` budget, rate-limit pacing, and quota-exhaustion stop as the
PSI coordinator — the stop semantics above apply unchanged, with
never-attempted populations recording the same explicit error rows. CrUX
data updates daily, so repeating a successful or canonically insufficient
same-day query cannot produce fresher field data; those responses are final
for the run, never retried to force new measurement content. Intermediate
transport retries are operational detail and do not become artifact rows;
the final per-population result is the measurement evidence.
