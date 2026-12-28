//
//  PageSpeedMeasurementCoordinator.swift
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

/// One PSI measurement cell: a page URL measured with one Lighthouse strategy.
public struct PageSpeedMeasurementTarget: Hashable, Sendable {
    /// Public page URL passed to PSI.
    public let pageURL: String
    /// Mobile or desktop Lighthouse execution strategy.
    public let strategy: PageSpeedService.Strategy

    /// Creates a measurement target.
    public init(pageURL: String, strategy: PageSpeedService.Strategy) {
        self.pageURL = pageURL
        self.strategy = strategy
    }
}

/// Execution policy for repeated PSI measurement.
///
/// The defaults implement the baseline's evidence design: five distinct
/// retained analyses per cell, at least 61 seconds after a cacheable
/// Lighthouse response completes before the same cell is requested again
/// (PSI's server-side response cache lasts about one minute), bounded
/// transient retries, and bounded duplicate-cache replacement attempts. A
/// retained analysis needs both a distinct timestamp and evidence that does
/// not exactly repeat an accepted sample's non-timestamp fields.
public struct PageSpeedMeasurementConfiguration: Sendable {
    /// Distinct logical analysis slots requested per page/form-factor cell.
    public let targetSampleCount: Int
    /// Minimum spacing between completion of a cacheable Lighthouse response
    /// and the next analysis request for the same cell.
    public let cacheSpacing: Duration
    /// Maximum number of PSI HTTP analyses in flight across all cells.
    /// Cells run independently while they sleep for cache spacing, so this
    /// bounds network/quota concurrency without serializing away the
    /// cross-page round-robin parallelism those cache windows make available.
    public let maximumConcurrentAttempts: Int
    /// Maximum total attempts for transient failure inside one logical slot,
    /// including the initial attempt.
    public let maximumTransientAttemptsPerSlot: Int
    /// Maximum duplicate-cache responses tolerated inside one logical slot
    /// before the slot is recorded as unfillable. Both repeated timestamps
    /// and timestamp-changing exact-evidence matches count as duplicates.
    public let maximumDuplicateAttemptsPerSlot: Int
    /// Initial exponential-backoff delay for transient failures.
    public let initialBackoff: Duration
    /// Maximum exponential-backoff delay before `Retry-After` is considered.
    public let maximumBackoff: Duration
    /// Initial backoff for rate-limit (HTTP 429 / `RESOURCE_EXHAUSTED`)
    /// retries. Quota windows pace far slower than burst recovery, so
    /// rate-limit retries use their own schedule: with the default attempt
    /// cap and jitter, the two default retries wait a cumulative 72–96
    /// seconds (the cap binds the second) — past the assumed one-minute
    /// quota window — before the slot's retries count as exhausted.
    public let rateLimitInitialBackoff: Duration
    /// Maximum rate-limit backoff delay before `Retry-After` is considered.
    public let rateLimitMaximumBackoff: Duration
    /// Maximum server-requested retry delay the coordinator will wait. A
    /// longer `Retry-After` on a transient failure is treated as quota
    /// exhaustion for this run rather than making a baseline run wait for
    /// a daily reset; permanent failures never retry, so the budget does
    /// not reach them.
    public let maximumRetryAfter: Duration
    /// Multiplicative jitter ratio applied around the exponential delay.
    /// The default 0.2 means ±20%.
    public let jitterRatio: Double

