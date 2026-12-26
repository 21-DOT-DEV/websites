//
//  BaselineReportWriterSpliceTests.swift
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

/// FR-007 — the marker contract: recognition, byte-for-byte preservation,
/// idempotent splicing, rejection shapes, and the seed template's validity.
@Suite("Vitals — BaselineReportWriter splicing")
struct VitalsBaselineReportWriterSpliceTests {
    private let pending = VitalsBaseline.pending(origins: ["https://21.dev"])

    // MARK: Preservation and idempotency

    @Test("everything through the marker line is preserved byte for byte")
    func preservationIsByteForByte() throws {
        let preamble = "# title\n\nunusual   whitespace\tand unicode é ø\n\n"
        let existing = preamble + BaselineReportWriter.seedTemplate
        let rendered = try BaselineReportWriter.render(baseline: pending, existingMarkdown: existing)
        #expect(rendered.markdown.hasPrefix(existing))
    }

    @Test("splicing the same body twice gives identical output")
    func spliceIsIdempotent() throws {
        let once = try BaselineReportWriter.render(baseline: pending, existingMarkdown: BaselineReportWriter.seedTemplate)
        let twice = try BaselineReportWriter.render(baseline: pending, existingMarkdown: once.markdown)
        #expect(twice.markdown == once.markdown)
    }

    @Test("a file ending exactly at the marker still splices idempotently")
    func truncatedMarkerFileSplicesIdempotently() throws {
        // No line terminator after the marker: the splice must supply it,
        // or the first render would miss the blank separator the second
        // render then adds — regeneration would not converge.
        let truncated = "# t\n<!-- GENERATED -->"
        let once = try BaselineReportWriter.render(baseline: pending, existingMarkdown: truncated)
        #expect(once.markdown.contains("-->\n\n"))
        let twice = try BaselineReportWriter.render(baseline: pending, existingMarkdown: once.markdown)
        #expect(twice.markdown == once.markdown)
    }

    @Test("regeneration replaces the previously generated body")
    func regenerationReplacesGeneratedBody() throws {
        let first = try BaselineReportWriter.render(
            baseline: BaselineReportWriterFixtures.measuredBaseline(),
            existingMarkdown: BaselineReportWriter.seedTemplate
        )
        #expect(first.markdown.contains("## PageSpeed Insights"))
        let second = try BaselineReportWriter.render(baseline: pending, existingMarkdown: first.markdown)
        #expect(!second.markdown.contains("## PageSpeed Insights"))
        #expect(second.markdown.contains("*(pending — no measurements yet)*"))
        // Regeneration is idempotent too — the pending body is stable.
        let third = try BaselineReportWriter.render(baseline: pending, existingMarkdown: second.markdown)
        #expect(third.markdown == second.markdown)
    }

    // MARK: Marker recognition errors

