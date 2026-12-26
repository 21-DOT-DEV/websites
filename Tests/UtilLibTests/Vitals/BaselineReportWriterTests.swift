//
//  BaselineReportWriterTests.swift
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

/// FR-006 — the writer's rendered content: deterministic JSON bytes, the
/// pending and measured digest bodies, and validation ordering. The marker
/// contract has its own suite in `BaselineReportWriterSpliceTests`.
@Suite("Vitals — BaselineReportWriter")
struct VitalsBaselineReportWriterTests {
    // MARK: - Pending body

    @Test("pending baseline renders the pending body")
    func pendingBody() throws {
        let baseline = VitalsBaseline(
            status: .pending,
            origins: ["https://21.dev"],
            gaps: ["crux", "inp-field"],
            notes: ["run the credentialed baseline"]
        )
        let rendered = try render(baseline)
        #expect(rendered.markdown.contains("**Status: PENDING — no credentialed run yet.**"))
        #expect(rendered.markdown.contains("*(pending — no measurements yet)*"))
        #expect(rendered.markdown.contains("- `crux`"))
        #expect(rendered.markdown.contains("- run the credentialed baseline"))
        // A pending artifact has no per-sample evidence to point at.
        #expect(!rendered.markdown.contains("[baseline.json](baseline.json)"))
        #expect(!rendered.markdown.contains("## PageSpeed Insights"))
        #expect(!rendered.markdown.contains("## CrUX field populations"))
    }

    // MARK: - Measured body content

    @Test("measured status line carries the generation timestamp")
    func measuredStatusLine() throws {
        let markdown = try render(BaselineReportWriterFixtures.measuredBaseline()).markdown
        #expect(markdown.contains("**Status: PARTIAL — generated 2026-01-01T00:00:00Z.**"))
    }

    @Test("the digest links to baseline.json for per-sample evidence")
    func digestLinksToEvidence() throws {
        let markdown = try render(BaselineReportWriterFixtures.mixedMeasuredBaseline()).markdown
        #expect(markdown.contains("[baseline.json](baseline.json)"))
    }

    @Test("PSI table shows median, coverage, and spread per metric")
    func psiTableContent() throws {
        let markdown = try render(BaselineReportWriterFixtures.mixedMeasuredBaseline()).markdown
        // Upper medians of two samples take the larger value; coverage 2/5;
        // spread is the observed min–max.
        #expect(markdown.contains("| https://21.dev/ | mobile | 2000 (2/5, 1700–2000) |"))
        #expect(markdown.contains("0.03 (2/5, 0.01–0.03)"))
        #expect(markdown.contains("90 (2/5, 84–90)"))
        // TBT errored in one sample: coverage degrades per metric to 1/5.
        #expect(markdown.contains("100 (1/5, 100–100)"))
    }

    @Test("absent measurements render as dashes, never zero")
    func absentMeasurementsAreDashes() throws {
        let markdown = try render(BaselineReportWriterFixtures.mixedMeasuredBaseline()).markdown
        // The desktop cell failed outright: seven dashes and no zeros.
        #expect(markdown.contains("| https://21.dev/ | desktop | — | — | — | — | — | — | — |"))
        // Observatory mobile only recorded LCP, CLS, and a score.
        #expect(markdown.contains("| https://21.dev/ | mobile | 1900 | 0.02 | — | — | — | — | 88 | — |"))
    }

    @Test("a failed PSI cell prints its error text")
    func failedCellPrintsError() throws {
        let markdown = try render(BaselineReportWriterFixtures.mixedMeasuredBaseline()).markdown
        let lines = markdown.split(separator: "\n").map(String.init)
        let healthRow = try #require(lines.first { $0.hasPrefix("| https://21.dev/ | desktop |") && $0.contains("HTTP 500") })
        #expect(healthRow.contains(#"{"error":{"code":500}}"#))
        #expect(healthRow.contains("0/5"))
    }

