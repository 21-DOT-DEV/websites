# CWV baseline — recorded observation

Regenerate with `nocorrect swift run util vitals baseline`. Do not edit by
hand below the GENERATED marker — the writer owns the status line there, so
this file can never disagree with `baseline.json`; maintainer-maintained
fields live above the marker.

## Maintainer-maintained readings

| Reading | Status | Date | Notes |
|---|---|---|---|
| Search Console CWV report — 21.dev | ☐ checked | — | dashboard-only, no API |
| Search Console CWV report — docs.21.dev | ☐ checked | — | expected "No data available" |
| Ahrefs Site Audit + PSI key — 21.dev | ☐ configured | — | scheduled crawl on |
| Ahrefs Site Audit + PSI key — docs.21.dev | ☐ configured | — | scheduled crawl on |
| Cloudflare beacon history (one-time GraphQL read) | ☑ declined by maintainer | 2026-11-19 | stays an available option — see `research.md` D2 |

## What's measured

| Source | Type | Covers | Notes |
|---|---|---|---|
| Cloudflare Observatory | lab | LCP, CLS, FCP, SI, TBT, TTFB, score × mobile/desktop, one region per page (~21 available; `--region` override) | REST API, plan quota |
| PageSpeed Insights | lab | same set, five distinct retained analyses per page/form factor; exact-evidence matches count once; per-metric medians + coverage | same API Ahrefs reads |
| CrUX API | field probe | origin p75 LCP/INP/CLS/FCP/TTFB for all/phone/desktop + collection dates | first run: both origins `available` |
| Cloudflare GraphQL | field (edge) | TTFB + origin-response p50/p95/p99, 28-day | only edge-observable metric |

INP is proxied by TBT (passive lab cannot measure interaction); WebPageTest
scripted tests are the documented upgrade path if a page becomes
interactive. Thresholds judged at p75: LCP ≤ 2.5s · INP ≤ 200ms · CLS ≤ 0.1.

<!-- GENERATED — everything below is rewritten by `util vitals baseline` -->

**Status: COMPLETE — generated 2026-12-29T09:17:25Z.**

Per-sample evidence — analysis timestamps, verbatim warnings, and audit error text — lives in [baseline.json](baseline.json).

## PageSpeed Insights — repeated lab measurements

Medians are upper medians over distinct retained analyses, computed independently per metric. Matching results are counted once because a PSI cache replay cannot be ruled out. Cells read `median (coverage, min–max)` — coverage counts the finite values behind that median against the cell's distinct-analysis target.

