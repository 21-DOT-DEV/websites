//
//  BaselineArtifactFilesTests.swift
//  UtilLibTests
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Synchronization
import Testing
import UtilLib

/// `BaselineArtifactFiles` real-filesystem policy — preflight before
/// credentials, deterministic pending publication, overwrite refusal,
/// complete-baseline protection, partial quarantine, and ordered atomic
/// writes. Temporary directories are unique per test.
@Suite("Vitals — BaselineArtifactFiles")
struct VitalsBaselineArtifactFilesTests {

    @Test("a missing output directory is an error and is never created")
    func missingOutputDirectoryRefuses() throws {
        try withTemporaryArtifactDirectory { root in
            let missing = root.appendingPathComponent("missing", isDirectory: true)
            let files = BaselineArtifactFiles(outputDirectory: missing)
            #expect(throws: BaselineArtifactFilesError.self) {
                _ = try files.preflight(mode: .measured)
            }
            #expect(!FileManager.default.fileExists(atPath: missing.path))
        }
    }

    @Test("an output path occupied by a regular file is not an output directory")
    func regularFileOutputPathRefuses() throws {
        try withTemporaryArtifactDirectory { root in
            let file = root.appendingPathComponent("not-a-directory")
            try writeTestText("occupied", to: file)
            let files = BaselineArtifactFiles(outputDirectory: file)
            #expect(throws: BaselineArtifactFilesError.self) {
                _ = try files.preflight(mode: .writePending)
            }
        }
    }

    @Test("an existing empty folder seeds only the maintainer Markdown template during preflight")
    func emptyFolderSeedsMarkdown() throws {
        try withTemporaryArtifactDirectory { directory in
            let files = BaselineArtifactFiles(outputDirectory: directory)
            let preflight = try files.preflight(mode: .measured)
            #expect(preflight.existingBaseline == nil)
            #expect(preflight.existingMarkdown == BaselineReportWriter.seedTemplate)
            #expect(preflight.notices == ["baseline.md was missing; seeded the maintainer template"])
            let markdownURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineMarkdownFilename)
            #expect(try readTestData(markdownURL) == Data(BaselineReportWriter.seedTemplate.utf8))
            let jsonURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineJSONFilename)
            #expect(!FileManager.default.fileExists(atPath: jsonURL.path))
        }
    }

    @Test("write-pending publishes deterministic exact bytes and may replace another pending artifact")
    func writePendingPublishesDeterministically() throws {
        try withTemporaryArtifactDirectory { directory in
            let files = BaselineArtifactFiles(outputDirectory: directory)
            let pending = VitalsBaseline.pending(origins: ["https://21.dev", "https://docs.21.dev"])
            let firstPreflight = try files.preflight(mode: .writePending)
            let first = try files.publish(baseline: pending, preflight: firstPreflight)

            #expect(first.disposition == .published)
            #expect(first.mainArtifactsUpdated)
            #expect(try readTestData(first.jsonPath) == first.jsonData)
            #expect(try readTestData(first.markdownPath) == first.markdownData)
            let decoded = try JSONDecoder().decode(VitalsBaseline.self, from: first.jsonData)
            #expect(decoded == pending)
            #expect(decoded.pageSet.isEmpty)
            #expect(decoded.gaps == ["gsc-cwv"])
            #expect(String(decoding: first.markdownData, as: UTF8.self).contains("Status: PENDING"))

            let secondPreflight = try files.preflight(mode: .writePending)
            let second = try files.publish(baseline: pending, preflight: secondPreflight)
            #expect(second.jsonData == first.jsonData)
            #expect(second.markdownData == first.markdownData)
        }
    }

    @Test("a measured artifact appearing after preflight still blocks write-pending")
    func writePendingRechecksPublicationOverwrite() throws {
        try withTemporaryArtifactDirectory { directory in
            let files = BaselineArtifactFiles(outputDirectory: directory)
            let preflight = try files.preflight(mode: .writePending)
            let measured = BaselineReportWriterFixtures.measuredBaseline()
            try writeArtifactPair(baseline: measured, to: directory)
            let jsonURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineJSONFilename)
            let markdownURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineMarkdownFilename)
            let jsonBefore = try readTestData(jsonURL)
            let markdownBefore = try readTestData(markdownURL)

            #expect(throws: BaselineArtifactFilesError.self) {
                _ = try files.publish(
                    baseline: VitalsBaseline.pending(origins: ["https://21.dev"]),
                    preflight: preflight
                )
            }
            #expect(try readTestData(jsonURL) == jsonBefore)
            #expect(try readTestData(markdownURL) == markdownBefore)
        }
    }

    @Test("a complete artifact appearing during measurement still quarantines a late partial")
    func publicationRechecksCompleteProtection() throws {
        try withTemporaryArtifactDirectory { directory in
            let files = BaselineArtifactFiles(outputDirectory: directory)
            let preflight = try files.preflight(mode: .measured)
            let complete = artifactCompleteBaseline()
            try writeArtifactPair(baseline: complete, to: directory)

            let partial = BaselineReportWriterFixtures.measuredBaseline()
            let publication = try files.publish(baseline: partial, preflight: preflight)

            #expect(publication.disposition == .quarantinedPartial)
            let mainJSONURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineJSONFilename)
            #expect(try VitalsJSON.decoder.decode(VitalsBaseline.self, from: readTestData(mainJSONURL)) == complete)
            #expect(try VitalsJSON.decoder.decode(VitalsBaseline.self, from: publication.jsonData) == partial)
        }
    }

    @Test("maintainer Markdown edits made during measurement survive publication")
    func publicationRereadsMaintainerMarkdown() throws {
        try withTemporaryArtifactDirectory { directory in
            let files = BaselineArtifactFiles(outputDirectory: directory)
            let preflight = try files.preflight(mode: .measured)
            let markdownURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineMarkdownFilename)
            try writeTestText(artifactMarkdownWithManualReading(), to: markdownURL)

            let publication = try files.publish(
                baseline: BaselineReportWriterFixtures.measuredBaseline(),
                preflight: preflight
            )

            #expect(String(decoding: publication.markdownData, as: UTF8.self)
                .contains("Manual reading retained by the maintainer."))
        }
    }

    @Test("write-pending refuses a non-pending artifact without changing either file")
    func writePendingRefusesMeasuredArtifact() throws {
        try withTemporaryArtifactDirectory { directory in
            try writeArtifactPair(
                baseline: BaselineReportWriterFixtures.measuredBaseline(),
                to: directory
            )
            let jsonURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineJSONFilename)
            let markdownURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineMarkdownFilename)
            let jsonBefore = try readTestData(jsonURL)
            let markdownBefore = try readTestData(markdownURL)
            let files = BaselineArtifactFiles(outputDirectory: directory)

            #expect(throws: BaselineArtifactFilesError.self) {
                _ = try files.preflight(mode: .writePending)
            }
            #expect(try readTestData(jsonURL) == jsonBefore)
            #expect(try readTestData(markdownURL) == markdownBefore)
        }
    }

    @Test("an undecodable existing baseline stops preflight before seeding Markdown")
    func undecodableBaselineStopsBeforeSeeding() throws {
        try withTemporaryArtifactDirectory { directory in
            let jsonURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineJSONFilename)
            try writeTestText("not json", to: jsonURL)
            let files = BaselineArtifactFiles(outputDirectory: directory)
            #expect(throws: BaselineArtifactFilesError.self) {
                _ = try files.preflight(mode: .writePending)
            }
            let markdownURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineMarkdownFilename)
            #expect(!FileManager.default.fileExists(atPath: markdownURL.path))
        }
    }

    @Test("an unreadable existing baseline is distinct from malformed JSON")
    func unreadableBaselineIsAPreflightError() throws {
        try withTemporaryArtifactDirectory { directory in
            let jsonURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineJSONFilename)
            try FileManager.default.createDirectory(at: jsonURL, withIntermediateDirectories: false)
            let files = BaselineArtifactFiles(outputDirectory: directory)
            do {
                _ = try files.preflight(mode: .measured)
                Issue.record("unreadable baseline.json unexpectedly passed preflight")
            } catch let error as BaselineArtifactFilesError {
                guard case .unreadableBaselineJSON = error else {
                    Issue.record("expected unreadableBaselineJSON, got \(error)")
                    return
                }
            }
        }
    }

    @Test("a broken Markdown marker fails preflight before measurement work")
    func invalidMarkdownMarkerFailsPreflight() throws {
        try withTemporaryArtifactDirectory { directory in
            let markdownURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineMarkdownFilename)
            try writeTestText("# Maintainer notes\n\nno marker here\n", to: markdownURL)
            let files = BaselineArtifactFiles(outputDirectory: directory)
            do {
                _ = try files.preflight(mode: .measured)
                Issue.record("marker-less baseline.md unexpectedly passed preflight")
            } catch let error as BaselineArtifactFilesError {
                guard case .invalidBaselineMarkdown = error else {
                    Issue.record("expected invalidBaselineMarkdown, got \(error)")
                    return
                }
            }
        }
    }

    @Test("non-UTF8 Markdown is unreadable rather than silently reseeded")
    func nonUTF8MarkdownFailsPreflight() throws {
        try withTemporaryArtifactDirectory { directory in
            let markdownURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineMarkdownFilename)
            try writeTestData(Data([0xFF, 0xFE, 0x00]), to: markdownURL)
            let files = BaselineArtifactFiles(outputDirectory: directory)
            do {
                _ = try files.preflight(mode: .measured)
                Issue.record("non-UTF8 baseline.md unexpectedly passed preflight")
            } catch let error as BaselineArtifactFilesError {
                guard case .unreadableBaselineMarkdown = error else {
                    Issue.record("expected unreadableBaselineMarkdown, got \(error)")
                    return
                }
            }
        }
    }

    @Test("a partial artifact publishes in place when no complete artifact exists")
    func partialPublishesWithoutCompletePredecessor() throws {
        try withTemporaryArtifactDirectory { directory in
            let files = BaselineArtifactFiles(outputDirectory: directory)
            let partial = BaselineReportWriterFixtures.measuredBaseline()
            let preflight = try files.preflight(mode: .measured)
            let publication = try files.publish(baseline: partial, preflight: preflight)
            #expect(publication.disposition == .published)
            #expect(publication.mainArtifactsUpdated)
            let decoded = try VitalsJSON.decoder.decode(
                VitalsBaseline.self,
                from: readTestData(publication.jsonPath)
            )
            #expect(decoded == partial)
        }
    }

    @Test("a late partial is quarantined and never changes a complete authoritative pair")
    func completeBaselineProtectsAgainstPartialReplacement() throws {
        try withTemporaryArtifactDirectory { directory in
            let markdownURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineMarkdownFilename)
            try writeTestText(artifactMarkdownWithManualReading(), to: markdownURL)
            let files = BaselineArtifactFiles(outputDirectory: directory)
            let complete = artifactCompleteBaseline()

            let initialPreflight = try files.preflight(mode: .measured)
            let initial = try files.publish(baseline: complete, preflight: initialPreflight)
            #expect(initial.disposition == .published)
            let jsonURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineJSONFilename)
            let mainJSONBefore = try readTestData(jsonURL)
            let mainMarkdownBefore = try readTestData(markdownURL)

            let partial = BaselineReportWriterFixtures.measuredBaseline()
            let partialPreflight = try files.preflight(mode: .measured)
            let quarantined = try files.publish(baseline: partial, preflight: partialPreflight)
            #expect(quarantined.disposition == .quarantinedPartial)
            #expect(!quarantined.mainArtifactsUpdated)
            #expect(quarantined.jsonPath.path.contains("/partial/"))
            #expect(try readTestData(jsonURL) == mainJSONBefore)
            #expect(try readTestData(markdownURL) == mainMarkdownBefore)

            let partialJSON = try readTestData(quarantined.jsonPath)
            #expect(try VitalsJSON.decoder.decode(VitalsBaseline.self, from: partialJSON) == partial)
            let partialMarkdown = String(decoding: try readTestData(quarantined.markdownPath), as: UTF8.self)
            #expect(partialMarkdown.contains("Manual reading retained by the maintainer."))

            // Re-quarantining later evidence replaces the quarantined partial,
            // not the protected complete artifact, and does not fail merely
            // because the partial directory already exists.
            let repeatPreflight = try files.preflight(mode: .measured)
            let repeated = try files.publish(baseline: partial, preflight: repeatPreflight)
            #expect(repeated.disposition == .quarantinedPartial)
            #expect(try readTestData(jsonURL) == mainJSONBefore)
        }
    }

    @Test("a complete artifact may replace a complete predecessor")
    func completeCanReplaceComplete() throws {
        try withTemporaryArtifactDirectory { directory in
            let complete = artifactCompleteBaseline()
            try writeArtifactPair(baseline: complete, to: directory)
            let files = BaselineArtifactFiles(outputDirectory: directory)
            let preflight = try files.preflight(mode: .measured)
            let publication = try files.publish(baseline: complete, preflight: preflight)
            #expect(publication.disposition == .published)
            #expect(publication.mainArtifactsUpdated)
        }
    }

    @Test("a partial artifact may replace a partial predecessor in place")
    func partialCanReplacePartial() throws {
        try withTemporaryArtifactDirectory { directory in
            let partial = BaselineReportWriterFixtures.measuredBaseline()
            try writeArtifactPair(baseline: partial, to: directory)
            let files = BaselineArtifactFiles(outputDirectory: directory)
            let preflight = try files.preflight(mode: .measured)
            let publication = try files.publish(baseline: partial, preflight: preflight)
            #expect(publication.disposition == .published)
            #expect(publication.mainArtifactsUpdated)
        }
    }

    @Test("when Markdown fails after JSON, the error says the Markdown artifact is out of date")
    func markdownFailureReportsStaleArtifact() throws {
        try withTemporaryArtifactDirectory { directory in
            let probe = ArtifactWriteProbe()
            let files = BaselineArtifactFiles(outputDirectory: directory, writeOperation: probe.operation)
            let preflight = try files.preflight(mode: .measured)
            let markdownURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineMarkdownFilename)
            let markdownBefore = try readTestData(markdownURL)
            probe.failWrites(to: BaselineArtifactFiles.baselineMarkdownFilename)

            do {
                _ = try files.publish(
                    baseline: BaselineReportWriterFixtures.measuredBaseline(),
                    preflight: preflight
                )
                Issue.record("the injected Markdown write failure unexpectedly accepted the atomic Markdown write")
            } catch let error as BaselineArtifactFilesError {
                guard case .markdownWriteFailedAfterJSON = error else {
                    Issue.record("expected markdownWriteFailedAfterJSON, got \(error)")
                    return
                }
                #expect(error.localizedDescription.contains("baseline.md is out of date"))
            }
            let jsonURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineJSONFilename)
            #expect(FileManager.default.fileExists(atPath: jsonURL.path))
            #expect(try readTestData(markdownURL) == markdownBefore)
        }
    }

    @Test("when JSON fails first, Markdown remains byte-for-byte unchanged")
    func jsonFailureLeavesMarkdownUnchanged() throws {
        try withTemporaryArtifactDirectory { directory in
            let probe = ArtifactWriteProbe()
            let files = BaselineArtifactFiles(outputDirectory: directory, writeOperation: probe.operation)
            let preflight = try files.preflight(mode: .measured)
            let jsonURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineJSONFilename)
            let markdownURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineMarkdownFilename)
            let markdownBefore = try readTestData(markdownURL)
            probe.failWrites(to: BaselineArtifactFiles.baselineJSONFilename)

            do {
                _ = try files.publish(
                    baseline: BaselineReportWriterFixtures.measuredBaseline(),
                    preflight: preflight
                )
                Issue.record("the injected JSON write failure unexpectedly accepted the atomic JSON write")
            } catch let error as BaselineArtifactFilesError {
                guard case .jsonWriteFailed = error else {
                    Issue.record("expected jsonWriteFailed, got \(error)")
                    return
                }
            }
            #expect(!FileManager.default.fileExists(atPath: jsonURL.path))
            #expect(try readTestData(markdownURL) == markdownBefore)
        }
    }

    @Test("an unwritable output directory fails preflight before measurement work")
    func unwritableOutputDirectoryFailsPreflight() throws {
        try withTemporaryArtifactDirectory { directory in
            try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: directory.path)
            defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path) }
            // A superuser can write despite the mode bits; the behavioral
            // assertion is meaningful only where the screen actually bites.
            guard !FileManager.default.isWritableFile(atPath: directory.path) else { return }

            do {
                _ = try BaselineArtifactFiles(outputDirectory: directory).preflight(mode: .writePending)
                Issue.record("an unwritable output directory unexpectedly passed preflight")
            } catch let error as BaselineArtifactFilesError {
                guard case .outputDirectoryNotWritable = error else {
                    Issue.record("expected outputDirectoryNotWritable, got \(error)")
                    return
                }
            }
        }
    }

    @Test("an unwritable partial quarantine directory fails measured preflight")
    func unwritablePartialDirectoryFailsPreflight() throws {
        try withTemporaryArtifactDirectory { directory in
            let complete = artifactCompleteBaseline()
            try writeArtifactPair(baseline: complete, to: directory)
            let partialURL = directory.appendingPathComponent(BaselineArtifactFiles.partialDirectoryName, isDirectory: true)
            try FileManager.default.createDirectory(at: partialURL, withIntermediateDirectories: false)
            try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: partialURL.path)
            defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: partialURL.path) }
            guard !FileManager.default.isWritableFile(atPath: partialURL.path) else { return }

            do {
                _ = try BaselineArtifactFiles(outputDirectory: directory).preflight(mode: .measured)
                Issue.record("an unwritable partial directory unexpectedly passed measured preflight")
            } catch let error as BaselineArtifactFilesError {
                guard case .partialDirectoryUnusable = error else {
                    Issue.record("expected partialDirectoryUnusable, got \(error)")
                    return
                }
            }
        }
    }

    @Test("a regular file occupying partial/ fails preflight before credentials or network use")
    func occupiedPartialPathPreventsQuarantine() throws {
        try withTemporaryArtifactDirectory { directory in
            let complete = artifactCompleteBaseline()
            try writeArtifactPair(baseline: complete, to: directory)
            let partialPath = directory.appendingPathComponent(BaselineArtifactFiles.partialDirectoryName)
            try writeTestText("occupied", to: partialPath)
            let jsonURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineJSONFilename)
            let markdownURL = directory.appendingPathComponent(BaselineArtifactFiles.baselineMarkdownFilename)
            let jsonBefore = try readTestData(jsonURL)
            let markdownBefore = try readTestData(markdownURL)
            let files = BaselineArtifactFiles(outputDirectory: directory)

            do {
                _ = try files.preflight(mode: .measured)
                Issue.record("a regular file at partial/ unexpectedly passed measured preflight")
            } catch let error as BaselineArtifactFilesError {
                guard case .partialDirectoryUnusable = error else {
                    Issue.record("expected partialDirectoryUnusable, got \(error)")
                    return
                }
            }
            #expect(try readTestData(jsonURL) == jsonBefore)
            #expect(try readTestData(markdownURL) == markdownBefore)
        }
    }
}

/// Deterministic write fault injection for publication-order tests. The probe
/// performs real atomic writes until a test arms one filename, then throws
/// before touching that file.
private final class ArtifactWriteProbe: Sendable {
    private let failingFilename = Mutex<String?>(nil)

    var operation: BaselineArtifactFiles.WriteOperation {
        { data, url in
            if self.shouldFail(url) { throw ArtifactWriteProbeFailure() }
            try data.write(to: url, options: .atomic)
        }
    }

    func failWrites(to filename: String) {
        failingFilename.withLock { $0 = filename }
    }

    private func shouldFail(_ url: URL) -> Bool {
        failingFilename.withLock { url.lastPathComponent == $0 }
    }
}

private struct ArtifactWriteProbeFailure: Error {}
