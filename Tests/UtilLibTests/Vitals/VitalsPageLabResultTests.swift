//
//  VitalsPageLabResultTests.swift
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

/// `PageLabResult` — a PageSpeed Insights page: `url` plus repeated-sampling
/// evidence and aggregated outcomes for mobile and desktop.
@Suite("Vitals — PageLabResult")
struct VitalsPageLabResultTests {

    private func sampledResult(lcpMs: Double) -> PageSpeedFormFactorResult {
        PageSpeedFormFactorResult(
            targetSampleCount: 1,
            samples: [PageSpeedRunEvidence(
                analysisTimestamp: "2026-12-10T12:00:00Z",
                metrics: LabMetrics(lcpMs: lcpMs)
            )]
        )
    }

    @Test("encodes url and both repeated-measurement form-factor objects")
    func encodesShape() throws {
        let result = PageLabResult(
            url: "https://21.dev/",
            mobile: sampledResult(lcpMs: 900),
            desktop: .failure("HTTP 500", targetSampleCount: 1)
        )
        let object = try VitalsJSON.object(of: result)

        #expect(Set(object.keys) == ["url", "mobile", "desktop"])
        #expect(object["url"] as? String == "https://21.dev/")
        let mobile = try #require(object["mobile"] as? [String: Any])
        #expect((mobile["metrics"] as? [String: Any])?["lcpMs"] as? Double == 900)
        #expect(mobile["error"] is NSNull)
        #expect(mobile["sampling"] != nil)
        let desktop = try #require(object["desktop"] as? [String: Any])
        #expect(desktop["metrics"] is NSNull)
        #expect(desktop["error"] as? String == "HTTP 500")
    }

    @Test("a missing form-factor object is a contract violation")
    func missingFormFactorThrows() throws {
        // The schema always shows mobile/desktop present — a payload
        // missing one is malformed, not an empty state. Build the retained
        // mobile object through the real encoder so this test cannot pass
        // merely because a hand-written payload drifted away from the model.
        let mobileData = try VitalsJSON.encoder.encode(sampledResult(lcpMs: 900))
        let mobileObject = try #require(
            JSONSerialization.jsonObject(with: mobileData) as? [String: Any]
        )
        let data = try JSONSerialization.data(withJSONObject: [
            "url": "https://21.dev/",
            "mobile": mobileObject,
        ])

        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(PageLabResult.self, from: data)
        }
    }

    @Test("a blank URL is not a valid measured-page identity")
    func blankURLRejected() throws {
        for url in ["   ", "not-a-url", "ftp://21.dev/", "https://user@21.dev/"] {
            let result = PageLabResult(
                url: url,
                mobile: sampledResult(lcpMs: 900),
                desktop: sampledResult(lcpMs: 800)
            )

            #expect(throws: EncodingError.self) {
                _ = try VitalsJSON.encoder.encode(result)
            }
        }

        let data = try JSONSerialization.data(withJSONObject: [
            "url": "   ",
            "mobile": try #require(JSONSerialization.jsonObject(
                with: VitalsJSON.encoder.encode(sampledResult(lcpMs: 900))
            ) as? [String: Any]),
            "desktop": try #require(JSONSerialization.jsonObject(
                with: VitalsJSON.encoder.encode(sampledResult(lcpMs: 800))
            ) as? [String: Any]),
        ])
        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(PageLabResult.self, from: data)
        }
    }

    @Test("round-trips a mixed outcome page")
    func roundTrip() throws {
        let result = PageLabResult(
            url: "https://docs.21.dev/",
            mobile: .failure("quota exhausted", targetSampleCount: 1),
            desktop: sampledResult(lcpMs: 800)
        )
        let data = try VitalsJSON.encoder.encode(result)
        let decoded = try VitalsJSON.decoder.decode(PageLabResult.self, from: data)

        #expect(decoded == result)
    }
}
