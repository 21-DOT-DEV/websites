//
//  BaselineArtifactFilesTestSupport.swift
//  UtilLibTests
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import UtilLib

/// Helpers for real-filesystem artifact-publication tests. Every directory
/// is unique test-owned temporary state and is removed after the test.

func withTemporaryArtifactDirectory(_ body: (URL) throws -> Void) throws {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("baseline-artifacts-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    try body(directory)
}

func writeTestData(_ data: Data, to url: URL) throws {
    try data.write(to: url)
}

func writeTestText(_ text: String, to url: URL) throws {
    try writeTestData(Data(text.utf8), to: url)
}

func readTestData(_ url: URL) throws -> Data {
    try Data(contentsOf: url)
}

func artifactMarkdownWithManualReading() -> String {
    BaselineReportWriter.seedTemplate.replacingOccurrences(
        of: "<!-- GENERATED — everything below is rewritten by `util vitals baseline` -->",
        with: "Manual reading retained by the maintainer.\n\n<!-- GENERATED — everything below is rewritten by `util vitals baseline` -->"
    )
}

func artifactCompleteBaseline() -> VitalsBaseline {
    VitalsBaseline(
        generatedAt: Date(timeIntervalSince1970: 1_767_225_600),
        status: .complete,
        origins: ["https://21.dev"],
        fieldData: VitalsBaseline.FieldData(
            crux: baselineCruxRows(origins: ["https://21.dev"]),
            edgeTtfb: [EdgeTtfbResult(
                host: "21.dev",
                status: .unavailable,
                detail: "edge analytics unavailable on this plan"
            )]
        ),
        lab: VitalsBaseline.Lab(
            observatory: [baselineObservatoryResult(url: "https://21.dev/", testId: "complete-test")],
            pagespeed: [PageLabResult(
                url: "https://21.dev/",
                mobile: baselinePageSpeedCell(targetSampleCount: 1),
                desktop: baselinePageSpeedCell(
                    timestamp: "2026-12-10T12:01:00Z",
                    targetSampleCount: 1
                )
            )]
        ),
        pageSet: ["https://21.dev/"],
        gaps: ["crux", "gsc-cwv", "inp-field"]
    )
}

func writeArtifactPair(
    baseline: VitalsBaseline,
    markdown: String = BaselineReportWriter.seedTemplate,
    to directory: URL
) throws {
    let rendered = try BaselineReportWriter.render(baseline: baseline, existingMarkdown: markdown)
    try writeTestText(
        rendered.json,
        to: directory.appendingPathComponent(BaselineArtifactFiles.baselineJSONFilename)
    )
    try writeTestText(
        rendered.markdown,
        to: directory.appendingPathComponent(BaselineArtifactFiles.baselineMarkdownFilename)
    )
}
