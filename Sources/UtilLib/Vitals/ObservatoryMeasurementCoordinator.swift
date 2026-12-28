//
//  ObservatoryMeasurementCoordinator.swift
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

/// Execution policy for Cloudflare Observatory measurement.
///
/// Observatory runs browser tests server-side. The coordinator therefore
/// starts tests in one phase, lets the long PSI phase use the waiting time,
/// and collects terminal results afterward. The defaults implement the
/// contract's narrow trigger retry, five-to-fifteen-second collection
/// backoff, server-directed collection rate-limit waits, and five-minute
/// whole-collection deadline.
public struct ObservatoryMeasurementConfiguration: Sendable {
    /// Maximum trigger attempts per test, including the initial attempt.
    /// Only HTTP 429 responses may use the second attempt.
    public let maximumStartAttempts: Int
    /// Delay used when a 429 carries no usable `Retry-After`.
    public let startRetryBackoff: Duration
    /// Longest server-requested trigger delay the coordinator will wait.
    public let maximumStartRetryAfter: Duration
    /// First delay after a nonterminal collection response.
    public let initialCollectionPollInterval: Duration
    /// Upper bound for collection backoff before jitter.
    public let maximumCollectionPollInterval: Duration
    /// Deadline shared by every test in one collection phase.
    public let collectionTimeLimit: Duration
    /// Multiplicative jitter ratio applied around collection backoff.
    /// The default 0.2 means ±20%.
    public let jitterRatio: Double

    /// Creates a measurement configuration. Counts and delays are clamped
    /// to their minimum useful values rather than trapping programmer input.
    public init(
        maximumStartAttempts: Int = 2,
        startRetryBackoff: Duration = .seconds(5),
        maximumStartRetryAfter: Duration = .seconds(30),
        initialCollectionPollInterval: Duration = .seconds(5),
        maximumCollectionPollInterval: Duration = .seconds(15),
        collectionTimeLimit: Duration = .seconds(300),
        jitterRatio: Double = 0.2
    ) {
        self.maximumStartAttempts = max(1, maximumStartAttempts)
        self.startRetryBackoff = max(.zero, startRetryBackoff)
        self.maximumStartRetryAfter = max(.zero, maximumStartRetryAfter)
        self.initialCollectionPollInterval = max(.zero, initialCollectionPollInterval)
        self.maximumCollectionPollInterval = max(.zero, maximumCollectionPollInterval)
        self.collectionTimeLimit = max(.zero, collectionTimeLimit)
        self.jitterRatio = min(1, max(0, jitterRatio))
    }
}

/// Attribution for one Observatory browser test accepted by Cloudflare.
public struct ObservatoryStartedTest: Equatable, Sendable {
    /// The measured page URL.
    public let pageURL: String
    /// Cloudflare's test identifier used by the collection phase.
    public let testID: String

    /// Creates test attribution.
    public init(pageURL: String, testID: String) {
        self.pageURL = pageURL
        self.testID = testID
    }
}

/// The product of one Observatory trigger phase. Started tests, terminal
/// trigger failures, and starts deferred because Cloudflare refused
/// simultaneous-test capacity are separated so the caller can continue PSI
/// before retrying deferred starts.
public struct ObservatoryStartReport: Equatable, Sendable {
    /// Tests accepted by Cloudflare, in input page order.
    public let startedTests: [ObservatoryStartedTest]
    /// Terminal per-page trigger failures, in input page order.
    public let failedResults: [ObservatoryPageResult]
    /// Pages whose starts should be retried after the PSI phase, in input order.
    public let deferredPages: [String]

    /// Creates a trigger-phase report.
    public init(
        startedTests: [ObservatoryStartedTest],
        failedResults: [ObservatoryPageResult],
        deferredPages: [String]
    ) {
        self.startedTests = startedTests
        self.failedResults = failedResults
        self.deferredPages = deferredPages
    }
}

