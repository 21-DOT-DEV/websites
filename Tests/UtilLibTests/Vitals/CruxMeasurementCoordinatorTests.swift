//
//  CruxMeasurementCoordinatorTests.swift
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

/// `CruxMeasurementCoordinator` — deterministic output ordering plus the
/// narrow retry policy appropriate to a daily-updated lookup: transient
/// transport/service failures only, never successful or insufficient data.
@Suite("Vitals — CrUX measurement coordinator")
struct VitalsCruxMeasurementCoordinatorTests {

    private let origin = "https://21.dev"
    private let secondOrigin = "https://docs.21.dev"

    @Test("duplicate origins are measured once and output preserves first-seen origin and population order")
    func outputOrderingAndDuplicateOrigins() async throws {
        let stub = OperationStub()
        let coordinator = makeCoordinator(stub: stub)

        let results = try await coordinator.measure(origins: [secondOrigin, origin, secondOrigin]).results

        #expect(results.map(\.origin) == [
            secondOrigin, secondOrigin, secondOrigin,
            origin, origin, origin,
        ])
        #expect(results.map(\.formFactor) == [
            .all, .phone, .desktop,
            .all, .phone, .desktop,
        ])
        #expect(stub.totalCallCount == 6)
    }

    @Test("equivalent origin spellings are one measurement target — case, root slash, and default port")
    func semanticDuplicateOriginsMeasureOnce() async throws {
        let stub = OperationStub()
        let coordinator = makeCoordinator(stub: stub)

        let results = try await coordinator.measure(origins: [
            "https://21.dev", "https://21.dev/", "HTTPS://21.DEV", "https://21.dev:443",
        ]).results

        #expect(results.map(\.origin) == ["https://21.dev", "https://21.dev", "https://21.dev"])
        #expect(stub.totalCallCount == 3)
    }

    @Test("a transient CrUX service failure is retried with deterministic exponential backoff")
    func transientFailureRetriesWithBackoff() async throws {
        let stub = OperationStub()
        let sleeps = SleepRecorder()
        let phone = target(origin, .phone)
        stub.enqueue([
            failure("HTTP 500", transient: true, formFactor: .phone),
            available(origin, .phone),
        ], for: phone)
        let coordinator = makeCoordinator(stub: stub, sleeps: sleeps)

        let results = try await coordinator.measure(origins: [origin]).results

        #expect(stub.callCount(for: phone) == 2)
        #expect(sleeps.intervals == [0.5])
        #expect(results.first(where: { $0.formFactor == .phone })?.status == .available)
    }

    @Test("a Retry-After inside the budget is the retry floor")
    func retryAfterFloorWithinBudget() async throws {
        let stub = OperationStub()
        let sleeps = SleepRecorder()
        let phone = target(origin, .phone)
        stub.enqueue([
            failure("HTTP 429", transient: true, retryAfter: 5, formFactor: .phone),
            available(origin, .phone),
        ], for: phone)
        let coordinator = makeCoordinator(
            stub: stub,
            sleeps: sleeps,
            configuration: CruxMeasurementConfiguration(maximumRetryAfter: .seconds(10))
        )

        let results = try await coordinator.measure(origins: [origin]).results

        #expect(stub.callCount(for: phone) == 2)
        #expect(sleeps.intervals == [5])
        #expect(results.first(where: { $0.formFactor == .phone })?.status == .available)
    }

    @Test("an over-budget Retry-After stops the run and never-attempted populations say why")
    func overBudgetRetryAfterStopsRun() async throws {
        // Two origins × three populations with one concurrency permit: the
        // first query to run trips the stop and the other five never send a
        // request. Assertions are ordering-independent on purpose.
        let stub = OperationStub()
        let coordinator = makeCoordinator(
            stub: stub,
            configuration: CruxMeasurementConfiguration(maximumConcurrentQueries: 1)
        )
        // Service overload rather than rate limiting: the stop is correct
        // but the cause must not be mislabeled quota exhaustion.
        for queriedOrigin in [origin, secondOrigin] {
            for formFactor in [CruxOriginResult.FormFactor.all, .phone, .desktop] {
                stub.enqueue([
                    failure("HTTP 503: service unavailable", transient: true, retryAfter: 300, formFactor: formFactor)
                ], for: target(queriedOrigin, formFactor))
            }
        }

        let report = try await coordinator.measure(origins: [origin, secondOrigin])
        let stopCause = "server-requested retry beyond run budget: HTTP 503: service unavailable"

        #expect(stub.totalCallCount == 1, "exactly one query may be sent after the stop is known")
        #expect(report.quotaExhaustionDetail == stopCause)
        #expect(report.results.filter { $0.detail == "HTTP 503: service unavailable" }.count == 1)
        let unattempted = report.results.filter {
            $0.detail == "not attempted — \(stopCause)"
        }
        #expect(unattempted.count == 5)
    }

    @Test("rate-limit retries pace on the long schedule before exhaustion trips the stop")
    func rateLimitRetriesUseLongSchedule() async throws {
        // Phone is the deterministic actor burning the retry budget; the
        // other populations return data immediately so they never sleep and
        // never trip — the sleep sequence belongs to the phone query alone
        // however the queries interleave.
        let stub = OperationStub()
        let sleeps = SleepRecorder()
        let phone = target(origin, .phone)
        stub.enqueue([
            failure("HTTP 429 first", transient: true, rateLimited: true, formFactor: .phone),
            failure("HTTP 429 second", transient: true, rateLimited: true, formFactor: .phone),
            failure("HTTP 429 third", transient: true, rateLimited: true, formFactor: .phone),
        ], for: phone)
        let coordinator = makeCoordinator(stub: stub, sleeps: sleeps)

        let report = try await coordinator.measure(origins: [origin])

        // jitter 0.5 is the exact midpoint: 30s then 60s — a cumulative 90
        // seconds, provably past the assumed one-minute quota window.
        #expect(sleeps.intervals == [30, 60])
        #expect(stub.callCount(for: phone) == 3)
        #expect(report.quotaExhaustionDetail == "quota exhausted: HTTP 429 third")
    }

    @Test("non-rate-limit transient exhaustion never trips the stop")
    func plainTransientExhaustionDoesNotStopRun() async throws {
        let stub = OperationStub()
        let coordinator = makeCoordinator(stub: stub)
        for formFactor in [CruxOriginResult.FormFactor.all, .phone, .desktop] {
            stub.enqueue([
                failure("HTTP 503 first", transient: true, formFactor: formFactor),
                failure("HTTP 503 second", transient: true, formFactor: formFactor),
                failure("HTTP 503 third", transient: true, formFactor: formFactor),
            ], for: target(origin, formFactor))
        }

        let report = try await coordinator.measure(origins: [origin])

        // Service overload is not quota exhaustion: every population burns
        // its own retry budget and the run reports no stop.
        #expect(stub.totalCallCount == 9)
        #expect(report.quotaExhaustionDetail == nil)
    }

    @Test("a Retry-After exactly at the run budget is still honored")
    func exactRetryAfterBudgetIsHonored() async throws {
        let stub = OperationStub()
        let sleeps = SleepRecorder()
        let phone = target(origin, .phone)
        stub.enqueue([
            failure("HTTP 429", transient: true, retryAfter: 10, formFactor: .phone),
            available(origin, .phone),
        ], for: phone)
        let coordinator = makeCoordinator(
            stub: stub,
            sleeps: sleeps,
            configuration: CruxMeasurementConfiguration(maximumRetryAfter: .seconds(10))
        )

        let results = try await coordinator.measure(origins: [origin]).results

        #expect(stub.callCount(for: phone) == 2)
        #expect(sleeps.intervals == [10])
        #expect(results.first(where: { $0.formFactor == .phone })?.status == .available)
    }

    @Test("maximumBackoff still bounds the delay after positive jitter")
    func maximumBackoffAppliesAfterJitter() async throws {
        let stub = OperationStub()
        let sleeps = SleepRecorder()
        let phone = target(origin, .phone)
        stub.enqueue([
            failure("HTTP 500", transient: true, formFactor: .phone),
            available(origin, .phone),
        ], for: phone)
        let coordinator = CruxMeasurementCoordinator(
            apiKey: "test-key",
            configuration: CruxMeasurementConfiguration(
                initialBackoff: .milliseconds(500),
                maximumBackoff: .milliseconds(600),
                jitterRatio: 1
            ),
            operation: { target in try stub.next(for: target) },
            sleep: { duration in sleeps.sleep(duration) },
            jitter: { 1 }
        )

        _ = try await coordinator.measure(origins: [origin]).results

        #expect(sleeps.intervals == [0.6])
    }

    @Test("the transient-attempt cap returns the final error rather than retrying forever")
    func transientAttemptCap() async throws {
        let stub = OperationStub()
        let sleeps = SleepRecorder()
        let phone = target(origin, .phone)
        stub.enqueue(Array(repeating: failure("HTTP 503", transient: true, formFactor: .phone), count: 5), for: phone)
        let coordinator = makeCoordinator(stub: stub, sleeps: sleeps)

        let results = try await coordinator.measure(origins: [origin]).results

        #expect(stub.callCount(for: phone) == 3)
        #expect(sleeps.intervals == [0.5, 1.0])
        let result = try #require(results.first(where: { $0.formFactor == .phone }))
        #expect(result.status == .error)
        #expect(result.detail == "HTTP 503")
    }

    @Test("permanent errors and canonically insufficient records are never retried")
    func permanentAndInsufficientDoNotRetry() async throws {
        let stub = OperationStub()
        let phone = target(origin, .phone)
        let desktop = target(origin, .desktop)
        stub.enqueue([failure("HTTP 403", transient: false, formFactor: .phone)], for: phone)
        stub.enqueue([CruxQueryOutcome(result: CruxOriginResult(
            origin: origin,
            formFactor: .desktop,
            status: .insufficient,
            detail: "chrome ux report data not found"
        ))], for: desktop)

        _ = try await makeCoordinator(stub: stub).measure(origins: [origin])

        #expect(stub.callCount(for: phone) == 1)
        #expect(stub.callCount(for: desktop) == 1)
    }

    @Test("an invalid configured origin is rejected before any query consumes quota")
    func invalidConfiguredOriginPreflightsWithoutOperations() async {
        let stub = OperationStub()
        let coordinator = makeCoordinator(stub: stub)

        for invalid in ["not-a-url", "https://21.dev/page"] {
            await #expect(throws: GoogleVitalsError.self) {
                _ = try await coordinator.measure(origins: [origin, invalid]).results
            }
            #expect(stub.totalCallCount == 0)
        }
    }

    @Test("cancellation propagates instead of becoming a fabricated CrUX measurement error")
    func cancellationPropagates() async throws {
        let coordinator = CruxMeasurementCoordinator(
            apiKey: "test-key",
            operation: { _ in throw CancellationError() },
            sleep: { _ in },
            jitter: { 0.5 }
        )

        await #expect(throws: CancellationError.self) {
            _ = try await coordinator.measure(origins: [origin]).results
        }
    }

    @Test("queries parked when the stop closes release their permits and the run completes")
    func parkedQueriesReleasePermitsWhenStopCloses() async throws {
        // One concurrency permit and six populations: exactly one query can
        // be in flight, so the other five cells are necessarily parked in
        // the permit queue (or yet to park) when the in-flight query trips
        // the stop. Evaluation closes the stop before releasing the permit,
        // so every parked cell wakes into the closed run. A parked cell
        // that exits without releasing its permit strands every cell still
        // queued behind it — the run never completes. The completion race
        // below turns that deadlock into a test failure instead of a hung
        // suite.
        let gate = OperationGate()
        let coordinator = CruxMeasurementCoordinator(
            apiKey: "test-key",
            configuration: CruxMeasurementConfiguration(
                maximumConcurrentQueries: 1,
                maximumTransientAttemptsPerQuery: 1
            ),
            operation: { target in try await gate.next(for: target) },
            sleep: { _ in },
            jitter: { 0.5 }
        )
        let completion = CompletionBox()
        let measurement = Task {
            do {
                completion.store(try await coordinator.measure(origins: [origin, secondOrigin]))
            } catch {
                completion.store(error)
            }
        }
        defer { measurement.cancel() }

        // Exactly one query starts; the single permit is held until the
        // test answers it.
        try await gate.waitForStartedCount(1)
        gate.finishOldest(with: CruxQueryOutcome(
            result: CruxOriginResult(
                origin: origin,
                formFactor: .all,
                status: .error,
                detail: "HTTP 429: quota exhausted"
            ),
            rejectionClass: .rateLimited,
            retryAfter: nil
        ))

        let report = try await completion.waitForReport()
        let stopCause = "quota exhausted: HTTP 429: quota exhausted"
        #expect(gate.startedCount == 1, "no parked query may fire its first attempt after the stop")
        #expect(report.quotaExhaustionDetail == stopCause)
        #expect(report.results.filter {
            $0.detail == "not attempted — \(stopCause)"
        }.count == 5)
    }

    private func makeCoordinator(
        stub: OperationStub,
        sleeps: SleepRecorder = SleepRecorder(),
        configuration: CruxMeasurementConfiguration = CruxMeasurementConfiguration()
    ) -> CruxMeasurementCoordinator {
        CruxMeasurementCoordinator(
            apiKey: "test-key",
            configuration: configuration,
            operation: { target in try stub.next(for: target) },
            sleep: { duration in sleeps.sleep(duration) },
            jitter: { 0.5 }
        )
    }

    private func target(
        _ origin: String,
        _ formFactor: CruxOriginResult.FormFactor
    ) -> CruxMeasurementTarget {
        CruxMeasurementTarget(origin: origin, formFactor: formFactor)
    }

    private func available(
        _ origin: String,
        _ formFactor: CruxOriginResult.FormFactor
    ) -> CruxQueryOutcome {
        CruxQueryOutcome(result: CruxOriginResult(
            origin: origin,
            formFactor: formFactor,
            status: .available,
            p75: CruxOriginResult.P75(lcpMs: 1_000)
        ))
    }

    private func failure(
        _ detail: String,
        transient: Bool,
        rateLimited: Bool = false,
        retryAfter: TimeInterval? = nil,
        formFactor: CruxOriginResult.FormFactor
    ) -> CruxQueryOutcome {
        CruxQueryOutcome(
            result: CruxOriginResult(
                origin: origin,
                formFactor: formFactor,
                status: .error,
                detail: detail
            ),
            rejectionClass: rateLimited ? .rateLimited : (transient ? .transient : .permanent),
            retryAfter: retryAfter
        )
    }

    /// A controllable query seam whose calls stay in flight until the test
    /// answers them, so permit ownership is observable rather than hoped
    /// for. Mirrors the PSI concurrency suite's blocking harness.
    private final class OperationGate: @unchecked Sendable {
        private struct Pending {
            var target: CruxMeasurementTarget
            var continuation: CheckedContinuation<CruxQueryOutcome, Never>
        }

        private let lock = NSLock()
        private var started: [CruxMeasurementTarget] = []
        private var pending: [Pending] = []

        var startedCount: Int {
            lock.lock()
            defer { lock.unlock() }
            return started.count
        }

        func waitForStartedCount(_ count: Int) async throws {
            for _ in 0..<2_000 {
                if startedCount >= count { return }
                try await Task.sleep(for: .milliseconds(1))
            }
            throw CoordinatorTestError.timedOut
        }

        func next(for target: CruxMeasurementTarget) async throws -> CruxQueryOutcome {
            await withCheckedContinuation { continuation in
                lock.lock()
                started.append(target)
                pending.append(Pending(target: target, continuation: continuation))
                lock.unlock()
            }
        }

        func finishOldest(with outcome: CruxQueryOutcome) {
            lock.lock()
            guard !pending.isEmpty else {
                lock.unlock()
                return
            }
            let oldest = pending.removeFirst()
            lock.unlock()
            oldest.continuation.resume(returning: outcome)
        }
    }

    /// A completion box for racing the measurement against a deadline: a
    /// deadlocked run produces no report, and the poll exhausts into a test
    /// failure instead of hanging the suite.
    private final class CompletionBox: @unchecked Sendable {
        private let lock = NSLock()
        private var report: CruxMeasurementReport?
        private var error: Error?

        func store(_ report: CruxMeasurementReport) {
            lock.lock()
            self.report = report
            lock.unlock()
        }

        func store(_ error: Error) {
            lock.lock()
            self.error = error
            lock.unlock()
        }

        private func snapshot() -> (CruxMeasurementReport?, Error?) {
            lock.lock()
            defer { lock.unlock() }
            return (report, error)
        }

        func waitForReport() async throws -> CruxMeasurementReport {
            for _ in 0..<2_000 {
                let (report, error) = snapshot()
                if let report { return report }
                if let error { throw error }
                try await Task.sleep(for: .milliseconds(1))
            }
            throw CoordinatorTestError.timedOut
        }
    }

    private enum CoordinatorTestError: Error {
        case timedOut
    }

    private final class OperationStub: @unchecked Sendable {
        private let lock = NSLock()
        private var queues: [CruxMeasurementTarget: [CruxQueryOutcome]] = [:]
        private var counts: [CruxMeasurementTarget: Int] = [:]

        var totalCallCount: Int {
            lock.lock()
            defer { lock.unlock() }
            return counts.values.reduce(0, +)
        }

        func enqueue(_ outcomes: [CruxQueryOutcome], for target: CruxMeasurementTarget) {
            lock.lock()
            queues[target] = outcomes
            lock.unlock()
        }

        func callCount(for target: CruxMeasurementTarget) -> Int {
            lock.lock()
            defer { lock.unlock() }
            return counts[target] ?? 0
        }

        func next(for target: CruxMeasurementTarget) throws -> CruxQueryOutcome {
            lock.lock()
            counts[target, default: 0] += 1
            let outcome = queues[target]?.isEmpty == false ? queues[target]?.removeFirst() : nil
            lock.unlock()
            if let outcome { return outcome }
            return CruxQueryOutcome(result: CruxOriginResult(
                origin: target.origin,
                formFactor: target.formFactor,
                status: .available,
                p75: CruxOriginResult.P75(lcpMs: 1_000)
            ))
        }
    }

    private final class SleepRecorder: @unchecked Sendable {
        private let lock = NSLock()
        private var recorded: [TimeInterval] = []

        var intervals: [TimeInterval] {
            lock.lock()
            defer { lock.unlock() }
            return recorded
        }

        func sleep(_ duration: Duration) {
            let components = duration.components
            let interval = TimeInterval(components.seconds)
                + TimeInterval(components.attoseconds) / 1_000_000_000_000_000_000
            lock.lock()
            recorded.append(interval)
            lock.unlock()
        }
    }
}