    @Test("sampling health counts rejected attempts, warnings, and audit errors")
    func samplingHealthCounts() throws {
        let markdown = try render(BaselineReportWriterFixtures.mixedMeasuredBaseline()).markdown
        // 2 samples of 5 targeted, 2 rejected attempts, 1 warning across all
        // samples, 1 audit error across all samples.
        #expect(markdown.contains("| https://21.dev/ | mobile | 2/5 | 2 | 1 | 1 | — |"))
    }

    @Test("CrUX and edge rows render their recorded outcomes")
    func cruxAndEdgeRows() throws {
        let markdown = try render(BaselineReportWriterFixtures.mixedMeasuredBaseline()).markdown
        #expect(markdown.contains("| https://21.dev | all | available | 2100 | 180 | 0.04 | 1100 | 600 | 2026-11-02 – 2026-11-29 | d 10% · p 90% |"))
        #expect(markdown.contains("insufficient — not enough traffic"))
        #expect(markdown.contains("| 21.dev | 7 | 1500 | 210/480/900 | 260/520/990 | available |"))
    }

    @Test("Observatory results are labeled single-run and print failure text")
    func observatoryRows() throws {
        let markdown = try render(BaselineReportWriterFixtures.mixedMeasuredBaseline()).markdown
        #expect(markdown.contains("single vendor report"))
        #expect(markdown.contains("| https://21.dev/ | desktop | — | — | — | — | — | — | — | scan INCONCLUSIVE |"))
    }

    @Test("negative zero renders as zero, never with a sign")
    func negativeZeroRendersUnsigned() throws {
        // IEEE -0.0 equals 0, so it passes the artifact's non-negative
        // validation — but printf-style formatting prints its sign.
        let baseline = VitalsBaseline(
            generatedAt: Date(timeIntervalSince1970: 1_767_225_600),
            status: .partial,
            origins: ["https://21.dev"],
            fieldData: VitalsBaseline.FieldData(
                crux: [CruxOriginResult(
                    origin: "https://21.dev", formFactor: .all, status: .available,
                    p75: .init(lcpMs: 100),
                    deviceMix: .init(desktop: -0.0)
                )]
            ),
            lab: VitalsBaseline.Lab(
                observatory: [ObservatoryPageResult(
                    url: "https://21.dev/", testId: "abc123", region: "us-east-1", error: nil,
                    mobile: .metrics(LabMetrics(cls: -0.0)),
                    desktop: .metrics(LabMetrics(lcpMs: 100))
                )]
            ),
            pageSet: ["https://21.dev/"]
        )
        let markdown = try render(baseline).markdown
        #expect(markdown.contains("| https://21.dev/ | mobile | — | 0 | — | — | — | — | — | — |"))
        #expect(markdown.contains("d 0%"))
        #expect(!markdown.contains("d -0%"))
        #expect(!markdown.contains("| — | -0 |"))
    }

    @Test("gaps and notes render as lists")
    func gapsAndNotesRender() throws {
        let markdown = try render(BaselineReportWriterFixtures.mixedMeasuredBaseline()).markdown
        #expect(markdown.contains("## Gaps"))
        #expect(markdown.contains("- `inp-field`"))
        #expect(markdown.contains("- `crux`"))
        #expect(markdown.contains("## Notes"))
        #expect(markdown.contains("- vendor text with a pipe | inside"))
    }

