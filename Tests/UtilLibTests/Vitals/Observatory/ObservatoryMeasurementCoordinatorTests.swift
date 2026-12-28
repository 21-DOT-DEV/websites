//
//  ObservatoryMeasurementCoordinatorTests.swift
//  UtilLibTests
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Synchronization
import Testing
import UtilLib

/// `ObservatoryMeasurementCoordinator` policy — narrow trigger retries,
/// simultaneous-start deferral, two-phase collection, backoff, deadlines,
/// and per-page evidence composition. All network operations are injected;
/// timing uses the shared virtual clock.
@Suite("Vitals — ObservatoryMeasurementCoordinator")
struct VitalsObservatoryMeasurementCoordinatorTests {

    private let root = "https://21.dev/"
    private let packages = "https://21.dev/packages/"
    private let docs = "https://docs.21.dev/"

    @Test("accepted starts preserve input page order and duplicate pages start once")
    func startsPreserveInputOrder() async throws {
        let harness = ObservatoryCoordinatorHarness()
        harness.operations.enqueueStart(root) { "test-root" }
        harness.operations.enqueueStart(packages) { "test-packages" }

        let report = try await harness.coordinator.start(pages: [root, packages, root])
        #expect(report.startedTests == [
            ObservatoryStartedTest(pageURL: root, testID: "test-root"),
            ObservatoryStartedTest(pageURL: packages, testID: "test-packages"),
        ])
        #expect(report.failedResults.isEmpty)
        #expect(report.deferredPages.isEmpty)
        #expect(harness.operations.totalStartCalls == 2)
    }

    @Test("a 429 start retries only after the bounded Retry-After delay")
    func rateLimitedStartRetriesAfterRetryAfter() async throws {
        let harness = ObservatoryCoordinatorHarness()
        harness.operations.enqueueStart(root) {
            throw ObservatoryError.rateLimited(retryAfter: 3, detail: "slow down")
        }
        harness.operations.enqueueStart(root) { "test-after-rate-limit" }

        let report = try await harness.coordinator.start(pages: [root])
        #expect(report.startedTests.map(\.testID) == ["test-after-rate-limit"])
        #expect(harness.clock.sleeps == [3])
        #expect(harness.operations.startCallCount(for: root) == 2)
    }

    @Test("a 429 without Retry-After uses the narrow configured backoff")
    func rateLimitedStartUsesFallbackBackoff() async throws {
        let harness = ObservatoryCoordinatorHarness(
            configuration: ObservatoryMeasurementConfiguration(startRetryBackoff: .seconds(4))
        )
        harness.operations.enqueueStart(root) {
            throw ObservatoryError.rateLimited(retryAfter: nil, detail: "slow down")
        }
        harness.operations.enqueueStart(root) { "test-after-rate-limit" }

        _ = try await harness.coordinator.start(pages: [root])
        #expect(harness.clock.sleeps == [4])
    }

    @Test("an over-budget Retry-After is terminal trigger evidence rather than a long wait")
    func overBudgetRetryAfterDoesNotRetry() async throws {
        let harness = ObservatoryCoordinatorHarness()
        harness.operations.enqueueStart(root) {
            throw ObservatoryError.rateLimited(retryAfter: 31, detail: "quota window")
        }

        let report = try await harness.coordinator.start(pages: [root])
        #expect(report.startedTests.isEmpty)
        #expect(harness.operations.startCallCount(for: root) == 1)
        let result = try #require(report.failedResults.first)
        #expect(result.testId == nil)
        #expect(result.error?.contains("rate limited") == true)
    }

    @Test("a network timeout during trigger does not retry")
    func triggerNetworkTimeoutDoesNotRetry() async throws {
        let harness = ObservatoryCoordinatorHarness()
        harness.operations.enqueueStart(root) { throw URLError(.timedOut) }

        let report = try await harness.coordinator.start(pages: [root])
        #expect(harness.operations.startCallCount(for: root) == 1)
        #expect(report.failedResults.first?.error?.contains("start failed") == true)
    }

    @Test("simultaneous-capacity refusal defers the first start and fails the post-PSI retry")
    func simultaneousRefusalDefersThenTerminal() async throws {
        let harness = ObservatoryCoordinatorHarness()
        harness.operations.enqueueStart(root) {
            throw ObservatoryError.apiError(409, "another test is already running")
        }

        let first = try await harness.coordinator.start(pages: [root])
        #expect(first.deferredPages == [root])
        #expect(first.startedTests.isEmpty)
        #expect(first.failedResults.isEmpty)
        #expect(harness.operations.startCallCount(for: root) == 1)

        harness.operations.enqueueStart(root) {
            throw ObservatoryError.apiError(409, "another test is already running")
        }
        let second = try await harness.coordinator.start(
            pages: first.deferredPages,
            deferSimultaneousRefusals: false
        )
        #expect(second.deferredPages.isEmpty)
        let failure = try #require(second.failedResults.first)
        #expect(failure.error?.contains("already running") == true)
    }

    @Test("invalid configured URLs fail before any start operation consumes quota")
    func invalidStartURLPreflights() async {
        let harness = ObservatoryCoordinatorHarness()
        await #expect(throws: ObservatoryError.self) {
            _ = try await harness.coordinator.start(pages: ["not a url"])
        }
        #expect(harness.operations.totalStartCalls == 0)
    }

    @Test("cancellation during trigger propagates rather than becoming page evidence")
    func triggerCancellationPropagates() async {
        let harness = ObservatoryCoordinatorHarness()
        harness.operations.enqueueStart(root) { throw CancellationError() }

        await #expect(throws: CancellationError.self) {
            _ = try await harness.coordinator.start(pages: [root])
        }
    }

    @Test("an immediately terminal collection maps metrics, report errors, provenance, and region fallback")
    func terminalCollectionMapsEvidence() async throws {
        let harness = ObservatoryCoordinatorHarness()
        let test = ObservatoryStartedTest(pageURL: root, testID: "test-root")
        harness.operations.enqueueCollect(root, testID: test.testID) {
            ObservatoryTestResult(
                testId: test.testID,
                mobile: ReportSnapshot(
                    state: "COMPLETE",
                    metrics: LabMetrics(lcpMs: 900, performanceScore: 88),
                    jsonReportUrl: "https://api.cloudflare.com/reports/mobile.json"
                ),
                desktop: ReportSnapshot(
                    state: "FAILED",
                    error: "NOT_REACHABLE: connection closed",
                    jsonReportUrl: "https://api.cloudflare.com/reports/desktop.json"
                )
            )
        }

        let results = try await harness.coordinator.collect([test])
        let result = try #require(results.first)
        #expect(result.error == nil)
        #expect(result.region == "test-region")
        #expect(result.mobile.metrics?.lcpMs == 900)
        #expect(result.mobile.jsonReportUrl == "https://api.cloudflare.com/reports/mobile.json")
        #expect(result.desktop.error == "NOT_REACHABLE: connection closed")
        #expect(result.desktop.jsonReportUrl == "https://api.cloudflare.com/reports/desktop.json")
        #expect(harness.clock.sleeps.isEmpty)
    }

    @Test("a running test backs off five seconds before the next collection request")
    func runningTestUsesInitialBackoff() async throws {
        let harness = ObservatoryCoordinatorHarness()
        let test = ObservatoryStartedTest(pageURL: root, testID: "test-root")
        harness.operations.enqueueCollect(root, testID: test.testID) {
            ObservatoryTestResult(
                testId: test.testID,
                mobile: ReportSnapshot(state: "RUNNING"),
                desktop: ReportSnapshot(state: "RUNNING")
            )
        }
        harness.operations.enqueueCollect(root, testID: test.testID) {
            ObservatoryTestResult(
                testId: test.testID,
                mobile: ReportSnapshot(state: "COMPLETE", metrics: LabMetrics(lcpMs: 800)),
                desktop: ReportSnapshot(state: "COMPLETE", metrics: LabMetrics(lcpMs: 500))
            )
        }

        let results = try await harness.coordinator.collect([test])
        #expect(results.first?.mobile.metrics?.lcpMs == 800)
        #expect(harness.operations.collectCallCount(for: root, testID: test.testID) == 2)
        #expect(harness.clock.sleeps == [5])
    }

    @Test("negative collection jitter never polls faster than five seconds")
    func collectionJitterHonorsMinimumPollInterval() async throws {
        let harness = ObservatoryCoordinatorHarness(jitter: { 0 })
        let test = ObservatoryStartedTest(pageURL: root, testID: "test-root")
        harness.operations.enqueueCollect(root, testID: test.testID) {
            ObservatoryTestResult(
                testId: test.testID,
                mobile: ReportSnapshot(state: "RUNNING"),
                desktop: ReportSnapshot(state: "RUNNING")
            )
        }
        harness.operations.enqueueCollect(root, testID: test.testID) {
            ObservatoryTestResult(
                testId: test.testID,
                mobile: ReportSnapshot(state: "COMPLETE", metrics: LabMetrics(lcpMs: 800)),
                desktop: ReportSnapshot(state: "COMPLETE", metrics: LabMetrics(lcpMs: 500))
            )
        }

        _ = try await harness.coordinator.collect([test])
        #expect(harness.clock.sleeps == [5])
    }

    @Test("collection backoff doubles and then caps at fifteen seconds")
    func collectionBackoffProgressesToCap() async throws {
        let harness = ObservatoryCoordinatorHarness()
        let test = ObservatoryStartedTest(pageURL: root, testID: "test-root")
        for _ in 0..<3 {
            harness.operations.enqueueCollect(root, testID: test.testID) {
                ObservatoryTestResult(
                    testId: test.testID,
                    mobile: ReportSnapshot(state: "RUNNING"),
                    desktop: ReportSnapshot(state: "RUNNING")
                )
            }
        }
        harness.operations.enqueueCollect(root, testID: test.testID) {
            ObservatoryTestResult(
                testId: test.testID,
                mobile: ReportSnapshot(state: "COMPLETE", metrics: LabMetrics(lcpMs: 800)),
                desktop: ReportSnapshot(state: "COMPLETE", metrics: LabMetrics(lcpMs: 500))
            )
        }

        _ = try await harness.coordinator.collect([test])
        #expect(harness.clock.sleeps == [5, 10, 15])
    }

    @Test("the shared collection deadline preserves the last-seen report states")
    func collectionDeadlineIncludesLastStates() async throws {
        let harness = ObservatoryCoordinatorHarness(
            configuration: ObservatoryMeasurementConfiguration(collectionTimeLimit: .seconds(6))
        )
        let test = ObservatoryStartedTest(pageURL: root, testID: "test-root")
        for desktopState in ["RUNNING", "COMPLETE"] {
            harness.operations.enqueueCollect(root, testID: test.testID) {
                ObservatoryTestResult(
                    testId: test.testID,
                    mobile: ReportSnapshot(state: "RUNNING"),
                    desktop: ReportSnapshot(state: desktopState)
                )
            }
        }

        let results = try await harness.coordinator.collect([test])
        let result = try #require(results.first)
        #expect(result.testId == test.testID)
        #expect(result.error?.contains("timed out after 6 s") == true)
        #expect(result.error?.contains("mobile: RUNNING") == true)
        #expect(result.error?.contains("desktop: COMPLETE") == true)
        #expect(harness.operations.collectCallCount(for: root, testID: test.testID) == 2)
        #expect(harness.clock.sleeps == [5, 1])
    }

    @Test("a rate-limited collection honors Retry-After and polls the same test again")
    func collectionRateLimitHonorsRetryAfter() async throws {
        let harness = ObservatoryCoordinatorHarness()
        let test = ObservatoryStartedTest(pageURL: root, testID: "test-root")
        harness.operations.enqueueCollect(root, testID: test.testID) {
            throw ObservatoryError.rateLimited(retryAfter: 12, detail: "slow down")
        }
        harness.operations.enqueueCollect(root, testID: test.testID) {
            ObservatoryTestResult(
                testId: test.testID,
                mobile: ReportSnapshot(state: "COMPLETE", metrics: LabMetrics(lcpMs: 800)),
                desktop: ReportSnapshot(state: "COMPLETE", metrics: LabMetrics(lcpMs: 500))
            )
        }

        let results = try await harness.coordinator.collect([test])
        #expect(results.first?.error == nil)
        #expect(results.first?.mobile.metrics?.lcpMs == 800)
        #expect(harness.operations.collectCallCount(for: root, testID: test.testID) == 2)
        #expect(harness.clock.sleeps == [12])
    }

    @Test("a collection rate limit beyond the shared deadline is terminal bounded evidence")
    func collectionRateLimitBeyondDeadlineIsRecorded() async throws {
        let harness = ObservatoryCoordinatorHarness(
            configuration: ObservatoryMeasurementConfiguration(collectionTimeLimit: .seconds(6))
        )
        let test = ObservatoryStartedTest(pageURL: root, testID: "test-root")
        harness.operations.enqueueCollect(root, testID: test.testID) {
            throw ObservatoryError.rateLimited(retryAfter: 7, detail: "slow down")
        }

        let results = try await harness.coordinator.collect([test])
        let result = try #require(results.first)
        #expect(result.error?.contains("rate limited beyond the collection deadline") == true)
        #expect(harness.operations.collectCallCount(for: root, testID: test.testID) == 1)
        #expect(harness.clock.sleeps.isEmpty)
    }

    @Test("a collection transport failure is terminal evidence for that page without polling again")
    func collectionTransportFailureIsRecorded() async throws {
        let harness = ObservatoryCoordinatorHarness()
        let test = ObservatoryStartedTest(pageURL: root, testID: "test-root")
        harness.operations.enqueueCollect(root, testID: test.testID) { throw URLError(.networkConnectionLost) }

        let results = try await harness.coordinator.collect([test])
        let result = try #require(results.first)
        #expect(result.error?.contains("Observatory poll failed") == true)
        #expect(result.mobile.error == result.error)
        #expect(result.desktop.error == result.error)
        #expect(harness.operations.collectCallCount(for: root, testID: test.testID) == 1)
    }

    @Test("collection results preserve input order even when tasks finish concurrently")
    func collectionPreservesInputOrder() async throws {
        let harness = ObservatoryCoordinatorHarness()
        let first = ObservatoryStartedTest(pageURL: root, testID: "test-root")
        let second = ObservatoryStartedTest(pageURL: docs, testID: "test-docs")
        for (test, lcp) in [(first, 900.0), (second, 700.0)] {
            harness.operations.enqueueCollect(test.pageURL, testID: test.testID) {
                ObservatoryTestResult(
                    testId: test.testID,
                    mobile: ReportSnapshot(state: "COMPLETE", metrics: LabMetrics(lcpMs: lcp)),
                    desktop: ReportSnapshot(state: "COMPLETE", metrics: LabMetrics(lcpMs: lcp))
                )
            }
        }

        let results = try await harness.coordinator.collect([first, second])
        #expect(results.map(\.url) == [root, docs])
        #expect(results.map(\.testId) == [first.testID, second.testID])
    }

    @Test("a pathological trigger failure is capped after the page-error prefix is added")
    func triggerFailureCompositeStaysWithinCap() async throws {
        let harness = ObservatoryCoordinatorHarness()
        let longMessage = String(repeating: "m", count: 400)
        harness.operations.enqueueStart(root) {
            throw ObservatoryError.apiError(500, longMessage)
        }

        let report = try await harness.coordinator.start(pages: [root])
        let detail = try #require(report.failedResults.first?.error)
        #expect(detail.count <= 240)
        #expect(detail.hasPrefix("Observatory start failed: Cloudflare API error 500:"))
        #expect(throws: Never.self) {
            _ = try VitalsJSON.encoder.encode(report.failedResults.first)
        }
    }
}

