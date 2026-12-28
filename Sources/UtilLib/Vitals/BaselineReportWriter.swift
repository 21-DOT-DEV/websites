//
//  BaselineReportWriter.swift
//  UtilLib
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// Errors from report rendering or marker splicing. Every case means
/// nothing was produced — the writer never emits a partial artifact.
public enum BaselineReportWriterError: Error, Equatable, Sendable, LocalizedError {
    /// The existing Markdown carries a carriage return — Windows or
    /// classic-Mac line endings, or a stray control byte in maintainer
    /// content — which the byte-preservation contract does not accept.
    case existingMarkdownContainsCarriageReturn
    /// No line in the existing Markdown satisfies the marker rule.
    case missingMarker
    /// More than one marker line exists; splicing could not choose a
    /// region unambiguously. Line numbers are one-based.
    case multipleMarkers(lineNumbers: [Int])
    /// The rendered body itself contains a column-one marker-shaped
    /// line. No current rendering path can produce one — cell-bound
    /// fields are single-line concise text, gap ids are slugs, and note
    /// continuations indent inside their bullet — so the scan is the
    /// splice contract's canary: if a future renderer ever emits
    /// column-one free text, regeneration would corrupt and this refuses
    /// before the corruption reaches the file.
    case generatedBodyContainsMarker
    /// The rendered body carries a carriage return — in practice a note
    /// with embedded Windows line breaks, since artifact text fields are
    /// otherwise concise. Written into `baseline.md` it would make the
    /// next regeneration refuse the file as Windows-formatted.
    case generatedBodyContainsCarriageReturn

    public var errorDescription: String? {
        switch self {
        case .existingMarkdownContainsCarriageReturn:
            return "baseline.md contains a carriage return — Windows or classic-Mac line endings, or a stray control byte; convert it to LF before regenerating"
        case .missingMarker:
            return "baseline.md has no `<!-- GENERATED … -->` marker line at column one; restore the marker or reseed the file"
        case .multipleMarkers(let lineNumbers):
            let list = lineNumbers.map(String.init).joined(separator: ", ")
            return "baseline.md has several `<!-- GENERATED … -->` marker lines (lines \(list)); exactly one is required"
        case .generatedBodyContainsMarker:
            return "the generated body contains a marker-shaped line at column one — inspect the artifact's free-text fields for `<!-- GENERATED`"
        case .generatedBodyContainsCarriageReturn:
            return "the generated body contains a carriage return — check notes for embedded Windows line breaks; written out, it would make the next regeneration refuse baseline.md"
        }
    }
}

/// Renders the committed vitals artifacts: deterministic `baseline.json`
/// bytes and the generated `baseline.md` body below its marker.
///
/// The writer is pure — no file access and no clock. File ownership
/// (folder checks, seeding, overwrite refusal, atomic writes) belongs to
/// the command layer. The marker contract: a marker is a line that starts
/// at column one with `<!-- GENERATED` plus a space and ends with `-->`.
/// Exactly one must exist; everything up to and including it is preserved
/// byte for byte, everything below is replaced.
public enum BaselineReportWriter {
    /// The minimal `baseline.md` seeded when the output folder has none —
    /// blank maintainer readings, no recorded decisions, one marker line.
    public static let seedTemplate = """
    # CWV baseline — recorded observation

    Regenerate with `nocorrect swift run util vitals baseline`. Do not edit by
    hand below the GENERATED marker — the writer owns everything below it;
    maintainer-maintained fields live above the marker.

    ## Maintainer-maintained readings

    | Reading | Status | Date | Notes |
    |---|---|---|---|
    | Search Console CWV report — 21.dev | ☐ checked | — | |
    | Search Console CWV report — docs.21.dev | ☐ checked | — | |
    | Ahrefs Site Audit + PSI key — 21.dev | ☐ configured | — | |
    | Ahrefs Site Audit + PSI key — docs.21.dev | ☐ configured | — | |

    <!-- GENERATED — everything below is rewritten by `util vitals baseline` -->

    """

