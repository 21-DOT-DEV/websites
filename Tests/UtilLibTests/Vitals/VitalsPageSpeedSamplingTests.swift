//
//  VitalsPageSpeedSamplingTests.swift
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

/// Repeated-PSI artifact models — independently aggregated medians,
/// explicit per-metric coverage, concise run evidence, and rejected-attempt
/// accounting.
@Suite("Vitals — PageSpeed sampling models")
struct VitalsPageSpeedSamplingTests {

    /// A valid artifact encoded through the production model, exposed as a
    /// mutable JSON object so corruption tests can change one invariant at a
    /// time without relying on the encoder accepting invalid evidence.
    private func validArtifactObject(
        sampleCount: Int = 1,
        rejectedAttempts: [PageSpeedRejectedAttempt] = []
    ) throws -> [String: Any] {
        let samples = (0..<sampleCount).map { index in
            PageSpeedRunEvidence(
                analysisTimestamp: String(format: "2026-12-10T12:%02d:00Z", index),
                metrics: LabMetrics(lcpMs: 900 + Double(index))
            )
        }
        let result = PageSpeedFormFactorResult(
            targetSampleCount: max(1, sampleCount),
            samples: samples,
            rejectedAttempts: rejectedAttempts
        )
        let data = try VitalsJSON.encoder.encode(result)
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func data(from object: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: object)
    }

    @Test("upper median selects an observed value for even-sized samples")
    func upperMedianSelectsObservedValue() {
        #expect(LabMetricsAggregation.upperMedian([1, 2, 3]) == 2)
        #expect(LabMetricsAggregation.upperMedian([1, 2, 3, 4]) == 3)
        #expect(LabMetricsAggregation.upperMedian([]) == nil)
    }

    @Test("aggregation is independent per metric and coverage counts only contributing samples")
    func independentPerMetricAggregation() {
        let samples = [
            LabMetrics(lcpMs: 1_000, cls: 0.01, tbtMs: 100, performanceScore: 90),
            LabMetrics(lcpMs: 2_000, cls: 0.02, fcpMs: 800, performanceScore: 80),
            LabMetrics(lcpMs: 3_000, tbtMs: 300, performanceScore: 70),
        ]

        let aggregate = LabMetricsAggregation.aggregate(samples)

        #expect(aggregate.metrics.lcpMs == 2_000)
        #expect(aggregate.metrics.cls == 0.02)
        #expect(aggregate.metrics.tbtMs == 300)
        #expect(aggregate.metrics.fcpMs == 800)
        #expect(aggregate.metrics.performanceScore == 80)
        #expect(aggregate.coverage.lcpMs.sampleCount == 3)
        #expect(aggregate.coverage.cls.sampleCount == 2)
        #expect(aggregate.coverage.tbtMs.sampleCount == 2)
        #expect(aggregate.coverage.fcpMs.sampleCount == 1)
        #expect(aggregate.coverage.speedIndexMs.sampleCount == 0)
        #expect(aggregate.coverage.performanceScore.sampleCount == 3)
    }

    @Test("coverage min and max expose spread without fabricating uncovered extrema")
    func coverageSpread() {
        let aggregate = LabMetricsAggregation.aggregate([
            LabMetrics(lcpMs: 3_000),
            LabMetrics(lcpMs: 1_000),
        ])

        #expect(aggregate.coverage.lcpMs.min == 1_000)
        #expect(aggregate.coverage.lcpMs.max == 3_000)
        #expect(aggregate.coverage.cls.min == nil)
        #expect(aggregate.coverage.cls.max == nil)
    }

    @Test("coverage series emits explicit null extrema when sampleCount is zero")
    func coverageSeriesNullShape() throws {
        let object = try VitalsJSON.object(of: LabMetricCoverage.Series(sampleCount: 0))

        #expect(object["sampleCount"] as? Int == 0)
        #expect(object["min"] is NSNull)
        #expect(object["max"] is NSNull)
    }