// MARK: - Test harness

private struct ObservatoryCoordinatorHarness {
    let clock: VirtualClock
    let operations: ObservatoryOperationStub
    let coordinator: ObservatoryMeasurementCoordinator

    init(
        configuration: ObservatoryMeasurementConfiguration = ObservatoryMeasurementConfiguration(),
        jitter: @escaping ObservatoryMeasurementCoordinator.JitterOperation = { 0.5 }
    ) {
        let clock = VirtualClock()
        let operations = ObservatoryOperationStub()
        self.clock = clock
        self.operations = operations
        self.coordinator = ObservatoryMeasurementCoordinator(
            zoneID: "zone",
            token: "token",
            region: "test-region",
            configuration: configuration,
            startOperation: { page in try operations.nextStart(for: page) },
            collectOperation: { page, testID in try operations.nextCollect(for: page, testID: testID) },
            sleep: { duration in clock.advance(duration) },
            now: { clock.now },
            jitter: jitter
        )
    }
}

private final class ObservatoryOperationStub: Sendable {
    typealias StartClosure = @Sendable () throws -> String
    typealias CollectClosure = @Sendable () throws -> ObservatoryTestResult

    private struct State {
        var startQueues: [String: [StartClosure]] = [:]
        var collectQueues: [String: [CollectClosure]] = [:]
        var startCounts: [String: Int] = [:]
        var collectCounts: [String: Int] = [:]
    }

