//
//  PageSpeedMeasurementCoordinatorConcurrencyTests.swift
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

/// `PageSpeedMeasurementCoordinator` — HTTP concurrency ownership and
/// cancellation while cells wait for permits. The controllable operation
/// seam makes scheduling observable without real network access.
@Suite("Vitals — PageSpeed measurement coordinator concurrency")
struct VitalsPageSpeedMeasurementCoordinatorConcurrencyTests {

    private let page = "https://21.dev/"

    @Test("a freed HTTP concurrency slot starts another cell even while an earlier cell remains in flight")
    func concurrencySlotsPipelineAcrossCells() async throws {
        let operations = BlockingOperations()
        let coordinator = PageSpeedMeasurementCoordinator(
            apiKey: "test-key",
            configuration: PageSpeedMeasurementConfiguration(
                targetSampleCount: 1,
                maximumConcurrentAttempts: 2
            ),
            operation: { target in try await operations.next(for: target) },
            sleep: { _ in },
            now: { Date(timeIntervalSince1970: 1_765_000_000) },
            jitter: { 0.5 }
        )
        let pages = ["https://21.dev/1", "https://21.dev/2", "https://21.dev/3"]

        let measurement = Task { try await coordinator.measure(pages: pages) }
        try await operations.waitForStartedCount(2)
        #expect(operations.startedCount == 2)

        // Finish only one of the two in-flight analyses. Under the
        // coordinator's pipelined policy the freed HTTP slot immediately
        // admits a third cell; batching whole cells would leave it unused
        // until the other in-flight cell also finished.
        operations.finishOldest()
        try await operations.waitForStartedCount(3)

        // Each finished cell admits another until all three pages × two form
        // factors have started. Keep feeding completions because a permit can
        // briefly be empty while the newly admitted task is being scheduled.
        for _ in 0..<2_000 where operations.startedCount < 6 {
            if operations.pendingCount > 0 { operations.finishOldest() }
            try await Task.sleep(for: .milliseconds(1))
        }
        guard operations.startedCount == 6 else { throw CoordinatorTestError.timedOut }
        while operations.pendingCount > 0 {
            operations.finishOldest()
        }
        let results = try await measurement.value.results
        #expect(results.count == 3)
        #expect(results.allSatisfy {
            $0.mobile.sampling.sampleCount == 1 && $0.desktop.sampling.sampleCount == 1
        })
    }

    @Test("cancellation of a cell waiting for an HTTP concurrency permit does not deadlock the run")
    func cancellationWhileWaitingForPermitPropagates() async throws {
        let operations = BlockingOperations()
        let waiterProbe = PermitWaiterProbe()
        let coordinator = PageSpeedMeasurementCoordinator(
            apiKey: "test-key",
            configuration: PageSpeedMeasurementConfiguration(
                targetSampleCount: 1,
                maximumConcurrentAttempts: 1
            ),
            operation: { target in try await operations.next(for: target) },
            sleep: { _ in },
            now: { Date(timeIntervalSince1970: 1_765_000_000) },
            jitter: { 0.5 },
            permitWaiterCountChanged: { count in waiterProbe.record(count) }
        )

        let measurement = Task { try await coordinator.measure(pages: [page]) }
        try await operations.waitForStartedCount(1)
        try await waiterProbe.waitForQueuedCount(1)
        measurement.cancel()
        operations.finishOldest()

        await #expect(throws: CancellationError.self) {
            _ = try await measurement.value
        }
    }


    // MARK: - Fixtures

    private enum CoordinatorTestError: Error {
        case timedOut
    }

    /// Observes the production permit pool's queued-waiter count so the
    /// cancellation test can prove that a cell is already parked before it
    /// is cancelled, rather than merely hoping scheduling reached that state.
    private final class PermitWaiterProbe: @unchecked Sendable {
        private let lock = NSLock()
        private var queuedCount = 0

        private var currentQueuedCount: Int {
            lock.lock()
            defer { lock.unlock() }
            return queuedCount
        }

        func record(_ count: Int) {
            lock.lock()
            queuedCount = count
            lock.unlock()
        }

        func waitForQueuedCount(_ count: Int) async throws {
            for _ in 0..<2_000 {
                if currentQueuedCount >= count { return }
                try await Task.sleep(for: .milliseconds(1))
            }
            throw CoordinatorTestError.timedOut
        }
    }

    /// A controllable operation seam whose calls stay in flight until the
    /// test finishes them. This makes concurrency ownership observable
    /// without relying on real network or wall-clock timing.
    private final class BlockingOperations: @unchecked Sendable {
        private struct Pending {
            var target: PageSpeedMeasurementTarget
            var continuation: CheckedContinuation<PageSpeedAttemptOutcome, Never>
        }

        private let lock = NSLock()
        private var started: [PageSpeedMeasurementTarget] = []
        private var pending: [Pending] = []

        var startedCount: Int {
            lock.lock()
            defer { lock.unlock() }
            return started.count
        }

        var pendingCount: Int {
            lock.lock()
            defer { lock.unlock() }
            return pending.count
        }

        func waitForStartedCount(_ count: Int) async throws {
            for _ in 0..<2_000 {
                if startedCount >= count { return }
                try await Task.sleep(for: .milliseconds(1))
            }
            throw CoordinatorTestError.timedOut
        }

        func next(for target: PageSpeedMeasurementTarget) async throws -> PageSpeedAttemptOutcome {
            await withCheckedContinuation { continuation in
                lock.lock()
                started.append(target)
                pending.append(Pending(target: target, continuation: continuation))
                lock.unlock()
            }
        }

        func finishOldest() {
            lock.lock()
            guard !pending.isEmpty else {
                lock.unlock()
                return
            }
            let oldest = pending.removeFirst()
            lock.unlock()
            oldest.continuation.resume(returning: .sample(PageSpeedRunEvidence(
                analysisTimestamp: "sample-\(oldest.target.pageURL)-\(oldest.target.strategy.rawValue)",
                metrics: LabMetrics(lcpMs: 1_000)
            )))
        }
    }

}
