//
//  VitalsEdgeTtfbResultTests.swift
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

/// `EdgeTtfbResult` — edge-observed TTFB quantiles per host; `null`
/// marks quantiles the plan or token scope didn't expose.
@Suite("Vitals — EdgeTtfbResult")
struct VitalsEdgeTtfbResultTests {

    /// A valid populated artifact encoded through the production model,
    /// exposed as mutable JSON so corruption tests alter one invariant.
    private func validObject() throws -> [String: Any] {
        let data = try VitalsJSON.encoder.encode(EdgeTtfbResult(
            host: "21.dev",
            windowDays: 28,
            sampleCount: 100,
            status: .available,
            p50Ms: 100
        ))
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func data(from object: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: object)
    }

    @Test("windowDays defaults to the 28-day contract window")
    func windowDaysDefault() {
        let result = EdgeTtfbResult(host: "21.dev", sampleCount: 1, status: .available, p50Ms: 100)

        #expect(result.windowDays == 28)
    }

    @Test("an unavailable host emits null quantiles with the reason in detail")
    func unavailableHost() throws {
        let result = EdgeTtfbResult(
            host: "docs.21.dev",
            sampleCount: nil,
            status: .unavailable,
            detail: "edgeTimeToFirstByteMs not exposed by plan"
        )
        let object = try VitalsJSON.object(of: result)

        #expect(object["status"] as? String == "unavailable")
        #expect(VitalsJSON.nullKeys(of: object) == [
            "sampleCount", "p50Ms", "p95Ms", "p99Ms",
            "originP50Ms", "originP95Ms", "originP99Ms",
        ])
        #expect(object["detail"] as? String == "edgeTimeToFirstByteMs not exposed by plan")
    }

    @Test("status encodes its wire value")
    func statusRawValues() throws {
        for (status, wire) in [
            (EdgeTtfbResult.Status.available, "available"),
            (.unavailable, "unavailable"),
        ] {
            let result = status == .available
                ? EdgeTtfbResult(host: "21.dev", sampleCount: 1, status: status, p50Ms: 100)
                : EdgeTtfbResult(host: "21.dev", status: status, detail: "edge timing unavailable")
            let object = try VitalsJSON.object(of: result)
            #expect(object["status"] as? String == wire)
        }
    }

    @Test("a plan-clamped window records the days actually used")
    func clampedWindow() throws {
        let result = EdgeTtfbResult(host: "21.dev", windowDays: 7, sampleCount: 1, status: .available, p50Ms: 100)
        let object = try VitalsJSON.object(of: result)

        #expect(object["windowDays"] as? Int == 7)
    }

    @Test("decoding rejects status, window, count, and measurement-state inconsistencies")
    func decodingRejectsInternallyInconsistentResults() throws {
        var cases: [(String, Data)] = []

        func mutated(_ name: String, _ mutate: (inout [String: Any]) -> Void) throws {
            var object = try validObject()
            mutate(&object)
            cases.append((name, try data(from: object)))
        }

        try mutated("empty host") { $0["host"] = "" }
        try mutated("host containing whitespace") { $0["host"] = "21 dev" }
        try mutated("host spelled as a URL") { $0["host"] = "https://21.dev" }
        try mutated("available without an edge quantile") { $0["p50Ms"] = NSNull() }
        try mutated("available without a sample count") { $0["sampleCount"] = NSNull() }
        try mutated("available with a zero sample count") { $0["sampleCount"] = 0 }
        try mutated("available with a skipped window") { $0["windowDays"] = 0 }
        try mutated("window beyond the contract's 28 days") { $0["windowDays"] = 29 }
        try mutated("negative sample count") { $0["sampleCount"] = -1 }
        try mutated("negative edge quantile") { $0["p50Ms"] = -1 }
        try mutated("unavailable result carrying measurement data") {
            $0["status"] = "unavailable"
            $0["detail"] = "no usable timing data"
        }
        try mutated("unavailable result without a reason") {
            $0["status"] = "unavailable"
            $0["p50Ms"] = NSNull()
            $0["detail"] = NSNull()
        }
        try mutated("unavailable result with an empty reason") {
            $0["status"] = "unavailable"
            $0["p50Ms"] = NSNull()
            $0["detail"] = "   "
        }

        for (name, corrupted) in cases {
            #expect(throws: DecodingError.self, "\(name) must not decode") {
                _ = try VitalsJSON.decoder.decode(EdgeTtfbResult.self, from: corrupted)
            }
        }
    }

    @Test("encoding refuses status, window, count, and measurement-state inconsistencies")
    func encodingRejectsInternallyInconsistentResults() {
        let cases: [(String, EdgeTtfbResult)] = [
            ("empty host", EdgeTtfbResult(host: "", status: .available, p50Ms: 100)),
            ("host containing whitespace", EdgeTtfbResult(host: "21 dev", sampleCount: 1, status: .available, p50Ms: 100)),
            ("host spelled as a URL", EdgeTtfbResult(host: "https://21.dev", sampleCount: 1, status: .available, p50Ms: 100)),
            ("available without an edge quantile", EdgeTtfbResult(host: "21.dev", status: .available)),
            ("available without a sample count", EdgeTtfbResult(host: "21.dev", status: .available, p50Ms: 100)),
            ("available with a zero sample count", EdgeTtfbResult(
                host: "21.dev", sampleCount: 0, status: .available, p50Ms: 100
            )),
            ("available with a skipped window", EdgeTtfbResult(
                host: "21.dev", windowDays: 0, status: .available, p50Ms: 100
            )),
            ("window beyond the contract's 28 days", EdgeTtfbResult(
                host: "21.dev", windowDays: 29, status: .available, p50Ms: 100
            )),
            ("negative sample count", EdgeTtfbResult(
                host: "21.dev", sampleCount: -1, status: .available, p50Ms: 100
            )),
            ("negative edge quantile", EdgeTtfbResult(
                host: "21.dev", sampleCount: 1, status: .available, p50Ms: -1
            )),
            ("unavailable result carrying measurement data", EdgeTtfbResult(
                host: "21.dev", status: .unavailable, p50Ms: 100, detail: "no usable timing data"
            )),
            ("unavailable result without a reason", EdgeTtfbResult(
                host: "21.dev", status: .unavailable
            )),
            ("unavailable result with an empty reason", EdgeTtfbResult(
                host: "21.dev", status: .unavailable, detail: "   "
            )),
        ]

        for (name, result) in cases {
            #expect(throws: EncodingError.self, "\(name) must not encode") {
                _ = try VitalsJSON.encoder.encode(result)
            }
        }
    }

    @Test("round-trips a populated result")
    func roundTrip() throws {
        let result = EdgeTtfbResult(
            host: "21.dev",
            windowDays: 28,
            sampleCount: 12_000,
            status: .available,
            p50Ms: 210, p95Ms: 480, p99Ms: 900,
            originP50Ms: 140, originP95Ms: 390, originP99Ms: 720,
            detail: nil
        )
        let data = try VitalsJSON.encoder.encode(result)
        let decoded = try VitalsJSON.decoder.decode(EdgeTtfbResult.self, from: data)

        #expect(decoded == result)
    }
}