    /// Creates a measurement configuration. Counts and delays are clamped
    /// to their minimum useful values rather than trapping programmer input.
    public init(
        targetSampleCount: Int = 5,
        cacheSpacing: Duration = .seconds(61),
        maximumConcurrentAttempts: Int = 4,
        maximumTransientAttemptsPerSlot: Int = 3,
        maximumDuplicateAttemptsPerSlot: Int = 3,
        initialBackoff: Duration = .milliseconds(500),
        maximumBackoff: Duration = .seconds(8),
        rateLimitInitialBackoff: Duration = .seconds(30),
        rateLimitMaximumBackoff: Duration = .seconds(60),
        maximumRetryAfter: Duration = .seconds(120),
        jitterRatio: Double = 0.2
    ) {
        self.targetSampleCount = max(1, targetSampleCount)
        self.cacheSpacing = max(.zero, cacheSpacing)
        self.maximumConcurrentAttempts = max(1, maximumConcurrentAttempts)
        self.maximumTransientAttemptsPerSlot = max(1, maximumTransientAttemptsPerSlot)
        self.maximumDuplicateAttemptsPerSlot = max(1, maximumDuplicateAttemptsPerSlot)
        self.initialBackoff = max(.zero, initialBackoff)
        self.maximumBackoff = max(.zero, maximumBackoff)
        self.rateLimitInitialBackoff = max(.zero, rateLimitInitialBackoff)
        self.rateLimitMaximumBackoff = max(.zero, rateLimitMaximumBackoff)
        self.maximumRetryAfter = max(.zero, maximumRetryAfter)
        self.jitterRatio = min(1, max(0, jitterRatio))
    }
}

/// The product of one coordinated PSI measurement run: per-page evidence
/// plus the operational cause a caller must surface in the baseline's root
/// notes rather than hide inside per-page rows.
public struct PageSpeedMeasurementReport: Equatable, Sendable {
    /// Per-page results in the input pages' document order.
    public let results: [PageLabResult]
    /// Why quota exhaustion closed the run early, when it did — the concise
    /// detail of the first terminal rate-limit signal. `nil` for a run that
    /// measured everything it attempted.
    public let quotaExhaustionDetail: String?

    /// Creates a measurement report.
    public init(results: [PageLabResult], quotaExhaustionDetail: String?) {
        self.results = results
        self.quotaExhaustionDetail = quotaExhaustionDetail
    }
}

/// Coordinates repeated PSI measurement without hiding policy inside the
/// one-shot ``PageSpeedService`` client.
///
/// The coordinator owns the measurement concerns the service must not own:
/// distinct-timestamp deduplication, cache-aware spacing, bounded transient
/// retries, replacement of cached duplicates, cancellation, and execution
/// evidence. Cells are serialized internally, while different cells run as a
/// round-robin pool bounded by the number of simultaneous HTTP analyses. A
/// cell therefore releases its concurrency slot while it waits out PSI's
/// cache window, letting other pages use that time instead of making the
/// whole run wait in batches.
public struct PageSpeedMeasurementCoordinator: Sendable {
    /// One measurement attempt. Injecting this seam keeps coordinator tests
    /// deterministic and off the network while production uses ``PageSpeedService``.
    public typealias AnalysisOperation =
        @Sendable (PageSpeedMeasurementTarget) async throws -> PageSpeedAttemptOutcome
    /// Suspends for a duration; injectable so tests use a virtual clock.
    public typealias SleepOperation = @Sendable (Duration) async throws -> Void
    /// Returns the current wall-clock date; injectable so tests use a virtual clock.
    public typealias ClockOperation = @Sendable () -> Date
    /// Returns a uniform random value in `0...1`; injectable for deterministic backoff tests.
    public typealias JitterOperation = @Sendable () -> Double
    /// Observes the number of measurement operations queued for an HTTP
    /// concurrency permit; injectable for deterministic cancellation tests.
    public typealias PermitWaiterCountObserver = @Sendable (Int) -> Void
    /// Receives one concise operator-progress line when a page/form-factor
    /// measurement cell reaches its terminal outcome.
    public typealias ProgressObserver = @Sendable (String) -> Void

    private let configuration: PageSpeedMeasurementConfiguration
    private let operation: AnalysisOperation
    private let sleep: SleepOperation
    private let now: ClockOperation
    private let jitter: JitterOperation
    private let permitWaiterCountChanged: PermitWaiterCountObserver?
    private let progress: ProgressObserver?

