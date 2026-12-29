//
//  BaselineCollectorTests.swift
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

/// `BaselineCollector` whole-run policy — availability preflight, vendor
/// phase ordering, deferred Observatory starts, row ordering, status and
/// evidence-derived gap derivation. All vendor operations are injected.
@Suite("Vitals — BaselineCollector")
struct VitalsBaselineCollectorTests {

    @Test("field probes finish before lab traffic and deferred Observatory starts wait for PSI")
    func measurementPhasesAreOrdered() async throws {
        let harness = BaselineCollectorHarness { stub in
            stub.startObservatoryImpl = { pages, deferRefusals in
                if deferRefusals {
                    return ObservatoryStartReport(
                        startedTests: [ObservatoryStartedTest(pageURL: pages[0], testID: "initial-root")],
                        failedResults: [],
                        deferredPages: [pages[1]]
                    )
                }
                return ObservatoryStartReport(
                    startedTests: [ObservatoryStartedTest(pageURL: pages[0], testID: "retry-docs")],
                    failedResults: [],
                    deferredPages: []
                )
            }
            stub.collectObservatoryImpl = { tests in
                tests.reversed().map {
                    baselineObservatoryResult(url: $0.pageURL, testId: $0.testID)
                }
            }
        }
        let progress = BaselineEventRecorder()

        let report = try await harness.collector.collect(
            scope: harness.scope,
            stopOnCertainObservatoryInsufficiency: true,
            progress: { progress.record($0) }
        )

        let events = harness.recorder.events
        func index(of event: String) throws -> Int {
            try #require(events.firstIndex(of: event))
        }
        #expect(try index(of: "crux-finish") < index(of: "observatory-start"))
        #expect(try index(of: "edge-finish") < index(of: "observatory-start"))
        #expect(try index(of: "observatory-start") < index(of: "pagespeed-start"))
        #expect(try index(of: "pagespeed-finish") < index(of: "observatory-retry"))
        #expect(try index(of: "observatory-retry") < index(of: "observatory-collect"))
        func progressIndex(of event: String) throws -> Int {
            try #require(progress.events.firstIndex(of: event))
        }
        #expect(progress.events.count == 19)
        for line in [
            "CrUX measurement finished — https://21.dev all: insufficient",
            "CrUX measurement finished — https://21.dev phone: insufficient",
            "CrUX measurement finished — https://21.dev desktop: insufficient",
            "CrUX measurement finished — https://docs.21.dev all: insufficient",
            "CrUX measurement finished — https://docs.21.dev phone: insufficient",
            "CrUX measurement finished — https://docs.21.dev desktop: insufficient",
            "edge TTFB measurement finished — 21.dev: unavailable — edge analytics unavailable on this plan",
            "edge TTFB measurement finished — docs.21.dev: unavailable — edge analytics unavailable on this plan",
            "Observatory test start finished — https://21.dev/: test initial-root accepted",
            "Observatory test start finished — https://docs.21.dev/: start deferred for simultaneous-test capacity",
            "Observatory test start finished — https://docs.21.dev/: test retry-docs accepted",
            "Observatory measurement finished — https://docs.21.dev/: test retry-docs measured",
            "Observatory measurement finished — https://21.dev/: test initial-root measured",
        ] {
            #expect(progress.events.contains(line), "missing progress line: \(line)")
        }
        #expect(try progressIndex(of: "CrUX measurement phase finished") < progressIndex(of: "Observatory start phase finished"))
        #expect(try progressIndex(of: "edge TTFB measurement phase finished") < progressIndex(of: "Observatory start phase finished"))
        #expect(try progressIndex(of: "Observatory start phase finished") < progressIndex(of: "PageSpeed measurement phase finished"))
        #expect(try progressIndex(of: "PageSpeed measurement phase finished") < progressIndex(of: "Observatory deferred start phase finished"))
        #expect(try progressIndex(of: "Observatory deferred start phase finished") < progressIndex(of: "Observatory collection phase finished"))

        let baseline = report.baseline
        #expect(baseline.status == .complete)
        #expect(baseline.generatedAt == harness.clock.now)
        #expect(baseline.origins == ["https://21.dev", "https://docs.21.dev"])
        #expect(baseline.pageSet == ["https://21.dev/", "https://docs.21.dev/"])
        #expect(baseline.lab.observatory.map(\.url) == ["https://21.dev/", "https://docs.21.dev/"])
        #expect(baseline.lab.observatory.map(\.testId) == ["initial-root", "retry-docs"])
        #expect(baseline.lab.pagespeed.map(\.url) == baseline.pageSet)
        #expect(baseline.fieldData.edgeTtfb.map(\.host) == ["21.dev", "docs.21.dev"])

        let encoded = try VitalsJSON.encoder.encode(baseline)
        #expect(try VitalsJSON.decoder.decode(VitalsBaseline.self, from: encoded) == baseline)
    }

