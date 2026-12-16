//
//  CruxMeasurementCoordinator.swift
//  UtilLib
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// One CrUX measurement cell: an origin queried for one device population.
public struct CruxMeasurementTarget: Hashable, Sendable {
    /// Origin passed to CrUX, including scheme.
    public let origin: String
    /// All-device aggregate, phone, or desktop population.
    public let formFactor: CruxOriginResult.FormFactor

    /// Creates a CrUX measurement target.
    public init(origin: String, formFactor: CruxOriginResult.FormFactor) {
        self.origin = origin
        self.formFactor = formFactor
    }
}

/// Execution policy for CrUX lookup retries.
///
/// CrUX is not repeatedly sampled inside one baseline run: its data updates
/// daily, so a successful or canonically insufficient response is final for
/// that run. This policy therefore covers only transport/service failure.
public struct CruxMeasurementConfiguration: Sendable {
    /// Maximum number of CrUX HTTP queries in flight across all origins.
    public let maximumConcurrentQueries: Int
    /// Maximum total attempts for transient failure inside one query,
    /// including the initial attempt.
    public let maximumTransientAttemptsPerQuery: Int
    /// Initial exponential-backoff delay for transient failures.
    public let initialBackoff: Duration
    /// Maximum exponential-backoff delay before `Retry-After` is considered.
    public let maximumBackoff: Duration
    /// Initial backoff for rate-limit retries, which pace on quota windows
    /// far slower than burst recovery — see ``PageSpeedMeasurementConfiguration``.
    public let rateLimitInitialBackoff: Duration
    /// Maximum rate-limit backoff delay before `Retry-After` is considered.
    public let rateLimitMaximumBackoff: Duration
    /// Maximum server-requested retry delay the coordinator will wait on a
    /// transient failure; permanent failures never retry, so the budget
    /// does not reach them.
    public let maximumRetryAfter: Duration
    /// Multiplicative jitter ratio applied around the exponential delay.
    public let jitterRatio: Double

    /// Creates a retry configuration. Counts and delays are clamped to
    /// their minimum useful values rather than trapping programmer input.
    public init(
        maximumConcurrentQueries: Int = 4,
        maximumTransientAttemptsPerQuery: Int = 3,
        initialBackoff: Duration = .milliseconds(500),
        maximumBackoff: Duration = .seconds(8),
        rateLimitInitialBackoff: Duration = .seconds(30),
        rateLimitMaximumBackoff: Duration = .seconds(60),
        maximumRetryAfter: Duration = .seconds(120),
        jitterRatio: Double = 0.2
    ) {
        self.maximumConcurrentQueries = max(1, maximumConcurrentQueries)
        self.maximumTransientAttemptsPerQuery = max(1, maximumTransientAttemptsPerQuery)
        self.initialBackoff = max(.zero, initialBackoff)
        self.maximumBackoff = max(.zero, maximumBackoff)
        self.rateLimitInitialBackoff = max(.zero, rateLimitInitialBackoff)
        self.rateLimitMaximumBackoff = max(.zero, rateLimitMaximumBackoff)
        self.maximumRetryAfter = max(.zero, maximumRetryAfter)
        self.jitterRatio = min(1, max(0, jitterRatio))
    }
}

/// The product of one coordinated CrUX measurement run: per-population
/// evidence plus the operational cause a caller must surface in the
/// baseline's root notes rather than hide inside per-origin rows.
public struct CruxMeasurementReport: Equatable, Sendable {
    /// Per-population results ordered by first-seen origin, then
    /// `all`, `phone`, and `desktop`.
    public let results: [CruxOriginResult]
    /// Why quota exhaustion closed the run early, when it did. `nil` for a
    /// run that measured everything it attempted.
    public let quotaExhaustionDetail: String?

    /// Creates a measurement report.
    public init(results: [CruxOriginResult], quotaExhaustionDetail: String?) {
        self.results = results
        self.quotaExhaustionDetail = quotaExhaustionDetail
    }
}

/// Coordinates CrUX population queries without hiding retry policy inside
/// the one-shot ``CruxService`` client.
///
/// Successful and canonically insufficient responses are never retried:
/// CrUX's collection data updates daily, so repeating them cannot produce
/// fresher content. Only transient transport/service errors receive bounded
/// backoff. Intermediate transport attempts are execution detail rather than
/// measurement evidence because they cannot change the same-day record; the
/// final artifact-shaped result is what the baseline retains.
public struct CruxMeasurementCoordinator: Sendable {
    /// One query attempt. Injecting this seam keeps tests deterministic and
    /// off the network while production uses ``CruxService``.
    public typealias QueryOperation =
        @Sendable (CruxMeasurementTarget) async throws -> CruxQueryOutcome
    /// Suspends for a duration; injectable so tests use a virtual clock.
    public typealias SleepOperation = @Sendable (Duration) async throws -> Void
    /// Returns a uniform random value in `0...1`; injectable for deterministic backoff tests.
    public typealias JitterOperation = @Sendable () -> Double