| Page | Factor | LCP ms | CLS | TBT ms | FCP ms | SI ms | TTFB ms | Score |
|---|---|---|---|---|---|---|---|---|
| https://21.dev | mobile | 901 (5/5, 901–902) | 0 (5/5, 0–0) | 0 (5/5, 0–0) | 901 (5/5, 901–902) | 901 (5/5, 901–902) | 18 (5/5, 16–231) | 100 (5/5, 100–100) |
| https://21.dev | desktop | 241 (5/5, 241–242) | 0 (5/5, 0–0) | 0 (5/5, 0–0) | 241 (5/5, 241–242) | 241 (5/5, 241–249) | 19 (5/5, 15–54) | 100 (5/5, 100–100) |
| https://21.dev/blog/hello-world/ | mobile | 901 (5/5, 901–901) | 0 (5/5, 0–0) | 0 (5/5, 0–0) | 901 (5/5, 901–901) | 901 (5/5, 901–1006) | 19 (5/5, 15–32) | 100 (5/5, 100–100) |
| https://21.dev/blog/hello-world/ | desktop | 241 (5/5, 241–241) | 0 (5/5, 0–0) | 0 (5/5, 0–0) | 241 (5/5, 241–241) | 241 (5/5, 241–290) | 17 (5/5, 14–36) | 100 (5/5, 100–100) |
| https://21.dev/packages/ | mobile | 901 (5/5, 901–901) | 0 (5/5, 0–0) | 0 (5/5, 0–0) | 901 (5/5, 901–901) | 901 (5/5, 901–901) | 18 (5/5, 15–45) | 100 (5/5, 100–100) |
| https://21.dev/packages/ | desktop | 241 (5/5, 241–242) | 0 (5/5, 0–0) | 0 (5/5, 0–0) | 241 (5/5, 241–242) | 242 (5/5, 241–251) | 26 (5/5, 17–34) | 100 (5/5, 100–100) |
| https://21.dev/packages/p256k/ | mobile | 1052 (5/5, 1051–1052) | 0 (5/5, 0–0) | 0 (5/5, 0–0) | 1052 (5/5, 1051–1052) | 1052 (5/5, 1051–1052) | 23 (5/5, 15–38) | 100 (5/5, 100–100) |
| https://21.dev/packages/p256k/ | desktop | 282 (5/5, 282–282) | 0 (5/5, 0–0) | 0 (5/5, 0–0) | 282 (5/5, 282–282) | 282 (5/5, 282–282) | 20 (5/5, 15–32) | 100 (5/5, 100–100) |
| https://docs.21.dev | mobile | 2619 (5/5, 2572–2824) | 0 (5/5, 0–0) | 117 (5/5, 27–352) | 1051 (5/5, 1051–1052) | 1505 (5/5, 1274–1984) | 16 (5/5, 16–17) | 96 (5/5, 87–97) |
| https://docs.21.dev | desktop | 635 (5/5, 628–645) | 0 (5/5, 0–0) | 3 (5/5, 2–4) | 281 (5/5, 281–282) | 539 (5/5, 462–572) | 15 (5/5, 14–19) | 100 (5/5, 100–100) |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/ | mobile | 2782 (5/5, 2611–2920) | 0 (5/5, 0–0) | 434 (5/5, 193–630) | 902 (5/5, 901–902) | 2167 (5/5, 1604–2567) | 16 (5/5, 15–29) | 85 (5/5, 79–94) |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/ | desktop | 759 (5/5, 724–809) | 0.003 (5/5, 0.003–0.003) | 141 (5/5, 113–179) | 242 (5/5, 241–242) | 723 (5/5, 637–792) | 15 (5/5, 15–68) | 97 (5/5, 95–98) |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/prune(\_:)/ | mobile | 2431 (5/5, 2422–2482) | 0 (5/5, 0–0) | 96 (5/5, 48–357) | 902 (5/5, 901–902) | 1284 (5/5, 1209–2027) | 14 (5/5, 14–142) | 97 (5/5, 89–98) |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/prune(\_:)/ | desktop | 638 (5/5, 537–734) | 0 (5/5, 0–0) | 58 (5/5, 40–232) | 242 (5/5, 241–242) | 533 (5/5, 468–775) | 14 (5/5, 13–15) | 100 (5/5, 92–100) |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/testnet()/ | mobile | 2427 (5/5, 2422–2456) | 0 (5/5, 0–0) | 73 (5/5, 50–141) | 902 (5/5, 901–902) | 1447 (5/5, 1272–1517) | 16 (5/5, 15–166) | 97 (5/5, 96–98) |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/testnet()/ | desktop | 650 (5/5, 632–814) | 0 (5/5, 0–0) | 76 (5/5, 50–338) | 242 (5/5, 241–242) | 589 (5/5, 474–795) | 15 (5/5, 14–16) | 99 (5/5, 85–100) |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/validate()/ | mobile | 2440 (5/5, 2421–2452) | 0 (5/5, 0–0) | 123 (5/5, 50–174) | 901 (5/5, 901–902) | 1407 (5/5, 1230–1431) | 16 (5/5, 14–33) | 97 (5/5, 95–98) |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/validate()/ | desktop | 652 (5/5, 633–772) | 0 (5/5, 0–0) | 96 (5/5, 60–246) | 242 (5/5, 241–242) | 591 (5/5, 532–792) | 13 (5/5, 12–18) | 99 (5/5, 90–100) |
| https://docs.21.dev/documentation/bitcoin/blocktemplate/ | mobile | 2453 (5/5, 2429–2642) | 0 (5/5, 0–0) | 155 (5/5, 74–409) | 902 (5/5, 901–902) | 1584 (5/5, 1294–1930) | 16 (5/5, 14–75) | 96 (5/5, 87–97) |
| https://docs.21.dev/documentation/bitcoin/blocktemplate/ | desktop | 684 (5/5, 670–754) | 0 (5/5, 0–0) | 106 (5/5, 78–180) | 241 (5/5, 241–242) | 630 (5/5, 566–702) | 15 (5/5, 13–17) | 99 (5/5, 95–99) |
| https://docs.21.dev/documentation/bitcoin/btcamount/\*(\_:\_:)/ | mobile | 2432 (5/5, 2132–2452) | 0 (5/5, 0–0) | 79 (5/5, 59–218) | 901 (5/5, 901–902) | 1295 (5/5, 1236–1549) | 15 (5/5, 12–17) | 98 (5/5, 94–99) |
| https://docs.21.dev/documentation/bitcoin/btcamount/\*(\_:\_:)/ | desktop | 630 (5/5, 626–696) | 0 (5/5, 0–0) | 56 (5/5, 49–96) | 241 (5/5, 241–242) | 511 (5/5, 504–630) | 16 (5/5, 13–18) | 100 (5/5, 99–100) |
| https://docs.21.dev/documentation/bitcoin/btcamount/-(\_:\_:)/ | mobile | 2440 (5/5, 2432–2450) | 0 (5/5, 0–0) | 107 (5/5, 71–169) | 902 (5/5, 902–902) | 1339 (5/5, 1257–1417) | 14 (5/5, 14–16) | 97 (5/5, 96–97) |
| https://docs.21.dev/documentation/bitcoin/btcamount/-(\_:\_:)/ | desktop | 651 (5/5, 584–741) | 0 (5/5, 0–0) | 60 (5/5, 43–160) | 241 (5/5, 241–242) | 550 (5/5, 504–724) | 16 (5/5, 13–30) | 100 (5/5, 96–100) |
| https://docs.21.dev/documentation/bitcoin/btcamount/ | mobile | 2458 (5/5, 2425–2625) | 0 (5/5, 0–0.03) | 192 (5/5, 102–350) | 902 (5/5, 901–902) | 1737 (5/5, 1427–1833) | 15 (5/5, 14–41) | 95 (5/5, 89–97) |
| https://docs.21.dev/documentation/bitcoin/btcamount/ | desktop | 664 (5/5, 649–685) | 0.022 (5/5, 0.022–0.022) | 82 (5/5, 70–113) | 241 (5/5, 241–242) | 624 (5/5, 589–701) | 15 (5/5, 13–167) | 99 (5/5, 98–99) |
| https://docs.21.dev/documentation/bitcoin/btcamount/init(btc:)/ | mobile | 2457 (5/5, 2421–2474) | 0.005 (5/5, 0.005–0.005) | 127 (5/5, 47–235) | 901 (5/5, 901–902) | 1524 (5/5, 1197–1542) | 16 (5/5, 15–17) | 96 (5/5, 93–98) |
| https://docs.21.dev/documentation/bitcoin/btcamount/init(btc:)/ | desktop | 722 (5/5, 638–762) | 0 (5/5, 0–0) | 164 (5/5, 68–366) | 242 (5/5, 241–242) | 661 (5/5, 518–853) | 14 (5/5, 14–18) | 96 (5/5, 84–99) |

