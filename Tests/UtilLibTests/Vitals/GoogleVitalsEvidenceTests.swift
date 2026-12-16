//
//  GoogleVitalsEvidenceTests.swift
//  UtilLibTests
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Testing
import UtilLib

/// PSI successful-response evidence parsing — independent metric acceptance,
/// provenance, warnings, concise audit errors, timestamp fallback, and the
/// artifact's performance-score scale. These are pure parser tests: fixtures
/// enter `parseRunPagespeed` directly and never touch the network.
@Suite("Vitals — PageSpeed evidence parsing")
struct VitalsGooglePageSpeedEvidenceTests {

    @Test("a complete PSI response maps metrics, provenance, warnings, and ignores field-data sections")
    func parsesCompletePageSpeedResponse() {
        let result = PageSpeedService.parseRunPagespeed(data: Data(GoogleVitalsFixtures.completePageSpeedFixture.utf8))

        #expect(result.sample == PageSpeedRunEvidence(
            analysisTimestamp: "2026-12-10T12:00:00Z",
            lighthouseVersion: "13.0.0",
            finalDisplayedUrl: "https://21.dev/packages/",
            userAgent: "Mozilla/5.0 Lighthouse/13.0.0",
            benchmarkIndex: 2100,
            warnings: [],
            metrics: LabMetrics(
                lcpMs: 1_840,
                cls: 0.02,
                tbtMs: 120,
                fcpMs: 910,
                speedIndexMs: 1_450,
                ttfbMs: 380,
                performanceScore: 92
            ),
            metricErrors: [:]
        ))
    }

    @Test("missing PSI audit numeric values stay null while unrelated values still map")
    func parsesSparsePageSpeedMetrics() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {
          "categories": {"performance": {"score": 0.5}},
          "audits": {
            "largest-contentful-paint": {"numericValue": 2100.0},
            "server-response-time": {"numericValue": 450.0}
          }
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample?.metrics == LabMetrics(
            lcpMs: 2_100,
            ttfbMs: 450,
            performanceScore: 50
        ))
    }

    @Test("a PSI score of zero remains a measurement, not a missing value")
    func parsesZeroPerformanceScore() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {
          "categories": {"performance": {"score": 0.0}},
          "audits": {"largest-contentful-paint": {"numericValue": 9000.0}}
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample?.metrics.performanceScore == 0)
    }

    @Test("binary floating-point noise in a PSI score still rounds to the intended integer percentage")
    func roundsPerformanceScoreNoise() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {
          "categories": {"performance": {"score": 0.9199999999999999}},
          "audits": {"largest-contentful-paint": {"numericValue": 900.0}}
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample?.metrics.performanceScore == 92)
    }

    @Test("negative Lighthouse numeric audit values are absent rather than impossible measurements")
    func negativeAuditValuesAreAbsent() {
        let data = Data(#"""
        {"analysisUTCTimestamp":"2026-12-10T12:00:00Z",
         "lighthouseResult":{
           "fetchTime":"2026-12-10T12:00:00Z",
           "audits":{
             "largest-contentful-paint":{"numericValue":-1,"scoreDisplayMode":"numeric"},
             "cumulative-layout-shift":{"numericValue":-0.1,"scoreDisplayMode":"numeric"}
           },
           "categories":{"performance":{"score":0.9}}}}
        """#.utf8)

        let outcome = PageSpeedService.parseRunPagespeed(data: data)

        #expect(outcome.sample?.metrics.lcpMs == nil)
        #expect(outcome.sample?.metrics.cls == nil)
    }

    @Test("an out-of-range PSI score is dropped rather than amplified outside the artifact's 0–100 schema")
    func dropsOutOfRangePerformanceScore() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {
          "categories": {"performance": {"score": 92}},
          "audits": {"largest-contentful-paint": {"numericValue": 900.0}}
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample?.metrics.lcpMs == 900)
        #expect(result.sample?.metrics.performanceScore == nil)
    }

    @Test("Lighthouse fetchTime is the compatibility fallback when PSI omits analysisUTCTimestamp")
    func fetchTimeFallbackSuppliesAnalysisTimestamp() {
        let data = Data(#"""
        {"lighthouseResult": {
          "fetchTime": "2026-12-10T12:00:01Z",
          "audits": {"largest-contentful-paint": {"numericValue": 900.0}}
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample?.analysisTimestamp == "2026-12-10T12:00:01Z")
    }

    @Test("runWarnings and audit errors are preserved while unrelated metrics remain usable")
    func warningsAndAuditErrorsAreEvidenceNotAutomaticFailure() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {
          "runWarnings": ["The page may not have finished loading"],
          "categories": {"performance": {"score": 0.4}},
          "audits": {
            "largest-contentful-paint": {"numericValue": 2100.0},
            "total-blocking-time": {
              "scoreDisplayMode": "error",
              "errorMessage": "trace ended before main thread quieted"
            }
          }
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample?.warnings == ["The page may not have finished loading"])
        #expect(result.sample?.metrics.lcpMs == 2_100)
        #expect(result.sample?.metrics.tbtMs == nil)
        #expect(result.sample?.metricErrors["tbtMs"] == "trace ended before main thread quieted")
    }

    @Test("a PSI audit in error display mode does not contribute even a present numeric value")
    func erroredAuditNumericValueDoesNotContribute() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {"audits": {
          "total-blocking-time": {"scoreDisplayMode": "error", "numericValue": 120.0,
            "errorMessage": "trace incomplete"},
          "largest-contentful-paint": {"numericValue": 900.0}
        }}}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample?.metrics.tbtMs == nil)
        #expect(result.sample?.metricErrors["tbtMs"] == "trace incomplete")
        #expect(result.sample?.metrics.lcpMs == 900)
    }

    @Test("one malformed PSI audit entry does not poison unrelated valid metrics")
    func malformedAuditEntryDoesNotPoisonUnrelatedMetrics() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {
          "audits": {
            "largest-contentful-paint": {"numericValue": 2100.0},
            "total-blocking-time": "vendor shape drift",
            "cumulative-layout-shift": {"numericValue": 0.02}
          }
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample?.metrics.lcpMs == 2_100)
        #expect(result.sample?.metrics.cls == 0.02)
        #expect(result.sample?.metrics.tbtMs == nil)
        #expect(result.sample?.metricErrors["tbtMs"] == "malformed audit entry")
    }

    @Test("a malformed PSI performance category affects only the score, not unrelated audits")
    func malformedPerformanceCategoryDoesNotPoisonAudits() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {
          "categories": {"performance": "vendor shape drift"},
          "audits": {"largest-contentful-paint": {"numericValue": 900.0}}
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample?.metrics.performanceScore == nil)
        #expect(result.sample?.metrics.lcpMs == 900)
    }

    @Test("non-string PSI warning elements are omitted while verbatim string warnings remain")
    func malformedWarningElementsAreOmitted() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {
          "runWarnings": ["first warning", 42, {"warning": "nested"}, "second warning"],
          "audits": {"largest-contentful-paint": {"numericValue": 900.0}}
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample?.warnings == ["first warning", "second warning"])
        #expect(result.sample?.metrics.lcpMs == 900)
    }

    @Test("PSI audit error evidence is concise single-line text rather than a raw diagnostic blob")
    func auditErrorEvidenceIsConcise() {
        let longDetail = String(repeating: "audit diagnostic ", count: 30)
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {"audits": {
          "total-blocking-time": {"scoreDisplayMode": "error",
            "errorMessage": "first line\n\nsecond   line \#(longDetail)"}
        }}}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)
        let detail = try? #require(result.sample?.metricErrors["tbtMs"])

        #expect(detail?.hasPrefix("first line second line audit diagnostic") == true)
        #expect(detail?.contains("\n") == false)
        #expect(detail?.count == 240)
        #expect(detail?.hasSuffix("…") == true)
    }

    @Test("not-applicable and manual modes reject a present number and record why")
    func noMeasurementModesRejectPresentNumbers() {
        for mode in ["notApplicable", "manual"] {
            let data = Data(#"""
            {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
             "lighthouseResult": {"audits": {
              "largest-contentful-paint": {"scoreDisplayMode": "numeric", "numericValue": 900.0},
              "total-blocking-time": {"scoreDisplayMode": "\#(mode)", "numericValue": 0.0}
            }}}
            """#.utf8)

            let result = PageSpeedService.parseRunPagespeed(data: data)

            #expect(result.sample?.metrics.lcpMs == 900, "\(mode) leaves unrelated metrics usable")
            #expect(result.sample?.metrics.tbtMs == nil, "\(mode) means no measurement happened")
            #expect(
                result.sample?.metricErrors["tbtMs"] == "not a measurement audit (display mode: \(mode))",
                "a present number rejected because of its mode must not vanish silently"
            )
        }
    }

    @Test("presentation-only display modes contribute their numeric measurement")
    func presentationOnlyModesContributeValues() {
        // Upstream documents `numericValue` as the unscored measurement
        // independent of score presentation; `informative`, `binary`, and
        // `metricSavings` have all labeled real time-to-first-byte numbers
        // across Lighthouse versions.
        for mode in ["informative", "binary", "metricSavings"] {
            let data = Data(#"""
            {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
             "lighthouseResult": {"audits": {
              "largest-contentful-paint": {"scoreDisplayMode": "numeric", "numericValue": 900.0},
              "server-response-time": {"scoreDisplayMode": "\#(mode)", "numericValue": 230.0}
            }}}
            """#.utf8)

            let result = PageSpeedService.parseRunPagespeed(data: data)

            #expect(result.sample?.metrics.lcpMs == 900, "\(mode) leaves unrelated metrics usable")
            #expect(result.sample?.metrics.ttfbMs == 230, "\(mode) only describes score presentation, not the number")
            #expect(result.sample?.metricErrors["ttfbMs"] == nil)
        }
    }

    @Test("a malformed audit display mode does not make its numeric placeholder trustworthy")
    func malformedAuditDisplayModeDoesNotContributeValue() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {"audits": {
          "largest-contentful-paint": {"scoreDisplayMode": "numeric", "numericValue": 900.0},
          "total-blocking-time": {"scoreDisplayMode": 0, "numericValue": 0.0}
        }}}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample?.metrics.lcpMs == 900)
        #expect(result.sample?.metrics.tbtMs == nil)
        #expect(result.sample?.metricErrors["tbtMs"] == "malformed audit display mode")
    }


    @Test("a real captured server-response-time audit contributes time-to-first-byte under metricSavings")
    func realCapturedTtfbAuditContributesValue() {
        // Verbatim audit object captured from a live PSI response
        // (Lighthouse 13.8.0, 21.dev, mobile, one passing fast result):
        // the time-to-first-byte number arrives under `metricSavings`, which
        // no allowlist of modes survives across vendor versions.
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {"lighthouseVersion": "13.8.0", "audits": {
          "server-response-time": {"id":"server-response-time","title":"Initial server response time was short","description":"Keep the server response time for the main document short because all other requests depend on it. [Learn more about the Time to First Byte metric](https://developer.chrome.com/docs/lighthouse/performance/time-to-first-byte/).","score":1,"scoreDisplayMode":"metricSavings","displayValue":"Root document took 0\u00a0ms","metricSavings":{"LCP":0,"FCP":0},"details":{"overallSavingsMs":0,"headings":[{"label":"URL","key":"url","valueType":"url"},{"valueType":"timespanMs","key":"responseTime","label":"Time Spent"}],"items":[{"responseTime":2,"url":"https://21.dev/"}],"type":"opportunity"},"numericValue":2,"numericUnit":"millisecond"}
        }}}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample?.metrics.ttfbMs == 2)
        #expect(result.sample?.metricErrors["ttfbMs"] == nil)
    }

    @Test("unknown or miscased display-mode labels neither grant nor revoke measurement status")
    func unknownDisplayModesArePresentationVariations() {
        // The three no-measurement modes are matched exact-case because the
        // vendor's labels are machine-generated in one canonical casing; a
        // miscased or future label is read as an unknown presentation
        // variation. Unknown labels never revoke the number's measurement
        // status — that failure direction silently emptied real metrics —
        // and they never trigger error-mode handling either.
        for (mode, numericValue) in [("NUMERIC", 0.0), ("Error", 120.0), ("someFutureMode", 42.0)] {
            let data = Data(#"""
            {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
             "lighthouseResult": {"audits": {
              "total-blocking-time": {"scoreDisplayMode": "\#(mode)", "numericValue": \#(numericValue)}
            }}}
            """#.utf8)

            let result = PageSpeedService.parseRunPagespeed(data: data)

            #expect(result.sample?.metrics.tbtMs == numericValue, "\(mode) is unknown, and unknown labels do not revoke measurements")
            #expect(result.sample?.metricErrors["tbtMs"] == nil, "\(mode) must not masquerade as the canonical error mode")
        }
    }

    @Test("a malformed runtime-error shape retains analysis timestamps and cache participation")
    func malformedRuntimeErrorShapeRetainsCacheParticipation() {
        let timestamped = PageSpeedService.parseRunPagespeed(data: Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {"runtimeError": "NO_FCP", "audits": {}}}
        """#.utf8))
        let untimestamped = PageSpeedService.parseRunPagespeed(data: Data(#"""
        {"lighthouseResult": {"runtimeError": "NO_FCP", "audits": {}}}
        """#.utf8))

        #expect(timestamped.sample == nil)
        #expect(timestamped.rejectedAttempt?.kind == .invalid)
        #expect(timestamped.rejectedAttempt?.analysisTimestamp == "2026-12-10T12:00:00Z")
        #expect(timestamped.cacheableLighthouseResponse == true)
        #expect(untimestamped.rejectedAttempt?.kind == .invalid)
        #expect(untimestamped.cacheableLighthouseResponse == true)
    }

    @Test("a malformed error envelope with an analysis timestamp remains cacheable evidence")
    func malformedErrorEnvelopeRetainsTimestampedCacheParticipation() {
        let outcome = PageSpeedService.parseRunPagespeed(
            data: Data(#"""
            {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
             "error": {"code": "500", "message": "wrong-shaped numeric code"}}
            """#.utf8),
            httpStatus: 500
        )

        #expect(outcome.rejectedAttempt?.kind == .invalid)
        #expect(outcome.rejectedAttempt?.analysisTimestamp == "2026-12-10T12:00:00Z")
        #expect(outcome.cacheableLighthouseResponse == true)
        #expect(outcome.isTransient == true)
    }

    @Test("a timestamped Lighthouse result with no usable metrics is still a zero-coverage sample")
    func timestampedMetriclessResultIsAcceptedAsZeroCoverage() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {
          "categories": {"performance": {}},
          "audits": {"largest-contentful-paint": {}}
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample != nil)
        #expect(result.sample?.metrics == LabMetrics())
    }

}
