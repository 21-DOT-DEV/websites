//
//  VitalsCruxOriginResultTests.swift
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

/// `CruxOriginResult` — one origin/form-factor field-data probe plus its
/// nested `P75`, collection-period, and device-mix blocks.
@Suite("Vitals — CruxOriginResult")
struct VitalsCruxOriginResultTests {

    @Test("status encodes its wire value")
    func statusRawValues() throws {
        for (status, wire) in [
            (CruxOriginResult.Status.insufficient, "insufficient"),
            (.available, "available"),
            (.error, "error"),
        ] {
            let result = CruxOriginResult(
                origin: "https://21.dev",
                status: status,
                p75: status == .available ? CruxOriginResult.P75(lcpMs: 1_000) : nil
            )
            let object = try VitalsJSON.object(of: result)
            #expect(object["status"] as? String == wire)
        }
    }

    @Test("form factor encodes its artifact value")
    func formFactorRawValues() throws {
        for (formFactor, wire) in [
            (CruxOriginResult.FormFactor.all, "all"),
            (.phone, "phone"),
            (.desktop, "desktop"),
        ] {
            let result = CruxOriginResult(origin: "https://21.dev", formFactor: formFactor, status: .error)
            let object = try VitalsJSON.object(of: result)
            #expect(object["formFactor"] as? String == wire)
        }
    }

    @Test("an insufficient probe emits null measurement blocks with the finding in detail")
    func insufficientProbe() throws {
        let result = CruxOriginResult(
            origin: "https://21.dev",
            formFactor: .phone,
            status: .insufficient,
            detail: "record not found — origin below CrUX eligibility"
        )
        let object = try VitalsJSON.object(of: result)

        #expect(object["formFactor"] as? String == "phone")
        #expect(object["p75"] is NSNull)
        #expect(object["collectionPeriod"] is NSNull)
        #expect(object["deviceMix"] is NSNull)
        #expect(object["detail"] as? String == "record not found — origin below CrUX eligibility")
    }

    @Test("P75 carries inpMs — the field-only metric absent from LabMetrics")
    func p75CarriesInp() throws {
        let p75 = CruxOriginResult.P75(lcpMs: 2100, inpMs: 180, cls: 0.05, fcpMs: 900, ttfbMs: 600)
        let object = try VitalsJSON.object(of: p75)

        #expect(Set(object.keys) == ["lcpMs", "inpMs", "cls", "fcpMs", "ttfbMs"])
        #expect(object["inpMs"] as? Double == 180)
    }

    @Test("negative p75 field measurements are rejected as impossible evidence")
    func negativeP75Rejected() {
        let result = CruxOriginResult(
            origin: "https://21.dev", status: .available,
            p75: CruxOriginResult.P75(lcpMs: -1)
        )
        #expect(throws: EncodingError.self) {
            _ = try VitalsJSON.encoder.encode(result)
        }