    @Test("a file without a marker line is an error")
    func missingMarkerIsError() {
        let noMarker = "# CWV baseline\n\nSome maintainer content, no marker.\n"
        #expect {
            try BaselineReportWriter.render(baseline: pending, existingMarkdown: noMarker)
        } throws: { error in
            guard case .missingMarker = error as? BaselineReportWriterError else { return false }
            return true
        }
    }

    @Test("several marker lines are an error naming every line")
    func severalMarkersAreError() {
        let twoMarkers = "# t\n<!-- GENERATED -- note -->\nmid\n<!-- GENERATED -->\n"
        #expect {
            try BaselineReportWriter.render(baseline: pending, existingMarkdown: twoMarkers)
        } throws: { error in
            guard case let .multipleMarkers(lineNumbers) = error as? BaselineReportWriterError else { return false }
            return lineNumbers == [2, 4]
        }
    }

    @Test("lookalike lines are not markers")
    func lookalikeLinesAreNotMarkers() {
        // Indented, missing the space, missing the closer, or trailing text.
        let lookalikes = """
            # t
              <!-- GENERATED -- note -->
            <!--GENERATED -- note -->
            <!-- GENERATED -- note
            <!-- GENERATED -- note --> trailing

            """
        #expect {
            try BaselineReportWriter.render(baseline: pending, existingMarkdown: lookalikes)
        } throws: { error in
            guard case .missingMarker = error as? BaselineReportWriterError else { return false }
            return true
        }
    }

    @Test("Windows line endings are rejected with their own error")
    func windowsLineEndingsRejected() {
        let crlf = "# t\r\n<!-- GENERATED -- note -->\r\nbody\r\n"
        #expect {
            try BaselineReportWriter.render(baseline: pending, existingMarkdown: crlf)
        } throws: { error in
            guard case .existingMarkdownContainsCarriageReturn = error as? BaselineReportWriterError else { return false }
            return true
        }
    }

    @Test("a file delimited by lone carriage returns is a line-ending error, not a missing marker")
    func loneCarriageReturnLineEndingsRejected() {
        // No plain line break exists in this file at all — a CRLF-only check
        // would misdiagnose it as missingMarker and advise restoring a
        // marker that is present, when the line endings are the problem.
        let crOnly = "# t\r<!-- GENERATED -- note -->\rbody\r"
        #expect {
            try BaselineReportWriter.render(baseline: pending, existingMarkdown: crOnly)
        } throws: { error in
            guard case .existingMarkdownContainsCarriageReturn = error as? BaselineReportWriterError else { return false }
            return true
        }
    }

    @Test("a stray carriage return in maintainer content is rejected rather than preserved")
    func strayCarriageReturnInHeadRejected() {
        // Byte preservation of the head would otherwise carry the byte into
        // every future regeneration — the file must be carriage-return-free
        // on the way in, exactly as the generated body is on the way out.
        let mixed = "# t\n\nstray\rbyte\n\n<!-- GENERATED -- note -->\nold body\n"
        #expect {
            try BaselineReportWriter.render(baseline: pending, existingMarkdown: mixed)
        } throws: { error in
            guard case .existingMarkdownContainsCarriageReturn = error as? BaselineReportWriterError else { return false }
            return true
        }
    }

    @Test("marker-shaped note text renders inert inside the bullet, regeneration converges")
    func markerShapedNoteTextIsInert() throws {
        // Notes are the schema's one free-text field and a newline inside
        // one survives validation — but the indented continuation keeps
        // the injected text inside the list item, away from column one,
        // so the splice scanner sees exactly one marker even across
        // regeneration. That convergence is the contract the generated-
        // body scan backs; the scan itself stays as the canary for any
        // future renderer emitting column-one free text.
        let injected = VitalsBaseline(
            status: .pending,
            origins: ["https://21.dev"],
            notes: ["finding text\n<!-- GENERATED -- injected -->"]
        )
        let once = try BaselineReportWriter.render(baseline: injected, existingMarkdown: BaselineReportWriter.seedTemplate)
        #expect(once.markdown.contains("- finding text\n  <!-- GENERATED -- injected -->"))
        let twice = try BaselineReportWriter.render(baseline: injected, existingMarkdown: once.markdown)
        #expect(twice.markdown == once.markdown)
    }

    // MARK: Seed template

    @Test("the seed template carries exactly one valid marker and blank rows")
    func seedTemplateShape() {
        let template = BaselineReportWriter.seedTemplate
        let markerLines = template.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { $0.hasPrefix("<!-- GENERATED ") }
        #expect(markerLines.count == 1)
        #expect(template.hasPrefix("# "))
        #expect(template.contains("Search Console CWV report"))
        #expect(template.contains("Ahrefs Site Audit"))
        #expect(template.contains("## Maintainer-maintained readings"))
        #expect(template.hasSuffix("\n"))
        #expect(!template.hasSuffix("\n\n"))
    }

    @Test("the seed template splices cleanly for a pending baseline")
    func seedTemplateSplices() throws {
        let rendered = try BaselineReportWriter.render(baseline: pending, existingMarkdown: BaselineReportWriter.seedTemplate)
        #expect(rendered.markdown.hasPrefix(BaselineReportWriter.seedTemplate))
        #expect(rendered.markdown.contains("*(pending — no measurements yet)*"))
    }

    // MARK: Carriage returns in generated content

    @Test("a Windows line break inside a note fails the render")
    func windowsBreakInNoteRejected() {
        let baseline = VitalsBaseline(
            status: .pending,
            origins: ["https://21.dev"],
            notes: ["first\r\nsecond"]
        )
        #expect {
            try BaselineReportWriter.render(baseline: baseline, existingMarkdown: BaselineReportWriter.seedTemplate)
        } throws: { error in
            guard case .generatedBodyContainsCarriageReturn = error as? BaselineReportWriterError else { return false }
            return true
        }
    }

    @Test("a lone carriage return inside a note fails the render")
    func loneCarriageReturnInNoteRejected() {
        let baseline = VitalsBaseline(
            status: .pending,
            origins: ["https://21.dev"],
            notes: ["lone\rbreak"]
        )
        #expect {
            try BaselineReportWriter.render(baseline: baseline, existingMarkdown: BaselineReportWriter.seedTemplate)
        } throws: { error in
            guard case .generatedBodyContainsCarriageReturn = error as? BaselineReportWriterError else { return false }
            return true
        }
    }

    @Test("a note with ordinary line breaks still renders, continuation lines indented")
    func multiLineNoteRenders() throws {
        let baseline = VitalsBaseline(
            status: .pending,
            origins: ["https://21.dev"],
            notes: ["first\nsecond"]
        )
        let rendered = try BaselineReportWriter.render(baseline: baseline, existingMarkdown: BaselineReportWriter.seedTemplate)
        // Two spaces align the continuation with the bullet's content
        // margin — the second line stays inside the list item.
        #expect(rendered.markdown.contains("- first\n  second"))
        // Byte-level: Swift treats a Windows line break as one character,
        // so a string-level search can miss exactly what this guards.
        #expect(!rendered.markdown.utf8.contains(0x0D))
    }

    @Test("a note's continuation lines cannot escape the bullet")
    func noteContinuationLinesStayInBullet() throws {
        // Unindented, a continuation line starting with `## ` or `- `
        // would leave the list item and render as a heading or a new
        // item, and one opening with `<!--` without a closing `-->`
        // would start an HTML block hiding the rest of the digest.
        let baseline = VitalsBaseline(
            status: .pending,
            origins: ["https://21.dev"],
            notes: ["finding\n## not a heading\n- not an item"]
        )
        let rendered = try BaselineReportWriter.render(baseline: baseline, existingMarkdown: BaselineReportWriter.seedTemplate)
        #expect(rendered.markdown.contains("- finding\n  ## not a heading\n  - not an item"))
        #expect(!rendered.markdown.contains("\n## not a heading"))
        #expect(!rendered.markdown.contains("\n- not an item"))
    }
}