/// Coordinates Observatory trigger and collection policy without hiding
/// measurement decisions inside the one-shot ``ObservatoryService`` client.
///
/// The coordinator deliberately has two public phases. `start(pages:)`
/// triggers server-side tests before the long PageSpeed phase and returns
/// accepted test IDs plus failures/deferrals. `collect(_:)` runs after
/// PageSpeed, usually needing only one request per already-finished test.
/// A start failure is measurement evidence recorded in the per-page result;
/// it never aborts sibling pages. Cancellation remains cancellation.
public struct ObservatoryMeasurementCoordinator: Sendable {
    /// Starts one test. Injectable so tests stay deterministic and offline.
    public typealias StartOperation = @Sendable (String) async throws -> String
    /// Polls one started test once. Injectable so tests stay deterministic.
    public typealias CollectOperation = @Sendable (String, String) async throws -> ObservatoryTestResult
    /// Suspends for a duration; injectable so tests use a virtual clock.
    public typealias SleepOperation = @Sendable (Duration) async throws -> Void
    /// Returns the current wall-clock date; injectable so tests use a virtual clock.
    public typealias ClockOperation = @Sendable () -> Date
    /// Returns a uniform random value in `0...1`; injectable for deterministic backoff tests.
    public typealias JitterOperation = @Sendable () -> Double

    private let region: String
    private let configuration: ObservatoryMeasurementConfiguration
    private let startOperation: StartOperation
    private let collectOperation: CollectOperation
    private let sleep: SleepOperation
    private let now: ClockOperation
    private let jitter: JitterOperation

    /// Creates a coordinator. Production callers normally provide only
    /// credentials, zone, region, and optional session/configuration; the
    /// operation and time seams exist for deterministic unit tests.
    public init(
        zoneID: String,
        token: String,
        region: String = ObservatoryService.defaultRegion,
        session: URLSession = .shared,
        configuration: ObservatoryMeasurementConfiguration = ObservatoryMeasurementConfiguration(),
        startOperation: StartOperation? = nil,
        collectOperation: CollectOperation? = nil,
        sleep: SleepOperation? = nil,
        now: ClockOperation? = nil,
        jitter: JitterOperation? = nil
    ) {
        self.region = region
        self.configuration = configuration
        self.startOperation = startOperation ?? { pageURL in
            try await ObservatoryService.startTest(
                zoneID: zoneID, pageURL: pageURL, region: region, token: token, session: session
            )
        }
        self.collectOperation = collectOperation ?? { pageURL, testID in
            try await ObservatoryService.fetchTest(
                zoneID: zoneID, pageURL: pageURL, testID: testID, token: token, session: session
            )
        }
        self.sleep = sleep ?? { duration in
            try await Task.sleep(for: duration)
        }
        self.now = now ?? { Date() }
        self.jitter = jitter ?? { Double.random(in: 0...1) }
    }

    /// Trigger tests for every page. Input order is preserved in each
    /// report section even though starts run concurrently. Duplicate input
    /// URLs are started once.
    ///
    /// A simultaneous-capacity refusal is deferred when `deferSimultaneousRefusals`
    /// is true; the caller passes false for the post-PSI retry so a second
    /// refusal becomes terminal evidence. Generic HTTP 429s receive only the
    /// configuration's narrow `Retry-After` retry — network timeouts and
    /// other API failures do not retry.
    ///
    /// - Throws: `CancellationError` when cancelled. Invalid configured URLs
    ///   propagate because they are programmer/configuration defects.
    public func start(
        pages: [String],
        deferSimultaneousRefusals: Bool = true
    ) async throws -> ObservatoryStartReport {
        let uniquePages = pages.reduce(into: [String]()) { result, page in
            if !result.contains(page) { result.append(page) }
        }
        for page in uniquePages where !VitalsURLValidation.isValidHTTPURL(page) {
            throw ObservatoryError.invalidURL(VitalsURLValidation.redactingUserinfo(in: page))
        }

        let outcomes = try await withThrowingTaskGroup(
            of: (Int, StartOutcome).self,
            returning: [(Int, StartOutcome)].self
        ) { group in
            for (index, page) in uniquePages.enumerated() {
                group.addTask {
                    (index, try await self.startOne(
                        page: page,
                        deferSimultaneousRefusal: deferSimultaneousRefusals
                    ))
                }
            }
            var outcomes: [(Int, StartOutcome)] = []
            for try await outcome in group {
                outcomes.append(outcome)
            }
            return outcomes
        }

        var startedTests: [ObservatoryStartedTest] = []
        var failedResults: [ObservatoryPageResult] = []
        var deferredPages: [String] = []
        for (_, outcome) in outcomes.sorted(by: { $0.0 < $1.0 }) {
            switch outcome {
            case .started(let test): startedTests.append(test)
            case .failed(let result): failedResults.append(result)
            case .deferred(let page): deferredPages.append(page)
            }
        }
        return ObservatoryStartReport(
            startedTests: startedTests,
            failedResults: failedResults,
            deferredPages: deferredPages
        )
    }