    private let configuration: CruxMeasurementConfiguration
    private let operation: QueryOperation
    private let sleep: SleepOperation
    private let jitter: JitterOperation

    /// Creates a coordinator. Production callers normally provide only the
    /// API key and optional session/configuration; the remaining seams exist
    /// for deterministic unit tests.
    public init(
        apiKey: String,
        session: URLSession = CruxService.defaultSession,
        configuration: CruxMeasurementConfiguration = CruxMeasurementConfiguration(),
        operation: QueryOperation? = nil,
        sleep: SleepOperation? = nil,
        jitter: JitterOperation? = nil
    ) {
        self.configuration = configuration
        self.operation = operation ?? { target in
            try await CruxService.queryRecord(
                origin: target.origin,
                formFactor: target.formFactor,
                apiKey: apiKey,
                session: session
            )
        }
        self.sleep = sleep ?? { duration in
            try await Task.sleep(for: duration)
        }
        self.jitter = jitter ?? { Double.random(in: 0...1) }
    }

    /// Measure every origin's all-device, phone, and desktop populations.
    /// Results are ordered by first-seen input origin, then `all`, `phone`,
    /// and `desktop`. Duplicate input origins are measured once. A terminal
    /// quota-exhaustion signal stops new attempts across the run —
    /// never-attempted populations record why — and the report carries the
    /// cause for the caller to surface.
    ///
    /// - Throws: `CancellationError` when cancelled. Errors thrown by the
    ///   operation itself propagate as configuration/programmer defects;
    ///   ordinary transport/API failure is represented in the returned
    ///   `CruxOriginResult` instead. ``MeasurementCoordinatorError/incompleteResults``
    ///   propagates if the coordinator's own task accounting is broken rather
    ///   than fabricating measurement evidence.
    public func measure(origins: [String]) async throws -> CruxMeasurementReport {
        // URL equality is not string equality: case-folded, default-port,
        // and root-slash spellings of one origin are a single measurement
        // target, so dedupe compares semantic origin identity while the
        // first-seen spelling stays the measured/emitted one.
        var seenOriginKeys = Set<String>()
        let uniqueOrigins = origins.reduce(into: [String]()) { result, origin in
            let key = GoogleWire.isValidHTTPOrigin(origin)
                ? VitalsURLValidation.canonicalHTTPOriginKey(origin) ?? origin
                : origin
            if seenOriginKeys.insert(key).inserted { result.append(origin) }
        }
        // Validate the whole configured origin set before any population
        // consumes quota. Request construction still validates each target as
        // defense in depth; this preflight keeps one programmer/configuration
        // defect from cancelling a partially measured run.
        for origin in uniqueOrigins where !GoogleWire.isValidHTTPOrigin(origin) {
            throw GoogleVitalsError.invalidURL(GoogleWire.redactingUserinfo(in: origin))
        }
        let formFactors: [CruxOriginResult.FormFactor] = [.all, .phone, .desktop]
        let targets = uniqueOrigins.flatMap { origin in
            formFactors.map { CruxMeasurementTarget(origin: origin, formFactor: $0) }
        }

        let permits = MeasurementPermitPool(count: configuration.maximumConcurrentQueries)
        let quotaStop = MeasurementQuotaStop()
        let collected = try await withThrowingTaskGroup(
            of: (CruxMeasurementTarget, CruxOriginResult).self,
            returning: [(CruxMeasurementTarget, CruxOriginResult)].self
        ) { group in
            for target in targets {
                group.addTask {
                    (target, try await self.measureQuery(target, permits: permits, quotaStop: quotaStop))
                }
            }
            var collected: [(CruxMeasurementTarget, CruxOriginResult)] = []
            for try await result in group {
                collected.append(result)
            }
            return collected
        }
        var results: [CruxMeasurementTarget: CruxOriginResult] = [:]
        for (target, result) in collected {
            results[target] = result
        }

        var ordered: [CruxOriginResult] = []
        for origin in uniqueOrigins {
            for formFactor in formFactors {
                let target = CruxMeasurementTarget(origin: origin, formFactor: formFactor)
                guard let result = results[target] else {
                    throw MeasurementCoordinatorError.incompleteResults
                }
                ordered.append(result)
            }
        }
        return CruxMeasurementReport(
            results: ordered,
            quotaExhaustionDetail: await quotaStop.detail
        )
    }

