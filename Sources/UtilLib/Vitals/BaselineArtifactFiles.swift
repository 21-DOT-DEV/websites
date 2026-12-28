//
//  BaselineArtifactFiles.swift
//  UtilLib
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// File-system failures and overwrite refusals for the committed vitals
/// artifacts. Associated details are operator-facing, single-line, and
/// never contain credential material.
public enum BaselineArtifactFilesError: Error, Equatable, Sendable, LocalizedError {
    /// The selected output folder does not exist. The command deliberately
    /// does not create it: an existing empty directory is part of the
    /// explicit-output contract.
    case missingOutputDirectory(path: String)
    /// The selected output path exists but is not a directory.
    case outputPathIsNotDirectory(path: String)
    /// The selected output directory cannot accept the atomic replacement
    /// files. Catching this at preflight avoids discovering it after an
    /// hours-long measurement run.
    case outputDirectoryNotWritable(path: String)
    /// An existing JSON artifact could not be read.
    case unreadableBaselineJSON(path: String, detail: String)
    /// An existing JSON artifact is not schema-valid under this build.
    case undecodableBaselineJSON(path: String, detail: String)
    /// `--write-pending` may replace only another pending artifact.
    case pendingOverwriteRefused(path: String, existingStatus: String)
    /// An existing Markdown artifact could not be read as UTF-8.
    case unreadableBaselineMarkdown(path: String, detail: String)
    /// An existing Markdown artifact violates the splice-marker contract.
    case invalidBaselineMarkdown(path: String, detail: String)
    /// The maintainer Markdown template could not be seeded.
    case seedWriteFailed(path: String, detail: String)
    /// The `partial/` quarantine folder could not be created or used.
    case partialDirectoryUnusable(path: String, detail: String)
    /// The atomic JSON write failed before either artifact changed.
    case jsonWriteFailed(path: String, detail: String)
    /// JSON was replaced but Markdown was not; the Markdown artifact is stale.
    case markdownWriteFailedAfterJSON(jsonPath: String, markdownPath: String, detail: String)

    public var errorDescription: String? {
        switch self {
        case .missingOutputDirectory(let path):
            "output directory does not exist: \(path)"
        case .outputPathIsNotDirectory(let path):
            "output path is not a directory: \(path)"
        case .outputDirectoryNotWritable(let path):
            "output directory is not writable: \(path)"
        case .unreadableBaselineJSON(let path, let detail):
            "existing baseline.json cannot be read at \(path): \(detail)"
        case .undecodableBaselineJSON(let path, let detail):
            "existing baseline.json cannot be decoded at \(path): \(detail)"
        case .pendingOverwriteRefused(let path, let existingStatus):
            "--write-pending refuses to overwrite the \(existingStatus) baseline at \(path)"
        case .unreadableBaselineMarkdown(let path, let detail):
            "existing baseline.md cannot be read at \(path): \(detail)"
        case .invalidBaselineMarkdown(let path, let detail):
            "existing baseline.md is invalid at \(path): \(detail)"
        case .seedWriteFailed(let path, let detail):
            "could not seed baseline.md at \(path): \(detail)"
        case .partialDirectoryUnusable(let path, let detail):
            "could not use the partial artifact directory at \(path): \(detail)"
        case .jsonWriteFailed(let path, let detail):
            "could not write baseline.json at \(path): \(detail)"
        case .markdownWriteFailedAfterJSON(let jsonPath, let markdownPath, let detail):
            "baseline.md is out of date: baseline.json was written at \(jsonPath), but baseline.md could not be written at \(markdownPath): \(detail)"
        }
    }
}

