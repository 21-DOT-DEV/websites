//
//  PageSpeedMeasurementCoordinatorDistinctnessTests.swift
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

/// `PageSpeedMeasurementCoordinator` — timestamp-changing exact-evidence
/// replay detection, replacement, and terminal cell progress. The shared
/// virtual-clock harness keeps every case deterministic and offline.
@Suite("Vitals — PageSpeed measurement coordinator distinctness")
struct VitalsPageSpeedMeasurementCoordinatorDistinctnessTests {

    private let page = "https://21.dev/"

    @Test("a timestamp-changing exact-evidence match is rejected, attributed, and replaced")
    func exactEvidenceReplayIsReplaced() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 2,
            cacheSpacing: .zero,
            maximumConcurrentAttempts: 1
        ))
        let mobile = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        let first = "2026-12-10T12:00:00Z"
        let replay = "2026-12-10T12:01:00Z"
        let distinct = "2026-12-10T12:02:00Z"
        harness.enqueue(mobile, [
            psiEvidence(first, lcpMs: 1_000),
            psiEvidence(replay, lcpMs: 1_000),
            psiEvidence(distinct, lcpMs: 1_001),
        ])

        let results = try await harness.coordinator.measure(pages: [page]).results
        let mobileResult = try #require(results.first?.mobile)

        #expect(mobileResult.samples.map(\.analysisTimestamp) == [first, distinct])
        let rejection = try #require(mobileResult.rejectedAttempts.first)
        #expect(rejection.kind == .duplicate)
        #expect(rejection.analysisTimestamp == replay)
        #expect(rejection.detail == "same measurements as the analysis at \(first)")
        #expect(harness.operations.callCount(for: mobile) == 3)
    }

    @Test("coarse-only exact repeats are not treated as replay evidence")
    func coarseOnlyExactRepeatsAreNotReplayEvidence() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 2,
            cacheSpacing: .zero,
            maximumConcurrentAttempts: 1
        ))
        let mobile = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        harness.enqueue(mobile, [
            psiEvidence("2026-12-10T12:00:00Z", lcpMs: nil, cls: 0),
            psiEvidence("2026-12-10T12:01:00Z", lcpMs: nil, cls: 0),
        ])

        let results = try await harness.coordinator.measure(pages: [page]).results
        let mobileResult = try #require(results.first?.mobile)

        #expect(mobileResult.samples.count == 2)
        #expect(mobileResult.rejectedAttempts.isEmpty)
        #expect(harness.operations.callCount(for: mobile) == 2)
    }

    @Test("every retained evidence field participates in replay comparison")
    func retainedEvidenceFieldsParticipateInComparison() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 8,
            cacheSpacing: .zero,
            maximumConcurrentAttempts: 1
        ))
        let mobile = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        harness.enqueue(mobile, [
            psiEvidence("2026-12-10T12:00:00Z", lcpMs: 1_000),
            psiEvidence("2026-12-10T12:01:00Z", lcpMs: 1_000, benchmarkIndex: 1_000),
            psiEvidence("2026-12-10T12:02:00Z", lcpMs: 1_000, warnings: ["warning"]),
            psiEvidence("2026-12-10T12:03:00Z", lcpMs: 1_000, userAgent: "agent"),
            psiEvidence("2026-12-10T12:04:00Z", lcpMs: 1_000, finalDisplayedUrl: page),
            psiEvidence("2026-12-10T12:05:00Z", lcpMs: 1_000, lighthouseVersion: "12.0.0"),
            psiEvidence("2026-12-10T12:06:00Z", lcpMs: 1_000, metricErrors: ["lcpMs": "audit error"]),
            psiEvidence("2026-12-10T12:07:00Z", lcpMs: 1_001),
        ])

        let results = try await harness.coordinator.measure(pages: [page]).results
        let mobileResult = try #require(results.first?.mobile)

        #expect(mobileResult.samples.count == 8)
        #expect(mobileResult.rejectedAttempts.isEmpty)
        #expect(harness.operations.callCount(for: mobile) == 8)
    }

    @Test("cell completion progress names the page, form factor, and retained coverage")
    func cellCompletionProgressIsDetailed() async throws {
        let progress = BaselineEventRecorder()
        let harness = CoordinatorHarness(
            configuration: PageSpeedMeasurementConfiguration(
                targetSampleCount: 1,
                maximumConcurrentAttempts: 1
            ),
            progress: { progress.record($0) }
        )
        harness.enqueue(PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile), [psiSample("mobile")])
        harness.enqueue(PageSpeedMeasurementTarget(pageURL: page, strategy: .desktop), [psiSample("desktop")])

        _ = try await harness.coordinator.measure(pages: [page]).results

        #expect(progress.events.count == 2)
        #expect(progress.events.contains(
            "PageSpeed measurement finished — https://21.dev/ mobile: 1/1 distinct analyses retained"
        ))
        #expect(progress.events.contains(
            "PageSpeed measurement finished — https://21.dev/ desktop: 1/1 distinct analyses retained"
        ))
    }
}