    @Test("run evidence emits explicit null provenance fields plus verbatim warnings and metric errors")
    func runEvidenceShape() throws {
        let evidence = PageSpeedRunEvidence(
            analysisTimestamp: "2026-12-10T12:00:00Z",
            warnings: ["warning one"],
            metrics: LabMetrics(lcpMs: 900),
            metricErrors: ["tbtMs": "audit errored"]
        )
        let object = try VitalsJSON.object(of: evidence)

        #expect(object["analysisTimestamp"] as? String == "2026-12-10T12:00:00Z")
        #expect(object["lighthouseVersion"] is NSNull)
        #expect(object["finalDisplayedUrl"] is NSNull)
        #expect(object["warnings"] as? [String] == ["warning one"])
        #expect((object["metricErrors"] as? [String: String])?["tbtMs"] == "audit errored")
    }

    @Test("rejected attempts distinguish duplicate, invalid, and failed outcomes")
    func rejectedAttemptKinds() throws {
        // A duplicate is only evidence when it names the repeated timestamp
        // it duplicates; invalid/failed attempts may precede any timestamped
        // analysis and legitimately carry none.
        let duplicate = try VitalsJSON.object(of: PageSpeedRejectedAttempt(
            kind: .duplicate,
            analysisTimestamp: "2026-12-10T12:00:00Z",
            detail: "detail"
        ))
        #expect(duplicate["kind"] as? String == "duplicate")
        #expect(duplicate["analysisTimestamp"] as? String == "2026-12-10T12:00:00Z")

        for (kind, wire) in [
            (PageSpeedRejectedAttempt.Kind.invalid, "invalid"),
            (.failed, "failed"),
        ] {
            let object = try VitalsJSON.object(of: PageSpeedRejectedAttempt(kind: kind, detail: "detail"))
            #expect(object["kind"] as? String == wire)
            #expect(object["analysisTimestamp"] is NSNull)
        }
    }

