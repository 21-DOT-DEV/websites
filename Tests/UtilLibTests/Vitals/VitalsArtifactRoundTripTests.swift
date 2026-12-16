//
//  VitalsArtifactRoundTripTests.swift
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

/// Artifact round-trip invariants. The models reject corrupt payloads at
/// both boundaries, so any payload that decodes must also encode — otherwise
/// corruption could enter the committed baseline but never leave it — and a
/// re-encoded object must decode back to an equal value. A structural
/// mutation sweep over valid fixtures proves the property across the schema
/// surface rather than only for hand-picked corruption cases.
@Suite("Vitals — artifact round-trip invariants")
struct VitalsArtifactRoundTripTests {

    private enum FixtureKind: String, CaseIterable {
        case labMetrics = "LabMetrics"
        case formFactorMetrics = "FormFactorResult.metrics"
        case formFactorFailure = "FormFactorResult.failure"
        case pageSpeedCell = "PageSpeedFormFactorResult"
        case pageLabResult = "PageLabResult"
        case cruxAvailable = "CruxOriginResult.available"
        case cruxInsufficient = "CruxOriginResult.insufficient"
        case edgeAvailable = "EdgeTtfbResult.available"
        case edgeUnavailable = "EdgeTtfbResult.unavailable"
        case observatoryPage = "ObservatoryPageResult"
        case baselinePending = "VitalsBaseline.pending"
        case baselineMeasured = "VitalsBaseline.measured"
    }

    /// One richly populated valid payload per artifact type.
    private func fixtures() throws -> [FixtureKind: Data] {
        let encoder = VitalsJSON.encoder
        var fixtures: [FixtureKind: Data] = [:]

        let metrics = LabMetrics(
            lcpMs: 900, cls: 0.02, tbtMs: 100, fcpMs: 500,
            speedIndexMs: 1200, ttfbMs: 300, performanceScore: 90
        )
        fixtures[.labMetrics] = try encoder.encode(metrics)
        fixtures[.formFactorMetrics] = try encoder.encode(
            FormFactorResult.metrics(metrics, jsonReportUrl: "https://api.cloudflare.com/report.json")
        )
        fixtures[.formFactorFailure] = try encoder.encode(
            FormFactorResult.failure("report FAILED", jsonReportUrl: nil)
        )

        let sample = PageSpeedRunEvidence(
            analysisTimestamp: "2026-12-10T12:00:00Z",
            lighthouseVersion: "13.0.0",
            finalDisplayedUrl: "https://21.dev/",
            userAgent: "Mozilla/5.0",
            benchmarkIndex: 2000,
            warnings: ["warning"],
            metrics: metrics,
            metricErrors: ["tbtMs": "audit errored"]
        )
        let cell = PageSpeedFormFactorResult(
            targetSampleCount: 5,
            samples: [sample],
            rejectedAttempts: [
                PageSpeedRejectedAttempt(kind: .failed, detail: "HTTP 429: quota"),
                PageSpeedRejectedAttempt(
                    kind: .duplicate,
                    analysisTimestamp: "2026-12-10T12:01:00Z",
                    detail: "duplicate analysis timestamp"
                ),
            ]
        )
        fixtures[.pageSpeedCell] = try encoder.encode(cell)
        fixtures[.pageLabResult] = try encoder.encode(
            PageLabResult(url: "https://21.dev/", mobile: cell, desktop: cell)
        )

        fixtures[.cruxAvailable] = try encoder.encode(CruxOriginResult(
            origin: "https://21.dev",
            status: .available,
            p75: CruxOriginResult.P75(lcpMs: 1800, inpMs: 200, cls: 0.05, fcpMs: 900, ttfbMs: 400),
            collectionPeriod: CruxOriginResult.CollectionPeriod(firstDate: "2026-11-01", lastDate: "2026-11-28"),
            deviceMix: CruxOriginResult.DeviceMix(desktop: 0.4, phone: 0.55, tablet: 0.05),
            detail: nil
        ))
        fixtures[.cruxInsufficient] = try encoder.encode(
            CruxOriginResult(origin: "https://21.dev", formFactor: .phone, status: .insufficient, detail: "not found")
        )

        fixtures[.edgeAvailable] = try encoder.encode(EdgeTtfbResult(
            host: "21.dev", windowDays: 28, sampleCount: 1000, status: .available,
            p50Ms: 100, p95Ms: 300, p99Ms: 500,
            originP50Ms: 150, originP95Ms: 350, originP99Ms: 550
        ))
        fixtures[.edgeUnavailable] = try encoder.encode(
            EdgeTtfbResult(host: "21.dev", windowDays: 0, status: .unavailable, detail: "plan-gated")
        )

        fixtures[.observatoryPage] = try encoder.encode(ObservatoryPageResult(
            url: "https://21.dev/", testId: "abc123", region: "us-central1", error: nil,
            mobile: .metrics(metrics), desktop: .metrics(metrics)
        ))
        fixtures[.baselinePending] = try encoder.encode(
            VitalsBaseline.pending(origins: ["https://21.dev"])
        )
        // A measured artifact, so the mutation sweep exercises the
        // `generatedAt` date wire shape rather than only the pending null.
        fixtures[.baselineMeasured] = try encoder.encode(
            VitalsBaseline(
                generatedAt: Date(timeIntervalSince1970: 1_763_500_000),
                status: .partial,
                origins: ["https://21.dev"],
                fieldData: VitalsBaseline.FieldData(crux: [CruxOriginResult(
                    origin: "https://21.dev", status: .insufficient, detail: "not found"
                )]),
                pageSet: ["https://21.dev/"],
                gaps: ["lcp-inp-correlation"],
                notes: ["first credentialed run"]
            )
        )
        return fixtures
    }