    /// Creates a coordinator. Production callers normally provide only the
    /// API key and optional session/configuration; the remaining seams exist
    /// for deterministic unit tests.
    public init(
        apiKey: String,
        session: URLSession = PageSpeedService.defaultSession,
        configuration: PageSpeedMeasurementConfiguration = PageSpeedMeasurementConfiguration(),
        operation: AnalysisOperation? = nil,
        sleep: SleepOperation? = nil,
        now: ClockOperation? = nil,
        jitter: JitterOperation? = nil,
        permitWaiterCountChanged: PermitWaiterCountObserver? = nil,
        progress: ProgressObserver? = nil
    ) {
        self.configuration = configuration
        self.permitWaiterCountChanged = permitWaiterCountChanged
        self.progress = progress
        self.operation = operation ?? { target in
            try await PageSpeedService.runPagespeed(
                pageURL: target.pageURL,
                strategy: target.strategy,
                apiKey: apiKey,
                session: session
            )
        }
        self.sleep = sleep ?? { duration in
            try await Task.sleep(for: duration)
        }
        self.now = now ?? { Date() }
        self.jitter = jitter ?? { Double.random(in: 0...1) }
    }

    /// Measure every page on mobile and desktop, returning results in the
    /// input pages' document order. Duplicate input URLs are measured once.
    /// A terminal quota-exhaustion signal stops new attempts across the run
    /// — never-attempted cells record why — and the report carries the cause
    /// for the caller to surface.
    ///
    /// - Throws: `CancellationError` when cancelled. Request-construction
    ///   errors from an invalid configured page URL also propagate because
    ///   they are programmer/configuration defects rather than measurements.
    ///   ``MeasurementCoordinatorError/incompleteResults`` propagates if the
    ///   coordinator's own task accounting is broken rather than fabricating
    ///   measurement evidence.
    public func measure(pages: [String]) async throws -> PageSpeedMeasurementReport {
        let uniquePages = pages.reduce(into: [String]()) { result, page in
            if !result.contains(page) { result.append(page) }
        }
        // Validate the whole configured page set before any cell consumes
        // quota. Request construction still validates each target as defense
        // in depth; this preflight keeps one programmer/configuration defect
        // from cancelling a partially measured run.
        for page in uniquePages where !GoogleWire.isValidHTTPURL(page) {
            throw GoogleVitalsError.invalidURL(GoogleWire.redactingUserinfo(in: page))
        }
        let targets = uniquePages.flatMap { page in
            [
                PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile),
                PageSpeedMeasurementTarget(pageURL: page, strategy: .desktop),
            ]
        }

        let permits = MeasurementPermitPool(
            count: configuration.maximumConcurrentAttempts,
            waiterCountChanged: permitWaiterCountChanged
        )
        let quotaStop = MeasurementQuotaStop()
        let collected = try await withThrowingTaskGroup(
            of: (PageSpeedMeasurementTarget, PageSpeedFormFactorResult).self,
            returning: [(PageSpeedMeasurementTarget, PageSpeedFormFactorResult)].self
        ) { group in
            for target in targets {
                group.addTask {
                    let result = try await self.measureCell(target, permits: permits, quotaStop: quotaStop)
                    self.progress?(Self.progressLine(target: target, result: result))
                    return (target, result)
                }
            }
            var collected: [(PageSpeedMeasurementTarget, PageSpeedFormFactorResult)] = []
            for try await result in group {
                collected.append(result)
            }
            return collected
        }
        var results: [PageSpeedMeasurementTarget: PageSpeedFormFactorResult] = [:]
        for (target, result) in collected {
            results[target] = result
        }

