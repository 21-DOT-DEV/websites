//
//  VitalsBaselineArtifactInvariantTests.swift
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

/// Artifact-level guards added for evidence-derived gaps and PSI replay
/// hardening. These tests corrupt otherwise valid artifacts rather than
/// relying on unrelated validation failures.
@Suite("Vitals — artifact evidence invariants")
struct VitalsBaselineArtifactInvariantTests {

    @Test("a pending baseline may carry the structural Search Console gap or no gap")
    func pendingAllowsOnlyStructuralGap() throws {
        for gaps in [[], ["gsc-cwv"]] {
            let baseline = VitalsBaseline(status: .pending, gaps: gaps)
            #expect(throws: Never.self) {
                _ = try VitalsJSON.encoder.encode(baseline)
            }
        }
        #expect(VitalsBaseline.pending(origins: []).gaps == ["gsc-cwv"])
    }

    @Test("a pending baseline cannot assert evidence-derived measurement gaps")
    func pendingRejectsMeasurementGaps() throws {
        for gap in ["crux", "inp-field", "psi-target-missing"] {
            let baseline = VitalsBaseline(status: .pending, gaps: [gap])
            #expect(throws: EncodingError.self, "\(gap) is evidence-derived and cannot be pending") {
                _ = try VitalsJSON.encoder.encode(baseline)
            }
        }

        let valid = try VitalsJSON.encoder.encode(VitalsBaseline.pending(origins: []))
        var object = try #require(JSONSerialization.jsonObject(with: valid) as? [String: Any])
        object["gaps"] = ["crux"]
        let corrupted = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(VitalsBaseline.self, from: corrupted)
        }
    }

    @Test("a pending baseline cannot claim pages were measured")
    func pendingRejectsPageSet() throws {
        let baseline = VitalsBaseline(
            status: .pending,
            origins: ["https://21.dev"],
            pageSet: ["https://21.dev/"]
        )
        #expect(throws: EncodingError.self) {
            _ = try VitalsJSON.encoder.encode(baseline)
        }

        let valid = try VitalsJSON.encoder.encode(VitalsBaseline.pending(origins: ["https://21.dev"]))
        var object = try #require(JSONSerialization.jsonObject(with: valid) as? [String: Any])
        object["pageSet"] = ["https://21.dev/"]
        let corrupted = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(VitalsBaseline.self, from: corrupted)
        }
    }

    @Test("a measured baseline cannot vacuously claim coverage of an empty scope")
    func measuredRejectsEmptyScope() throws {
        for status in [VitalsBaseline.Status.partial, .complete] {
            let baseline = VitalsBaseline(
                generatedAt: Date(timeIntervalSince1970: 1_765_420_800),
                status: status
            )
            #expect(throws: EncodingError.self, "\(status) cannot have an empty measurement scope") {
                _ = try VitalsJSON.encoder.encode(baseline)
            }
        }

        let valid = try VitalsJSON.encoder.encode(VitalsBaseline(
            generatedAt: Date(timeIntervalSince1970: 1_765_420_800),
            status: .partial,
            origins: ["https://21.dev"],
            pageSet: ["https://21.dev/"]
        ))
        var object = try #require(JSONSerialization.jsonObject(with: valid) as? [String: Any])
        object["pageSet"] = []
        let corrupted = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(VitalsBaseline.self, from: corrupted)
        }
    }

    @Test("a measured baseline cannot carry a client-local fragment as measured evidence")
    func measuredRejectsFragmentPage() {
        let baseline = VitalsBaseline(
            generatedAt: Date(timeIntervalSince1970: 1_765_420_800),
            status: .partial,
            origins: ["https://21.dev"],
            pageSet: ["https://21.dev/#fragment"]
        )
        #expect(throws: EncodingError.self) {
            _ = try VitalsJSON.encoder.encode(baseline)
        }
    }

    @Test("a measured baseline cannot carry equivalent page spellings as separate evidence")
    func measuredRejectsEquivalentPages() {
        let baseline = VitalsBaseline(
            generatedAt: Date(timeIntervalSince1970: 1_765_420_800),
            status: .partial,
            origins: ["https://21.dev"],
            pageSet: ["https://21.dev", "https://21.dev/"]
        )
        #expect(throws: EncodingError.self) {
            _ = try VitalsJSON.encoder.encode(baseline)
        }
    }

    @Test("exactly repeated non-timestamp PSI evidence cannot be encoded as two retained samples")
    func exactEvidenceDuplicateRejectedOnEncode() {
        let samples = [
            evidence("2026-12-10T12:00:00Z", lcpMs: 1_000),
            evidence("2026-12-10T12:01:00Z", lcpMs: 1_000),
        ]
        let cell = PageSpeedFormFactorResult(targetSampleCount: 2, samples: samples)

        #expect(throws: EncodingError.self) {
            _ = try VitalsJSON.encoder.encode(cell)
        }
    }

    @Test("exactly repeated non-timestamp PSI evidence is corrupt when decoded")
    func exactEvidenceDuplicateRejectedOnDecode() throws {
        let validCell = PageSpeedFormFactorResult(targetSampleCount: 2, samples: [
            evidence("2026-12-10T12:00:00Z", lcpMs: 1_000),
            evidence("2026-12-10T12:01:00Z", lcpMs: 1_001),
        ])
        let valid = try VitalsJSON.encoder.encode(validCell)
        var object = try #require(JSONSerialization.jsonObject(with: valid) as? [String: Any])
        var samples = try #require(object["samples"] as? [[String: Any]])
        var secondMetrics = try #require(samples[1]["metrics"] as? [String: Any])
        secondMetrics["lcpMs"] = 1_000
        samples[1]["metrics"] = secondMetrics
        object["samples"] = samples
        // Keep the derived aggregates consistent with the duplicated samples:
        // two 1_000 ms measurements median to 1_000 with a 1_000…1_000 spread.
        // Without this the coverage or aggregate consistency guards throw
        // first, and the test cannot detect the duplicate guard going missing.
        var metrics = try #require(object["metrics"] as? [String: Any])
        metrics["lcpMs"] = 1_000
        object["metrics"] = metrics
        var sampling = try #require(object["sampling"] as? [String: Any])
        var coverage = try #require(sampling["coverage"] as? [String: Any])
        coverage["lcpMs"] = ["sampleCount": 2, "min": 1_000, "max": 1_000]
        sampling["coverage"] = coverage
        object["sampling"] = sampling
        let corrupted = try JSONSerialization.data(withJSONObject: object)

        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(PageSpeedFormFactorResult.self, from: corrupted)
        }
    }

    @Test("coarse-only repeated samples remain encodable because they prove no replay")
    func coarseOnlyRepeatsRemainEncodable() {
        let cell = PageSpeedFormFactorResult(targetSampleCount: 2, samples: [
            evidence("2026-12-10T12:00:00Z", lcpMs: nil, cls: 0),
            evidence("2026-12-10T12:01:00Z", lcpMs: nil, cls: 0),
        ])

        #expect(throws: Never.self) {
            _ = try VitalsJSON.encoder.encode(cell)
        }
    }

    private func evidence(
        _ timestamp: String,
        lcpMs: Double?,
        cls: Double? = nil
    ) -> PageSpeedRunEvidence {
        PageSpeedRunEvidence(
            analysisTimestamp: timestamp,
            lighthouseVersion: "12.0.0",
            finalDisplayedUrl: "https://21.dev/",
            userAgent: "agent",
            benchmarkIndex: 1_000,
            metrics: LabMetrics(lcpMs: lcpMs, cls: cls)
        )
    }
}