    @Test("run-evidence decoding mirrors its timestamp and metric-key encoding invariants")
    func runEvidenceDecodeValidation() throws {
        let invalidTimestamp: [String: Any] = [
            "analysisTimestamp": "2026-02-30T12:00:00Z",
            "lighthouseVersion": NSNull(), "finalDisplayedUrl": NSNull(),
            "userAgent": NSNull(), "benchmarkIndex": NSNull(),
            "warnings": [], "metrics": [:], "metricErrors": [:],
        ]
        let invalidMetricKey: [String: Any] = [
            "analysisTimestamp": "2026-12-10T12:00:00Z",
            "lighthouseVersion": NSNull(), "finalDisplayedUrl": NSNull(),
            "userAgent": NSNull(), "benchmarkIndex": NSNull(),
            "warnings": [], "metrics": [:], "metricErrors": ["inventedMetric": "bad"],
        ]

        for object in [invalidTimestamp, invalidMetricKey] {
            let data = try JSONSerialization.data(withJSONObject: object)
            #expect(throws: DecodingError.self) {
                _ = try VitalsJSON.decoder.decode(PageSpeedRunEvidence.self, from: data)
            }
        }
    }

    @Test("blank or padding-carrying optional run provenance is rejected, not normalized to null")
    func optionalRunProvenanceValidation() throws {
        func evidence(
            lighthouseVersion: String? = nil,
            finalDisplayedUrl: String? = nil,
            userAgent: String? = nil
        ) -> PageSpeedRunEvidence {
            PageSpeedRunEvidence(
                analysisTimestamp: "2026-12-10T12:00:00Z",
                lighthouseVersion: lighthouseVersion,
                finalDisplayedUrl: finalDisplayedUrl,
                userAgent: userAgent,
                metrics: LabMetrics(lcpMs: 900)
            )
        }
        for value in ["", "   ", " value "] {
            for sample in [
                evidence(lighthouseVersion: value),
                evidence(finalDisplayedUrl: value),
                evidence(userAgent: value),
            ] {
                #expect(throws: EncodingError.self, "\(value.debugDescription) must not encode as present provenance") {
                    _ = try VitalsJSON.encoder.encode(sample)
                }
            }
        }

        let object: [String: Any] = [
            "analysisTimestamp": "2026-12-10T12:00:00Z",
            "lighthouseVersion": " ", "finalDisplayedUrl": NSNull(),
            "userAgent": NSNull(), "benchmarkIndex": NSNull(),
            "warnings": [], "metrics": [:], "metricErrors": [:],
        ]
        let data = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(PageSpeedRunEvidence.self, from: data)
        }
    }

    @Test("metric-error values must retain the schema's concise one-line capped form")
    func metricErrorValueValidation() throws {
        let long = String(repeating: "x", count: 241)
        for value in ["", "   ", " audit   failed\n", "\u{09}compressed error  ", long] {
            let evidence = PageSpeedRunEvidence(
                analysisTimestamp: "2026-12-10T12:00:00Z",
                metrics: LabMetrics(lcpMs: 900),
                metricErrors: ["tbtMs": value]
            )
            #expect(throws: EncodingError.self) {
                _ = try VitalsJSON.encoder.encode(evidence)
            }

            let object: [String: Any] = [
                "analysisTimestamp": "2026-12-10T12:00:00Z",
                "lighthouseVersion": NSNull(), "finalDisplayedUrl": NSNull(),
                "userAgent": NSNull(), "benchmarkIndex": NSNull(),
                "warnings": [], "metrics": [:], "metricErrors": ["tbtMs": value],
            ]
            let data = try JSONSerialization.data(withJSONObject: object)
            #expect(throws: DecodingError.self) {
                _ = try VitalsJSON.decoder.decode(PageSpeedRunEvidence.self, from: data)
            }
        }

        let capped = String(repeating: "x", count: 239) + "…"
        _ = try VitalsJSON.encoder.encode(PageSpeedRunEvidence(
            analysisTimestamp: "2026-12-10T12:00:00Z",
            metrics: LabMetrics(lcpMs: 900),
            metricErrors: ["tbtMs": capped]
        ))
    }

    @Test("rejected-attempt decoding mirrors its timestamp encoding invariant")
    func rejectedAttemptDecodeValidation() throws {
        let data = Data(#"""
        {"kind": "invalid", "analysisTimestamp": "2026-02-30T12:00:00Z", "detail": "bad timestamp"}
        """#.utf8)

        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(PageSpeedRejectedAttempt.self, from: data)
        }
    }

    @Test("blank rejected-attempt detail is not a recorded reason")
    func blankRejectedAttemptDetailRejected() throws {
        for detail in ["", "   "] {
            #expect(throws: EncodingError.self) {
                _ = try VitalsJSON.encoder.encode(PageSpeedRejectedAttempt(kind: .failed, detail: detail))
            }
            let payload = #"{"kind":"failed","analysisTimestamp":null,"detail":"\#(detail)"}"#
            #expect(throws: DecodingError.self) {
                _ = try VitalsJSON.decoder.decode(PageSpeedRejectedAttempt.self, from: Data(payload.utf8))
            }
        }
    }

    @Test("a sampled form-factor result exposes medians, counts, coverage, and no error")
    func sampledFormFactorResult() {
        let samples = [
            PageSpeedRunEvidence(analysisTimestamp: "2026-12-10T12:00:00Z", metrics: LabMetrics(lcpMs: 1_000, tbtMs: 100)),
            PageSpeedRunEvidence(analysisTimestamp: "2026-12-10T12:01:00Z", metrics: LabMetrics(lcpMs: 2_000)),
        ]
        let rejected = [PageSpeedRejectedAttempt(kind: .failed, detail: "HTTP 500")]
        let result = PageSpeedFormFactorResult(
            targetSampleCount: 3,
            samples: samples,
            rejectedAttempts: rejected
        )

        #expect(result.metrics?.lcpMs == 2_000)
        #expect(result.metrics?.tbtMs == 100)
        #expect(result.error == nil)
        // The literal, not the constant: a constant rename must not
        // silently change the artifact's wire format under a green suite.
        #expect(result.sampling.method == "upper-median-per-metric")
        #expect(result.sampling.targetSampleCount == 3)
        #expect(result.sampling.sampleCount == 2)
        #expect(result.sampling.rejectedAttemptCount == 1)
        #expect(result.sampling.coverage.lcpMs.sampleCount == 2)
        #expect(result.sampling.coverage.tbtMs.sampleCount == 1)
    }

    @Test("a form-factor result with no retained samples is metrics-null plus error, never metrics-null plus success")
    func failedFormFactorResult() throws {
        let result = PageSpeedFormFactorResult.failure(
            "HTTP 403: PERMISSION_DENIED",
            rejectedAttempts: [PageSpeedRejectedAttempt(kind: .failed, detail: "HTTP 403")]
        )
        let object = try VitalsJSON.object(of: result)

        #expect(object["metrics"] is NSNull)
        #expect(object["error"] as? String == "HTTP 403: PERMISSION_DENIED")
        #expect((object["samples"] as? [Any])?.isEmpty == true)
        #expect((object["rejectedAttempts"] as? [Any])?.count == 1)
    }

    @Test("whitespace-only cell failure text is not a recorded reason")
    func whitespaceCellFailureTextFallsBack() throws {
        let result = PageSpeedFormFactorResult.failure("   ", targetSampleCount: 1)

        #expect(result.error == "no valid PSI analyses")

        // An artifact spelling that bypassed the writer is corrupt rather
        // than a blank explanation readers must interpret.
        var object = try validArtifactObject(sampleCount: 0)
        object["error"] = "   "
        let data = try data(from: object)
        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(PageSpeedFormFactorResult.self, from: data)
        }
    }

    @Test("a cell of zero-coverage samples keeps an all-null metrics object rather than a cell error")
    func zeroCoverageSamplesRemainPartialMeasurements() {
        let result = PageSpeedFormFactorResult(
            targetSampleCount: 2,
            samples: [
                PageSpeedRunEvidence(
                    analysisTimestamp: "2026-12-10T12:00:00Z",
                    metrics: LabMetrics()
                ),
                PageSpeedRunEvidence(
                    analysisTimestamp: "2026-12-10T12:01:00Z",
                    metrics: LabMetrics()
                ),
            ]
        )

        #expect(result.metrics == LabMetrics())
        #expect(result.error == nil)
        #expect(result.sampling.coverage.lcpMs.sampleCount == 0)
        #expect(result.sampling.coverage.performanceScore.sampleCount == 0)
    }

    @Test("decoding rejects duplicate retained sample timestamps")
    func rejectsNonDistinctRetainedTimestamps() throws {
        var object = try validArtifactObject(sampleCount: 2)
        var samples = try #require(object["samples"] as? [[String: Any]])
        samples[1]["analysisTimestamp"] = samples[0]["analysisTimestamp"]
        object["samples"] = samples
        let corrupted = try data(from: object)

        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(PageSpeedFormFactorResult.self, from: corrupted)
        }
    }

    @Test("decoding rejects an empty retained sample timestamp even without a duplicate")
    func rejectsEmptyRetainedTimestamp() throws {
        var object = try validArtifactObject()
        var samples = try #require(object["samples"] as? [[String: Any]])
        samples[0]["analysisTimestamp"] = ""
        object["samples"] = samples
        let corrupted = try data(from: object)

        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(PageSpeedFormFactorResult.self, from: corrupted)
        }
    }

    @Test("decoding rejects malformed retained sample timestamps even when they are distinct")
    func rejectsMalformedRetainedTimestamps() throws {
        var object = try validArtifactObject(sampleCount: 2)
        var samples = try #require(object["samples"] as? [[String: Any]])
        samples[1]["analysisTimestamp"] = "not-a-date"
        object["samples"] = samples
        let corrupted = try data(from: object)

        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(PageSpeedFormFactorResult.self, from: corrupted)
        }
    }

    @Test("decoding rejects duplicate analysis instants even when their ISO8601 spellings differ")
    func rejectsDuplicateInstantsAcrossTimestampSpellings() throws {
        var object = try validArtifactObject(sampleCount: 2)
        var samples = try #require(object["samples"] as? [[String: Any]])
        samples[1]["analysisTimestamp"] = "2026-12-10T12:00:00.000Z"
        object["samples"] = samples
        let corrupted = try data(from: object)

        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(PageSpeedFormFactorResult.self, from: corrupted)
        }
    }

    @Test("decoding rejects malformed rejected-attempt timestamps")
    func rejectsMalformedRejectedAttemptTimestamps() throws {
        var object = try validArtifactObject(rejectedAttempts: [PageSpeedRejectedAttempt(
            kind: .failed,
            analysisTimestamp: "2026-12-10T12:01:00Z",
            detail: "HTTP 500"
        )])
        var rejectedAttempts = try #require(object["rejectedAttempts"] as? [[String: Any]])
        rejectedAttempts[0]["analysisTimestamp"] = "not-a-date"
        object["rejectedAttempts"] = rejectedAttempts
        let corrupted = try data(from: object)

        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(PageSpeedFormFactorResult.self, from: corrupted)
        }
    }

    @Test("decoding rejects summary counts that disagree with the retained evidence")
    func rejectsInconsistentSampleCount() throws {
        let result = PageSpeedFormFactorResult(
            targetSampleCount: 1,
            samples: [PageSpeedRunEvidence(analysisTimestamp: "2026-12-10T12:00:00Z", metrics: LabMetrics(lcpMs: 900))]
        )
        let data = try VitalsJSON.encoder.encode(result)
        var object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        var sampling = try #require(object["sampling"] as? [String: Any])
        sampling["sampleCount"] = 0
        object["sampling"] = sampling
        let corrupted = try JSONSerialization.data(withJSONObject: object)

        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(PageSpeedFormFactorResult.self, from: corrupted)
        }
    }

    @Test("decoding rejects aggregate medians that disagree with the retained samples")
    func rejectsInconsistentAggregateMetrics() throws {
        let result = PageSpeedFormFactorResult(
            targetSampleCount: 1,
            samples: [PageSpeedRunEvidence(analysisTimestamp: "2026-12-10T12:00:00Z", metrics: LabMetrics(lcpMs: 900))]
        )
        let data = try VitalsJSON.encoder.encode(result)
        var object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        var metrics = try #require(object["metrics"] as? [String: Any])
        metrics["lcpMs"] = 100
        object["metrics"] = metrics
        let corrupted = try JSONSerialization.data(withJSONObject: object)

        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(PageSpeedFormFactorResult.self, from: corrupted)
        }
    }

    @Test("decoding rejects internally inconsistent sampling methods, counts, coverage, and terminal state")
    func rejectsInternallyInconsistentArtifacts() throws {
        let sampled = PageSpeedFormFactorResult(
            targetSampleCount: 1,
            samples: [PageSpeedRunEvidence(analysisTimestamp: "2026-12-10T12:00:00Z", metrics: LabMetrics(lcpMs: 900))],
            rejectedAttempts: [PageSpeedRejectedAttempt(kind: .failed, detail: "HTTP 500")]
        )
        let empty = PageSpeedFormFactorResult.failure(
            "HTTP 403: PERMISSION_DENIED",
            rejectedAttempts: [PageSpeedRejectedAttempt(kind: .failed, detail: "HTTP 403")]
        )

        func object(for result: PageSpeedFormFactorResult) throws -> [String: Any] {
            let data = try VitalsJSON.encoder.encode(result)
            return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        }
        func data(from object: [String: Any]) throws -> Data {
            try JSONSerialization.data(withJSONObject: object)
        }

        var cases: [(String, Data)] = []

        var wrongMethod = try object(for: sampled)
        var sampling = try #require(wrongMethod["sampling"] as? [String: Any])
        sampling["method"] = "median-of-complete-runs"
        wrongMethod["sampling"] = sampling
        cases.append(("wrong aggregation method", try data(from: wrongMethod)))

        var impossibleTarget = try object(for: sampled)
        sampling = try #require(impossibleTarget["sampling"] as? [String: Any])
        sampling["targetSampleCount"] = 0
        impossibleTarget["sampling"] = sampling
        cases.append(("zero target sample count", try data(from: impossibleTarget)))

        var wrongRejectedCount = try object(for: sampled)
        sampling = try #require(wrongRejectedCount["sampling"] as? [String: Any])
        sampling["rejectedAttemptCount"] = 0
        wrongRejectedCount["sampling"] = sampling
        cases.append(("wrong rejected-attempt count", try data(from: wrongRejectedCount)))

        var wrongCoverage = try object(for: sampled)
        sampling = try #require(wrongCoverage["sampling"] as? [String: Any])
        var coverage = try #require(sampling["coverage"] as? [String: Any])
        var lcpCoverage = try #require(coverage["lcpMs"] as? [String: Any])
        lcpCoverage["sampleCount"] = 0
        coverage["lcpMs"] = lcpCoverage
        sampling["coverage"] = coverage
        wrongCoverage["sampling"] = sampling
        cases.append(("coverage that does not match the samples", try data(from: wrongCoverage)))

        var sampledWithoutMetrics = try object(for: sampled)
        sampledWithoutMetrics["metrics"] = NSNull()
        cases.append(("sampled cell with null metrics", try data(from: sampledWithoutMetrics)))

        var sampledWithError = try object(for: sampled)
        sampledWithError["error"] = "HTTP 500"
        cases.append(("sampled cell with a terminal error", try data(from: sampledWithError)))

        var emptyWithoutError = try object(for: empty)
        emptyWithoutError["error"] = NSNull()
        cases.append(("empty cell without an error", try data(from: emptyWithoutError)))

        var emptyWithMetrics = try object(for: empty)
        emptyWithMetrics["metrics"] = ["lcpMs": 900]
        cases.append(("empty cell with metrics", try data(from: emptyWithMetrics)))

        for (name, corrupted) in cases {
            #expect(throws: DecodingError.self, "\(name) must not decode") {
                _ = try VitalsJSON.decoder.decode(PageSpeedFormFactorResult.self, from: corrupted)
            }
        }
    }

    @Test("decoding rejects metric-error keys outside the artifact metric vocabulary")
    func rejectsUnknownMetricErrorKeys() throws {
        var object = try validArtifactObject()
        var samples = try #require(object["samples"] as? [[String: Any]])
        samples[0]["metricErrors"] = ["inventedMetric": "not in schema"]
        object["samples"] = samples
        let corrupted = try data(from: object)

        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(PageSpeedFormFactorResult.self, from: corrupted)
        }
    }

    @Test("encoding refuses internally inconsistent repeated-measurement evidence")
    func encodingRejectsInconsistentEvidence() throws {
        func sample(
            timestamp: String = "2026-12-10T12:00:00Z",
            metricErrors: [String: String] = [:]
        ) -> PageSpeedRunEvidence {
            PageSpeedRunEvidence(
                analysisTimestamp: timestamp,
                metrics: LabMetrics(lcpMs: 900),
                metricErrors: metricErrors
            )
        }

        let cases: [(String, PageSpeedFormFactorResult)] = [
            ("empty retained timestamp", PageSpeedFormFactorResult(
                targetSampleCount: 1,
                samples: [sample(timestamp: "")]
            )),
            ("malformed retained timestamp", PageSpeedFormFactorResult(
                targetSampleCount: 1,
                samples: [sample(timestamp: "not-a-date")]
            )),
            ("duplicate retained instants", PageSpeedFormFactorResult(
                targetSampleCount: 2,
                samples: [
                    sample(),
                    sample(timestamp: "2026-12-10T12:00:00.000Z"),
                ]
            )),
            ("target count below retained sample count", PageSpeedFormFactorResult(
                targetSampleCount: 0,
                samples: [sample()]
            )),
            ("unknown metric-error key", PageSpeedFormFactorResult(
                targetSampleCount: 1,
                samples: [sample(metricErrors: ["inventedMetric": "not in schema"])]
            )),
            ("malformed rejected-attempt timestamp", PageSpeedFormFactorResult(
                targetSampleCount: 1,
                samples: [sample()],
                rejectedAttempts: [PageSpeedRejectedAttempt(
                    kind: .failed,
                    analysisTimestamp: "not-a-date",
                    detail: "HTTP 500"
                )]
            )),
        ]

        for (name, result) in cases {
            #expect(throws: EncodingError.self, "\(name) must not encode") {
                _ = try VitalsJSON.encoder.encode(result)
            }
        }
    }

    @Test("round-trips a populated repeated-measurement result")
    func roundTrip() throws {
        let result = PageSpeedFormFactorResult(
            targetSampleCount: 5,
            samples: [
                PageSpeedRunEvidence(
                    analysisTimestamp: "2026-12-10T12:00:00Z",
                    lighthouseVersion: "13.0.0",
                    finalDisplayedUrl: "https://21.dev/",
                    userAgent: "Lighthouse",
                    benchmarkIndex: 2000,
                    warnings: ["warning"],
                    metrics: LabMetrics(lcpMs: 900, cls: 0.01, performanceScore: 92),
                    metricErrors: ["ttfbMs": "audit errored"]
                )
            ],
            rejectedAttempts: [
                PageSpeedRejectedAttempt(
                    kind: .duplicate,
                    analysisTimestamp: "2026-12-10T12:00:00Z",
                    detail: "duplicate analysis timestamp"
                )
            ]
        )

        let data = try VitalsJSON.encoder.encode(result)
        let decoded = try VitalsJSON.decoder.decode(PageSpeedFormFactorResult.self, from: data)

        #expect(decoded == result)
    }
}