    /// Collect started tests after the PageSpeed phase. Every test shares
    /// the same whole-step deadline; most server-side tests should already
    /// be terminal on the first request. Results preserve input order.
    ///
    /// - Throws: `CancellationError` when cancelled. Invalid test
    ///   attribution propagates because it is programmer/configuration
    ///   corruption rather than measurement evidence.
    public func collect(_ tests: [ObservatoryStartedTest]) async throws -> [ObservatoryPageResult] {
        guard !tests.isEmpty else { return [] }
        for test in tests {
            guard VitalsURLValidation.isValidHTTPURL(test.pageURL),
                  VitalsTextValidation.isValidRequiredCanonicalText(test.testID) else {
                throw ObservatoryError.invalidURL(VitalsURLValidation.redactingUserinfo(in: test.pageURL))
            }
        }

        let collectionStartedAt = now()
        let outcomes = try await withThrowingTaskGroup(
            of: (Int, ObservatoryPageResult).self,
            returning: [(Int, ObservatoryPageResult)].self
        ) { group in
            for (index, test) in tests.enumerated() {
                group.addTask {
                    (index, try await self.collectOne(test, collectionStartedAt: collectionStartedAt))
                }
            }
            var outcomes: [(Int, ObservatoryPageResult)] = []
            for try await outcome in group {
                outcomes.append(outcome)
            }
            return outcomes
        }
        return outcomes.sorted(by: { $0.0 < $1.0 }).map(\.1)
    }

    // MARK: Trigger phase

    private enum StartOutcome: Sendable {
        case started(ObservatoryStartedTest)
        case failed(ObservatoryPageResult)
        case deferred(String)
    }

    private func startOne(
        page: String,
        deferSimultaneousRefusal: Bool
    ) async throws -> StartOutcome {
        var attempt = 0
        while true {
            attempt += 1
            do {
                let testID = try await startOperation(page)
                guard VitalsTextValidation.isValidRequiredCanonicalText(testID) else {
                    return .failed(failureResult(
                        page: page,
                        testID: nil,
                        detail: "Observatory start failed: the API returned no usable test id"
                    ))
                }
                return .started(ObservatoryStartedTest(pageURL: page, testID: testID))
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                if deferSimultaneousRefusal, isSimultaneousTestRefusal(error) {
                    return .deferred(page)
                }
                if case ObservatoryError.rateLimited(let retryAfter, _) = error,
                   attempt < configuration.maximumStartAttempts,
                   retryAfterWithinLimit(retryAfter) {
                    let seconds = retryAfter ?? MeasurementTiming.seconds(configuration.startRetryBackoff)
                    try await sleep(MeasurementTiming.duration(seconds: seconds))
                    continue
                }
                return .failed(failureResult(
                    page: page,
                    testID: nil,
                    detail: conciseComposite("Observatory start failed", error: error)
                ))
            }
        }
    }

    private func retryAfterWithinLimit(_ retryAfter: TimeInterval?) -> Bool {
        guard let retryAfter else { return true }
        return retryAfter <= MeasurementTiming.seconds(configuration.maximumStartRetryAfter)
    }

    /// Cloudflare's simultaneous-test refusal shape is beta API evidence,
    /// not a documented stable code. HTTP 409 is treated as conflict; text
    /// matching catches the beta's explicit capacity messages without
    /// treating quota exhaustion as deferrable.
    private func isSimultaneousTestRefusal(_ error: Error) -> Bool {
        let detail: String
        switch error {
        case ObservatoryError.apiError(let status, let message):
            if status == 409 { return true }
            detail = message
        case ObservatoryError.rateLimited(_, let message):
            detail = message
        default:
            return false
        }
        let text = detail.lowercased()
        return text.contains("already running")
            || text.contains("another test")
            || text.contains("concurrent")
            || text.contains("simultaneous")
            || text.contains("in progress")
    }

    // MARK: Collection phase

