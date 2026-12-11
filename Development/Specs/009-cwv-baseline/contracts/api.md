# Contracts — external APIs

The four surfaces `util vitals` touches. Auth details live in
`CredentialStore` / `VitalsCommand`; this file pins the wire shapes.

Credential rule that applies to every surface: secrets travel in request
**headers**, never URL query strings — recorded error text lands in
committed `baseline.*` artifacts, and a `?key=` parameter inside a logged
URL would leak it.

## Cloudflare REST (Observatory, open beta) — `https://api.cloudflare.com/client/v4`

Auth: `Authorization: Bearer <CLOUDFLARE_API_TOKEN>` (token needs
**Zone → Settings → Write** to trigger tests and **Zone → Analytics → Read**
for the GraphQL query below — `httpRequestsAdaptiveGroups` is zone-scoped,
so Account-level Analytics Read does not cover it).

| Call | Purpose |
|---|---|
| `GET /zones/{zone}/speed_api/availabilities` | Plan quota + allowed regions |
| `POST /zones/{zone}/speed_api/pages/{url}/tests` body `{"region": "<region>"}` | Start a test; `{url}` is the full page URL percent-encoded into the path. Returns `result.id` |
| `GET /zones/{zone}/speed_api/pages/{url}/tests/{id}` | Poll until `desktopReport.state` and `mobileReport.state` are `COMPLETE`/`FAILED` |
| `POST /zones/{zone}/speed_api/schedule/{url}` | (Optional) create a recurring schedule — dashboard equivalent |

Envelope: `{"success": bool, "result": …, "errors": [{"code", "message"}]}`.
Each `*Report` is a `LighthouseReport`: `cls`, `fcp`, `lcp`, `performanceScore`,
`si`, `tbt`, `ttfb`, `deviceType`, `state`, `error{code,detail}`, `jsonReportUrl`.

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
(`0` when the settings gate meant no data query was sent).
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
uppercase enum values above are the wire shape the client emits.

Reads `lighthouseResult.categories.performance.score` and
`audits.{largest-contentful-paint, cumulative-layout-shift,
total-blocking-time, first-contentful-paint, speed-index,
server-response-time}.numericValue`. PSI's score is a 0–1 fraction and is
recorded as the nearest integer on the artifact's 0–100 scale; scores outside
that documented input range are recorded as null rather than amplified, and
missing audit numeric values stay null. A legacy `runtimeError` code of
`NO_ERROR` is success; any other runtime error fails the form factor.
`loadingExperience` sections are parse-tolerant but ignored — Google is
deprecating field data in PSI.

## Chrome UX Report — `POST https://chromeuxreport.googleapis.com/v1/records:queryRecord`

Auth: `X-Goog-Api-Key: <GOOGLE_API_KEY>` header (same Google key as PSI;
enable both APIs on the one project).

Body: `{"origin": "<origin>", "metrics": ["largest_contentful_paint",
"interaction_to_next_paint", "cumulative_layout_shift",
"first_contentful_paint", "experimental_time_to_first_byte"]}`

Use the non-prefixed `interaction_to_next_paint` name. The API discovery
document's prose still names the deprecated experimental spelling, while
Chrome's current CrUX documentation says the non-prefixed schema should be
used going forward.

- HTTP 404 → `insufficient` (expected for both origins — recorded finding).
- HTTP 200 → `record.metrics.<metric>.percentiles.p75` per metric.
