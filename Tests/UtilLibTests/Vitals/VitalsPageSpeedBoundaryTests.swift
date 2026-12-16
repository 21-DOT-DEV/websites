//
//  VitalsPageSpeedBoundaryTests.swift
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

/// Boundary enforcement for repeated-PSI artifact models: input that is
/// not measurement evidence — non-finite metric values, duplicate
/// rejections missing the timestamp they duplicate — is excluded or
/// rejected rather than silently carried. Kept out of the over-length
/// sampling suite pending its dedicated split.
@Suite("Vitals — PageSpeed artifact boundary enforcement")
struct VitalsPageSpeedBoundaryTests {

    @Test("non-finite measurements are excluded from medians and coverage rather than sorted in")
    func nonFiniteValuesAreExcluded() {
        // `LabMetrics`'s public init cannot stop a caller constructing
        // `.nan`/`.infinity`; aggregation is the boundary that keeps them
        // out of evidence. NaN compares unordered and infinity sorts last,
        // so either would corrupt both extrema and medians if retained.
        #expect(LabMetricsAggregation.upperMedian([.nan, 1, 2, 3]) == 2)
        #expect(LabMetricsAggregation.upperMedian([.infinity, 1, 2, 3]) == 2)
        #expect(LabMetricsAggregation.upperMedian([-.infinity, 1, 2, 3]) == 2)
        #expect(LabMetricsAggregation.upperMedian([.nan, .infinity]) == nil)

        let aggregate = LabMetricsAggregation.aggregate([
            LabMetrics(lcpMs: .nan, tbtMs: .infinity),
            LabMetrics(lcpMs: 1_000, tbtMs: 100),
            LabMetrics(lcpMs: 2_000),
        ])
        #expect(aggregate.metrics.lcpMs == 2_000)
        #expect(aggregate.coverage.lcpMs.sampleCount == 2)
        #expect(aggregate.coverage.lcpMs.min == 1_000)
        #expect(aggregate.coverage.lcpMs.max == 2_000)
        #expect(aggregate.metrics.tbtMs == 100)
        #expect(aggregate.coverage.tbtMs.sampleCount == 1)
    }

    @Test("a duplicate rejection without the repeated timestamp is not encodable evidence")
    func duplicateRequiresTimestamp() throws {
        #expect(throws: EncodingError.self) {
            _ = try VitalsJSON.object(of: PageSpeedRejectedAttempt(kind: .duplicate, detail: "detail"))
        }
        let object: [String: Any] = [
            "kind": "duplicate", "analysisTimestamp": NSNull(), "detail": "detail",
        ]
        let data = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(PageSpeedRejectedAttempt.self, from: data)
        }
    }
}
