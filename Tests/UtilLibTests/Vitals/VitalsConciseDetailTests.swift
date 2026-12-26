//
//  VitalsConciseDetailTests.swift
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

/// The schema commits every detail string as whitespace-collapsed single-line
/// text of at most 240 characters. Composition sites that embed bounded
/// vendor prose inside a longer sentence — stop causes, cell errors, HTTP
/// status prefixes — must re-cap the composite at construction, or a verbose
/// but legitimate vendor detail produces artifact rows the encoder rejects,
/// and the run's whole evidence is lost with them.
@Suite("Vitals — concise detail construction and validation")
struct VitalsConciseDetailTests {

    private let page = "https://21.dev/"
    private let secondPage = "https://docs.21.dev/"
    /// A vendor detail exactly at the concise cap — the worst legitimate
    /// input, because `conciseDetail` truncates verbose prose to exactly
    /// this length rather than merely allowing it.
    private let verboseDetail = String(repeating: "x", count: 240)

    @Test("never-started cell errors stay encodable when the stop cause embeds verbose vendor prose")
    func psiNeverStartedCellErrorWithinCap() async throws {
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 1,
            maximumConcurrentAttempts: 1,
            maximumTransientAttemptsPerSlot: 1
        ))
        for strategy in [PageSpeedService.Strategy.mobile, .desktop] {
            for url in [page, secondPage] {
                harness.enqueue(PageSpeedMeasurementTarget(pageURL: url, strategy: strategy), [
                    psiFailure(verboseDetail, transient: true, rateLimited: true)
                ])
            }
        }

        let report = try await harness.coordinator.measure(pages: [page, secondPage])
        let cells = report.results.flatMap { [$0.mobile, $0.desktop] }
        let unattempted = cells.filter { $0.rejectedAttempts.isEmpty }
        #expect(!unattempted.isEmpty, "the stop must leave cells that never started")
        for cell in cells {
            if let error = cell.error {
                #expect(error.count <= 240, "cell error of \(error.count) characters overflows the cap")
            }
            #expect(throws: Never.self) {
                _ = try VitalsJSON.encoder.encode(cell)
            }
        }
    }

    @Test("cut-short cell errors stay encodable when the stop cause embeds verbose vendor prose")
    func psiCutShortCellErrorWithinCap() async throws {
        // One over-budget Retry-After trips the stop on the first attempt;
        // with a second slot still owed, the loop-top check cuts the cell
        // short — the branch carrying the bare stop cause. (With exactly one
        // slot owed there is nothing to cut short: the failed slot completes
        // the cell's inventory normally.)
        let harness = CoordinatorHarness(configuration: PageSpeedMeasurementConfiguration(
            targetSampleCount: 2,
            maximumConcurrentAttempts: 1
        ))
        let target = PageSpeedMeasurementTarget(pageURL: page, strategy: .mobile)
        harness.enqueue(target, [
            psiFailure(verboseDetail, transient: true, retryAfter: 300)
        ])

        let report = try await harness.coordinator.measure(pages: [page])
        let mobile = try #require(report.results.first?.mobile)
        #expect(mobile.rejectedAttempts.count == 1)
        let error = try #require(mobile.error)
        #expect(error.count <= 240, "cut-short error of \(error.count) characters overflows the cap")
        #expect(error.hasPrefix("server-requested retry beyond run budget"), "the cause context survives capping")
        #expect(throws: Never.self) {
            _ = try VitalsJSON.encoder.encode(mobile)
        }
    }

    @Test("CrUX never-started details stay within the cap when the stop cause embeds verbose vendor prose")
    func cruxNeverStartedDetailWithinCap() async throws {
        let coordinator = CruxMeasurementCoordinator(
            apiKey: "test-key",
            configuration: CruxMeasurementConfiguration(
                maximumConcurrentQueries: 1,
                maximumTransientAttemptsPerQuery: 1
            ),
            operation: { _ in
                CruxQueryOutcome(
                    result: CruxOriginResult(
                        origin: "https://21.dev",
                        formFactor: .all,
                        status: .error,
                        detail: verboseDetail
                    ),
                    rejectionClass: .rateLimited,
                    retryAfter: nil
                )
            },
            sleep: { _ in },
            jitter: { 0.5 }
        )

        let report = try await coordinator.measure(origins: ["https://21.dev", "https://docs.21.dev"])
        let unattempted = report.results.filter { $0.detail?.hasPrefix("not attempted") == true }
        #expect(!unattempted.isEmpty, "the stop must leave populations that never started")
        for result in report.results {
            if let detail = result.detail {
                #expect(detail.count <= 240, "CrUX detail of \(detail.count) characters overflows the cap")
            }
        }
    }

    @Test("an HTTP error prefix on verbose GraphQL prose stays within the cap")
    func edgeParserStatusPrefixedDetailWithinCap() {
        let verboseMessage = String(repeating: "y", count: 400)
        let data = Data((#"{"errors": [{"message": ""# + verboseMessage + #""}]}"#).utf8)

        let result = ObservatoryService.parseEdgeTtfb(
            data: data, host: "21.dev", windowDays: 28, httpStatus: 500)

        let detail = try? #require(result.detail)
        #expect(detail?.count ?? 0 <= 240, "edge detail of \(detail?.count ?? 0) characters overflows the cap")
        #expect(detail?.hasPrefix("HTTP 500: ") == true, "the status context survives capping")
    }

    @Test("CrUX rows reject over-length details at both coding boundaries")
    func cruxDetailValidation() throws {
        let row = CruxOriginResult(
            origin: "https://21.dev", formFactor: .all,
            status: .error, detail: String(repeating: "z", count: 300))
        #expect(throws: EncodingError.self) {
            _ = try VitalsJSON.encoder.encode(row)
        }
        let wire = #"{"origin":"https://21.dev","formFactor":"all","status":"error","detail":""#
            + String(repeating: "z", count: 300) + #""}"#
        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(CruxOriginResult.self, from: Data((wire).utf8))
        }
    }

    @Test("edge rows reject over-length details at both coding boundaries")
    func edgeDetailValidation() throws {
        let row = EdgeTtfbResult(
            host: "21.dev", status: .unavailable,
            detail: String(repeating: "z", count: 300))
        #expect(throws: EncodingError.self) {
            _ = try VitalsJSON.encoder.encode(row)
        }
        let wire = #"{"host":"21.dev","status":"unavailable","detail":""#
            + String(repeating: "z", count: 300) + #""}"#
        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(EdgeTtfbResult.self, from: Data((wire).utf8))
        }
    }

    @Test("control characters fail concise validation at both coding boundaries")
    func controlCharactersRejected() throws {
        // ANSI escapes and other control bytes are not evidence prose —
        // pipe escaping does not neutralize them, so committed they would
        // act on the terminal of whoever views the digest. Validation
        // rejects them rather than trusting every consumer to strip.
        let row = CruxOriginResult(
            origin: "https://21.dev", formFactor: .all,
            status: .error, detail: "failure \u{1B}[31m in red")
        #expect(throws: EncodingError.self) {
            _ = try VitalsJSON.encoder.encode(row)
        }
        let wire = #"{"origin":"https://21.dev","formFactor":"all","status":"error","detail":"failure \u001b[31m in red"}"#
        #expect(throws: DecodingError.self) {
            _ = try VitalsJSON.decoder.decode(CruxOriginResult.self, from: Data(wire.utf8))
        }
    }

    @Test("vendor prose carrying control bytes is stripped to clean concise text at construction")
    func vendorControlCharactersStrippedAtConstruction() throws {
        // The constructor strips control bytes rather than refusing the
        // evidence outright: the visible remnants stay in the committed
        // text, inert in any terminal, and the row stays encodable.
        let data = Data(#"{"errors": [{"message": "denied \u001b[31m in red"}]}"#.utf8)
        let result = ObservatoryService.parseEdgeTtfb(
            data: data, host: "21.dev", windowDays: 28, httpStatus: 200)
        let detail = try #require(result.detail)
        #expect(!detail.contains("\u{1B}"))
        #expect(detail.contains("[31m in red"))
        #expect(throws: Never.self) {
            _ = try VitalsJSON.encoder.encode(result)
        }
    }

}