### Sampling health

| Page | Factor | Samples | Rejected | Warnings | Audit errors | Cell error |
|---|---|---|---|---|---|---|
| https://21.dev | mobile | 5/5 | 1 | 0 | 0 | — |
| https://21.dev | desktop | 5/5 | 1 | 0 | 0 | — |
| https://21.dev/blog/hello-world/ | mobile | 5/5 | 0 | 0 | 0 | — |
| https://21.dev/blog/hello-world/ | desktop | 5/5 | 1 | 0 | 0 | — |
| https://21.dev/packages/ | mobile | 5/5 | 1 | 0 | 0 | — |
| https://21.dev/packages/ | desktop | 5/5 | 0 | 0 | 0 | — |
| https://21.dev/packages/p256k/ | mobile | 5/5 | 0 | 0 | 0 | — |
| https://21.dev/packages/p256k/ | desktop | 5/5 | 0 | 0 | 0 | — |
| https://docs.21.dev | mobile | 5/5 | 0 | 5 | 0 | — |
| https://docs.21.dev | desktop | 5/5 | 0 | 5 | 0 | — |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/ | mobile | 5/5 | 0 | 0 | 0 | — |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/ | desktop | 5/5 | 0 | 0 | 0 | — |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/prune(\_:)/ | mobile | 5/5 | 0 | 0 | 0 | — |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/prune(\_:)/ | desktop | 5/5 | 0 | 0 | 0 | — |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/testnet()/ | mobile | 5/5 | 0 | 0 | 0 | — |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/testnet()/ | desktop | 5/5 | 0 | 0 | 0 | — |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/validate()/ | mobile | 5/5 | 0 | 0 | 0 | — |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/validate()/ | desktop | 5/5 | 0 | 0 | 0 | — |
| https://docs.21.dev/documentation/bitcoin/blocktemplate/ | mobile | 5/5 | 0 | 0 | 0 | — |
| https://docs.21.dev/documentation/bitcoin/blocktemplate/ | desktop | 5/5 | 0 | 0 | 0 | — |
| https://docs.21.dev/documentation/bitcoin/btcamount/\*(\_:\_:)/ | mobile | 5/5 | 0 | 0 | 0 | — |
| https://docs.21.dev/documentation/bitcoin/btcamount/\*(\_:\_:)/ | desktop | 5/5 | 0 | 0 | 0 | — |
| https://docs.21.dev/documentation/bitcoin/btcamount/-(\_:\_:)/ | mobile | 5/5 | 0 | 0 | 0 | — |
| https://docs.21.dev/documentation/bitcoin/btcamount/-(\_:\_:)/ | desktop | 5/5 | 0 | 0 | 0 | — |
| https://docs.21.dev/documentation/bitcoin/btcamount/ | mobile | 5/5 | 0 | 0 | 0 | — |
| https://docs.21.dev/documentation/bitcoin/btcamount/ | desktop | 5/5 | 0 | 0 | 0 | — |
| https://docs.21.dev/documentation/bitcoin/btcamount/init(btc:)/ | mobile | 5/5 | 0 | 0 | 0 | — |
| https://docs.21.dev/documentation/bitcoin/btcamount/init(btc:)/ | desktop | 5/5 | 0 | 0 | 0 | — |