    @Test("a pipe inside table-cell text is escaped rather than splitting the row")
    func pipesInCellsAreEscaped() throws {
        // Concise evidence text legitimately carries pipes — they survive
        // artifact validation, so the digest must escape them in every cell.
        let baseline = VitalsBaseline(
            generatedAt: Date(timeIntervalSince1970: 1_767_225_600),
            status: .partial,
            origins: ["https://21.dev"],
            fieldData: VitalsBaseline.FieldData(
                crux: [CruxOriginResult(
                    origin: "https://21.dev", formFactor: .phone,
                    status: .insufficient, detail: "traffic split | low"
                )]
            ),
            lab: VitalsBaseline.Lab(
                observatory: [ObservatoryPageResult(
                    url: "https://21.dev/", testId: "abc123", region: "us-east-1", error: nil,
                    mobile: .metrics(LabMetrics(lcpMs: 900)),
                    desktop: .failure("net::ERR | pipe")
                )],
                pagespeed: [PageLabResult(
                    url: "https://21.dev/",
                    mobile: .failure("HTTP 500 | upstream", targetSampleCount: 5),
                    desktop: .failure("no valid PSI analyses", targetSampleCount: 5)
                )]
            ),
            pageSet: ["https://21.dev/"]
        )
        let markdown = try render(baseline).markdown
        #expect(markdown.contains(#"HTTP 500 \| upstream"#))
        #expect(markdown.contains(#"net::ERR \| pipe"#))
        #expect(markdown.contains(#"insufficient — traffic split \| low"#))
        // No row carries the raw pipe inside its text — the only unescaped
        // pipes are the cell separators themselves.
        #expect(!markdown.contains("HTTP 500 | upstream"))
    }

