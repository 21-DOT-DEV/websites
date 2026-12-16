//
//  PageSpeedMeasurementCoordinatorTests.swift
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

/// `PageSpeedMeasurementCoordinator` — distinct-timestamp enforcement,
/// cache-aware spacing, bounded duplicate replacement, transient retry
/// classification, cancellation, and aggregate output assembly. Every test
/// uses a virtual clock and an injected operation seam; no test touches the
/// real network or sleeps wall-clock time.
@Suite("Vitals — PageSpeed measurement coordinator")
struct VitalsPageSpeedMeasurementCoordinatorTests {

    private let page = "https://21.dev/"

    @Test("distinct timestamped analyses are retained and same-cell requests are cache-spaced")
    func distinctSamplesAreCacheSpaced() async throws {
        let harness = CoordinatorHarness(
            configuration: PageSpeedMeasurementConfiguration(
                targetSampleCount: 3,
                cacheSpacing: .seconds(61),
                maximumConcurrentAttempts: 1
            ),
            operationElapsed: 20
        )
        let mobile = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        harness.enqueue(mobile, [
            psiSample("t1", lcpMs: 1_000),
            psiSample("t2", lcpMs: 2_000),
            psiSample("t3", lcpMs: 3_000),
        ])

        let results = try await harness.coordinator.measure(pages: [page]).results
        let mobileResult = try #require(results.first?.mobile)

        #expect(mobileResult.sampling.sampleCount == 3)
        #expect(mobileResult.metrics?.lcpMs == 2_000)
        #expect(harness.operations.callCount(for: mobile) == 3)
        // The first mobile request is immediate. Although every virtual
        // operation consumes 20 seconds, spacing anchors at response
        // completion, so each next request still waits the full cache window.
        #expect(Array(harness.clock.sleeps.prefix(2)) == [61, 61])
    }

