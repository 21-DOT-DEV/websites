//
//  BaselineReportWriterTestSupport.swift
//  UtilLibTests
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import UtilLib

// Shared baselines for the writer suites: the render tests assert exact
// output against the mixed population, and the splice tests reuse the small
// measured shape for regeneration. Both are `.partial` — completeness makes
// a coverage claim these deliberately thin fixtures do not satisfy.

enum BaselineReportWriterFixtures {
    /// A minimal measured baseline — one PSI page whose mobile cell holds
    /// two samples and whose desktop cell failed — small enough for exact
    /// table-row assertions.
    static func measuredBaseline() -> VitalsBaseline {
        let mobileSamples = [
            PageSpeedRunEvidence(
                analysisTimestamp: "2026-12-10T12:00:00Z",
                metrics: LabMetrics(lcpMs: 1700, cls: 0.01, tbtMs: 100, fcpMs: 800, speedIndexMs: 1300, ttfbMs: 300, performanceScore: 84)
            ),
            PageSpeedRunEvidence(
                analysisTimestamp: "2026-12-10T12:03:00Z",
                metrics: LabMetrics(lcpMs: 2000, cls: 0.03, tbtMs: 240, fcpMs: 950, speedIndexMs: 1500, ttfbMs: 350, performanceScore: 90)
            ),
        ]
        return VitalsBaseline(
            generatedAt: Date(timeIntervalSince1970: 1_767_225_600),
            status: .partial,
            origins: ["https://21.dev"],
            lab: .init(
                pagespeed: [PageLabResult(
                    url: "https://21.dev/",
                    mobile: PageSpeedFormFactorResult(targetSampleCount: 5, samples: mobileSamples),
                    desktop: .failure("no valid PSI analyses", targetSampleCount: 5)
                )]
            ),
            pageSet: ["https://21.dev/"]
        )
    }

    /// A measured baseline exercising every table the writer renders: PSI
    /// medians with coverage and spread, rejected attempts, warnings, audit
    /// errors, a failed cell whose error text carries JSON, Observatory
    /// success and failure, CrUX populations measured and insufficient, edge
    /// percentiles, gaps, and notes with vendor-hostile characters.
    static func mixedMeasuredBaseline() -> VitalsBaseline {
        let mobileSamples = [
            PageSpeedRunEvidence(
                analysisTimestamp: "2026-12-10T12:00:00Z",
                warnings: ["Lighthouse warning: viewport"],
                metrics: LabMetrics(lcpMs: 1700, cls: 0.01, tbtMs: 100, fcpMs: 800, speedIndexMs: 1300, ttfbMs: 300, performanceScore: 84)
            ),
            PageSpeedRunEvidence(
                analysisTimestamp: "2026-12-10T12:03:00Z",
                metrics: LabMetrics(lcpMs: 2000, cls: 0.03, fcpMs: 950, speedIndexMs: 1500, ttfbMs: 350, performanceScore: 90),
                metricErrors: ["tbtMs": "audit errored"]
            ),
        ]
        let mobile = PageSpeedFormFactorResult(
            targetSampleCount: 5,
            samples: mobileSamples,
            rejectedAttempts: [
                PageSpeedRejectedAttempt(kind: .failed, detail: "HTTP 429"),
                PageSpeedRejectedAttempt(kind: .failed, detail: "HTTP 500"),
            ]
        )
        let cruxAll = CruxOriginResult(
            origin: "https://21.dev",
            formFactor: .all,
            status: .available,
            p75: .init(lcpMs: 2100, inpMs: 180, cls: 0.04, fcpMs: 1100, ttfbMs: 600),
            collectionPeriod: .init(firstDate: "2026-11-02", lastDate: "2026-11-29"),
            deviceMix: .init(desktop: 0.1, phone: 0.9)
        )
        let edge = EdgeTtfbResult(
            host: "21.dev",
            windowDays: 7,
            sampleCount: 1500,
            status: .available,
            p50Ms: 210, p95Ms: 480, p99Ms: 900,
            originP50Ms: 260, originP95Ms: 520, originP99Ms: 990
        )
        let observatory = ObservatoryPageResult(
            url: "https://21.dev/",
            testId: "abc123",
            region: "us-east-1",
            error: nil,
            mobile: .metrics(LabMetrics(lcpMs: 1900, cls: 0.02, performanceScore: 88)),
            desktop: .failure("scan INCONCLUSIVE")
        )
        return VitalsBaseline(
            generatedAt: Date(timeIntervalSince1970: 1_767_225_600),
            status: .partial,
            origins: ["https://21.dev"],
            fieldData: VitalsBaseline.FieldData(
                crux: [cruxAll, CruxOriginResult(origin: "https://21.dev", formFactor: .phone, status: .insufficient, detail: "not enough traffic")],
                edgeTtfb: [edge]
            ),
            lab: VitalsBaseline.Lab(
                observatory: [observatory],
                pagespeed: [PageLabResult(
                    url: "https://21.dev/",
                    mobile: mobile,
                    desktop: .failure(#"HTTP 500 {"error":{"code":500}}"#, targetSampleCount: 5)
                )]
            ),
            pageSet: ["https://21.dev/"],
            gaps: ["inp-field", "crux"],
            notes: ["vendor text with a pipe | inside"]
        )
    }
}
