//
//  PageSpeedMeasurementCoordinatorQuotaTests.swift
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

/// `PageSpeedMeasurementCoordinator` quota-exhaustion stop semantics: the
/// first terminal rate-limit signal closes the run to new attempts while
/// in-flight work finishes and everything already collected is kept.
@Suite("Vitals — PageSpeed coordinator quota-exhaustion stop")
struct VitalsPageSpeedMeasurementCoordinatorQuotaTests {

    private let page = "https://21.dev/"

    /// The cells of a run as one flat ordered collection for
    /// ordering-independent assertions.
    private func cells(of report: PageSpeedMeasurementReport) -> [PageSpeedFormFactorResult] {
        report.results.flatMap { [$0.mobile, $0.desktop] }
    }

    @Test("an over-budget Retry-After stops the run with honest non-quota wording, and never-attempted cells say why")
    func overBudgetRetryAfterStopsRun() async throws {
        // Two pages × two form factors with one concurrency permit: the
        // first cell to run trips the stop, and the other three never send
        // a request. Assertions are ordering-independent on purpose. The
        // failure is service overload, not rate limiting — the stop is
        // correct but the cause must not be mislabeled quota exhaustion.
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 2,
            maximumConcurrentAttempts: 1
        ))
        for strategy in [PageSpeedService.Strategy.mobile, .desktop] {
            for url in [page, "https://docs.21.dev/"] {
                let target = PageSpeedMeasurementTarget(pageURL: url, strategy: strategy)
                harness.enqueue(target, [
                    psiFailure("HTTP 503: service unavailable", transient: true, retryAfter: 300)
                ])
            }
        }

        let report = try await harness.coordinator.measure(pages: [page, "https://docs.21.dev/"])
        let cells = cells(of: report)
        let stopCause = "server-requested retry beyond run budget: HTTP 503: service unavailable"

        #expect(harness.operations.totalCount == 1, "exactly one request may be sent after the stop is known")
        #expect(report.quotaExhaustionDetail == stopCause)
        let cutShort = cells.filter { $0.rejectedAttempts.count == 1 }
        #expect(cutShort.count == 1)
        #expect(
            cutShort.first?.error == stopCause,
            "a cell the stop cut short reports the stop cause, not its own last failure"
        )
        let unattempted = cells.filter { $0.rejectedAttempts.isEmpty }
        #expect(unattempted.count == 3)
        #expect(unattempted.allSatisfy {
            $0.error == "not attempted — \(stopCause)"
        })
        #expect(cells.allSatisfy { $0.sampling.sampleCount == 0 })
    }

    @Test("samples collected before the stop are kept at reduced coverage")
    func collectedSamplesSurviveTheStop() async throws {
        // The mobile cell is the deterministic actor: it always collects its
        // first sample before its own slot-2 failure trips the stop. The
        // desktop cell is left unstubbed — however its permanent failures
        // interleave, they cannot trip anything.
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 3,
            maximumConcurrentAttempts: 1
        ))
        let mobileTarget = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        harness.enqueue(mobileTarget, [
            psiSample("2026-12-10T12:00:00Z"),
            psiFailure("HTTP 429: quota exhausted", transient: true, rateLimited: true, retryAfter: 300),
        ])

        let report = try await harness.coordinator.measure(pages: [page])
        let mobile = report.results.first?.mobile

        #expect(mobile?.sampling.sampleCount == 1, "the in-progress cell keeps its collected sample")
        #expect(mobile?.error == nil, "a cell with retained samples is reduced coverage, not a failure")
        #expect(report.quotaExhaustionDetail == "quota exhausted: HTTP 429: quota exhausted")
    }

    @Test("rate-limit retries pace on the long schedule before exhaustion trips the stop")
    func rateLimitRetriesUseLongSchedule() async throws {
        // Mobile is the deterministic actor burning the retry budget;
        // desktop gets a single sample so it never sleeps and never trips —
        // the sleep sequence then belongs to the mobile cell alone however
        // the two cells interleave.
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 1,
            maximumConcurrentAttempts: 1,
            maximumTransientAttemptsPerSlot: 3
        ))
        let mobileTarget = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        let desktopTarget = PageSpeedMeasurementTarget(pageURL: page, strategy: .desktop)
        harness.enqueue(mobileTarget, [
            psiFailure("HTTP 429 first", transient: true, rateLimited: true),
            psiFailure("HTTP 429 second", transient: true, rateLimited: true),
            psiFailure("HTTP 429 third", transient: true, rateLimited: true),
        ])
        harness.enqueue(desktopTarget, [psiSample("2026-12-10T12:00:00Z")])

        let report = try await harness.coordinator.measure(pages: [page])
        let mobile = report.results.first?.mobile

        // jitter 0.5 is the exact midpoint, so the rate-limit schedule is
        // deterministic: 30s then 60s — a cumulative 90 seconds, provably
        // past the assumed one-minute quota window before exhaustion.
        #expect(harness.clock.sleeps == [30, 60])
        #expect(mobile?.rejectedAttempts.count == 3)
        #expect(report.quotaExhaustionDetail == "quota exhausted: HTTP 429 third")
    }

    @Test("non-rate-limit transient exhaustion never trips the stop")
    func plainTransientExhaustionDoesNotStopRun() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 1,
            maximumConcurrentAttempts: 1,
            maximumTransientAttemptsPerSlot: 3,
            initialBackoff: .seconds(1)
        ))
        for strategy in [PageSpeedService.Strategy.mobile, .desktop] {
            let target = PageSpeedMeasurementTarget(pageURL: page, strategy: strategy)
            harness.enqueue(target, [
                psiFailure("HTTP 503 first", transient: true),
                psiFailure("HTTP 503 second", transient: true),
                psiFailure("HTTP 503 third", transient: true),
            ])
        }

        let report = try await harness.coordinator.measure(pages: [page])

        // Both cells measure independently: service overload is not quota
        // exhaustion, so the run completes every attempt it planned.
        #expect(harness.operations.totalCount == 6)
        #expect(report.quotaExhaustionDetail == nil)
        // Cells interleave their backoff waits because no permit is held
        // while sleeping, so only the multiset of waits is deterministic.
        #expect(harness.clock.sleeps.sorted() == [1, 1, 2, 2], "both cells burn the short schedule independently")
    }

    @Test("an over-budget Retry-After on a permanent failure is irrelevant, not a stop signal")
    func permanentFailureWithOverBudgetRetryAfterDoesNotStopRun() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 1,
            maximumConcurrentAttempts: 1
        ))
        for strategy in [PageSpeedService.Strategy.mobile, .desktop] {
            let target = PageSpeedMeasurementTarget(pageURL: page, strategy: strategy)
            harness.enqueue(target, [
                psiFailure("HTTP 403: forbidden", transient: false, retryAfter: 300),
                psiSample("2026-12-10T12:00:00Z"),
            ])
        }

        let report = try await harness.coordinator.measure(pages: [page])

        // A permanent failure consumes its slot without retrying regardless
        // of what the header says; the sibling cell still measures normally.
        #expect(harness.operations.totalCount == 2)
        #expect(report.quotaExhaustionDetail == nil)
    }
}
