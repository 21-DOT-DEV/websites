//
//  BaselineCollectorTestSupport.swift
//  UtilLibTests
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Synchronization
import UtilLib

/// Shared harness for whole-run baseline orchestration tests. Every vendor
/// boundary is injected; the wrappers record phase ordering without making
/// timing depend on the process clock.

final class BaselineEventRecorder: Sendable {
    private let recordedEvents = Mutex<[String]>([])

    var events: [String] {
        recordedEvents.withLock { $0 }
    }

    func record(_ event: String) {
        recordedEvents.withLock { $0.append(event) }
    }
}

func baselineCruxRows(
    origins: [String],
    status: CruxOriginResult.Status = .insufficient,
    inpMs: Double? = nil,
    detail: String? = nil
) -> [CruxOriginResult] {
    origins.flatMap { origin in
        [CruxOriginResult.FormFactor.all, .phone, .desktop].map { formFactor in
            CruxOriginResult(
                origin: origin,
                formFactor: formFactor,
                status: status,
                p75: status == .available
                    ? CruxOriginResult.P75(lcpMs: 2_000, inpMs: inpMs, cls: 0.01)
                    : nil,
                detail: detail
            )
        }
    }
}

func baselinePageSpeedEvidence(
    timestamp: String,
    lcpMs: Double = 1_000,
    benchmarkIndex: Double? = 500
) -> PageSpeedRunEvidence {
    PageSpeedRunEvidence(
        analysisTimestamp: timestamp,
        lighthouseVersion: "12.0.0",
        finalDisplayedUrl: "https://21.dev/",
        userAgent: "baseline-test-agent",
        benchmarkIndex: benchmarkIndex,
        metrics: LabMetrics(
            lcpMs: lcpMs,
            cls: 0.01,
            tbtMs: 50,
            fcpMs: 700,
            speedIndexMs: 1_100,
            ttfbMs: 200,
            performanceScore: 90
        )
    )
}

func baselinePageSpeedCell(
    timestamp: String = "2026-12-10T12:00:00Z",
    targetSampleCount: Int = 5
) -> PageSpeedFormFactorResult {
    PageSpeedFormFactorResult(
        targetSampleCount: targetSampleCount,
        samples: [baselinePageSpeedEvidence(timestamp: timestamp)]
    )
}

func baselinePageSpeedResult(url: String) -> PageLabResult {
    PageLabResult(
        url: url,
        mobile: baselinePageSpeedCell(),
        desktop: baselinePageSpeedCell(timestamp: "2026-12-10T12:01:00Z")
    )
}

func baselineObservatoryResult(
    url: String,
    testId: String?,
    error: String? = nil
) -> ObservatoryPageResult {
    if let error {
        return ObservatoryPageResult(
            url: url,
            testId: testId,
            region: "test-region",
            error: error,
            mobile: .failure(error),
            desktop: .failure(error)
        )
    }
    let metrics = LabMetrics(
        lcpMs: 900,
        cls: 0.01,
        tbtMs: 40,
        fcpMs: 650,
        speedIndexMs: 1_000,
        ttfbMs: 180,
        performanceScore: 92
    )
    return ObservatoryPageResult(
        url: url,
        testId: testId,
        region: "test-region",
        error: nil,
        mobile: .metrics(metrics),
        desktop: .metrics(metrics)
    )
}

final class BaselineOperationsStub: Sendable {
    private struct State {
        var availabilityImpl: BaselineCollector.AvailabilityOperation = {
            ObservatoryAvailability(plan: "pro", remainingTests: 100, regions: ["test-region"])
        }
        var cruxImpl: BaselineCollector.CruxOperation = { origins in
            CruxMeasurementReport(
                results: baselineCruxRows(origins: origins),
                quotaExhaustionDetail: nil
            )
        }
        var edgeImpl: BaselineCollector.EdgeOperation = { hosts in
            hosts.map {
                EdgeTtfbResult(
                    host: $0,
                    status: .unavailable,
                    detail: "edge analytics unavailable on this plan"
                )
            }
        }
        var pageSpeedImpl: BaselineCollector.PageSpeedOperation = { pages in
            PageSpeedMeasurementReport(
                results: pages.map(baselinePageSpeedResult),
                quotaExhaustionDetail: nil
            )
        }
        var startObservatoryImpl: BaselineCollector.ObservatoryStartOperation = { pages, deferredMode in
            ObservatoryStartReport(
                startedTests: pages.enumerated().map { index, page in
                    ObservatoryStartedTest(
                        pageURL: page,
                        testID: "\(deferredMode ? "initial" : "retry")-\(index)"
                    )
                },
                failedResults: [],
                deferredPages: []
            )
        }
        var collectObservatoryImpl: BaselineCollector.ObservatoryCollectOperation = { tests in
            tests.map { baselineObservatoryResult(url: $0.pageURL, testId: $0.testID) }
        }
    }