    private func collectOne(
        _ test: ObservatoryStartedTest,
        collectionStartedAt: Date
    ) async throws -> ObservatoryPageResult {
        let timeLimit = MeasurementTiming.seconds(configuration.collectionTimeLimit)
        var retryIndex = 0
        var lastMobileState = "PENDING"
        var lastDesktopState = "PENDING"

        while true {
            let elapsed = now().timeIntervalSince(collectionStartedAt)
            if elapsed >= timeLimit {
                return collectionTimeoutResult(
                    test,
                    seconds: timeLimit,
                    mobileState: lastMobileState,
                    desktopState: lastDesktopState
                )
            }

            let result: ObservatoryTestResult
            do {
                result = try await collectOperation(test.pageURL, test.testID)
            } catch is CancellationError {
                throw CancellationError()
            } catch ObservatoryError.rateLimited(let retryAfter, let detail) {
                let remaining = timeLimit - now().timeIntervalSince(collectionStartedAt)
                let backoff = MeasurementTiming.retryDelay(
                    retryIndex: retryIndex,
                    retryAfter: retryAfter,
                    initialBackoff: configuration.initialCollectionPollInterval,
                    maximumBackoff: configuration.maximumCollectionPollInterval,
                    jitterRatio: configuration.jitterRatio,
                    jitter: jitter
                )
                retryIndex += 1
                let wait = MeasurementTiming.seconds(backoff)
                guard remaining > 0, wait < remaining else {
                    return failureResult(
                        page: test.pageURL,
                        testID: test.testID,
                        detail: VitalsTextValidation.conciseDetail(
                            "Observatory poll rate limited beyond the collection deadline: \(detail)"
                        )
                    )
                }
                try await sleep(MeasurementTiming.duration(seconds: wait))
                continue
            } catch {
                return failureResult(
                    page: test.pageURL,
                    testID: test.testID,
                    detail: conciseComposite("Observatory poll failed", error: error)
                )
            }

            lastMobileState = result.mobile.state
            lastDesktopState = result.desktop.state
            if result.isComplete {
                return measuredResult(test, result)
            }

            let remaining = timeLimit - now().timeIntervalSince(collectionStartedAt)
            if remaining <= 0 {
                return collectionTimeoutResult(
                    test,
                    seconds: timeLimit,
                    mobileState: lastMobileState,
                    desktopState: lastDesktopState
                )
            }
            let backoff = MeasurementTiming.retryDelay(
                retryIndex: retryIndex,
                retryAfter: nil,
                initialBackoff: configuration.initialCollectionPollInterval,
                maximumBackoff: configuration.maximumCollectionPollInterval,
                jitterRatio: configuration.jitterRatio,
                jitter: jitter
            )
            retryIndex += 1
            let wait = min(MeasurementTiming.seconds(backoff), remaining)
            try await sleep(MeasurementTiming.duration(seconds: wait))
        }
    }

    private func measuredResult(
        _ test: ObservatoryStartedTest,
        _ result: ObservatoryTestResult
    ) -> ObservatoryPageResult {
        ObservatoryPageResult(
            url: test.pageURL,
            testId: test.testID,
            region: result.region ?? region,
            error: nil,
            mobile: formFactorResult(result.mobile),
            desktop: formFactorResult(result.desktop)
        )
    }

    private func formFactorResult(_ report: ReportSnapshot) -> FormFactorResult {
        if let metrics = report.metrics {
            return .metrics(metrics, jsonReportUrl: report.jsonReportUrl)
        }
        let detail = report.error ?? "report ended \(report.state) without metrics"
        return .failure(
            VitalsTextValidation.conciseDetail(detail),
            jsonReportUrl: report.jsonReportUrl
        )
    }

    private func collectionTimeoutResult(
        _ test: ObservatoryStartedTest,
        seconds: TimeInterval,
        mobileState: String,
        desktopState: String
    ) -> ObservatoryPageResult {
        failureResult(
            page: test.pageURL,
            testID: test.testID,
            detail: "Observatory collection timed out after \(Int(seconds.rounded(.down))) s; "
                + "last-seen states mobile: \(mobileState), desktop: \(desktopState)"
        )
    }

    // MARK: Result composition

    private func failureResult(
        page: String,
        testID: String?,
        detail: String
    ) -> ObservatoryPageResult {
        let concise = VitalsTextValidation.conciseDetail(detail)
        let safeDetail = concise.isEmpty ? "Observatory measurement failed without detail" : concise
        return ObservatoryPageResult(
            url: page,
            testId: testID,
            region: region,
            error: safeDetail,
            mobile: .failure(safeDetail),
            desktop: .failure(safeDetail)
        )
    }

    /// Compose operator-facing error evidence, then cap the composite.
    /// Prefixing after capping would let the combined sentence overflow
    /// the artifact's 240-character detail bound.
    private func conciseComposite(_ prefix: String, error: Error) -> String {
        VitalsTextValidation.conciseDetail("\(prefix): \(error.localizedDescription)")
    }
}
