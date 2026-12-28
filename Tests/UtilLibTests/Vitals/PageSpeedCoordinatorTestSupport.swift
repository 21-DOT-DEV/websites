//
//  PageSpeedCoordinatorTestSupport.swift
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

/// Shared harness for PageSpeed coordinator tests — extracted so the
/// quota-stop suite can drive the same virtual-clock operations without
/// piling into the already over-length coordinator test file.


func psiSample(_ timestamp: String, lcpMs: Double = 1_000) -> PageSpeedAttemptOutcome {
    .sample(PageSpeedRunEvidence(
        analysisTimestamp: timestamp,
        metrics: LabMetrics(lcpMs: lcpMs)
    ))
}

/// A richer PSI sample whose every non-timestamp field can be controlled.
/// Exact-evidence distinctness tests use this helper rather than relying on
/// the intentionally sparse `psiSample` fixture.
func psiEvidence(
    _ timestamp: String,
    lcpMs: Double? = 1_000,
    cls: Double? = nil,
    benchmarkIndex: Double? = nil,
    warnings: [String] = [],
    userAgent: String? = nil,
    finalDisplayedUrl: String? = nil,
    lighthouseVersion: String? = nil,
    metricErrors: [String: String] = [:]
) -> PageSpeedAttemptOutcome {
    .sample(PageSpeedRunEvidence(
        analysisTimestamp: timestamp,
        lighthouseVersion: lighthouseVersion,
        finalDisplayedUrl: finalDisplayedUrl,
        userAgent: userAgent,
        benchmarkIndex: benchmarkIndex,
        warnings: warnings,
        metrics: LabMetrics(lcpMs: lcpMs, cls: cls),
        metricErrors: metricErrors
    ))
}

func psiFailure(
    _ detail: String,
    kind: PageSpeedRejectedAttempt.Kind = .failed,
    timestamp: String? = nil,
    transient: Bool,
    rateLimited: Bool = false,
    retryAfter: TimeInterval? = nil,
    cacheableLighthouseResponse: Bool = false
) -> PageSpeedAttemptOutcome {
    .rejected(
        PageSpeedRejectedAttempt(kind: kind, analysisTimestamp: timestamp, detail: detail),
        classification: rateLimited ? .rateLimited : (transient ? .transient : .permanent),
        retryAfter: retryAfter,
        cacheableLighthouseResponse: cacheableLighthouseResponse || timestamp != nil
    )
}

struct CoordinatorHarness {
    let clock: VirtualClock
    let operations: OperationStub
    let coordinator: PageSpeedMeasurementCoordinator

    init(
        configuration: PageSpeedMeasurementConfiguration,
        operationElapsed: TimeInterval = 0,
        progress: PageSpeedMeasurementCoordinator.ProgressObserver? = nil
    ) {
        let clock = VirtualClock()
        let operations = OperationStub()
        self.clock = clock
        self.operations = operations
        self.coordinator = PageSpeedMeasurementCoordinator(
            apiKey: "test-key",
            configuration: configuration,
            operation: { target in
                let outcome = try operations.next(for: target)
                // Timing assertions are mobile-cell assertions. Desktop
                // operations still exercise pipelining/cancellation, but
                // must not consume shared virtual time while the two
                // cell tasks interleave — that would make the mobile
                // cache-spacing remainder depend on task scheduling.
                clock.elapse(target.strategy == .mobile ? operationElapsed : 0)
                return outcome
            },
            sleep: { duration in clock.advance(duration) },
            now: { clock.now },
            jitter: { 0.5 },
            progress: progress
        )
    }

    func enqueue(
        _ target: PageSpeedMeasurementTarget,
        _ outcomes: [PageSpeedAttemptOutcome]
    ) {
        operations.enqueue(outcomes, for: target)
    }
}

final class VirtualClock: Sendable {
    private struct State {
        var current = Date(timeIntervalSince1970: 1_765_000_000)
        var recordedSleeps: [TimeInterval] = []
    }

    private let state = Mutex(State())

    var now: Date {
        state.withLock { $0.current }
    }

    var sleeps: [TimeInterval] {
        state.withLock { $0.recordedSleeps }
    }

    func elapse(_ interval: TimeInterval) {
        state.withLock { $0.current += interval }
    }

    func advance(_ duration: Duration) {
        let components = duration.components
        let interval = TimeInterval(components.seconds)
            + TimeInterval(components.attoseconds) / 1_000_000_000_000_000_000
        state.withLock {
            $0.current += interval
            $0.recordedSleeps.append(interval)
        }
    }
}

final class OperationStub: Sendable {
    private struct State {
        var queues: [PageSpeedMeasurementTarget: [PageSpeedAttemptOutcome]] = [:]
        var counts: [PageSpeedMeasurementTarget: Int] = [:]
        var failWithCancellation = false
    }

    private let state = Mutex(State())

    var failWithCancellation: Bool {
        get { state.withLock { $0.failWithCancellation } }
        set { state.withLock { $0.failWithCancellation = newValue } }
    }

    func enqueue(
        _ outcomes: [PageSpeedAttemptOutcome],
        for target: PageSpeedMeasurementTarget
    ) {
        state.withLock { $0.queues[target] = outcomes }
    }

    var totalCount: Int {
        state.withLock { $0.counts.values.reduce(0, +) }
    }

    func callCount(for target: PageSpeedMeasurementTarget) -> Int {
        state.withLock { $0.counts[target] ?? 0 }
    }

    func next(for target: PageSpeedMeasurementTarget) throws -> PageSpeedAttemptOutcome {
        let outcome = try state.withLock { state -> PageSpeedAttemptOutcome? in
            if state.failWithCancellation { throw CancellationError() }
            state.counts[target, default: 0] += 1
            return state.queues[target]?.isEmpty == false ? state.queues[target]?.removeFirst() : nil
        }
        return outcome ?? .rejected(
            PageSpeedRejectedAttempt(kind: .failed, detail: "unstubbed measurement"),
            classification: .permanent,
            retryAfter: nil
        )
    }
}