    @Test("a duplicate analysis timestamp is rejected and replaced rather than counted as a sample")
    func duplicateTimestampIsReplaced() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 2,
            cacheSpacing: .seconds(61),
            maximumConcurrentAttempts: 1
        ))
        let mobile = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        harness.enqueue(mobile, [
            psiSample("t1", lcpMs: 1_000),
            psiSample("t1", lcpMs: 9_000),
            psiSample("t2", lcpMs: 2_000),
        ])

        let results = try await harness.coordinator.measure(pages: [page]).results
        let mobileResult = try #require(results.first?.mobile)

        #expect(mobileResult.sampling.sampleCount == 2)
        #expect(mobileResult.samples.map(\.analysisTimestamp) == ["t1", "t2"])
        #expect(mobileResult.rejectedAttempts.count == 1)
        #expect(mobileResult.rejectedAttempts.first?.kind == .duplicate)
        #expect(mobileResult.rejectedAttempts.first?.analysisTimestamp == "t1")
        #expect(mobileResult.metrics?.lcpMs == 2_000)
        #expect(harness.operations.callCount(for: mobile) == 3)
    }

    @Test("timestamps spelling the same instant differently are still cache duplicates")
    func equivalentTimestampSpellingsAreDuplicates() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 2,
            cacheSpacing: .zero,
            maximumConcurrentAttempts: 1
        ))
        let mobile = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        harness.enqueue(mobile, [
            psiSample("2026-12-10T12:00:00Z", lcpMs: 1_000),
            psiSample("2026-12-10T12:00:00.000Z", lcpMs: 9_000),
            psiSample("2026-12-10T12:01:00Z", lcpMs: 2_000),
        ])

        let results = try await harness.coordinator.measure(pages: [page]).results
        let mobileResult = try #require(results.first?.mobile)

        #expect(mobileResult.sampling.sampleCount == 2)
        #expect(mobileResult.samples.map(\.analysisTimestamp) == [
            "2026-12-10T12:00:00Z", "2026-12-10T12:01:00Z",
        ])
        #expect(mobileResult.rejectedAttempts.map(\.kind) == [.duplicate])
        #expect(mobileResult.metrics?.lcpMs == 2_000)
    }

    @Test("the duplicate-cache cap settles a slot with reduced coverage instead of looping forever")
    func duplicateCapSettlesSlot() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 2,
            cacheSpacing: .seconds(61),
            maximumConcurrentAttempts: 1,
            maximumDuplicateAttemptsPerSlot: 2
        ))
        let mobile = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        harness.enqueue(mobile, [
            psiSample("t1", lcpMs: 1_000),
            psiSample("t1", lcpMs: 9_000),
            psiSample("t1", lcpMs: 8_000),
        ])

        let results = try await harness.coordinator.measure(pages: [page]).results
        let mobileResult = try #require(results.first?.mobile)

        #expect(mobileResult.sampling.sampleCount == 1)
        #expect(mobileResult.sampling.targetSampleCount == 2)
        #expect(mobileResult.rejectedAttempts.map(\.kind) == [.duplicate, .duplicate])
        #expect(harness.operations.callCount(for: mobile) == 3)
    }

    @Test("a transient transport failure is retried with deterministic exponential backoff")
    func transientFailureBackoff() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 1,
            maximumConcurrentAttempts: 1,
            maximumTransientAttemptsPerSlot: 3,
            initialBackoff: .seconds(1),
            maximumBackoff: .seconds(8)
        ))
        let mobile = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        harness.enqueue(mobile, [
            psiFailure("HTTP 500: request failed", transient: true),
            psiSample("t1", lcpMs: 1_000),
        ])

        let results = try await harness.coordinator.measure(pages: [page]).results
        let mobileResult = try #require(results.first?.mobile)

        #expect(mobileResult.sampling.sampleCount == 1)
        #expect(mobileResult.rejectedAttempts.map(\.detail) == ["HTTP 500: request failed"])
        #expect(harness.operations.callCount(for: mobile) == 2)
        #expect(harness.clock.sleeps.first == 1)
    }

    @Test("a timestamped transient invalid analysis waits out both backoff and the cache window")
    func timestampedTransientRetryStillCacheSpaces() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 1,
            cacheSpacing: .seconds(61),
            maximumConcurrentAttempts: 1,
            initialBackoff: .seconds(1)
        ))
        let mobile = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        harness.enqueue(mobile, [
            psiFailure(
                "PROTOCOL_TIMEOUT: protocol timed out",
                kind: .invalid,
                timestamp: "bad-t1",
                transient: true
            ),
            psiSample("t1", lcpMs: 1_000),
        ])

        let results = try await harness.coordinator.measure(pages: [page]).results
        let mobileResult = try #require(results.first?.mobile)

        #expect(mobileResult.sampling.sampleCount == 1)
        #expect(mobileResult.rejectedAttempts.first?.kind == .invalid)
        #expect(Array(harness.clock.sleeps.prefix(2)) == [1, 60])
    }

    @Test("a permanent failure consumes one bounded logical slot and the next slot is still attempted")
    func permanentFailureConsumesOnlyOneSlot() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 2,
            maximumConcurrentAttempts: 1
        ))
        let mobile = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        harness.enqueue(mobile, [
            psiFailure("HTTP 403: PERMISSION_DENIED", transient: false),
            psiSample("t1", lcpMs: 1_000),
        ])

        let results = try await harness.coordinator.measure(pages: [page]).results
        let mobileResult = try #require(results.first?.mobile)

        #expect(mobileResult.sampling.sampleCount == 1)
        #expect(mobileResult.rejectedAttempts.count == 1)
        #expect(mobileResult.sampling.coverage.lcpMs.sampleCount == 1)
        #expect(harness.operations.callCount(for: mobile) == 2)
        #expect(harness.clock.sleeps.isEmpty)
    }

    @Test("a malformed timestamped Lighthouse response still spaces the next logical slot")
    func malformedTimestampedLighthouseResponseCacheSpaces() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 2,
            cacheSpacing: .seconds(61),
            maximumConcurrentAttempts: 1
        ))
        let mobile = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        let malformed = PageSpeedService.parseRunPagespeed(data: Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {"runtimeError": "NO_FCP", "audits": {}}}
        """#.utf8))
        harness.enqueue(mobile, [
            malformed,
            psiSample("2026-12-10T12:01:00Z", lcpMs: 1_000),
        ])

        let results = try await harness.coordinator.measure(pages: [page]).results
        let mobileResult = try #require(results.first?.mobile)

        #expect(malformed.rejectedAttempt?.kind == .invalid)
        #expect(malformed.cacheableLighthouseResponse == true)
        #expect(mobileResult.sampling.sampleCount == 1)
        #expect(harness.operations.callCount(for: mobile) == 2)
        #expect(harness.clock.sleeps.first == 61)
    }

    @Test("an untimestamped executed-Lighthouse failure still observes the cache window before replacement")
    func untimestampedExecutedFailureStillCacheSpaces() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 1,
            cacheSpacing: .seconds(61),
            maximumConcurrentAttempts: 1,
            initialBackoff: .seconds(1)
        ))
        let mobile = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        harness.enqueue(mobile, [
            psiFailure(
                "HTTP 500: Lighthouse returned error: NO_SCREENSHOTS",
                transient: true,
                cacheableLighthouseResponse: true
            ),
            psiSample("t1", lcpMs: 1_000),
        ])

        let results = try await harness.coordinator.measure(pages: [page]).results

        #expect(results.first?.mobile.sampling.sampleCount == 1)
        #expect(Array(harness.clock.sleeps.prefix(2)) == [1, 60])
    }

    @Test("the transient-attempt cap records terminal failure rather than retrying forever")
    func transientCapIsTerminal() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 1,
            maximumConcurrentAttempts: 1,
            maximumTransientAttemptsPerSlot: 2,
            initialBackoff: .seconds(1)
        ))
        let mobile = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        harness.enqueue(mobile, [
            psiFailure("HTTP 500 first", transient: true),
            psiFailure("HTTP 500 second", transient: true),
        ])

        let results = try await harness.coordinator.measure(pages: [page]).results
        let mobileResult = try #require(results.first?.mobile)

        #expect(mobileResult.metrics == nil)
        #expect(mobileResult.error == "HTTP 500 second")
        #expect(mobileResult.rejectedAttempts.map(\.detail) == ["HTTP 500 first", "HTTP 500 second"])
        #expect(harness.operations.callCount(for: mobile) == 2)
    }

    @Test("a bounded Retry-After is the floor for a transient PSI retry")
    func boundedRetryAfterFloorsRetryDelay() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 1,
            maximumConcurrentAttempts: 1,
            initialBackoff: .seconds(1),
            maximumRetryAfter: .seconds(10)
        ))
        let mobile = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        harness.enqueue(mobile, [
            psiFailure("HTTP 429: RESOURCE_EXHAUSTED", transient: true, retryAfter: 5),
            psiSample("t1", lcpMs: 1_000),
        ])

        let results = try await harness.coordinator.measure(pages: [page]).results

        #expect(results.first?.mobile.sampling.sampleCount == 1)
        #expect(harness.clock.sleeps.first == 5)
    }

    @Test("a Retry-After beyond the run budget is quota exhaustion, not a long hidden wait")
    func excessiveRetryAfterDoesNotRetry() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 1,
            maximumConcurrentAttempts: 1,
            maximumRetryAfter: .seconds(120)
        ))
        let mobile = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        harness.enqueue(mobile, [
            psiFailure("HTTP 429: RESOURCE_EXHAUSTED", transient: true, retryAfter: 121),
        ])

        let results = try await harness.coordinator.measure(pages: [page]).results
        let mobileResult = try #require(results.first?.mobile)

        #expect(mobileResult.metrics == nil)
        #expect(mobileResult.error == "HTTP 429: RESOURCE_EXHAUSTED")
        #expect(harness.operations.callCount(for: mobile) == 1)
        #expect(harness.clock.sleeps.isEmpty)
    }

    @Test("a Retry-After exactly at the run budget is still honored")
    func exactRetryAfterBudgetIsHonored() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 1,
            maximumConcurrentAttempts: 1,
            maximumRetryAfter: .seconds(10)
        ))
        let mobile = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        harness.enqueue(mobile, [
            psiFailure("HTTP 429: RESOURCE_EXHAUSTED", transient: true, retryAfter: 10),
            psiSample("t1", lcpMs: 1_000),
        ])

        let results = try await harness.coordinator.measure(pages: [page]).results

        #expect(results.first?.mobile.sampling.sampleCount == 1)
        #expect(harness.operations.callCount(for: mobile) == 2)
        #expect(harness.clock.sleeps.first == 10)
    }

    @Test("a rejected analysis instant cannot be recounted as a replacement sample")
    func rejectedAnalysisInstantIsNotRecounted() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 2,
            cacheSpacing: .zero,
            maximumConcurrentAttempts: 1
        ))
        let mobile = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        let rejectedInstant = "2026-12-10T12:00:00Z"
        let distinctInstant = "2026-12-10T12:01:00Z"
        harness.enqueue(mobile, [
            psiFailure(
                "ERRORED_DOCUMENT_REQUEST: the document could not be loaded",
                kind: .invalid,
                timestamp: rejectedInstant,
                transient: false
            ),
            psiSample(rejectedInstant, lcpMs: 9_000),
            psiSample(distinctInstant, lcpMs: 1_000),
        ])

        let results = try await harness.coordinator.measure(pages: [page]).results
        let mobileResult = try #require(results.first?.mobile)

        #expect(mobileResult.samples.map(\.analysisTimestamp) == [distinctInstant])
        #expect(mobileResult.rejectedAttempts.map(\.kind) == [.invalid, .duplicate])
        #expect(mobileResult.metrics?.lcpMs == 1_000)
        #expect(harness.operations.callCount(for: mobile) == 3)
    }

    @Test("duplicate input pages are measured once and output preserves first-seen document order")
    func outputOrderingAndInputDeduplication() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 1,
            maximumConcurrentAttempts: 1
        ))
        for page in ["https://21.dev/b", "https://21.dev/a"] {
            for strategy in [PageSpeedService.Strategy.mobile, .desktop] {
                let target = PageSpeedMeasurementTarget(pageURL: page, strategy: strategy)
                harness.enqueue(target, [psiSample("\(page)-\(strategy.rawValue)")])
            }
        }

        let results = try await harness.coordinator.measure(pages: [
            "https://21.dev/b",
            "https://21.dev/a",
            "https://21.dev/b",
        ]).results

        #expect(results.map(\.url) == ["https://21.dev/b", "https://21.dev/a"])
        #expect(results.allSatisfy { $0.mobile.sampling.sampleCount == 1 && $0.desktop.sampling.sampleCount == 1 })
    }

    @Test("an invalid configured page is rejected before any analysis consumes quota")
    func invalidConfiguredPagePreflightsWithoutOperations() async {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 1,
            maximumConcurrentAttempts: 1
        ))

        await #expect(throws: GoogleVitalsError.self) {
            _ = try await harness.coordinator.measure(pages: [page, "not-a-url"]).results
        }
        #expect(harness.operations.totalCount == 0)
    }

    @Test("cancellation propagates instead of being converted into measurement evidence")
    func cancellationPropagates() async {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 1,
            maximumConcurrentAttempts: 1
        ))
        harness.operations.failWithCancellation = true

        await #expect(throws: CancellationError.self) {
            _ = try await harness.coordinator.measure(pages: [page]).results
        }
    }
}