    /// Renders both artifacts. JSON is encoded first so the model's own
    /// validation runs before any Markdown exists; a baseline that violates
    /// the artifact invariants throws there and produces nothing.
    ///
    /// - Returns: the exact `baseline.json` bytes (sorted keys, unescaped
    ///   slashes, one trailing newline) and the full spliced `baseline.md`.
    public static func render(
        baseline: VitalsBaseline,
        existingMarkdown: String
    ) throws -> (json: String, markdown: String) {
        let json = try renderJSON(baseline)
        let body = try renderBody(baseline)
        let markdown = try splice(body: body, into: existingMarkdown)
        return (json, markdown)
    }

    // MARK: - JSON

    /// Deterministic JSON bytes: alphabetically sorted keys, pretty-printed,
    /// forward slashes unescaped, exactly one trailing newline. Encoding
    /// runs the model's artifact validation.
    private static func renderJSON(_ baseline: VitalsBaseline) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(baseline)
        return String(decoding: data, as: UTF8.self) + "\n"
    }

    // MARK: - Marker splicing

    /// Whether a line satisfies the marker rule: column one, the
    /// `<!-- GENERATED` prefix plus a space, `-->` closing the same line.
    private static func isMarkerLine(_ line: String) -> Bool {
        line.hasPrefix("<!-- GENERATED ") && line.hasSuffix("-->")
    }

    /// Validates maintainer Markdown before a long measurement run starts.
    /// The same marker and carriage-return rules are enforced again during
    /// rendering; this preflight exists so a broken file fails before
    /// credentials or network work rather than hours later.
    public static func validateExistingMarkdown(_ existing: String) throws {
        _ = try markerEnd(in: existing)
    }

    /// Splices `body` below the single marker line, preserving everything
    /// through the marker byte for byte and replacing everything below it.
    private static func splice(body: String, into existing: String) throws -> String {
        let markerEnd = try markerEnd(in: existing)
        var prefix = String(existing[existing.startIndex..<markerEnd])
        if !prefix.hasSuffix("\n") {
            // A truncated file ending exactly at the marker still needs the
            // line terminator so the splice stays idempotent.
            prefix += "\n"
        }
        return prefix + body
    }

    /// The index immediately after the single valid marker line, including
    /// its newline when present.
    private static func markerEnd(in existing: String) throws -> String.Index {
        // Byte-level, like the generated-body scan: a pair-wise search
        // would miss lone carriage returns, whose lines the scan below
        // cannot split — and whose bytes byte-preservation would carry
        // into every regeneration.
        guard !existing.utf8.contains(0x0D) else {
            throw BaselineReportWriterError.existingMarkdownContainsCarriageReturn
        }

        var markerLines: [(number: Int, end: String.Index)] = []
        var lineStart = existing.startIndex
        var lineNumber = 1
        while lineStart < existing.endIndex {
            let lineEnd = existing[lineStart...].firstIndex(of: "\n") ?? existing.endIndex
            if isMarkerLine(String(existing[lineStart..<lineEnd])) {
                let end = lineEnd == existing.endIndex ? lineEnd : existing.index(after: lineEnd)
                markerLines.append((lineNumber, end))
            }
            guard lineEnd < existing.endIndex else { break }
            lineStart = existing.index(after: lineEnd)
            lineNumber += 1
        }

        guard let first = markerLines.first else {
            throw BaselineReportWriterError.missingMarker
        }
        guard markerLines.count == 1 else {
            throw BaselineReportWriterError.multipleMarkers(lineNumbers: markerLines.map(\.number))
        }
        return first.end
    }

    // MARK: - Markdown body

    /// The generated body as blocks separated by blank lines, starting with
    /// the blank line that follows the marker and ending with one newline.
    private static func renderBody(_ baseline: VitalsBaseline) throws -> String {
        var blocks: [String] = []
        switch baseline.status {
        case .pending:
            blocks.append("**Status: PENDING — no credentialed run yet.**")
            blocks.append("*(pending — no measurements yet)*")
        case .partial, .complete:
            var statusLine = "**Status: \(baseline.status.rawValue.uppercased())"
            if let generatedAt = baseline.generatedAt {
                statusLine += " — generated \(ISO8601DateFormatter().string(from: generatedAt))"
            }
            blocks.append(statusLine + ".**")
            blocks.append(
                "Per-sample evidence — analysis timestamps, verbatim warnings, and audit error text — "
                    + "lives in [baseline.json](baseline.json)."
            )
            blocks.append(pageSpeedSection(baseline.lab.pagespeed))
            blocks.append(observatorySection(baseline.lab.observatory))
            blocks.append(cruxSection(baseline.fieldData.crux))
            blocks.append(edgeSection(baseline.fieldData.edgeTtfb))
        }
        if !baseline.gaps.isEmpty {
            blocks.append("## Gaps\n\n" + baseline.gaps.map { "- `\($0)`" }.joined(separator: "\n"))
        }
        if !baseline.notes.isEmpty {
            blocks.append("## Notes\n\n" + baseline.notes.map(bulletItem).joined(separator: "\n"))
        }

        let body = "\n" + blocks.joined(separator: "\n\n") + "\n"
        // Byte-level, ahead of the marker scan: Swift treats a Windows
        // line break as one character, so a string-level search can miss
        // it, and the scan below splits only on plain line breaks — it
        // could never see a marker line hiding behind one.
        if body.utf8.contains(0x0D) {
            throw BaselineReportWriterError.generatedBodyContainsCarriageReturn
        }
        for line in body.split(separator: "\n", omittingEmptySubsequences: false) {
            if isMarkerLine(String(line)) {
                throw BaselineReportWriterError.generatedBodyContainsMarker
            }
        }
        return body
    }

    /// PageSpeed digest: one row per page and form factor with median,
    /// coverage, and spread per metric, then the sampling-health table.
    private static func pageSpeedSection(_ pages: [PageLabResult]) -> String {
        let header = """
        ## PageSpeed Insights — repeated lab measurements

        Medians are upper medians over distinct retained analyses, computed independently \
        per metric. Matching results are counted once because a PSI cache replay cannot be \
        ruled out. Cells read `median (coverage, min–max)` — coverage counts the finite values \
        behind that median against the cell's distinct-analysis target.
        """
        guard !pages.isEmpty else { return header + "\n\n*(no rows recorded)*" }

        var table = "| Page | Factor | LCP ms | CLS | TBT ms | FCP ms | SI ms | TTFB ms | Score |\n"
            + "|---|---|---|---|---|---|---|---|---|"
        var health = "| Page | Factor | Samples | Rejected | Warnings | Audit errors | Cell error |\n"
            + "|---|---|---|---|---|---|---|"
        for page in pages {
            for (factor, cell) in [("mobile", page.mobile), ("desktop", page.desktop)] {
                let metrics = cell.metrics
                let coverage = cell.sampling.coverage
                let target = cell.sampling.targetSampleCount
                let cells = [
                    psiCell(median: metrics?.lcpMs, series: coverage.lcpMs, target: target, kind: .milliseconds),
                    psiCell(median: metrics?.cls, series: coverage.cls, target: target, kind: .layoutShift),
                    psiCell(median: metrics?.tbtMs, series: coverage.tbtMs, target: target, kind: .milliseconds),
                    psiCell(median: metrics?.fcpMs, series: coverage.fcpMs, target: target, kind: .milliseconds),
                    psiCell(median: metrics?.speedIndexMs, series: coverage.speedIndexMs, target: target, kind: .milliseconds),
                    psiCell(median: metrics?.ttfbMs, series: coverage.ttfbMs, target: target, kind: .milliseconds),
                    psiCell(
                        median: metrics?.performanceScore.map(Double.init),
                        series: coverage.performanceScore, target: target, kind: .milliseconds
                    ),
                ]
                table += "\n| \(escapeCell(page.url)) | \(factor) | " + cells.joined(separator: " | ") + " |"

                let warnings = cell.samples.reduce(0) { $0 + $1.warnings.count }
                let auditErrors = cell.samples.reduce(0) { $0 + $1.metricErrors.count }
                let cellError = cell.error.map(escapeCell) ?? "—"
                health += "\n| \(escapeCell(page.url)) | \(factor)"
                    + " | \(cell.sampling.sampleCount)/\(target)"
                    + " | \(cell.sampling.rejectedAttemptCount) | \(warnings) | \(auditErrors)"
                    + " | \(cellError) |"
            }
        }
        return header + "\n\n" + table + "\n\n### Sampling health\n\n" + health
    }

    /// Observatory digest: same metric columns, plain single-run values,
    /// failure text in the final column.
    private static func observatorySection(_ pages: [ObservatoryPageResult]) -> String {
        let header = """
        ## Cloudflare Observatory — single-run lab measurements

        One test per page; each form factor is a single vendor report, so treat these as spot \
        checks beside the repeated PageSpeed medians.
        """
        guard !pages.isEmpty else { return header + "\n\n*(no rows recorded)*" }

        var table = "| Page | Factor | LCP ms | CLS | TBT ms | FCP ms | SI ms | TTFB ms | Score | Error |\n"
            + "|---|---|---|---|---|---|---|---|---|---|"
        for page in pages {
            for (factor, result) in [("mobile", page.mobile), ("desktop", page.desktop)] {
                let values: [String]
                if let metrics = result.metrics {
                    values = [
                        metrics.lcpMs.map(formatMilliseconds) ?? "—",
                        metrics.cls.map(formatLayoutShift) ?? "—",
                        metrics.tbtMs.map(formatMilliseconds) ?? "—",
                        metrics.fcpMs.map(formatMilliseconds) ?? "—",
                        metrics.speedIndexMs.map(formatMilliseconds) ?? "—",
                        metrics.ttfbMs.map(formatMilliseconds) ?? "—",
                        metrics.performanceScore.map(String.init) ?? "—",
                    ]
                } else {
                    values = Array(repeating: "—", count: 7)
                }
                let errorText = [result.error, page.error].compactedUnique().map(escapeCell) ?? "—"
                table += "\n| \(escapeCell(page.url)) | \(factor) | " + values.joined(separator: " | ")
                    + " | \(errorText) |"
            }
        }
        return header + "\n\n" + table
    }

    /// CrUX digest: p75 values and provenance per device population.
    private static func cruxSection(_ rows: [CruxOriginResult]) -> String {
        let header = "## CrUX field populations\n\np75 values per device population; collection windows are CrUX's own provenance."
        guard !rows.isEmpty else { return header + "\n\n*(no rows recorded)*" }

        var table = "| Origin | Population | Result | LCP ms | INP ms | CLS | FCP ms | TTFB ms"
            + " | Collection window | Device mix |\n|---|---|---|---|---|---|---|---|---|---|"
        for row in rows {
            let result = row.detail.map { "\(row.status.rawValue) — \(escapeCell($0))" } ?? row.status.rawValue
            let p75 = row.p75
            let window = row.collectionPeriod.map { "\($0.firstDate) – \($0.lastDate)" } ?? "—"
            table += "\n| \(escapeCell(row.origin)) | \(row.formFactor.rawValue) | \(result)"
                + " | \(p75?.lcpMs.map(formatMilliseconds) ?? "—")"
                + " | \(p75?.inpMs.map(formatMilliseconds) ?? "—")"
                + " | \(p75?.cls.map(formatLayoutShift) ?? "—")"
                + " | \(p75?.fcpMs.map(formatMilliseconds) ?? "—")"
                + " | \(p75?.ttfbMs.map(formatMilliseconds) ?? "—")"
                + " | \(window) | \(formatDeviceMix(row.deviceMix)) |"
        }
        return header + "\n\n" + table
    }

    /// Edge-TTFB digest: percentile triples per host.
    private static func edgeSection(_ rows: [EdgeTtfbResult]) -> String {
        let header = "## Edge TTFB — Cloudflare edge observation\n\nPercentile triples read p50/p95/p99 in milliseconds."
        guard !rows.isEmpty else { return header + "\n\n*(no rows recorded)*" }

        var table = "| Host | Window days | Requests | Edge p50/p95/p99 ms | Origin p50/p95/p99 ms | Result |\n"
            + "|---|---|---|---|---|---|"
        for row in rows {
            let result = row.detail.map { "\(row.status.rawValue) — \(escapeCell($0))" } ?? row.status.rawValue
            table += "\n| \(escapeCell(row.host)) | \(row.windowDays)"
                + " | \(row.sampleCount.map(String.init) ?? "—")"
                + " | \(formatTriple(row.p50Ms, row.p95Ms, row.p99Ms))"
                + " | \(formatTriple(row.originP50Ms, row.originP95Ms, row.originP99Ms))"
                + " | \(result) |"
        }
        return header + "\n\n" + table
    }

    // MARK: - Cell formatting

    private enum MetricKind {
        case milliseconds, layoutShift
    }

    /// One PSI digest cell: `median (coverage, min–max)`, or a dash when no
    /// finite value contributed. Missing evidence never becomes zero.
    private static func psiCell(
        median: Double?,
        series: LabMetricCoverage.Series,
        target: Int,
        kind: MetricKind
    ) -> String {
        guard let median, series.sampleCount > 0, let min = series.min, let max = series.max else {
            return "—"
        }
        let format = kind == .layoutShift ? formatLayoutShift : formatMilliseconds
        return "\(format(median)) (\(series.sampleCount)/\(target), \(format(min))–\(format(max)))"
    }

    /// Whole-millisecond display — locale-stable ASCII digits. Full-precision
    /// values remain in `baseline.json`; the digest is for review.
    private static func formatMilliseconds(_ value: Double) -> String {
        String(format: "%.0f", value.unsignedZero)
    }

    /// Layout-shift display with up to three decimals, trailing zeros trimmed.
    private static func formatLayoutShift(_ value: Double) -> String {
        var text = String(format: "%.3f", value.unsignedZero)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }

    /// One percentile triple `p50/p95/p99`; absent values are dashes inside
    /// the triple and an entirely absent triple collapses to one dash.
    private static func formatTriple(_ p50: Double?, _ p95: Double?, _ p99: Double?) -> String {
        guard p50 != nil || p95 != nil || p99 != nil else { return "—" }
        return [p50, p95, p99].map { $0.map(formatMilliseconds) ?? "—" }.joined(separator: "/")
    }

    /// Compact device-mix display, e.g. `d 40% · p 55% · t 5%`.
    private static func formatDeviceMix(_ mix: CruxOriginResult.DeviceMix?) -> String {
        guard let mix else { return "—" }
        let parts = [("d", mix.desktop), ("p", mix.phone), ("t", mix.tablet)].compactMap { label, fraction in
            fraction.map { "\(label) \(String(format: "%.0f%%", $0.unsignedZero * 100))" }
        }
        return parts.isEmpty ? "—" : parts.joined(separator: " · ")
    }

    /// A note bullet: the text with every interior line break continued
    /// inside the list item. Unindented continuation lines would escape
    /// the bullet — a line opening with `## ` renders a heading, `- ` a
    /// new item, and `<!--` without a closing `-->` an HTML block hiding
    /// the rest of the digest. Non-blank continuations indent two spaces
    /// to the bullet's content margin; blank and whitespace-only lines
    /// emit empty so no output line carries trailing whitespace.
    private static func bulletItem(_ text: String) -> String {
        "- " + text
            .split(separator: "\n", omittingEmptySubsequences: false)
            .enumerated()
            .map { index, line in
                if index == 0 { return String(line) }
                return line.allSatisfy(\.isWhitespace) ? "" : "  " + line
            }
            .joined(separator: "\n")
    }

    /// Table-cell escaping for network-sourced prose. Backslashes double
    /// first — each character in one pass — so a pre-existing `\|` cannot
    /// combine with the pipe escaping into an escaped backslash followed
    /// by a live delimiter, which several Markdown parsers would split
    /// on. The remaining set is pipe plus the ASCII punctuation that
    /// opens inline constructs — code spans, emphasis, links, raw HTML,
    /// entity references, strikethrough — so vendor error text renders
    /// literally instead of as live formatting in the committed digest.
    /// Block-level punctuation needs no escaping inside a single-line
    /// cell, and bare URLs autolinking is ordinary text rendering, not
    /// structural injection.
    private static func escapeCell(_ text: String) -> String {
        var result = ""
        result.reserveCapacity(text.count)
        for character in text {
            if "\\`*_[]<!&~|".contains(character) {
                result.append("\\")
            }
            result.append(character)
        }
        return result
    }
}

private extension Double {
    /// Positive zero for display: IEEE `-0.0` compares equal to zero, so
    /// it passes non-negative validation, but printf-style formatting
    /// prints its sign. Validation rejects every other negative value, so
    /// exact-zero normalization is the whole display concern.
    var unsignedZero: Double {
        self == 0 ? 0.0 : self
    }
}

private extension Array where Element == String? {
    /// The non-nil elements, duplicates removed, joined — or nil when empty.
    func compactedUnique() -> String? {
        var seen: [String] = []
        for element in compactMap({ $0 }) where !seen.contains(element) {
            seen.append(element)
        }
        return seen.isEmpty ? nil : seen.joined(separator: " · ")
    }
}