        var ordered: [PageLabResult] = []
        for pageURL in uniquePages {
            let mobileTarget = PageSpeedMeasurementTarget(pageURL: pageURL, strategy: .mobile)
            let desktopTarget = PageSpeedMeasurementTarget(pageURL: pageURL, strategy: .desktop)
            guard let mobile = results[mobileTarget], let desktop = results[desktopTarget] else {
                throw MeasurementCoordinatorError.incompleteResults
            }
            ordered.append(PageLabResult(url: pageURL, mobile: mobile, desktop: desktop))
        }
        return PageSpeedMeasurementReport(
            results: ordered,
            quotaExhaustionDetail: await quotaStop.detail
        )
    }

    /// Measure one cell. Logical slots are counted separately from HTTP
    /// attempts: transient failures can be retried inside a slot, while a
    /// terminal failure or permanent invalid analysis still consumes that
    /// slot so the run remains bounded and its reduced coverage is explicit.
    private func measureCell(
        _ target: PageSpeedMeasurementTarget,
        permits: MeasurementPermitPool,
        quotaStop: MeasurementQuotaStop
    ) async throws -> PageSpeedFormFactorResult {
        var samples: [PageSpeedRunEvidence] = []
        var rejectedAttempts: [PageSpeedRejectedAttempt] = []
        var seenTimestamps = Set<String>()
        var settledSlots = 0
        var lastCacheableResponseEnd: Date?
        var stopped = false

        while settledSlots < configuration.targetSampleCount, !stopped {
            var duplicateAttempts = 0
            var transientAttempts = 0
            var slotSettled = false

            while !slotSettled {
                // The stop is a shared flag checked before each new attempt,
                // not a cancellation: work already in flight finishes and
                // everything already collected is kept.
                if await quotaStop.isClosed {
                    stopped = true
                    break
                }
                if let lastCacheableResponseEnd {
                    try await enforceCacheSpacing(since: lastCacheableResponseEnd, quotaStop: quotaStop)
                }
                try await permits.wait()
                // The flag is re-checked after the permit wait: a cell can
                // pass the loop-top check while the run is open, park in the
                // queue, and wake only after exhaustion closed the run —
                // the attempt must be the thing that never happens.
                if await quotaStop.isClosed {
                    await permits.signal()
                    stopped = true
                    break
                }
                let outcome: PageSpeedAttemptOutcome
                do {
                    outcome = try await operation(target)
                } catch {
                    await permits.signal()
                    throw error
                }
                let responseEndedAt = now()
                // Cancellation must never strand the permit: any throw
                // between acquisition and release is funneled through the
                // same release-and-rethrow path as an operation failure.
                do {
                    try Task.checkCancellation()
                } catch {
                    await permits.signal()
                    throw error
                }
                if outcome.cacheableLighthouseResponse {
                    lastCacheableResponseEnd = responseEndedAt
                }

                // The outcome is processed while the permit is still held,
                // and the permit releases only after any quota-exhaustion
                // decision closes the run: a cell parked in the queue then
                // always reads the final flag state when it wakes rather than
                // racing the outcome processing. Processing is microseconds;
                // backoff and cache spacing still happen permit-free.
                var pendingDelay: Duration?
                var tripDetail: String?
                switch outcome {
                case .sample(let evidence):
                    if seenTimestamps.contains(
                        VitalsISO8601.distinctnessKey(evidence.analysisTimestamp)
                    ) {
                        rejectedAttempts.append(PageSpeedRejectedAttempt(
                            kind: .duplicate,
                            analysisTimestamp: evidence.analysisTimestamp,
                            detail: "duplicate analysis timestamp"
                        ))
                        duplicateAttempts += 1
                        if duplicateAttempts >= configuration.maximumDuplicateAttemptsPerSlot {
                            settledSlots += 1
                            slotSettled = true
                        }
                    } else if let matchedTimestamp = PageSpeedEvidenceDistinctness.matchingSampleTimestamp(
                        for: evidence,
                        among: samples
                    ) {
                        rejectedAttempts.append(PageSpeedRejectedAttempt(
                            kind: .duplicate,
                            analysisTimestamp: evidence.analysisTimestamp,
                            detail: "same measurements as the analysis at \(matchedTimestamp)"
                        ))
                        duplicateAttempts += 1
                        if duplicateAttempts >= configuration.maximumDuplicateAttemptsPerSlot {
                            settledSlots += 1
                            slotSettled = true
                        }
                    } else {
                        seenTimestamps.insert(VitalsISO8601.distinctnessKey(evidence.analysisTimestamp))
                        samples.append(evidence)
                        settledSlots += 1
                        slotSettled = true
                    }

                case .rejected(let attempt, let classification, let retryAfter, _):
                    var effectiveAttempt = attempt
                    var isDuplicate = false
                    if let timestamp = attempt.analysisTimestamp {
                        if seenTimestamps.contains(VitalsISO8601.distinctnessKey(timestamp)) {
                            effectiveAttempt = PageSpeedRejectedAttempt(
                                kind: .duplicate,
                                analysisTimestamp: timestamp,
                                detail: "duplicate analysis timestamp"
                            )
                            isDuplicate = true
                        } else {
                            seenTimestamps.insert(VitalsISO8601.distinctnessKey(timestamp))
                        }
                    }

                    if isDuplicate {
                        rejectedAttempts.append(effectiveAttempt)
                        duplicateAttempts += 1
                        if duplicateAttempts >= configuration.maximumDuplicateAttemptsPerSlot {
                            settledSlots += 1
                            slotSettled = true
                        }
                    } else {
                        let retryAfterIsOverBudget = classification.isTransient
                            && !retryAfterIsWithinRunBudget(retryAfter)
                        let canRetry = classification.isTransient
                            && transientAttempts + 1 < configuration.maximumTransientAttemptsPerSlot
                            && retryAfterIsWithinRunBudget(retryAfter)
                        if canRetry {
                            rejectedAttempts.append(effectiveAttempt)
                            transientAttempts += 1
                            // Rate-limit retries pace on their own schedule:
                            // a one-minute quota window cannot clear inside
                            // the transport backoff's few seconds.
                            pendingDelay = classification == .rateLimited
                                ? rateLimitRetryDelay(
                                    retryIndex: transientAttempts - 1,
                                    retryAfter: retryAfter
                                )
                                : retryDelay(
                                    retryIndex: transientAttempts - 1,
                                    retryAfter: retryAfter
                                )
                        } else {
                            rejectedAttempts.append(effectiveAttempt)
                            settledSlots += 1
                            slotSettled = true
                            // Quota exhaustion stops the run, per API. An
                            // over-budget `Retry-After` is the server saying
                            // its wait outlasts anything this run can afford;
                            // a rate-limit failure that exhausted the long
                            // retry window means the limit did not clear. In
                            // either shape every further request is noise —
                            // but the cause is recorded honestly: only rate
                            // limiting is quota exhaustion; a beyond-budget
                            // wait on overload is its own phrase.
                            if classification == .rateLimited {
                                tripDetail = effectiveAttempt.detail.isEmpty
                                    ? "quota exhausted"
                                    : "quota exhausted: \(effectiveAttempt.detail)"
                            } else if retryAfterIsOverBudget {
                                tripDetail = effectiveAttempt.detail.isEmpty
                                    ? "server-requested retry beyond run budget"
                                    : "server-requested retry beyond run budget: \(effectiveAttempt.detail)"
                            }
                        }
                    }
                }
                if let tripDetail {
                    await quotaStop.close(detail: tripDetail)
                }
                await permits.signal()
                if let pendingDelay {
                    // The stop interrupts the wait: a cell whose sibling
                    // exhausted quota does not sleep out a backoff for a
                    // retry that will never fire. The loop-top check still
                    // owns the stop decision; this only reclaims latency.
                    _ = try await quotaStop.sleeping(pendingDelay, with: sleep)
                }
            }
        }

        let stopDetail = await quotaStop.detail
        let errorDetail: String?
        if !samples.isEmpty {
            errorDetail = nil
        } else if stopped, let stopDetail {
            // The stop, not the cell's own luck, ended the measurement —
            // the cause is the honest summary. Cells that never started
            // say so; cells cut short mid-retry carry the cause itself,
            // with their partial evidence still visible in rejectedAttempts.
            errorDetail = rejectedAttempts.isEmpty
                ? "not attempted — \(stopDetail)"
                : stopDetail
        } else {
            errorDetail = rejectedAttempts.last?.detail ?? "no valid PSI analyses"
        }
        // The composite, not the parts, carries the schema's concise cap:
        // a stop cause embedding a full-length vendor detail overflows the
        // artifact's detail cap once the cell-error lead-in joins it, and an
        // over-cap error fails artifact encoding — losing the run's evidence
        // with it. Capping here keeps the cause's prefix context intact.
        return PageSpeedFormFactorResult(
            targetSampleCount: configuration.targetSampleCount,
            samples: samples,
            rejectedAttempts: rejectedAttempts,
            error: errorDetail.map { VitalsTextValidation.conciseDetail($0) }
        )
    }

    /// Compose one plain operator-progress line for a terminal measurement
    /// cell. The detail is already concise artifact-safe text, and the line
    /// contains no credential-bearing request material.
    private static func progressLine(
        target: PageSpeedMeasurementTarget,
        result: PageSpeedFormFactorResult
    ) -> String {
        let strategy = target.strategy.rawValue.lowercased()
        let status: String
        if let error = result.error {
            status = "failed — \(error)"
        } else {
            var text = "\(result.sampling.sampleCount)/\(result.sampling.targetSampleCount) distinct analyses retained"
            if result.sampling.rejectedAttemptCount > 0 {
                let noun = result.sampling.rejectedAttemptCount == 1 ? "attempt" : "attempts"
                text += "; \(result.sampling.rejectedAttemptCount) rejected \(noun)"
            }
            status = text
        }
        return "PageSpeed measurement finished — \(target.pageURL) \(strategy): \(status)"
    }

    /// Enforce the same-cell spacing window from completion of the most
    /// recent cacheable Lighthouse response. Google's guidance does not say whether
    /// its response-cache lifetime is anchored at request start or response
    /// generation; completion is the conservative local anchor, and the
    /// permit pool lets other cells use this wait productively.
    private func enforceCacheSpacing(since start: Date, quotaStop: MeasurementQuotaStop) async throws {
        let elapsed = now().timeIntervalSince(start)
        let remaining = MeasurementTiming.seconds(configuration.cacheSpacing) - elapsed
        guard remaining > 0 else { return }
        _ = try await quotaStop.sleeping(MeasurementTiming.duration(seconds: remaining), with: sleep)
    }

    private func retryAfterIsWithinRunBudget(_ retryAfter: TimeInterval?) -> Bool {
        guard let retryAfter else { return true }
        return retryAfter <= MeasurementTiming.seconds(configuration.maximumRetryAfter)
    }

    /// Google-style truncated exponential backoff with multiplicative jitter.
    /// A server-supplied `Retry-After` raises the delay but is already capped
    /// by ``PageSpeedMeasurementConfiguration/maximumRetryAfter`` before a
    /// retry is attempted.
    private func retryDelay(retryIndex: Int, retryAfter: TimeInterval?) -> Duration {
        MeasurementTiming.retryDelay(
            retryIndex: retryIndex,
            retryAfter: retryAfter,
            initialBackoff: configuration.initialBackoff,
            maximumBackoff: configuration.maximumBackoff,
            jitterRatio: configuration.jitterRatio,
            jitter: jitter
        )
    }

    /// Rate-limit retries pace on a slower schedule: the defaults outlast
    /// the assumed one-minute quota window before a slot's retries count as
    /// exhausted, so brief throttling — including throttling caused by other
    /// consumers of the same key — never ends a run early.
    private func rateLimitRetryDelay(retryIndex: Int, retryAfter: TimeInterval?) -> Duration {
        MeasurementTiming.retryDelay(
            retryIndex: retryIndex,
            retryAfter: retryAfter,
            initialBackoff: configuration.rateLimitInitialBackoff,
            maximumBackoff: configuration.rateLimitMaximumBackoff,
            jitterRatio: configuration.jitterRatio,
            jitter: jitter
        )
    }
}
