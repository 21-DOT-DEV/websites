//
//  VitalsObservatoryPageResultTests.swift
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

/// `ObservatoryPageResult` — adds test-level attribution (`testId`,
/// `region`, `error`) to the per-form-factor shape.
@Suite("Vitals — ObservatoryPageResult")
struct VitalsObservatoryPageResultTests {

    /// A valid completed result encoded through the production model,
    /// exposed as mutable JSON so corruption tests alter one invariant.
    private func validObject() throws -> [String: Any] {
        let data = try VitalsJSON.encoder.encode(ObservatoryPageResult(
            url: "https://21.dev/",
            testId: "abc123",
            region: "us-west1",
            error: nil,
            mobile: .metrics(LabMetrics(lcpMs: 900)),
            desktop: .metrics(LabMetrics(lcpMs: 700))
        ))
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func data(from object: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: object)
    }

    @Test("a successful test encodes its id and a null page error")
    func successfulExplicitNullError() throws {
        let result = ObservatoryPageResult(
            url: "https://21.dev/",
            testId: "abc123",
            region: "us-west1",
            error: nil,
            mobile: .metrics(LabMetrics(lcpMs: 900)),
            desktop: .metrics(LabMetrics(lcpMs: 700))
        )
        let object = try VitalsJSON.object(of: result)

        #expect(object["testId"] as? String == "abc123")
        #expect(object["error"] is NSNull)
        #expect(object["region"] as? String == "us-west1")
    }

    @Test("a refused trigger records testId null, page error, and failed form factors")
    func refusedTriggerShape() throws {
        let result = ObservatoryPageResult(
            url: "https://21.dev/blog/",
            testId: nil,
            region: "us-east1",
            error: "quota exhausted",
            mobile: .failure("quota exhausted"),
            desktop: .failure("quota exhausted")
        )
        let object = try VitalsJSON.object(of: result)

        #expect(object["testId"] is NSNull)
        #expect(object["error"] as? String == "quota exhausted")
        let data = try VitalsJSON.encoder.encode(result)
        let decoded = try VitalsJSON.decoder.decode(ObservatoryPageResult.self, from: data)
        #expect(decoded == result)
    }

    @Test("a never-completing poll keeps its testId and records the failure in error")
    func pollTimeoutShape() throws {
        // A refused trigger has no testId; a poll timeout does — the POST
        // succeeded, only the report never arrived. Per contract the id
        // is retained and the failure moves to the page-level error.
        let result = ObservatoryPageResult(
            url: "https://21.dev/",
            testId: "abc123",
            region: "us-west1",
            error: "poll timed out before report",
            mobile: .failure("no report"),
            desktop: .failure("no report")
        )
        let object = try VitalsJSON.object(of: result)

        #expect(object["testId"] as? String == "abc123")
        #expect(object["error"] as? String == "poll timed out before report")
    }