/// Owns preflight, rendering, overwrite protection, and atomic publication
/// for `baseline.json` and `baseline.md` under one output directory.
///
/// Preflight is deliberately separate from publication: the command performs
/// it before resolving credentials or touching the network, so an unreadable
/// artifact, broken Markdown splice marker, missing output folder, or
/// forbidden pending overwrite fails before an hours-long measurement run.
/// The type performs no printing; notices are returned for the command to
/// send to stderr.
public struct BaselineArtifactFiles: Sendable {
    /// The machine artifact filename.
    public static let baselineJSONFilename = "baseline.json"
    /// The human artifact filename.
    public static let baselineMarkdownFilename = "baseline.md"
    /// The subdirectory receiving a partial artifact that cannot replace a
    /// complete baseline.
    public static let partialDirectoryName = "partial"

    /// Atomic file-write primitive. Tests inject this seam so ordered-write
    /// failure behavior is deterministic rather than dependent on filesystem
    /// race or permission tricks.
    package typealias WriteOperation = @Sendable (Data, URL) throws -> Void

    /// Which preflight overwrite rules apply.
    public enum PreflightMode: Equatable, Sendable {
        /// A credentialed measurement run. Existing measured artifacts are
        /// read so complete-output protection can be applied after collection.
        case measured
        /// The deterministic offline pending-artifact write. Only another
        /// pending artifact may be replaced.
        case writePending
    }

    /// Proof that artifact inputs were validated before expensive work.
    /// Publication re-reads the mutable files before writing because a
    /// measurement run can take hours; these values describe the preflight-time
    /// state rather than acting as authoritative overwrite inputs.
    public struct Preflight: Equatable, Sendable {
        /// The decoded JSON artifact at preflight time, or `nil` when none existed.
        public let existingBaseline: VitalsBaseline?
        /// The maintainer Markdown at preflight time, or the newly seeded template.
        public let existingMarkdown: String
        /// Non-secret notices the command should print to stderr.
        public let notices: [String]
    }

    /// Where publication wrote the two artifacts.
    public enum Disposition: Equatable, Sendable {
        /// The output folder's main `baseline.json` and `baseline.md` were
        /// replaced by the requested artifact.
        case published
        /// A complete main baseline was protected; partial evidence went to
        /// `partial/baseline.json` and `partial/baseline.md` instead.
        case quarantinedPartial
    }

    /// The result of one successful publication.
    public struct Publication: Equatable, Sendable {
        /// Exact path of the written JSON artifact.
        public let jsonPath: URL
        /// Exact path of the written Markdown artifact.
        public let markdownPath: URL
        /// Exact bytes written to `baseline.json`, including the trailing newline.
        public let jsonData: Data
        /// Exact bytes written to `baseline.md`.
        public let markdownData: Data
        /// Whether publication updated the main artifacts or quarantined a partial.
        public let disposition: Disposition

        /// `true` when the requested artifact occupies the output folder's
        /// main artifact paths. A quarantined partial exits nonzero at the
        /// command layer even though its evidence was successfully preserved.
        public var mainArtifactsUpdated: Bool { disposition == .published }
    }

    private let outputDirectory: URL
    private let writeOperation: WriteOperation

    /// Creates artifact file ownership for an existing output directory.
    public init(outputDirectory: URL) {
        self.init(outputDirectory: outputDirectory, writeOperation: nil)
    }

    /// Creates artifact file ownership with an injectable write primitive.
    package init(outputDirectory: URL, writeOperation: WriteOperation?) {
        self.outputDirectory = outputDirectory
        self.writeOperation = writeOperation ?? { data, url in
            try data.write(to: url, options: .atomic)
        }
    }