    @Test("valid fixtures encode, decode to equal values, and reach a stable re-encode fixpoint")
    func validFixturesRoundTrip() throws {
        for (kind, data) in try fixtures() {
            try verify(kind: kind, data: data, mustDecode: true)
        }
    }

    @Test("single-key mutations either fail decoding or satisfy the same round-trip invariant")
    func mutatedPayloadsNeverStrandCorruption() throws {
        for (kind, data) in try fixtures() {
            guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }
            for key in object.keys.sorted() {
                for mutation in ["missing", "null", "wrongType"] {
                    var mutant = object
                    switch mutation {
                    case "missing": mutant.removeValue(forKey: key)
                    case "null": mutant[key] = NSNull()
                    default: mutant[key] = ["wrong": "type"]
                    }
                    let mutatedData = try JSONSerialization.data(withJSONObject: mutant)
                    try verify(kind: kind, data: mutatedData, mustDecode: false)
                }
            }
        }
    }

    /// Decode/re-encode equivalence for one payload. Mutants that fail
    /// decoding are the acceptable outcome; a mutant that decodes must
    /// re-encode and reproduce an equal value.
    private func verify(kind: FixtureKind, data: Data, mustDecode: Bool) throws {
        func check<T: Codable & Equatable>(_ type: T.Type, _ label: String) throws {
            guard let decoded = try? VitalsJSON.decoder.decode(T.self, from: data) else {
                if mustDecode { Issue.record("\(label): valid fixture failed to decode") }
                return
            }
            let reencoded: Data
            do {
                reencoded = try VitalsJSON.encoder.encode(decoded)
            } catch {
                Issue.record("\(label): decoded value cannot re-encode — corruption enters but never leaves")
                return
            }
            guard let roundTripped = try? VitalsJSON.decoder.decode(T.self, from: reencoded) else {
                Issue.record("\(label): re-encoded payload does not decode")
                return
            }
            #expect(roundTripped == decoded, "\(label): round-trip is not value-stable")
        }

        let label = kind.rawValue
        switch kind {
        case .labMetrics: try check(LabMetrics.self, label)
        case .formFactorMetrics, .formFactorFailure: try check(FormFactorResult.self, label)
        case .pageSpeedCell: try check(PageSpeedFormFactorResult.self, label)
        case .pageLabResult: try check(PageLabResult.self, label)
        case .cruxAvailable, .cruxInsufficient: try check(CruxOriginResult.self, label)
        case .edgeAvailable, .edgeUnavailable: try check(EdgeTtfbResult.self, label)
        case .observatoryPage: try check(ObservatoryPageResult.self, label)
        case .baselinePending, .baselineMeasured: try check(VitalsBaseline.self, label)
        }
    }
}