## Cloudflare Observatory — single-run lab measurements

One test per page; each form factor is a single vendor report, so treat these as spot checks beside the repeated PageSpeed medians.

| Page | Factor | LCP ms | CLS | TBT ms | FCP ms | SI ms | TTFB ms | Score | Error |
|---|---|---|---|---|---|---|---|---|---|
| https://21.dev | mobile | 839 | 0 | 0 | 839 | 839 | 24 | 100 | — |
| https://21.dev | desktop | 269 | 0 | 0 | 258 | 307 | 52 | 100 | — |
| https://21.dev/blog/hello-world/ | mobile | 862 | 0 | 0 | 862 | 862 | 22 | 100 | — |
| https://21.dev/blog/hello-world/ | desktop | 261 | 0 | 0 | 240 | 255 | 22 | 100 | — |
| https://21.dev/packages/ | mobile | 898 | 0 | 22 | 898 | 898 | 36 | 100 | — |
| https://21.dev/packages/ | desktop | 260 | 0 | 0 | 237 | 237 | 19 | 100 | — |
| https://21.dev/packages/p256k/ | mobile | 1080 | 0 | 28 | 1080 | 1080 | 33 | 100 | — |
| https://21.dev/packages/p256k/ | desktop | 315 | 0 | 0 | 315 | 399 | 32 | 100 | — |
| https://docs.21.dev | mobile | 3027 | 0 | 807 | 1134 | 1850 | 22 | 75 | — |
| https://docs.21.dev | desktop | 732 | 0 | 59 | 302 | 690 | 42 | 100 | — |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/ | mobile | 3873 | 0 | 1953 | 1228 | 2649 | 24 | 60 | — |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/ | desktop | 823 | 0 | 158 | 348 | 886 | 54 | 95 | — |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/prune(\_:)/ | mobile | 2884 | 0 | 1118 | 1123 | 1838 | 23 | 72 | — |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/prune(\_:)/ | desktop | 676 | 0 | 65 | 297 | 651 | 22 | 99 | — |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/testnet()/ | mobile | 3484 | 0 | 1582 | 1165 | 2172 | 40 | 64 | — |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/testnet()/ | desktop | 722 | 0 | 126 | 297 | 671 | 21 | 98 | — |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/validate()/ | mobile | 2834 | 0 | 1078 | 1126 | 1719 | 19 | 73 | — |
| https://docs.21.dev/documentation/bitcoin/bitcoinconfig/validate()/ | desktop | 828 | 0 | 302 | 300 | 947 | 20 | 86 | — |
| https://docs.21.dev/documentation/bitcoin/blocktemplate/ | mobile | 3515 | 0 | 1802 | 1219 | 2456 | 24 | 63 | — |
| https://docs.21.dev/documentation/bitcoin/blocktemplate/ | desktop | 718 | 0 | 135 | 297 | 725 | 22 | 97 | — |
| https://docs.21.dev/documentation/bitcoin/btcamount/\*(\_:\_:)/ | mobile | 3204 | 0 | 1324 | 1132 | 2016 | 43 | 68 | — |
| https://docs.21.dev/documentation/bitcoin/btcamount/\*(\_:\_:)/ | desktop | 893 | 0 | 271 | 313 | 967 | 21 | 88 | — |
| https://docs.21.dev/documentation/bitcoin/btcamount/-(\_:\_:)/ | mobile | 2649 | 0 | 612 | 1121 | 1567 | 59 | 81 | — |
| https://docs.21.dev/documentation/bitcoin/btcamount/-(\_:\_:)/ | desktop | 750 | 0 | 125 | 298 | 845 | 50 | 98 | — |
| https://docs.21.dev/documentation/bitcoin/btcamount/ | mobile | 3323 | 0.03 | 1477 | 1129 | 2377 | 56 | 66 | — |
| https://docs.21.dev/documentation/bitcoin/btcamount/ | desktop | 796 | 0.02 | 204 | 301 | 926 | 23 | 93 | — |
| https://docs.21.dev/documentation/bitcoin/btcamount/init(btc:)/ | mobile | 2743 | 0 | 764 | 1122 | 1560 | 21 | 77 | — |
| https://docs.21.dev/documentation/bitcoin/btcamount/init(btc:)/ | desktop | 667 | 0 | 50 | 296 | 582 | 20 | 100 | — |