    /// Validate all artifact inputs before credentials or network use. When
    /// `baseline.md` is absent, this seeds the maintainer template after all
    /// refusal checks pass and returns the notice the command must print.
    public func preflight(mode: PreflightMode) throws -> Preflight {
        let fileManager = FileManager.default
        var isDirectory = ObjCBool(false)
        guard fileManager.fileExists(atPath: outputDirectory.path, isDirectory: &isDirectory) else {
            throw BaselineArtifactFilesError.missingOutputDirectory(path: outputDirectory.path)
        }
        guard isDirectory.boolValue else {
            throw BaselineArtifactFilesError.outputPathIsNotDirectory(path: outputDirectory.path)
        }
        guard fileManager.isWritableFile(atPath: outputDirectory.path) else {
            throw BaselineArtifactFilesError.outputDirectoryNotWritable(path: outputDirectory.path)
        }

        let jsonURL = outputDirectory.appendingPathComponent(Self.baselineJSONFilename)
        let existingBaseline = try readExistingBaseline(at: jsonURL)
        if mode == .writePending,
           let existingBaseline,
           existingBaseline.status != .pending {
            throw BaselineArtifactFilesError.pendingOverwriteRefused(
                path: jsonURL.path,
                existingStatus: existingBaseline.status.rawValue
            )
        }

        // When a complete artifact already occupies the main paths, any
        // partial successor is quarantined. A regular file blocking that
        // quarantine is knowable before credentials or network use, so it
        // belongs to preflight even though the directory itself is created
        // only when a partial artifact actually needs it.
        if mode == .measured, existingBaseline?.status == .complete {
            let partialURL = outputDirectory.appendingPathComponent(Self.partialDirectoryName, isDirectory: true)
            var partialIsDirectory = ObjCBool(false)
            if fileManager.fileExists(atPath: partialURL.path, isDirectory: &partialIsDirectory) {
                guard partialIsDirectory.boolValue else {
                    throw BaselineArtifactFilesError.partialDirectoryUnusable(
                        path: partialURL.path,
                        detail: "a non-directory file already occupies the path"
                    )
                }
                guard fileManager.isWritableFile(atPath: partialURL.path) else {
                    throw BaselineArtifactFilesError.partialDirectoryUnusable(
                        path: partialURL.path,
                        detail: "the directory is not writable"
                    )
                }
            }
        }

        let markdownURL = outputDirectory.appendingPathComponent(Self.baselineMarkdownFilename)
        let existingMarkdown = try readExistingMarkdown(at: markdownURL)
        let markdownExists = existingMarkdown != nil
        let markdown = existingMarkdown ?? BaselineReportWriter.seedTemplate

        var notices: [String] = []
        if !markdownExists {
            do {
                try writeOperation(Data(markdown.utf8), markdownURL)
            } catch {
                throw BaselineArtifactFilesError.seedWriteFailed(
                    path: markdownURL.path,
                    detail: concise(error.localizedDescription)
                )
            }
            notices.append("baseline.md was missing; seeded the maintainer template")
        }
        return Preflight(
            existingBaseline: existingBaseline,
            existingMarkdown: markdown,
            notices: notices
        )
    }

