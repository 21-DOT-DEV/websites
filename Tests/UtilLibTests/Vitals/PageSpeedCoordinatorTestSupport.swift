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

    init(configuration: PageSpeedMeasurementConfiguration, operationElapsed: TimeInterval = 0) {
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
            jitter: { 0.5 }
        )
    }

    func enqueue(
        _ target: PageSpeedMeasurementTarget,
        _ outcomes: [PageSpeedAttemptOutcome]
    ) {
        operations.enqueue(outcomes, for: target)
    }
}

final class VirtualClock: @unchecked Sendable {
    private let lock = NSLock()
    private var current = Date(timeIntervalSince1970: 1_765_000_000)
    private var recordedSleeps: [TimeInterval] = []

    var now: Date {
        lock.lock()
        defer { lock.unlock() }
        return current
    }

    var sleeps: [TimeInterval] {
        lock.lock()
        defer { lock.unlock() }
        return recordedSleeps
    }

    func elapse(_ interval: TimeInterval) {
        lock.lock()
        current += interval
        lock.unlock()
    }

    func advance(_ duration: Duration) {
        let components = duration.components
        let interval = TimeInterval(components.seconds)
            + TimeInterval(components.attoseconds) / 1_000_000_000_000_000_000
        lock.lock()
        current += interval
        recordedSleeps.append(interval)
        lock.unlock()
    }
}

final class OperationStub: @unchecked Sendable {
    private let lock = NSLock()
    private var queues: [PageSpeedMeasurementTarget: [PageSpeedAttemptOutcome]] = [:]
    private var counts: [PageSpeedMeasurementTarget: Int] = [:]
    var failWithCancellation = false

    func enqueue(
        _ outcomes: [PageSpeedAttemptOutcome],
        for target: PageSpeedMeasurementTarget
    ) {
        lock.lock()
        queues[target] = outcomes
        lock.unlock()
    }

    var totalCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return counts.values.reduce(0, +)
    }

    func callCount(for target: PageSpeedMeasurementTarget) -> Int {
        lock.lock()
        defer { lock.unlock() }
        return counts[target] ?? 0
    }

    func next(for target: PageSpeedMeasurementTarget) throws -> PageSpeedAttemptOutcome {
        if failWithCancellation { throw CancellationError() }
        lock.lock()
        counts[target, default: 0] += 1
        let outcome = queues[target]?.isEmpty == false ? queues[target]?.removeFirst() : nil
        lock.unlock()
        return outcome ?? .rejected(
            PageSpeedRejectedAttempt(kind: .failed, detail: "unstubbed measurement"),
            classification: .permanent,
            retryAfter: nil
        )
    }
}