        let data = Data(#"""
        {"origin":"https://21.dev","formFactor":"all","status":"available",
         "p75":{"lcpMs":-1},"collectionPeriod":null,"deviceMix":null,"detail":null}
        """#.utf8)
        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(CruxOriginResult.self, from: data)
        }
    }

    @Test("P75 and DeviceMix emit null keys for unreported values")
    func optionalNestedBlocksEmitNulls() throws {
        let p75 = try VitalsJSON.object(of: CruxOriginResult.P75())
        let mix = try VitalsJSON.object(of: CruxOriginResult.DeviceMix(phone: 0.5))

        #expect(VitalsJSON.nullKeys(of: p75).count == 5)
        #expect(VitalsJSON.nullKeys(of: mix) == ["desktop", "tablet"])
    }

    @Test("out-of-range or mutually impossible device-mix fractions are rejected")
    func invalidDeviceMixThrows() throws {
        let payloads = [
            #"{"origin":"https://21.dev","formFactor":"all","status":"available","p75":{"lcpMs":1000},"deviceMix":{"phone":1.2}}"#,
            #"{"origin":"https://21.dev","formFactor":"all","status":"available","p75":{"lcpMs":1000},"deviceMix":{}}"#,
            #"{"origin":"https://21.dev","formFactor":"all","status":"available","p75":{"lcpMs":1000},"deviceMix":{"phone":0.8,"desktop":0.8}}"#,
        ]

        for payload in payloads {
            #expect(throws: DecodingError.self) {
                _ = try VitalsJSON.decoder.decode(CruxOriginResult.self, from: Data(payload.utf8))
            }
        }
    }

    @Test("device-mix rounding noise slightly above one is valid while impossible overlap is not")
    func deviceMixRoundingNoise() throws {
        let rounded = Data(#"""
        {"origin":"https://21.dev","formFactor":"all","status":"available",
         "p75":{"lcpMs":1000},
         "deviceMix":{"phone":0.3333,"desktop":0.3333,"tablet":0.3335}}
        """#.utf8)

        let decoded = try VitalsJSON.decoder.decode(CruxOriginResult.self, from: rounded)
        #expect(decoded.deviceMix == CruxOriginResult.DeviceMix(desktop: 0.3333, phone: 0.3333, tablet: 0.3335))
    }

    @Test("collection period encodes inclusive ISO calendar dates")
    func collectionPeriodShape() throws {
        let period = CruxOriginResult.CollectionPeriod(firstDate: "2026-11-10", lastDate: "2026-12-07")
        let object = try VitalsJSON.object(of: period)

        #expect(object["firstDate"] as? String == "2026-11-10")
        #expect(object["lastDate"] as? String == "2026-12-07")
        #expect(Set(object.keys) == ["firstDate", "lastDate"])
    }

    @Test("malformed or reversed collection-period dates are rejected")
    func invalidCollectionPeriodThrows() throws {
        let payloads = [
            #"{"origin":"https://21.dev","formFactor":"all","status":"available","p75":{"lcpMs":1000},"collectionPeriod":{"firstDate":"2026-02-30","lastDate":"2026-12-07"}}"#,
            #"{"origin":"https://21.dev","formFactor":"all","status":"available","p75":{"lcpMs":1000},"collectionPeriod":{"firstDate":"2026-12-07","lastDate":"2026-11-10"}}"#,
        ]

        for payload in payloads {
            #expect(throws: DecodingError.self) {
                _ = try VitalsJSON.decoder.decode(CruxOriginResult.self, from: Data(payload.utf8))
            }
        }
    }

    @Test("decodes when optional keys are absent, not just null")
    func decodesAbsentOptionalKeys() throws {
        let data = Data(#"{"origin": "https://21.dev", "formFactor": "all", "status": "insufficient"}"#.utf8)
        let decoded = try VitalsJSON.decoder.decode(CruxOriginResult.self, from: data)

        #expect(decoded.p75 == nil)
        #expect(decoded.collectionPeriod == nil)
        #expect(decoded.deviceMix == nil)
        #expect(decoded.detail == nil)
    }

    @Test("a missing formFactor is a contract violation")
    func missingFormFactorThrows() throws {
        let data = Data(#"{"origin": "https://21.dev", "status": "insufficient"}"#.utf8)

        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(CruxOriginResult.self, from: data)
        }
    }

    @Test("a whitespace-only origin is not a valid evidence identity")
    func whitespaceOriginRejected() {
        let result = CruxOriginResult(origin: "   ", status: .insufficient, detail: "no record")

        #expect(throws: EncodingError.self) {
            _ = try VitalsJSON.encoder.encode(result)
        }

        let data = Data(#"""
        {"origin":"   ","formFactor":"all","status":"insufficient",
         "p75":null,"collectionPeriod":null,"deviceMix":null,"detail":"no record"}
        """#.utf8)
        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(CruxOriginResult.self, from: data)
        }
    }

    @Test("a non-HTTP origin is not valid measured evidence")
    func malformedOriginRejected() {
        for origin in ["not-a-url", "ftp://21.dev", "https://user@21.dev"] {
            let result = CruxOriginResult(origin: origin, status: .insufficient, detail: "no record")
            #expect(throws: EncodingError.self) {
                _ = try VitalsJSON.encoder.encode(result)
            }
        }
    }

    @Test("an origin carrying a page path, query, or fragment is not a CrUX origin")
    func pageLikeOriginRejected() {
        for origin in [
            "https://21.dev/page", "https://21.dev/?x=1", "https://21.dev/#fragment",
        ] {
            let result = CruxOriginResult(origin: origin, status: .insufficient, detail: "no record")
            #expect(throws: EncodingError.self, "\(origin) must not encode") {
                _ = try VitalsJSON.encoder.encode(result)
            }
        }
    }

    @Test("inconsistent status payloads are rejected rather than read as plausible measurements")
    func inconsistentStatusPayloadsThrow() throws {
        let payloads = [
            // Available without any p75 object.
            #"{"origin":"https://21.dev","formFactor":"all","status":"available"}"#,
            // Available with a p75 object containing no usable value.
            #"{"origin":"https://21.dev","formFactor":"all","status":"available","p75":{}}"#,
            // An error carrying measurements.
            #"{"origin":"https://21.dev","formFactor":"all","status":"error","p75":{"lcpMs":1000}}"#,
            // Device mix outside the all-device aggregate.
            #"{"origin":"https://21.dev","formFactor":"phone","status":"available","p75":{"lcpMs":1000},"deviceMix":{"phone":1}}"#,
        ]

        for payload in payloads {
            #expect(throws: DecodingError.self) {
                _ = try VitalsJSON.decoder.decode(CruxOriginResult.self, from: Data(payload.utf8))
            }
        }
    }

    @Test("encoding refuses internally inconsistent status payloads")
    func encodingRejectsInconsistentStatusPayloads() {
        let availableWithoutP75 = CruxOriginResult(
            origin: "https://21.dev",
            formFactor: .all,
            status: .available
        )
        let errorWithMeasurements = CruxOriginResult(
            origin: "https://21.dev",
            formFactor: .all,
            status: .error,
            p75: CruxOriginResult.P75(lcpMs: 1_000)
        )
        let phoneWithDeviceMix = CruxOriginResult(
            origin: "https://21.dev",
            formFactor: .phone,
            status: .available,
            p75: CruxOriginResult.P75(lcpMs: 1_000),
            deviceMix: CruxOriginResult.DeviceMix(phone: 1)
        )

        for result in [availableWithoutP75, errorWithMeasurements, phoneWithDeviceMix] {
            #expect(throws: EncodingError.self) {
                _ = try VitalsJSON.encoder.encode(result)
            }
        }
    }

    @Test("encoding refuses malformed nested provenance rather than writing an unreadable artifact")
    func encodingRejectsMalformedNestedProvenance() {
        let reversedPeriod = CruxOriginResult(
            origin: "https://21.dev",
            status: .available,
            p75: CruxOriginResult.P75(lcpMs: 1_000),
            collectionPeriod: CruxOriginResult.CollectionPeriod(firstDate: "2026-12-07", lastDate: "2026-11-10")
        )
        let impossibleMix = CruxOriginResult(
            origin: "https://21.dev",
            status: .available,
            p75: CruxOriginResult.P75(lcpMs: 1_000),
            deviceMix: CruxOriginResult.DeviceMix(desktop: 0.8, phone: 0.8)
        )
        let emptyMix = CruxOriginResult(
            origin: "https://21.dev",
            status: .available,
            p75: CruxOriginResult.P75(lcpMs: 1_000),
            deviceMix: CruxOriginResult.DeviceMix()
        )

        for result in [reversedPeriod, impossibleMix, emptyMix] {
            #expect(throws: EncodingError.self) {
                _ = try VitalsJSON.encoder.encode(result)
            }
        }
    }

    @Test("round-trips an available probe")
    func roundTrip() throws {
        let result = CruxOriginResult(
            origin: "https://docs.21.dev",
            formFactor: .desktop,
            status: .available,
            p75: CruxOriginResult.P75(lcpMs: 1500, inpMs: 120, cls: 0.01, fcpMs: 700, ttfbMs: 300),
            collectionPeriod: CruxOriginResult.CollectionPeriod(firstDate: "2026-11-10", lastDate: "2026-12-07"),
            detail: "origin-level desktop data"
        )
        let data = try VitalsJSON.encoder.encode(result)
        let decoded = try VitalsJSON.decoder.decode(CruxOriginResult.self, from: data)

        #expect(decoded == result)
    }
}