    /// Perform one logical query. Only transient error outcomes retry, and
    /// the attempt count includes the initial attempt.
    private func measureQuery(
        _ target: CruxMeasurementTarget,
        permits: MeasurementPermitPool,
        quotaStop: MeasurementQuotaStop
    ) async throws -> CruxOriginResult {
        var transientAttempts = 0
        var lastOutcome: CruxQueryOutcome?

        while true {
            try Task.checkCancellation()
            // The stop is a shared flag checked before each new attempt, not
            // a cancellation: queries already in flight finish and count.
            if await quotaStop.isClosed {
                if let lastOutcome { return lastOutcome.result }
                let detail = await quotaStop.detail ?? "quota exhausted"
                // Capped as a composite, not trusted from its parts: the
                // stop detail can itself embed a full-length vendor failure,
                // and the lead-in then overflows the artifact's detail cap.
                return CruxOriginResult(
                    origin: target.origin,
                    formFactor: target.formFactor,
                    status: .error,
                    detail: VitalsTextValidation.conciseDetail("not attempted — \(detail)")
                )
            }
            try await permits.wait()
            // Re-checked after the permit wait: a query can pass the loop-top
            // check while the run is open, park in the queue, and wake only
            // after exhaustion closed it. The permit releases on this path
            // too — leaking it would strand every query still parked behind
            // this one in a run that can never complete.
            if await quotaStop.isClosed {
                await permits.signal()
                if let lastOutcome { return lastOutcome.result }
                let detail = await quotaStop.detail ?? "quota exhausted"
                // Capped as a composite, not trusted from its parts: the
                // stop detail can itself embed a full-length vendor failure,
                // and the lead-in then overflows the artifact's detail cap.
                return CruxOriginResult(
                    origin: target.origin,
                    formFactor: target.formFactor,
                    status: .error,
                    detail: VitalsTextValidation.conciseDetail("not attempted — \(detail)")
                )
            }
            let outcome: CruxQueryOutcome
            do {
                outcome = try await operation(target)
            } catch {
                await permits.signal()
                throw error
            }
            // Cancellation must never strand the permit: any throw between
            // acquisition and release funnels through release-and-rethrow.
            do {
                try Task.checkCancellation()
            } catch {
                await permits.signal()
                throw error
            }

            // The outcome is evaluated while the permit is still held, and
            // the permit releases only after any quota-exhaustion decision
            // closes the run: a query parked in the queue then always reads
            // the final flag state when it wakes rather than racing the
            // evaluation. Evaluation is microseconds; backoff still happens
            // permit-free below.
            guard outcome.result.status == .error, outcome.isTransient else {
                await permits.signal()
                return outcome.result
            }
            lastOutcome = outcome
            let retryAfterIsOverBudget = !retryAfterIsWithinRunBudget(outcome.retryAfter)
            let canRetry = transientAttempts + 1 < configuration.maximumTransientAttemptsPerQuery
                && retryAfterIsWithinRunBudget(outcome.retryAfter)
            guard canRetry else {
                // Same quota-exhaustion stop as PSI: an over-budget
                // `Retry-After` or a rate-limit failure that outlasted the
                // long retry window means every further query is noise.
                // The cause is recorded honestly: only rate limiting is
                // quota exhaustion; a beyond-budget wait on overload is
                // its own phrase.
                // A present-but-empty detail is no cause at all — same
                // nil-or-empty rule the PSI coordinator applies, so the
                // recorded phrase never ends in a dangling colon.
                let detail = outcome.result.detail.flatMap { $0.isEmpty ? nil : $0 }
                if outcome.rejectionClass == .rateLimited {
                    await quotaStop.close(
                        detail: detail.map { "quota exhausted: \($0)" } ?? "quota exhausted"
                    )
                } else if retryAfterIsOverBudget {
                    await quotaStop.close(
                        detail: detail.map { "server-requested retry beyond run budget: \($0)" }
                            ?? "server-requested retry beyond run budget"
                    )
                }
                await permits.signal()
                return outcome.result
            }

            transientAttempts += 1
            let rateLimited = outcome.rejectionClass == .rateLimited
            let delay = MeasurementTiming.retryDelay(
                retryIndex: transientAttempts - 1,
                retryAfter: outcome.retryAfter,
                initialBackoff: rateLimited ? configuration.rateLimitInitialBackoff : configuration.initialBackoff,
                maximumBackoff: rateLimited ? configuration.rateLimitMaximumBackoff : configuration.maximumBackoff,
                jitterRatio: configuration.jitterRatio,
                jitter: jitter
            )
            await permits.signal()
            // The stop interrupts the wait — see the PSI coordinator; the
            // loop-top check still owns the stop decision.
            _ = try await quotaStop.sleeping(delay, with: sleep)
        }
    }

    private func retryAfterIsWithinRunBudget(_ retryAfter: TimeInterval?) -> Bool {
        guard let retryAfter else { return true }
        return retryAfter <= MeasurementTiming.seconds(configuration.maximumRetryAfter)
    }
}