    private let state = Mutex(State())

    var totalStartCalls: Int {
        state.withLock { $0.startCounts.values.reduce(0, +) }
    }

    func startCallCount(for page: String) -> Int {
        state.withLock { $0.startCounts[page] ?? 0 }
    }

    func collectCallCount(for page: String, testID: String) -> Int {
        state.withLock { $0.collectCounts[collectKey(page, testID)] ?? 0 }
    }

    func enqueueStart(_ page: String, operation: @escaping StartClosure) {
        state.withLock { $0.startQueues[page, default: []].append(operation) }
    }

    func enqueueCollect(_ page: String, testID: String, operation: @escaping CollectClosure) {
        state.withLock { $0.collectQueues[collectKey(page, testID), default: []].append(operation) }
    }

    func nextStart(for page: String) throws -> String {
        let operation = state.withLock { state -> StartClosure? in
            state.startCounts[page, default: 0] += 1
            return state.startQueues[page]?.isEmpty == false ? state.startQueues[page]?.removeFirst() : nil
        }
        if let operation { return try operation() }
        throw ObservatoryError.apiError(500, "unstubbed start")
    }

    func nextCollect(for page: String, testID: String) throws -> ObservatoryTestResult {
        let key = collectKey(page, testID)
        let operation = state.withLock { state -> CollectClosure? in
            state.collectCounts[key, default: 0] += 1
            return state.collectQueues[key]?.isEmpty == false ? state.collectQueues[key]?.removeFirst() : nil
        }
        if let operation { return try operation() }
        throw ObservatoryError.apiError(500, "unstubbed collection")
    }

    private func collectKey(_ page: String, _ testID: String) -> String {
        "\(page)|\(testID)"
    }
}