    @Test("backslashes and inline Markdown punctuation in cells cannot split rows or render live")
    func markdownActiveTextInCellsIsEscaped() throws {
        // A pre-existing `\|` must not combine with pipe escaping into an
        // escaped backslash plus a live delimiter, and network-sourced
        // prose must not render as links, emphasis, or code spans in the
        // committed digest.
        let baseline = VitalsBaseline(
            generatedAt: Date(timeIntervalSince1970: 1_767_225_600),
            status: .partial,
            origins: ["https://21.dev"],
            lab: VitalsBaseline.Lab(
                observatory: [ObservatoryPageResult(
                    url: "https://21.dev/", testId: "abc123", region: "us-east-1", error: nil,
                    mobile: .metrics(LabMetrics(lcpMs: 900)),
                    desktop: .failure(#"a\|b [x](https://21.dev) *em* `c`"#)
                )]
            ),
            pageSet: ["https://21.dev/"]
        )
        let markdown = try render(baseline).markdown
        let lines = markdown.split(separator: "\n").map(String.init)
        // The doubled backslash keeps the original literal, and the pipe
        // after it is escaped in its own right — every parser family then
        // reads one cell, not two.
        let row = try #require(lines.first { $0.contains(#"a\\\|b"#) })
        #expect(row.contains(#"\[x\](https://21.dev)"#))
        #expect(row.contains(#"\*em\*"#))
        #expect(row.contains(#"\`c\`"#))
        // The structural assertion: stripping escaped pipes leaves exactly
        // the Observatory row's eleven delimiter pipes — nothing in the
        // error text can split the row.
        let delimitersOnly = row.replacingOccurrences(of: "\\|", with: "")
        #expect(delimitersOnly.filter { $0 == "|" }.count == 11)
    }

    @Test("Observatory rows combine page-level and per-report failure text, once when identical")
    func observatoryErrorCombination() throws {
        // A poll-level failure can coincide with per-report failures: the
        // row prints both, but never repeats text they share.
        let baseline = VitalsBaseline(
            generatedAt: Date(timeIntervalSince1970: 1_767_225_600),
            status: .partial,
            origins: ["https://21.dev"],
            lab: VitalsBaseline.Lab(
                observatory: [ObservatoryPageResult(
                    url: "https://21.dev/", testId: "abc123", region: "us-east-1",
                    error: "poll timed out",
                    mobile: .failure("scan INCONCLUSIVE"),
                    desktop: .failure("poll timed out")
                )]
            ),
            pageSet: ["https://21.dev/"]
        )
        let markdown = try render(baseline).markdown
        #expect(markdown.contains("| https://21.dev/ | mobile | — | — | — | — | — | — | — | scan INCONCLUSIVE · poll timed out |"))
        #expect(markdown.contains("| https://21.dev/ | desktop | — | — | — | — | — | — | — | poll timed out |"))
        #expect(!markdown.contains("poll timed out · poll timed out"))
    }

    // MARK: - JSON encoding bytes

    @Test("JSON keys are sorted at the top level and inside nested objects")
    func jsonKeysAreSorted() throws {
        let json = try render(BaselineReportWriterFixtures.mixedMeasuredBaseline()).json
        // Depth-one keys sit at a two-space indent in the pretty-printed
        // output; nested keys are indented further, so this prefix selects
        // exactly the top level — `status` also appears nested inside CrUX
        // entries, which first-occurrence offsets would misplace.
        let topLevelKeys = json.split(separator: "\n").compactMap { line -> String? in
            guard line.hasPrefix("  \"") else { return nil }
            let rest = line.dropFirst(3)
            guard let end = rest.firstIndex(of: "\"") else { return nil }
            return String(rest[..<end])
        }
        #expect(topLevelKeys == ["fieldData", "gaps", "generatedAt", "lab", "notes", "origins", "pageSet", "schemaVersion", "status"])
        #expect(topLevelKeys == topLevelKeys.sorted())
        let observatoryIndex = try #require(json.range(of: "\"observatory\"")?.lowerBound)
        let pagespeedIndex = try #require(json.range(of: "\"pagespeed\"")?.lowerBound)
        #expect(observatoryIndex < pagespeedIndex)
    }

    @Test("JSON ends with exactly one trailing newline and no carriage returns")
    func jsonTrailingNewline() throws {
        let json = try render(BaselineReportWriterFixtures.mixedMeasuredBaseline()).json
        #expect(json.hasSuffix("\n"))
        #expect(!json.hasSuffix("\n\n"))
        #expect(!json.contains("\r"))
    }

    @Test("JSON leaves forward slashes unescaped")
    func jsonSlashesUnescaped() throws {
        let json = try render(BaselineReportWriterFixtures.mixedMeasuredBaseline()).json
        #expect(json.contains("https://21.dev"))
        #expect(!json.contains("https:\\/"))
    }

    @Test("render is byte-identical across runs")
    func renderIsDeterministic() throws {
        let first = try render(BaselineReportWriterFixtures.mixedMeasuredBaseline())
        let second = try render(BaselineReportWriterFixtures.mixedMeasuredBaseline())
        let third = try render(BaselineReportWriterFixtures.mixedMeasuredBaseline())
        #expect(first.json == second.json)
        #expect(second.json == third.json)
        #expect(first.markdown == second.markdown)
        #expect(second.markdown == third.markdown)
    }

    @Test("writer output decodes back to the exact baseline, JSON text in error detail included")
    func roundTripThroughWriterOutput() throws {
        let baseline = BaselineReportWriterFixtures.mixedMeasuredBaseline()
        let rendered = try render(baseline)
        let decoded = try JSONDecoder().decode(VitalsBaseline.self, from: Data(rendered.json.utf8))
        #expect(decoded == baseline)
        // The cell error carries raw JSON text — slashes, quotes, and braces
        // survive the round trip byte for byte.
        #expect(decoded.lab.pagespeed.first?.desktop.error == #"HTTP 500 {"error":{"code":500}}"#)
    }

    // MARK: - Validation ordering

    @Test("an inconsistent baseline fails at JSON encoding before any Markdown exists")
    func validationFailurePrecedesMarkdown() {
        // A pending baseline may not carry a generation date — the artifact
        // invariant is enforced by the model's own encoding validation.
        let broken = VitalsBaseline(
            generatedAt: Date(timeIntervalSince1970: 1_767_225_600),
            status: .pending,
            origins: ["https://21.dev"]
        )
        #expect {
            // The input carries no marker at all: if Markdown rendering or
            // splicing ran first, this would throw a splice error instead.
            try BaselineReportWriter.render(baseline: broken, existingMarkdown: "no marker here at all")
        } throws: { error in
            guard case EncodingError.invalidValue = error else { return false }
            return true
        }
    }

    // MARK: - Helpers

    /// Renders against the seed template: the common case for content tests.
    private func render(_ baseline: VitalsBaseline) throws -> (json: String, markdown: String) {
        try BaselineReportWriter.render(baseline: baseline, existingMarkdown: BaselineReportWriter.seedTemplate)
    }
}
