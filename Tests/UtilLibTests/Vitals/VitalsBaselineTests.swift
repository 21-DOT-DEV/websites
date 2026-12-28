//
//  VitalsBaselineTests.swift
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

/// `VitalsBaseline` — the committed artifact root; the pending state
/// encodes every key with `null` where data doesn't exist yet.
@Suite("Vitals — VitalsBaseline")
struct VitalsBaselineTests {

    /// The committed `baseline.json` in spec 009's folder.
    private var committedBaseline: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // file name
            .deletingLastPathComponent() // Vitals/
            .deletingLastPathComponent() // UtilLibTests/
            .deletingLastPathComponent() // Tests/
            .appendingPathComponent("Development/Specs/009-cwv-baseline/baseline.json")
    }

    @Test("pending factory produces the contract's pending state")
    func pendingFactory() {
        let baseline = VitalsBaseline.pending(origins: ["https://21.dev", "https://docs.21.dev"])

        #expect(baseline.schemaVersion == 2)
        #expect(baseline.status == .pending)
        #expect(baseline.generatedAt == nil)
        #expect(baseline.gaps == ["gsc-cwv"])
        #expect(baseline.fieldData.crux.isEmpty)
        #expect(baseline.lab.observatory.isEmpty)
    }

    @Test("pending state encodes generatedAt as an explicit null")
    func pendingEncodesNullGeneratedAt() throws {
        let object = try VitalsJSON.object(of: VitalsBaseline.pending(origins: []))

        #expect(object["generatedAt"] is NSNull)
        #expect(Set(object.keys) == [
            "schemaVersion", "generatedAt", "status", "origins",
            "fieldData", "lab", "pageSet", "gaps", "notes",
        ])
    }

    @Test("generatedAt encodes as the ISO8601 string the writer produces")
    func generatedAtWireFormat() throws {
        let date = Date(timeIntervalSince1970: 1_763_500_000)
        let object = try VitalsJSON.object(of: VitalsBaseline(
            generatedAt: date,
            status: .partial,
            origins: ["https://21.dev"],
            pageSet: ["https://21.dev/"]
        ))

        #expect(object["generatedAt"] as? String == "2025-11-18T21:06:40Z")
    }

    @Test("generatedAt emits ISO8601 under a default, unconfigured encoder")
    func generatedAtOwnsItsWireFormat() throws {
        // The model formats the date itself — a caller's plain
        // JSONEncoder() (no dateEncodingStrategy) must still produce the
        // contract's ISO8601 string, not a seconds-since-2001 number.
        let date = Date(timeIntervalSince1970: 1_763_500_000)
        let data = try JSONEncoder().encode(VitalsBaseline(
            generatedAt: date,
            status: .partial,
            origins: ["https://21.dev"],
            pageSet: ["https://21.dev/"]
        ))
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])

        #expect(object["generatedAt"] as? String == "2025-11-18T21:06:40Z")
    }

    @Test("generatedAt carries second precision — in memory and on the wire")
    func generatedAtSecondPrecision() throws {
        // Sub-second components are dropped at construction, so the
        // in-memory baseline equals what a round-trip produces.
        let baseline = VitalsBaseline(
            generatedAt: Date(timeIntervalSince1970: 1_763_500_000.5),
            status: .partial,
            origins: ["https://21.dev"],
            pageSet: ["https://21.dev/"]
        )
        #expect(baseline.generatedAt == Date(timeIntervalSince1970: 1_763_500_000))

        let data = try VitalsJSON.encoder.encode(baseline)
        let decoded = try VitalsJSON.decoder.decode(VitalsBaseline.self, from: data)
        #expect(decoded == baseline)
    }

    @Test("status encodes its wire value")
    func statusRawValues() throws {
        // Object-level: the artifact's `status` key must carry the wire value,
        // not merely round-trip — a wrong raw value paired with a matching
        // decoder round-trips silently. The partial fixture mirrors
        // `roundTrip`'s measured shape; the complete one is the shared
        // artifact fixture.
        let partial = VitalsBaseline(
            generatedAt: Date(timeIntervalSince1970: 1_763_500_000),
            status: .partial,
            origins: ["https://21.dev"],
            fieldData: VitalsBaseline.FieldData(
                crux: [CruxOriginResult(origin: "https://21.dev", status: .insufficient, detail: "no record")],
                edgeTtfb: [EdgeTtfbResult(host: "21.dev", status: .unavailable, detail: "plan-gated")]
            ),
            lab: VitalsBaseline.Lab(
                observatory: [],
                pagespeed: [PageLabResult(
                    url: "https://21.dev/",
                    mobile: PageSpeedFormFactorResult(
                        targetSampleCount: 1,
                        samples: [PageSpeedRunEvidence(
                            analysisTimestamp: "2026-12-10T12:00:00Z",
                            metrics: LabMetrics(lcpMs: 1_840)
                        )]
                    ),
                    desktop: .failure("HTTP 500", targetSampleCount: 1)
                )]
            ),
            pageSet: ["https://21.dev/"],
            notes: ["edge TTFB plan-gated"]
        )
        for (baseline, wire) in [
            (VitalsBaseline.pending(origins: ["https://21.dev"]), "pending"),
            (partial, "partial"),
            (artifactCompleteBaseline(), "complete"),
        ] {
            let data = try VitalsJSON.encoder.encode(baseline)
            let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
            #expect(object["status"] as? String == wire, "status \(wire) encoded as \(object["status"] ?? "<absent>")")
        }
    }

    @Test("the committed baseline.json decodes and re-encodes losslessly")
    func committedBaselineRoundTrips() throws {
        let data = try Data(contentsOf: committedBaseline)
        let decoded = try VitalsJSON.decoder.decode(VitalsBaseline.self, from: data)

        // Structural invariants only — T018 replaces the pending
        // placeholder with the first live artifact, so this asserts what
        // survives that change: the version, and a lossless round-trip.
        // The pending shape itself is pinned by the factory tests above.
        #expect(decoded.schemaVersion == 2)

        let reencoded = try VitalsJSON.encoder.encode(decoded)
        let reparsed = try VitalsJSON.decoder.decode(VitalsBaseline.self, from: reencoded)
        #expect(reparsed == decoded)
    }

    @Test("round-trips a populated baseline")
    func roundTrip() throws {
        let baseline = VitalsBaseline(
            generatedAt: Date(timeIntervalSince1970: 1_763_500_000),
            status: .partial,
            origins: ["https://21.dev"],
            fieldData: VitalsBaseline.FieldData(
                crux: [CruxOriginResult(origin: "https://21.dev", status: .insufficient, detail: "no record")],
                edgeTtfb: [EdgeTtfbResult(host: "21.dev", status: .unavailable, detail: "plan-gated")]
            ),
            lab: VitalsBaseline.Lab(
                observatory: [],
                pagespeed: [PageLabResult(
                    url: "https://21.dev/",
                    mobile: PageSpeedFormFactorResult(
                        targetSampleCount: 1,
                        samples: [PageSpeedRunEvidence(
                            analysisTimestamp: "2026-12-10T12:00:00Z",
                            metrics: LabMetrics(lcpMs: 1840)
                        )]
                    ),
                    desktop: .failure("HTTP 500", targetSampleCount: 1)
                )]
            ),
            pageSet: ["https://21.dev/"],
            notes: ["edge TTFB plan-gated"]
        )
        let data = try VitalsJSON.encoder.encode(baseline)
        let decoded = try VitalsJSON.decoder.decode(VitalsBaseline.self, from: data)

        #expect(decoded == baseline)
    }

    @Test("encoding refuses an internally inconsistent status and generatedAt pair")
    func encodingRejectsStatusTimestampInconsistency() {
        let pendingWithDate = VitalsBaseline(
            generatedAt: Date(timeIntervalSince1970: 1_763_500_000),
            status: .pending
        )
        let measuredWithoutDate = VitalsBaseline(status: .partial)

        for baseline in [pendingWithDate, measuredWithoutDate] {
            #expect(throws: EncodingError.self) {
                _ = try VitalsJSON.encoder.encode(baseline)
            }
        }
    }

    @Test("a non-UTC generatedAt spelling is rejected even when it denotes a valid instant")
    func nonUTCGeneratedAtSpellingRejected() {
        let data = Data(#"""
        {"schemaVersion": 2, "generatedAt": "2026-12-10T01:00:00+01:00",
         "status": "complete", "origins": [], "fieldData": {"crux": [], "edgeTtfb": []},
         "lab": {"observatory": [], "pagespeed": []}, "pageSet": [], "gaps": [], "notes": []}
        """#.utf8)

        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(VitalsBaseline.self, from: data)
        }
    }

    @Test("an unparseable, impossible, or fractional generatedAt is rejected, not silently dropped")
    func malformedGeneratedAtRejected() throws {
        // A timestamp that isn't canonical whole-second UTC ISO8601 is
        // corruption, not "no run yet" — decoding must fail rather than
        // record generatedAt as null or normalize an impossible date.
        for timestamp in [
            "last tuesday",
            "2026-02-30T12:00:00Z",
            "2026-13-10T12:00:00Z",
            "2026-12-10T12:00:00.000Z",
            "2026-12-10T12:00:00.5Z",
        ] {
            let data = Data("""
            {"schemaVersion": 2, "generatedAt": "\(timestamp)", "status": "complete", "origins": [], "fieldData": {"crux": [], "edgeTtfb": []}, "lab": {"observatory": [], "pagespeed": []}, "pageSet": [], "gaps": [], "notes": []}
            """.utf8)
            #expect(throws: DecodingError.self, "\(timestamp) must not decode as generatedAt") {
                _ = try VitalsJSON.decoder.decode(VitalsBaseline.self, from: data)
            }
        }
    }

    @Test("generatedAt consistency with pending versus measured status is enforced")
    func generatedAtMustMatchStatus() throws {
        let pendingWithDate = Data(#"""
        {"schemaVersion": 2, "generatedAt": "2026-12-10T12:00:00Z", "status": "pending",
         "origins": [], "fieldData": {"crux": [], "edgeTtfb": []},
         "lab": {"observatory": [], "pagespeed": []},
         "pageSet": [], "gaps": [], "notes": []}
        """#.utf8)
        let measuredWithoutDate = Data(#"""
        {"schemaVersion": 2, "generatedAt": null, "status": "partial",
         "origins": [], "fieldData": {"crux": [], "edgeTtfb": []},
         "lab": {"observatory": [], "pagespeed": []},
         "pageSet": [], "gaps": [], "notes": []}
        """#.utf8)

        for data in [pendingWithDate, measuredWithoutDate] {
            #expect(throws: DecodingError.self) {
                _ = try VitalsJSON.decoder.decode(VitalsBaseline.self, from: data)
            }
        }
    }

    @Test("a pending baseline cannot carry measurement rows")
    func pendingBaselineCannotCarryMeasurements() throws {
        let crux = CruxOriginResult(origin: "https://21.dev", status: .insufficient, detail: "no record")
        let edge = EdgeTtfbResult(host: "21.dev", status: .unavailable, detail: "plan-gated")
        let observatory = ObservatoryPageResult(
            url: "https://21.dev/", testId: nil, region: "us-central1", error: "quota exhausted",
            mobile: .failure("quota exhausted"), desktop: .failure("quota exhausted")
        )
        let pagespeed = PageLabResult(
            url: "https://21.dev/",
            mobile: .failure("HTTP 500", targetSampleCount: 1),
            desktop: .failure("HTTP 500", targetSampleCount: 1)
        )
        // Every case declares the scope its row belongs to first — without
        // it the encode fails at the row-scope guards, and the pending-rows
        // guard the test names would pass for the wrong reason.
        let cases: [(String, VitalsBaseline)] = [
            ("CrUX row", VitalsBaseline(
                status: .pending,
                origins: ["https://21.dev"],
                fieldData: VitalsBaseline.FieldData(crux: [crux])
            )),
            ("edge row", VitalsBaseline(
                status: .pending,
                origins: ["https://21.dev"],
                fieldData: VitalsBaseline.FieldData(edgeTtfb: [edge])
            )),
            ("Observatory row", VitalsBaseline(
                status: .pending,
                origins: ["https://21.dev"],
                lab: VitalsBaseline.Lab(observatory: [observatory]),
                pageSet: ["https://21.dev/"]
            )),
            ("PageSpeed row", VitalsBaseline(
                status: .pending,
                origins: ["https://21.dev"],
                lab: VitalsBaseline.Lab(pagespeed: [pagespeed]),
                pageSet: ["https://21.dev/"]
            )),
        ]

        for (name, baseline) in cases {
            #expect(throws: EncodingError.self, "\(name) must not encode in a pending baseline") {
                _ = try VitalsJSON.encoder.encode(baseline)
            }
        }

        // Decode-side corruption uses a measured artifact as valid JSON,
        // then changes only the root state back to pending.
        let measured = VitalsBaseline(
            generatedAt: Date(timeIntervalSince1970: 1_763_500_000),
            status: .partial,
            origins: ["https://21.dev"],
            fieldData: VitalsBaseline.FieldData(crux: [crux], edgeTtfb: [edge]),
            lab: VitalsBaseline.Lab(observatory: [observatory], pagespeed: [pagespeed]),
            pageSet: ["https://21.dev/"]
        )
        let measuredData = try VitalsJSON.encoder.encode(measured)
        var object = try #require(JSONSerialization.jsonObject(with: measuredData) as? [String: Any])
        object["status"] = "pending"
        object["generatedAt"] = NSNull()
        let corrupted = try JSONSerialization.data(withJSONObject: object)

        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(VitalsBaseline.self, from: corrupted)
        }
    }

    @Test("origin and page-set entries must be absolute HTTP URLs")
    func rootURLListsRejectMalformedEntries() throws {
        let cases: [(String, VitalsBaseline)] = [
            ("origin", VitalsBaseline(status: .pending, origins: ["not-a-url"])),
            ("credential-bearing origin", VitalsBaseline(status: .pending, origins: ["https://user@21.dev"])),
            ("page-like origin", VitalsBaseline(status: .pending, origins: ["https://21.dev/page"])),
            ("page", VitalsBaseline(status: .pending, pageSet: ["ftp://21.dev/"])),
            ("blank page", VitalsBaseline(status: .pending, pageSet: ["   "])),
        ]
        for (name, baseline) in cases {
            #expect(throws: EncodingError.self, "\(name) must not encode") {
                _ = try VitalsJSON.encoder.encode(baseline)
            }
        }

        let valid = try VitalsJSON.encoder.encode(VitalsBaseline(
            generatedAt: Date(timeIntervalSince1970: 1_763_500_000),
            status: .partial,
            origins: ["https://21.dev"],
            pageSet: ["https://21.dev/"]
        ))
        var object = try #require(JSONSerialization.jsonObject(with: valid) as? [String: Any])
        object["pageSet"] = ["not-a-url"]
        let corrupted = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(VitalsBaseline.self, from: corrupted)
        }
    }



    @Test("gap entries are unique nonempty stable identifiers")
    func gapIDsRejectBlankPaddingAndDuplicates() {
        for gaps in [[""], ["   "], [" crux"], ["crux", "crux"]] {
            let baseline = VitalsBaseline(status: .pending, gaps: gaps)
            #expect(throws: EncodingError.self, "\(gaps) must not encode") {
                _ = try VitalsJSON.encoder.encode(baseline)
            }
        }
    }

    @Test("measurement rows must reference the declared origins and page set without duplicates")
    func measurementRowsMustMatchDeclaredScope() throws {
        let crux = CruxOriginResult(origin: "https://21.dev", status: .insufficient, detail: "no record")
        let edge = EdgeTtfbResult(host: "21.dev", status: .unavailable, detail: "plan-gated")
        let observatory = ObservatoryPageResult(
            url: "https://21.dev/", testId: nil, region: "us-central1", error: "quota exhausted",
            mobile: .failure("quota exhausted"), desktop: .failure("quota exhausted")
        )
        let pagespeed = PageLabResult(
            url: "https://21.dev/",
            mobile: .failure("HTTP 500", targetSampleCount: 1),
            desktop: .failure("HTTP 500", targetSampleCount: 1)
        )
        let date = Date(timeIntervalSince1970: 1_763_500_000)
        let cases: [(String, VitalsBaseline)] = [
            ("duplicate declared origin", VitalsBaseline(
                generatedAt: date, status: .partial,
                origins: ["https://21.dev", "https://21.dev"]
            )),
            ("root-slash duplicate declared origin", VitalsBaseline(
                generatedAt: date, status: .partial,
                origins: ["https://21.dev", "https://21.dev/"]
            )),
            ("default-port duplicate declared origin", VitalsBaseline(
                generatedAt: date, status: .partial,
                origins: ["https://21.dev", "https://21.dev:443"]
            )),
            ("case-folded duplicate declared origin", VitalsBaseline(
                generatedAt: date, status: .partial,
                origins: ["https://21.dev", "HTTPS://21.DEV"]
            )),
            // Pins the `canonicalHTTPOriginKey` doc claim: on this toolchain
            // `URLComponents` normalizes IDN spellings into one host value,
            // so punycode and Unicode input fold together. If a platform's
            // Foundation stops normalizing, this case fails rather than the
            // dedupe silently drifting.
            ("IDN-spelling duplicate declared origin", VitalsBaseline(
                generatedAt: date, status: .partial,
                origins: ["https://bücher.example", "https://xn--bcher-kva.example"]
            )),
            ("duplicate declared page", VitalsBaseline(
                generatedAt: date, status: .partial,
                pageSet: ["https://21.dev/", "https://21.dev/"]
            )),
            ("CrUX row outside origins", VitalsBaseline(
                generatedAt: date, status: .partial,
                origins: ["https://docs.21.dev"],
                fieldData: VitalsBaseline.FieldData(crux: [crux])
            )),
            ("duplicate CrUX population", VitalsBaseline(
                generatedAt: date, status: .partial,
                origins: ["https://21.dev"],
                fieldData: VitalsBaseline.FieldData(crux: [crux, crux])
            )),
            ("edge row outside origin hosts", VitalsBaseline(
                generatedAt: date, status: .partial,
                origins: ["https://docs.21.dev"],
                fieldData: VitalsBaseline.FieldData(edgeTtfb: [edge])
            )),
            ("duplicate edge host", VitalsBaseline(
                generatedAt: date, status: .partial,
                origins: ["https://21.dev"],
                fieldData: VitalsBaseline.FieldData(edgeTtfb: [edge, edge])
            )),
            ("Observatory row outside pageSet", VitalsBaseline(
                generatedAt: date, status: .partial,
                origins: ["https://docs.21.dev"],
                lab: VitalsBaseline.Lab(observatory: [observatory]),
                pageSet: ["https://docs.21.dev/"]
            )),
            ("duplicate Observatory page", VitalsBaseline(
                generatedAt: date, status: .partial,
                origins: ["https://21.dev"],
                lab: VitalsBaseline.Lab(observatory: [observatory, observatory]),
                pageSet: ["https://21.dev/"]
            )),
            ("PageSpeed row outside pageSet", VitalsBaseline(
                generatedAt: date, status: .partial,
                origins: ["https://docs.21.dev"],
                lab: VitalsBaseline.Lab(pagespeed: [pagespeed]),
                pageSet: ["https://docs.21.dev/"]
            )),
            ("duplicate PageSpeed page", VitalsBaseline(
                generatedAt: date, status: .partial,
                origins: ["https://21.dev"],
                lab: VitalsBaseline.Lab(pagespeed: [pagespeed, pagespeed]),
                pageSet: ["https://21.dev/"]
            )),
            ("pageSet entry outside declared origins", VitalsBaseline(
                generatedAt: date, status: .partial,
                origins: ["https://21.dev"],
                pageSet: ["https://docs.21.dev/"]
            )),
            ("pageSet entry on the wrong scheme of a declared host", VitalsBaseline(
                generatedAt: date, status: .partial,
                origins: ["https://21.dev"],
                pageSet: ["http://21.dev/"]
            )),
        ]

        for (name, baseline) in cases {
            #expect(throws: EncodingError.self, "\(name) must not encode") {
                _ = try VitalsJSON.encoder.encode(baseline)
            }
        }

        let valid = VitalsBaseline(
            generatedAt: date, status: .partial,
            origins: ["https://21.dev"],
            fieldData: VitalsBaseline.FieldData(crux: [crux], edgeTtfb: [edge]),
            lab: VitalsBaseline.Lab(observatory: [observatory], pagespeed: [pagespeed]),
            pageSet: ["https://21.dev/"]
        )
        let validData = try VitalsJSON.encoder.encode(valid)
        var object = try #require(JSONSerialization.jsonObject(with: validData) as? [String: Any])
        object["pageSet"] = []
        let corrupted = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(VitalsBaseline.self, from: corrupted)
        }
    }

    @Test("a complete baseline covers every requested target")
    func completeBaselineRequiresRowsForEveryRequestedTarget() throws {
        let date = Date(timeIntervalSince1970: 1_763_500_000)
        let incomplete = VitalsBaseline(
            generatedAt: date,
            status: .complete,
            origins: ["https://21.dev"],
            pageSet: ["https://21.dev/"]
        )

        #expect(throws: EncodingError.self) {
            _ = try VitalsJSON.encoder.encode(incomplete)
        }

        let valid = VitalsBaseline(
            generatedAt: date,
            status: .complete,
            origins: ["https://21.dev"],
            fieldData: VitalsBaseline.FieldData(
                crux: [
                    CruxOriginResult(origin: "https://21.dev", formFactor: .all, status: .insufficient, detail: "no record"),
                    CruxOriginResult(origin: "https://21.dev", formFactor: .phone, status: .insufficient, detail: "no record"),
                    CruxOriginResult(origin: "https://21.dev", formFactor: .desktop, status: .insufficient, detail: "no record"),
                ],
                edgeTtfb: [EdgeTtfbResult(host: "21.dev", status: .unavailable, detail: "plan-gated")]
            ),
            lab: VitalsBaseline.Lab(
                observatory: [ObservatoryPageResult(
                    url: "https://21.dev/", testId: "test-1", region: "us-central1", error: nil,
                    mobile: .metrics(LabMetrics(lcpMs: 1_000)),
                    desktop: .metrics(LabMetrics(lcpMs: 900))
                )],
                pagespeed: [PageLabResult(
                    url: "https://21.dev/",
                    mobile: PageSpeedFormFactorResult(
                        targetSampleCount: 1,
                        samples: [PageSpeedRunEvidence(
                            analysisTimestamp: "2026-12-10T12:00:00Z",
                            metrics: LabMetrics(lcpMs: 1_000)
                        )]
                    ),
                    desktop: PageSpeedFormFactorResult(
                        targetSampleCount: 1,
                        samples: [PageSpeedRunEvidence(
                            analysisTimestamp: "2026-12-10T12:00:10Z",
                            metrics: LabMetrics(lcpMs: 900)
                        )]
                    )
                )]
            ),
            pageSet: ["https://21.dev/"]
        )
        #expect(try VitalsJSON.decoder.decode(
            VitalsBaseline.self,
            from: VitalsJSON.encoder.encode(valid)
        ) == valid)
    }

    @Test("a complete baseline cannot carry hard measurement errors")
    func completeBaselineRejectsErrorRows() throws {
        let date = Date(timeIntervalSince1970: 1_763_500_000)
        let sufficientCrux = [
            CruxOriginResult(origin: "https://21.dev", formFactor: .all, status: .insufficient, detail: "no record"),
            CruxOriginResult(origin: "https://21.dev", formFactor: .phone, status: .insufficient, detail: "no record"),
            CruxOriginResult(origin: "https://21.dev", formFactor: .desktop, status: .insufficient, detail: "no record"),
        ]
        let edge = EdgeTtfbResult(host: "21.dev", status: .unavailable, detail: "plan-gated")
        let validObservatory = ObservatoryPageResult(
            url: "https://21.dev/", testId: "test-1", region: "us-central1", error: nil,
            mobile: .metrics(LabMetrics(lcpMs: 1_000)),
            desktop: .metrics(LabMetrics(lcpMs: 900))
        )
        let validPagespeed = PageLabResult(
            url: "https://21.dev/",
            mobile: PageSpeedFormFactorResult(
                targetSampleCount: 1,
                samples: [PageSpeedRunEvidence(
                    analysisTimestamp: "2026-12-10T12:00:00Z",
                    metrics: LabMetrics(lcpMs: 1_000)
                )]
            ),
            desktop: PageSpeedFormFactorResult(
                targetSampleCount: 1,
                samples: [PageSpeedRunEvidence(
                    analysisTimestamp: "2026-12-10T12:00:10Z",
                    metrics: LabMetrics(lcpMs: 900)
                )]
            )
        )
        func baseline(
            crux: [CruxOriginResult],
            observatory: ObservatoryPageResult,
            pagespeed: PageLabResult
        ) -> VitalsBaseline {
            VitalsBaseline(
                generatedAt: date,
                status: .complete,
                origins: ["https://21.dev"],
                fieldData: VitalsBaseline.FieldData(crux: crux, edgeTtfb: [edge]),
                lab: VitalsBaseline.Lab(observatory: [observatory], pagespeed: [pagespeed]),
                pageSet: ["https://21.dev/"]
            )
        }

        let cruxError = CruxOriginResult(origin: "https://21.dev", formFactor: .all, status: .error, detail: "HTTP 500")
        let observatoryError = ObservatoryPageResult(
            url: "https://21.dev/", testId: nil, region: "us-central1", error: "quota exhausted",
            mobile: .failure("quota exhausted"), desktop: .failure("quota exhausted")
        )
        let pagespeedError = PageLabResult(
            url: "https://21.dev/",
            mobile: .failure("HTTP 500", targetSampleCount: 1),
            desktop: .failure("HTTP 500", targetSampleCount: 1)
        )
        let cases: [(String, VitalsBaseline)] = [
            ("CrUX error", baseline(
                crux: [cruxError] + sufficientCrux.dropFirst(),
                observatory: validObservatory,
                pagespeed: validPagespeed
            )),
            ("Observatory failure", baseline(
                crux: sufficientCrux,
                observatory: observatoryError,
                pagespeed: validPagespeed
            )),
            ("PageSpeed failure", baseline(
                crux: sufficientCrux,
                observatory: validObservatory,
                pagespeed: pagespeedError
            )),
        ]

        for (name, baseline) in cases {
            #expect(throws: EncodingError.self, "\(name) must not encode as complete") {
                _ = try VitalsJSON.encoder.encode(baseline)
            }
        }

        // Positive control: the shared scaffolding with only valid rows
        // must encode as complete — otherwise the negative cases above
        // could be passing for an unrelated scaffolding defect.
        let control = baseline(
            crux: sufficientCrux,
            observatory: validObservatory,
            pagespeed: validPagespeed
        )
        #expect(try VitalsJSON.decoder.decode(
            VitalsBaseline.self,
            from: VitalsJSON.encoder.encode(control)
        ) == control)
    }

    @Test("gap identifiers are lowercase ASCII slugs — anything looser fails both coding boundaries")
    func gapIdentifiersMustBeSlugs() throws {
        // Gap ids render verbatim inside the digest's code spans and join
        // the committed artifact's stable vocabulary, so the model pins
        // their shape: lowercase alphanumeric segments joined by single
        // hyphens. A looser id could carry an interior line break — a
        // column-one marker in waiting — or a backtick ending the span.
        for invalid in [
            "Crux",                        // case noise
            "crux field",                  // whitespace
            "crux\r\ninjected",            // interior line break
            "x\n<!-- GENERATED -->\ny",    // a marker in waiting
            "cr`ux",                       // ends the digest's code span
            "-crux", "crux-", "crux--in--field", // hyphen edges and doubles
            "",
        ] {
            let baseline = VitalsBaseline(status: .pending, origins: ["https://21.dev"], gaps: [invalid])
            #expect(throws: EncodingError.self, "gap id '\(invalid)' must not encode") {
                _ = try VitalsJSON.encoder.encode(baseline)
            }
        }
        // The measured-run vocabulary — lowercase slugs, digits included —
        // round-trips untouched. Pending artifacts may carry only `gsc-cwv`,
        // so this shape test uses a measured partial root.
        let valid = VitalsBaseline(
            generatedAt: Date(timeIntervalSince1970: 1_763_500_000),
            status: .partial, origins: ["https://21.dev"],
            pageSet: ["https://21.dev/"],
            gaps: ["crux", "gsc-cwv", "inp-field", "http2"])
        let data = try VitalsJSON.encoder.encode(valid)
        #expect(try VitalsJSON.decoder.decode(VitalsBaseline.self, from: data) == valid)
        // Decoding rejects what encoding refuses — the rule is symmetric.
        let wire = Data("""
        {"schemaVersion": 2, "generatedAt": null, "status": "pending", "origins": [], "fieldData": {"crux": [], "edgeTtfb": []}, "lab": {"observatory": [], "pagespeed": []}, "pageSet": [], "gaps": ["Crux"], "notes": []}
        """.utf8)
        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(VitalsBaseline.self, from: wire)
        }
    }

    @Test("notes are unique nonempty findings without ragged edges")
    func notesMustBeNonemptyUniqueCanonical() throws {
        // Notes are maintainer-authored free text — interior line breaks
        // are legitimate multi-line prose — but an empty note renders a
        // degenerate bullet and a duplicate is a copy-paste error, so the
        // artifact refuses both at the boundary.
        for (name, notes) in [
            ("leading or trailing whitespace", [" trailing"]),
            ("empty", [""]),
            ("whitespace-only", ["  \n "]),
            ("duplicate", ["same finding", "same finding"]),
        ] {
            let baseline = VitalsBaseline(status: .pending, notes: notes)
            #expect(throws: EncodingError.self, "\(name) notes must not encode") {
                _ = try VitalsJSON.encoder.encode(baseline)
            }
        }
        // Interior line breaks stay legal — multi-line notes are deliberate.
        let multiLine = VitalsBaseline(status: .pending, notes: ["first\nsecond"])
        #expect(throws: Never.self) {
            _ = try VitalsJSON.encoder.encode(multiLine)
        }
    }

    @Test("a future schemaVersion is rejected, not silently read")
    func futureSchemaVersionRejected() throws {
        let data = Data(#"{"schemaVersion": 3, "generatedAt": null, "status": "pending", "origins": [], "fieldData": {"crux": [], "edgeTtfb": []}, "lab": {"observatory": [], "pagespeed": []}, "pageSet": [], "gaps": [], "notes": []}"#.utf8)
        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(VitalsBaseline.self, from: data)
        }
    }
}