    @Test("certain Observatory quota insufficiency stops before any measurement consumes quota")
    func quotaInsufficiencyStopsDefaultRun() async throws {
        let harness = BaselineCollectorHarness { stub in
            stub.availabilityImpl = {
                ObservatoryAvailability(plan: "pro", remainingTests: 1, regions: ["test-region"])
            }
        }

        await #expect(throws: BaselineCollectionError.self) {
            _ = try await harness.collector.collect(
                scope: harness.scope,
                stopOnCertainObservatoryInsufficiency: true
            )
        }
        #expect(harness.recorder.events == ["availability-start", "availability-finish"])
    }

    @Test("an explicit-output run records certain quota insufficiency and preserves other evidence")
    func quotaInsufficiencyContinuesForExplicitOutput() async throws {
        let harness = BaselineCollectorHarness { stub in
            stub.availabilityImpl = {
                ObservatoryAvailability(plan: "pro", remainingTests: 1, regions: ["test-region"])
            }
        }

        let progress = BaselineEventRecorder()
        let report = try await harness.collector.collect(
            scope: harness.scope,
            stopOnCertainObservatoryInsufficiency: false,
            progress: { progress.record($0) },
            operatorNotice: { harness.recorder.record("notice: \($0)") }
        )
        let events = harness.recorder.events
        let noticeIndex = try #require(events.firstIndex { $0.hasPrefix("notice: remaining Observatory capacity") })
        let cruxIndex = try #require(events.firstIndex(of: "crux-start"))
        #expect(noticeIndex < cruxIndex)
        #expect(!events.contains("observatory-start"))
        #expect(!events.contains("observatory-retry"))
        #expect(!events.contains("observatory-collect"))
        #expect(events.contains("pagespeed-start"))
        #expect(report.operatorNotices.contains {
            $0.contains("remaining Observatory capacity covers only 1 of 2 requested pages")
                && $0.contains("continuing because --out-dir was explicit")
        })
        #expect(report.baseline.notes.contains {
            $0.hasPrefix("Observatory: remaining Observatory capacity covers only 1 of 2 requested pages")
                && $0.contains("measurement continued without Observatory tests")
        })
        let expectedError = "Observatory test was not triggered — "
            + "remaining Observatory capacity covers only 1 of 2 requested pages"
        #expect(progress.events.contains(
            "Observatory measurement skipped — https://21.dev/: \(expectedError)"
        ))
        #expect(progress.events.contains(
            "Observatory measurement skipped — https://docs.21.dev/: \(expectedError)"
        ))
        #expect(report.baseline.lab.observatory.count == report.baseline.pageSet.count)
        #expect(report.baseline.lab.observatory.allSatisfy {
            $0.testId == nil && $0.error == expectedError
                && $0.mobile.error == expectedError && $0.desktop.error == expectedError
        })
        #expect(report.baseline.status == .partial)
        let encoded = try VitalsJSON.encoder.encode(report.baseline)
        #expect(try VitalsJSON.decoder.decode(VitalsBaseline.self, from: encoded) == report.baseline)
    }

    @Test("a region absent from the plan allowlist is certain Observatory insufficiency and names the allowed regions")
    func disallowedRegionStopsDefaultRun() async throws {
        let harness = BaselineCollectorHarness { stub in
            stub.availabilityImpl = {
                ObservatoryAvailability(plan: "pro", remainingTests: 100, regions: ["us-central1", "europe-west1"])
            }
        }

        await #expect(
            throws: BaselineCollectionError.observatoryInsufficient(
                "region test-region is not in the zone's allowed Observatory regions [us-central1, europe-west1]"
            )
        ) {
            _ = try await harness.collector.collect(
                scope: harness.scope,
                stopOnCertainObservatoryInsufficiency: true
            )
        }
        #expect(harness.recorder.events == ["availability-start", "availability-finish"])
    }

    @Test("a narrowed scope warns before measurement and is recorded in artifact notes")
    func narrowedScopeWarnsBeforeMeasurement() async throws {
        let harness = BaselineCollectorHarness()
        let report = try await harness.collector.collect(
            scope: harness.scope,
            stopOnCertainObservatoryInsufficiency: true,
            operatorNotice: { harness.recorder.record("notice: \($0)") }
        )

        let expected = "scope selection is narrowed to an explicit --url replacement list; "
            + "this run does not update the authoritative baseline"
        #expect(report.operatorNotices.contains(expected))
        #expect(report.baseline.notes.contains("Scope: \(expected)"))
        let noticeIndex = try #require(harness.recorder.events.firstIndex(of: "notice: \(expected)"))
        let measurementIndex = try #require(harness.recorder.events.firstIndex(of: "crux-start"))
        #expect(noticeIndex < measurementIndex)
    }

    @Test("an unanswered availability endpoint retries one transient failure, then an explicit-output run continues with a note")
    func transientAvailabilityFailureRetriesThenContinuesForExplicitOutput() async throws {
        let harness = BaselineCollectorHarness(
            configuration: BaselineCollectionConfiguration(
                availabilityAttempts: 2,
                availabilityRetryDelay: .seconds(2)
            )
        ) { stub in
            stub.availabilityImpl = { throw URLError(.timedOut) }
        }

        let report = try await harness.collector.collect(
            scope: harness.scope,
            stopOnCertainObservatoryInsufficiency: false
        )
        #expect(harness.clock.sleeps == [2])
        #expect(harness.recorder.events.filter { $0 == "availability-start" }.count == 2)
        #expect(harness.recorder.events.contains("crux-start"))
        #expect(harness.recorder.events.contains("pagespeed-start"))
        #expect(!harness.recorder.events.contains("observatory-start"))
        #expect(!harness.recorder.events.contains("observatory-retry"))
        #expect(!harness.recorder.events.contains("observatory-collect"))
        #expect(report.operatorNotices.contains {
            $0.contains("Observatory sufficiency could not be proved")
                && $0.contains("continuing because --out-dir was explicit")
        })
        #expect(report.baseline.notes.contains {
            $0.hasPrefix("Observatory: sufficiency unknown — the availability request did not answer")
        })
        #expect(report.baseline.lab.observatory.count == report.baseline.pageSet.count)
        #expect(report.baseline.lab.observatory.allSatisfy {
            $0.testId == nil
                && $0.error?.hasPrefix("Observatory test was not triggered — the availability request did not answer") == true
                && $0.mobile.error == $0.error && $0.desktop.error == $0.error
        })
        #expect(report.baseline.status == .partial)
    }

    @Test("an unanswered availability endpoint stops a default-output run before measurement")
    func unknownAvailabilityStopsDefaultRun() async throws {
        let harness = BaselineCollectorHarness { stub in
            stub.availabilityImpl = { throw URLError(.timedOut) }
        }

        await #expect(throws: BaselineCollectionError.self) {
            _ = try await harness.collector.collect(
                scope: harness.scope,
                stopOnCertainObservatoryInsufficiency: true
            )
        }
        #expect(!harness.recorder.events.contains("crux-start"))
        #expect(!harness.recorder.events.contains("edge-start"))
        #expect(!harness.recorder.events.contains("observatory-start"))
        #expect(!harness.recorder.events.contains("pagespeed-start"))
    }

    @Test("unreported quota or regions produce a sufficiency warning without stopping measurement")
    func unreportedAvailabilityFieldsWarnAndContinue() async throws {
        let harness = BaselineCollectorHarness { stub in
            stub.availabilityImpl = { ObservatoryAvailability(plan: "pro") }
        }

        let report = try await harness.collector.collect(
            scope: harness.scope,
            stopOnCertainObservatoryInsufficiency: true
        )
        #expect(harness.recorder.events.contains("crux-start"))
        #expect(harness.recorder.events.contains("observatory-start"))
        #expect(harness.recorder.events.contains("pagespeed-start"))
        #expect(report.operatorNotices.contains {
            $0.contains("remaining test capacity was not reported")
                && $0.contains("allowed regions were not reported")
                && $0.contains("measurement continues without that proof")
        })
        #expect(report.baseline.notes.contains {
            $0.hasPrefix("Observatory: sufficiency unknown — remaining test capacity was not reported")
        })
    }

    @Test("a credential-shaped availability failure does not retry")
    func permanentAvailabilityFailureDoesNotRetry() async throws {
        let harness = BaselineCollectorHarness { stub in
            stub.availabilityImpl = { throw ObservatoryError.apiError(401, "invalid token") }
        }

        let report = try await harness.collector.collect(
            scope: harness.scope,
            stopOnCertainObservatoryInsufficiency: false
        )
        #expect(harness.clock.sleeps.isEmpty)
        #expect(harness.recorder.events.filter { $0 == "availability-start" }.count == 1)
        #expect(!harness.recorder.events.contains("observatory-start"))
        #expect(!harness.recorder.events.contains("observatory-collect"))
        #expect(report.baseline.lab.observatory.allSatisfy { $0.testId == nil && $0.error != nil })
    }

    @Test("all-insufficient CrUX evidence derives both real-user gaps")
    func allInsufficientCruxDerivesGaps() async throws {
        let harness = BaselineCollectorHarness()
        let report = try await harness.collector.collect(
            scope: harness.scope,
            stopOnCertainObservatoryInsufficiency: true
        )
        #expect(report.baseline.gaps == ["crux", "edge-ttfb", "gsc-cwv", "inp-field"])
        #expect(report.baseline.notes.allSatisfy { !$0.contains("eligibility unknown") })
    }

    @Test("a host with usable edge evidence suppresses the edge-ttfb gap")
    func availableEdgeSuppressesGap() async throws {
        let harness = BaselineCollectorHarness { stub in
            stub.edgeImpl = { hosts in
                hosts.enumerated().map { index, host in
                    EdgeTtfbResult(
                        host: host,
                        sampleCount: index == 0 ? 1_000 : nil,
                        status: index == 0 ? .available : .unavailable,
                        p50Ms: index == 0 ? 120 : nil,
                        detail: index == 0 ? nil : "edge analytics unavailable on this plan"
                    )
                }
            }
        }
        let report = try await harness.collector.collect(
            scope: harness.scope,
            stopOnCertainObservatoryInsufficiency: true
        )
        #expect(!report.baseline.gaps.contains("edge-ttfb"))
    }

    @Test("usable CrUX data with INP clears both real-user gaps")
    func availableCruxWithINPClearsGaps() async throws {
        let harness = BaselineCollectorHarness { stub in
            stub.cruxImpl = { origins in
                CruxMeasurementReport(
                    results: baselineCruxRows(origins: origins, status: .available, inpMs: 180),
                    quotaExhaustionDetail: nil
                )
            }
        }
        let report = try await harness.collector.collect(
            scope: harness.scope,
            stopOnCertainObservatoryInsufficiency: true
        )
        #expect(report.baseline.gaps == ["edge-ttfb", "gsc-cwv"])
    }

    @Test("usable CrUX data without INP keeps only the field-INP gap")
    func availableCruxWithoutINPKeepsINPGap() async throws {
        let harness = BaselineCollectorHarness { stub in
            stub.cruxImpl = { origins in
                CruxMeasurementReport(
                    results: baselineCruxRows(origins: origins, status: .available),
                    quotaExhaustionDetail: nil
                )
            }
        }
        let report = try await harness.collector.collect(
            scope: harness.scope,
            stopOnCertainObservatoryInsufficiency: true
        )
        #expect(report.baseline.gaps == ["edge-ttfb", "gsc-cwv", "inp-field"])
    }

    @Test("mixed-origin CrUX availability names the origin without usable data")
    func mixedCruxAvailabilityAddsOriginNote() async throws {
        let harness = BaselineCollectorHarness { stub in
            stub.cruxImpl = { origins in
                CruxMeasurementReport(
                    results: baselineCruxRows(
                        origins: [origins[0]],
                        status: .available,
                        inpMs: 160
                    ) + baselineCruxRows(origins: [origins[1]]),
                    quotaExhaustionDetail: nil
                )
            }
        }
        let report = try await harness.collector.collect(
            scope: harness.scope,
            stopOnCertainObservatoryInsufficiency: true
        )
        #expect(report.baseline.gaps == ["edge-ttfb", "gsc-cwv"])
        #expect(report.baseline.notes.contains("CrUX: no usable data for https://docs.21.dev"))
    }

    @Test("mixed-origin CrUX errors name the origin whose availability is unknown")
    func mixedCruxErrorsAddOriginNote() async throws {
        let harness = BaselineCollectorHarness { stub in
            stub.cruxImpl = { origins in
                var rows = baselineCruxRows(
                    origins: [origins[0]],
                    status: .available,
                    inpMs: 160
                )
                rows.append(CruxOriginResult(
                    origin: origins[1],
                    formFactor: .all,
                    status: .error,
                    detail: "CrUX HTTP 500"
                ))
                rows.append(CruxOriginResult(
                    origin: origins[1],
                    formFactor: .phone,
                    status: .insufficient
                ))
                return CruxMeasurementReport(results: rows, quotaExhaustionDetail: nil)
            }
        }
        let report = try await harness.collector.collect(
            scope: harness.scope,
            stopOnCertainObservatoryInsufficiency: true
        )
        #expect(report.baseline.notes.contains(
            "CrUX: no usable data for https://docs.21.dev; availability unknown because populations errored or were missing"
        ))
    }

    @Test("CrUX errors make eligibility unknown instead of proving either gap")
    func cruxErrorsKeepGapsUnknown() async throws {
        let harness = BaselineCollectorHarness { stub in
            stub.cruxImpl = { origins in
                var rows = baselineCruxRows(origins: origins, status: .available)
                rows[5] = CruxOriginResult(
                    origin: origins[1],
                    formFactor: .desktop,
                    status: .error,
                    detail: "CrUX HTTP 500"
                )
                return CruxMeasurementReport(results: rows, quotaExhaustionDetail: nil)
            }
        }
        let report = try await harness.collector.collect(
            scope: harness.scope,
            stopOnCertainObservatoryInsufficiency: true
        )
        #expect(report.baseline.status == .partial)
        #expect(report.baseline.gaps == ["edge-ttfb", "gsc-cwv"])
        #expect(report.baseline.notes.contains {
            $0.hasPrefix("CrUX: eligibility unknown because 1 queried population errored")
        })
        #expect(report.baseline.notes.contains {
            $0.hasPrefix("CrUX: INP availability unknown")
        })
    }

    @Test("quota-exhaustion causes are copied once into source-labelled artifact notes")
    func quotaDetailsBecomeNotes() async throws {
        let harness = BaselineCollectorHarness { stub in
            stub.cruxImpl = { origins in
                CruxMeasurementReport(
                    results: baselineCruxRows(origins: origins),
                    quotaExhaustionDetail: "quota exhausted after HTTP 429"
                )
            }
            stub.pageSpeedImpl = { pages in
                PageSpeedMeasurementReport(
                    results: pages.map(baselinePageSpeedResult),
                    quotaExhaustionDetail: "RESOURCE_EXHAUSTED: daily quota"
                )
            }
        }
        let report = try await harness.collector.collect(
            scope: harness.scope,
            stopOnCertainObservatoryInsufficiency: true
        )
        #expect(report.baseline.notes.contains("CrUX: quota exhausted after HTTP 429"))
        #expect(report.baseline.notes.contains("PageSpeed: RESOURCE_EXHAUSTED: daily quota"))
        #expect(report.operatorNotices.contains("CrUX: quota exhausted after HTTP 429"))
        #expect(report.operatorNotices.contains("PageSpeed: RESOURCE_EXHAUSTED: daily quota"))
    }

    @Test("hard Observatory failures remain page evidence and make the artifact partial")
    func observatoryFailureMakesPartialArtifact() async throws {
        let harness = BaselineCollectorHarness { stub in
            stub.startObservatoryImpl = { pages, _ in
                ObservatoryStartReport(
                    startedTests: [ObservatoryStartedTest(pageURL: pages[0], testID: "accepted-root")],
                    failedResults: [baselineObservatoryResult(
                        url: pages[1],
                        testId: nil,
                        error: "start failed: Cloudflare HTTP 500"
                    )],
                    deferredPages: []
                )
            }
        }
        let report = try await harness.collector.collect(
            scope: harness.scope,
            stopOnCertainObservatoryInsufficiency: true
        )
        #expect(report.baseline.status == .partial)
        let docsRow = try #require(report.baseline.lab.observatory.first { $0.url == "https://docs.21.dev/" })
        #expect(docsRow.error == "start failed: Cloudflare HTTP 500")
        let encoded = try VitalsJSON.encoder.encode(report.baseline)
        #expect(try VitalsJSON.decoder.decode(VitalsBaseline.self, from: encoded) == report.baseline)
    }

    @Test("reduced PSI coverage alone does not turn measured evidence into a hard failure")
    func reducedCoverageCanStillBeComplete() async throws {
        let harness = BaselineCollectorHarness()
        let report = try await harness.collector.collect(
            scope: harness.scope,
            stopOnCertainObservatoryInsufficiency: true
        )
        #expect(report.baseline.status == .complete)
        #expect(report.baseline.lab.pagespeed.allSatisfy {
            $0.mobile.sampling.sampleCount == 1 && $0.mobile.sampling.targetSampleCount == 5
        })
    }

    @Test("a missing edge row is visible as incomplete coverage rather than dropped silently")
    func missingEdgeRowMakesPartialArtifact() async throws {
        let harness = BaselineCollectorHarness { stub in
            stub.edgeImpl = { hosts in
                [EdgeTtfbResult(
                    host: hosts[0],
                    status: .unavailable,
                    detail: "edge analytics unavailable on this plan"
                )]
            }
        }
        let report = try await harness.collector.collect(
            scope: harness.scope,
            stopOnCertainObservatoryInsufficiency: true
        )
        #expect(report.baseline.status == .partial)
        #expect(report.baseline.fieldData.edgeTtfb.count == 1)
    }

    @Test("scope fallback notices are printed for operators and preserved as artifact notes")
    func scopeNoticesArePreserved() async throws {
        let harness = BaselineCollectorHarness()
        let scope = try BaselineScope.discovery(
            sites: [.dev21],
            maxPages: 1,
            sitemapXML: [:],
            requireUsableSitemaps: false
        )
        let report = try await harness.collector.collect(
            scope: scope,
            stopOnCertainObservatoryInsufficiency: true,
            operatorNotice: { harness.recorder.record("notice: \($0)") }
        )
        #expect(harness.recorder.events.first?.hasPrefix("notice: sitemap for 21-dev") == true)
        #expect(report.operatorNotices.contains { $0.contains("measuring the origin root alone") })
        #expect(report.baseline.notes.contains {
            $0.hasPrefix("Scope: sitemap for 21-dev is missing") && $0.contains("origin root alone")
        })
    }

    @Test("cancellation during availability preflight propagates without becoming measurement evidence")
    func availabilityCancellationPropagates() async throws {
        let harness = BaselineCollectorHarness { stub in
            stub.availabilityImpl = { throw CancellationError() }
        }
        await #expect(throws: CancellationError.self) {
            _ = try await harness.collector.collect(
                scope: harness.scope,
                stopOnCertainObservatoryInsufficiency: true
            )
        }
        #expect(!harness.recorder.events.contains("crux-start"))
    }
}