    private let state = Mutex(State())

    var availabilityImpl: BaselineCollector.AvailabilityOperation {
        get { state.withLock { $0.availabilityImpl } }
        set { state.withLock { $0.availabilityImpl = newValue } }
    }

    var cruxImpl: BaselineCollector.CruxOperation {
        get { state.withLock { $0.cruxImpl } }
        set { state.withLock { $0.cruxImpl = newValue } }
    }

    var edgeImpl: BaselineCollector.EdgeOperation {
        get { state.withLock { $0.edgeImpl } }
        set { state.withLock { $0.edgeImpl = newValue } }
    }

    var pageSpeedImpl: BaselineCollector.PageSpeedOperation {
        get { state.withLock { $0.pageSpeedImpl } }
        set { state.withLock { $0.pageSpeedImpl = newValue } }
    }

    var startObservatoryImpl: BaselineCollector.ObservatoryStartOperation {
        get { state.withLock { $0.startObservatoryImpl } }
        set { state.withLock { $0.startObservatoryImpl = newValue } }
    }

    var collectObservatoryImpl: BaselineCollector.ObservatoryCollectOperation {
        get { state.withLock { $0.collectObservatoryImpl } }
        set { state.withLock { $0.collectObservatoryImpl = newValue } }
    }

    func makeOperations(recorder: BaselineEventRecorder) -> BaselineCollector.Operations {
        BaselineCollector.Operations(
            availability: {
                recorder.record("availability-start")
                do {
                    let value = try await self.availabilityImpl()
                    recorder.record("availability-finish")
                    return value
                } catch {
                    recorder.record("availability-finish")
                    throw error
                }
            },
            crux: { origins in
                recorder.record("crux-start")
                let value = try await self.cruxImpl(origins)
                recorder.record("crux-finish")
                return value
            },
            edge: { hosts in
                recorder.record("edge-start")
                let value = try await self.edgeImpl(hosts)
                recorder.record("edge-finish")
                return value
            },
            pageSpeed: { pages in
                recorder.record("pagespeed-start")
                let value = try await self.pageSpeedImpl(pages)
                recorder.record("pagespeed-finish")
                return value
            },
            startObservatory: { pages, deferRefusals in
                recorder.record(deferRefusals ? "observatory-start" : "observatory-retry")
                return try await self.startObservatoryImpl(pages, deferRefusals)
            },
            collectObservatory: { tests in
                recorder.record("observatory-collect")
                return try await self.collectObservatoryImpl(tests)
            }
        )
    }
}

struct BaselineCollectorHarness {
    let clock: VirtualClock
    let recorder: BaselineEventRecorder
    let stub: BaselineOperationsStub
    let collector: BaselineCollector

    init(
        configuration: BaselineCollectionConfiguration = BaselineCollectionConfiguration(),
        configure: (BaselineOperationsStub) -> Void = { _ in }
    ) {
        let clock = VirtualClock()
        let recorder = BaselineEventRecorder()
        let stub = BaselineOperationsStub()
        configure(stub)
        self.clock = clock
        self.recorder = recorder
        self.stub = stub
        self.collector = BaselineCollector(
            zoneID: "zone-id",
            cloudflareToken: "cloudflare-token",
            googleAPIKey: "google-key",
            region: "test-region",
            configuration: configuration,
            operations: stub.makeOperations(recorder: recorder),
            sleep: { duration in clock.advance(duration) },
            now: { clock.now }
        )
    }

    var scope: BaselineScope {
        get throws {
            try BaselineScope.explicit(urls: ["https://21.dev/", "https://docs.21.dev/"])
        }
    }
}