    /// Render and publish one artifact. JSON is written first and Markdown
    /// second, each atomically. If Markdown fails after JSON succeeded, the
    /// thrown error explicitly reports the stale Markdown artifact rather
    /// than pretending no write occurred.
    public func publish(
        baseline: VitalsBaseline,
        preflight: Preflight
    ) throws -> Publication {
        // Publication revalidates the mutable files rather than trusting a
        // preflight snapshot for hours. Besides closing most of the overwrite
        // race, this preserves maintainer Markdown edits made while measurement
        // was running.
        let mainJSONURL = outputDirectory.appendingPathComponent(Self.baselineJSONFilename)
        let mainMarkdownURL = outputDirectory.appendingPathComponent(Self.baselineMarkdownFilename)
        let currentBaseline = try readExistingBaseline(at: mainJSONURL)
        if baseline.status == .pending,
           let currentBaseline,
           currentBaseline.status != .pending {
            throw BaselineArtifactFilesError.pendingOverwriteRefused(
                path: mainJSONURL.path,
                existingStatus: currentBaseline.status.rawValue
            )
        }
        guard let currentMarkdown = try readExistingMarkdown(at: mainMarkdownURL) else {
            throw BaselineArtifactFilesError.unreadableBaselineMarkdown(
                path: mainMarkdownURL.path,
                detail: "the file disappeared after preflight"
            )
        }

        let rendered = try BaselineReportWriter.render(
            baseline: baseline,
            existingMarkdown: currentMarkdown
        )
        let quarantinePartial = currentBaseline?.status == .complete
            && baseline.status == .partial
        let destinationDirectory = quarantinePartial
            ? outputDirectory.appendingPathComponent(Self.partialDirectoryName, isDirectory: true)
            : outputDirectory

        if quarantinePartial {
            var partialIsDirectory = ObjCBool(false)
            if FileManager.default.fileExists(
                atPath: destinationDirectory.path,
                isDirectory: &partialIsDirectory
            ) {
                guard partialIsDirectory.boolValue else {
                    throw BaselineArtifactFilesError.partialDirectoryUnusable(
                        path: destinationDirectory.path,
                        detail: "a non-directory file already occupies the path"
                    )
                }
            } else {
                do {
                    try FileManager.default.createDirectory(
                        at: destinationDirectory,
                        withIntermediateDirectories: false
                    )
                } catch {
                    throw BaselineArtifactFilesError.partialDirectoryUnusable(
                        path: destinationDirectory.path,
                        detail: concise(error.localizedDescription)
                    )
                }
            }
        }

        let jsonURL = destinationDirectory.appendingPathComponent(Self.baselineJSONFilename)
        let markdownURL = destinationDirectory.appendingPathComponent(Self.baselineMarkdownFilename)
        let jsonData = Data(rendered.json.utf8)
        let markdownData = Data(rendered.markdown.utf8)
        do {
            try writeOperation(jsonData, jsonURL)
        } catch {
            throw BaselineArtifactFilesError.jsonWriteFailed(
                path: jsonURL.path,
                detail: concise(error.localizedDescription)
            )
        }
        do {
            try writeOperation(markdownData, markdownURL)
        } catch {
            throw BaselineArtifactFilesError.markdownWriteFailedAfterJSON(
                jsonPath: jsonURL.path,
                markdownPath: markdownURL.path,
                detail: concise(error.localizedDescription)
            )
        }

        return Publication(
            jsonPath: jsonURL,
            markdownPath: markdownURL,
            jsonData: jsonData,
            markdownData: markdownData,
            disposition: quarantinePartial ? .quarantinedPartial : .published
        )
    }

    /// Read and schema-validate the current JSON artifact. Unknown bytes are
    /// never overwritten merely because they cannot be interpreted.
    private func readExistingBaseline(at url: URL) throws -> VitalsBaseline? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw BaselineArtifactFilesError.unreadableBaselineJSON(
                path: url.path,
                detail: concise(error.localizedDescription)
            )
        }
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(VitalsBaseline.self, from: data)
        } catch {
            throw BaselineArtifactFilesError.undecodableBaselineJSON(
                path: url.path,
                detail: concise(error.localizedDescription)
            )
        }
    }

    /// Read and validate the current maintainer Markdown artifact.
    private func readExistingMarkdown(at url: URL) throws -> String? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw BaselineArtifactFilesError.unreadableBaselineMarkdown(
                path: url.path,
                detail: concise(error.localizedDescription)
            )
        }
        guard let text = String(data: data, encoding: .utf8) else {
            throw BaselineArtifactFilesError.unreadableBaselineMarkdown(
                path: url.path,
                detail: "the file is not valid UTF-8"
            )
        }
        do {
            try BaselineReportWriter.validateExistingMarkdown(text)
        } catch {
            throw BaselineArtifactFilesError.invalidBaselineMarkdown(
                path: url.path,
                detail: concise(error.localizedDescription)
            )
        }
        return text
    }

    private func concise(_ detail: String) -> String {
        VitalsTextValidation.conciseDetail(detail)
    }
}