## CrUX field populations

p75 values per device population; collection windows are CrUX's own provenance.

| Origin | Population | Result | LCP ms | INP ms | CLS | FCP ms | TTFB ms | Collection window | Device mix |
|---|---|---|---|---|---|---|---|---|---|
| https://21.dev | all | available | 1242 | 72 | 0 | 1241 | 742 | 2026-11-30 – 2026-12-27 | d 81% · p 19% · t 0% |
| https://21.dev | phone | available | 1658 | 113 | 0 | 1688 | 891 | 2026-11-30 – 2026-12-27 | — |
| https://21.dev | desktop | available | 1116 | 58 | 0 | 1115 | 695 | 2026-11-30 – 2026-12-27 | — |
| https://docs.21.dev | all | available | 1931 | 71 | 0 | 1027 | 382 | 2026-11-30 – 2026-12-27 | d 77% · p 23% · t 0% |
| https://docs.21.dev | phone | available | 2385 | — | 0 | 1334 | 496 | 2026-11-30 – 2026-12-27 | — |
| https://docs.21.dev | desktop | available | 1750 | 61 | 0.03 | 915 | 347 | 2026-11-30 – 2026-12-27 | — |

## Edge TTFB — Cloudflare edge observation

Percentile triples read p50/p95/p99 in milliseconds.

| Host | Window days | Requests | Edge p50/p95/p99 ms | Origin p50/p95/p99 ms | Result |
|---|---|---|---|---|---|
| 21.dev | 28 | — | — | — | unavailable — zone '\<zone>' does not have access to the field 'edgetimetofirstbytemsp50' from the path; plan reports timing fields: avg\_originResponseDurationMs, dimensions\_originResponseDurationMs, quantiles\_originResponseDurationMsP25, quantiles\_origi… |
| docs.21.dev | 28 | — | — | — | unavailable — zone '\<zone>' does not have access to the field 'edgetimetofirstbytemsp50' from the path; plan reports timing fields: avg\_originResponseDurationMs, dimensions\_originResponseDurationMs, quantiles\_originResponseDurationMsP25, quantiles\_origi… |

## Gaps

- `edge-ttfb`
- `gsc-cwv`