    @Test("decoding rejects inconsistent test-level attribution")
    func decodingRejectsInconsistentAttribution() throws {
        var cases: [(String, Data)] = []

        func mutated(_ name: String, _ mutate: (inout [String: Any]) -> Void) throws {
            var object = try validObject()
            mutate(&object)
            cases.append((name, try data(from: object)))
        }

        try mutated("empty URL") { $0["url"] = "" }
        try mutated("empty region") { $0["region"] = "   " }
        try mutated("successful page without a test id") { $0["testId"] = NSNull() }
        try mutated("whitespace page error") { $0["error"] = "   " }
        try mutated("whitespace test id") { $0["testId"] = "   " }
        try mutated("page error beside a successful mobile result") {
            $0["error"] = "poll timed out"
        }
        try mutated("page error beside a successful desktop result") {
            $0["error"] = "poll timed out"
            $0["mobile"] = [
                "metrics": NSNull(),
                "error": "poll timed out",
                "jsonReportUrl": NSNull(),
            ]
        }

        for (name, corrupted) in cases {
            #expect(throws: DecodingError.self, "\(name) must not decode") {
                _ = try VitalsJSON.decoder.decode(ObservatoryPageResult.self, from: corrupted)
            }
        }
    }

    @Test("encoding refuses inconsistent test-level attribution")
    func encodingRejectsInconsistentAttribution() {
        let success = FormFactorResult.metrics(LabMetrics(lcpMs: 900))
        let failure = FormFactorResult.failure("poll timed out")
        let cases: [(String, ObservatoryPageResult)] = [
            ("empty URL", ObservatoryPageResult(
                url: "", testId: "abc123", region: "us-west1", error: nil,
                mobile: success, desktop: success
            )),
            ("empty region", ObservatoryPageResult(
                url: "https://21.dev/", testId: "abc123", region: " ", error: nil,
                mobile: success, desktop: success
            )),
            ("successful page without a test id", ObservatoryPageResult(
                url: "https://21.dev/", testId: nil, region: "us-west1", error: nil,
                mobile: success, desktop: success
            )),
            ("whitespace page error", ObservatoryPageResult(
                url: "https://21.dev/", testId: "abc123", region: "us-west1", error: "  ",
                mobile: failure, desktop: failure
            )),
            ("whitespace test id", ObservatoryPageResult(
                url: "https://21.dev/", testId: "  ", region: "us-west1", error: nil,
                mobile: success, desktop: success
            )),
            ("page error beside a successful mobile result", ObservatoryPageResult(
                url: "https://21.dev/", testId: "abc123", region: "us-west1", error: "poll timed out",
                mobile: success, desktop: failure
            )),
            ("page error beside a successful desktop result", ObservatoryPageResult(
                url: "https://21.dev/", testId: "abc123", region: "us-west1", error: "poll timed out",
                mobile: failure, desktop: success
            )),
        ]

        for (name, result) in cases {
            #expect(throws: EncodingError.self, "\(name) must not encode") {
                _ = try VitalsJSON.encoder.encode(result)
            }
        }
    }

    @Test("non-HTTP page URLs are not valid measured evidence")
    func malformedPageURLRejected() {
        for url in ["   ", "not-a-url", "ftp://21.dev/", "https://user@21.dev/"] {
            let result = ObservatoryPageResult(
                url: url, testId: nil, region: "us-central1", error: "quota exhausted",
                mobile: .failure("quota exhausted"), desktop: .failure("quota exhausted")
            )
            #expect(throws: EncodingError.self) {
                _ = try VitalsJSON.encoder.encode(result)
            }
        }
    }

    @Test("round-trips a completed test")
    func roundTrip() throws {
        let result = ObservatoryPageResult(
            url: "https://21.dev/",
            testId: "abc123",
            region: "eu-west1",
            error: nil,
            mobile: .metrics(LabMetrics(lcpMs: 1840, performanceScore: 92)),
            desktop: .metrics(LabMetrics(lcpMs: 700, performanceScore: 99))
        )
        let data = try VitalsJSON.encoder.encode(result)
        let decoded = try VitalsJSON.decoder.decode(ObservatoryPageResult.self, from: data)

        #expect(decoded == result)
    }
    @Test("test id and region use canonical untrimmed-or-null evidence text")
    func attributionIdentifiersRejectPadding() {
        let result = ObservatoryPageResult(
            url: "https://21.dev/", testId: " abc ", region: "us-central1", error: nil,
            mobile: .failure("mobile failed"), desktop: .metrics(LabMetrics(lcpMs: 100))
        )
        #expect(throws: EncodingError.self) {
            _ = try VitalsJSON.encoder.encode(result)
        }

        let paddedRegion = ObservatoryPageResult(
            url: "https://21.dev/", testId: "abc", region: " us-central1", error: nil,
            mobile: .failure("mobile failed"), desktop: .metrics(LabMetrics(lcpMs: 100))
        )
        #expect(throws: EncodingError.self) {
            _ = try VitalsJSON.encoder.encode(paddedRegion)
        }
    }

    @Test("the page-level error must be concise single-line evidence text")
    func uncollapsedPageErrorRejected() throws {
        let invalid = ["line one\nline two", "windows\r\nbreak", String(repeating: "x", count: 241)]
        for text in invalid {
            let result = ObservatoryPageResult(
                url: "https://21.dev/", testId: "abc123", region: "us-west1", error: text,
                mobile: .failure("mobile failed"), desktop: .failure("desktop failed")
            )
            #expect(throws: EncodingError.self) {
                _ = try VitalsJSON.encoder.encode(result)
            }
        }

        let validFailure = ObservatoryPageResult(
            url: "https://21.dev/", testId: "abc123", region: "us-west1", error: "poll timed out",
            mobile: .failure("mobile failed"), desktop: .failure("desktop failed")
        )
        let validData = try VitalsJSON.encoder.encode(validFailure)
        let validPayload = try #require(JSONSerialization.jsonObject(with: validData) as? [String: Any])
        for text in invalid {
            var mutated = validPayload
            mutated["error"] = text
            let data = try JSONSerialization.data(withJSONObject: mutated)
            #expect(throws: DecodingError.self) {
                _ = try VitalsJSON.decoder.decode(ObservatoryPageResult.self, from: data)
            }
        }
    }

}
