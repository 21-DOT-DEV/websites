//
//  AssetChecker.swift
//  Utilities
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// Errors that abort an `assets check` pass.
public enum AssetCheckError: Error, LocalizedError {
    /// The headers file could not be read — the check cannot decide whether
    /// it is armed, so it fails (FR-008).
    case cannotReadHeaders(String)

    public var errorDescription: String? {
        switch self {
        case .cannotReadHeaders(let path):
            return "Cannot read headers file: \(path)"
        }
    }
}

/// The `util assets check` engine (FR-008): armed only when a headers rule
/// matching an `/assets/` path sets `immutable`; while armed, every
/// non-dotfile under `assets/` must carry the fingerprinted form with a
/// content-matching hash.
public enum AssetChecker {

    /// Checks a generated site's `assets/` filenames against its headers
    /// policy.
    /// - Parameters:
    ///   - outputPath: Generated site root (e.g. `Websites/21-dev`).
    ///   - headersPath: The `_headers` file to evaluate — the production
    ///     policy file in CI, so pull requests are checked against it.
    /// - Returns: An ``AssetCheckReport``.
    /// - Throws: ``AssetCheckError/cannotReadHeaders(_:)`` when the headers
    ///   file cannot be read, ``HeadersError`` on parse failures, and
    ///   ``AssetFingerprintError`` on enumeration failures.
    public static func check(at outputPath: String, headersPath: String) throws -> AssetCheckReport {
        guard let headersContent = try? String(contentsOfFile: headersPath, encoding: .utf8) else {
            throw AssetCheckError.cannotReadHeaders(headersPath)
        }
        let rules = try HeadersValidator.parseHeaders(headersContent)

        let outputPath = AssetFingerprinter.normalizedRoot(outputPath)
        let assetsDir = (outputPath as NSString).appendingPathComponent("assets")
        var isDirectory: ObjCBool = false
        // Dotfiles and files under dot-directories are never served (FR-001)
        // and are exempt from the filename check.
        let assetFiles = FileManager.default.fileExists(atPath: assetsDir, isDirectory: &isDirectory)
            && isDirectory.boolValue
            ? try AssetFingerprinter.enumerateFiles(under: assetsDir).filter {
                !AssetFingerprinter.hasDotComponent(
                    AssetFingerprinter.relativePath(of: $0, under: assetsDir))
            }
            : []
        let assetSitePaths = assetFiles.map {
            "/assets/" + AssetFingerprinter.relativePath(of: $0, under: assetsDir)
        }

        let armedRule = rules.first {
            HeadersAssetPolicy.isArmed(rule: $0, assetPaths: assetSitePaths)
        }
        guard let armedRule else {
            return AssetCheckReport(
                headersPath: headersPath, armed: false, armedBy: nil,
                rulesExamined: rules.count, filesChecked: assetFiles.count
            )
        }

        var violations: [AssetViolation] = []
        for absolutePath in assetFiles {
            let basename = (absolutePath as NSString).lastPathComponent
            let relative = AssetFingerprinter.relativePath(of: absolutePath, under: outputPath)
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: absolutePath)) else {
                violations.append(AssetViolation(
                    file: relative, context: "asset file", value: "unreadable"
                ))
                continue
            }
            let hash = AssetNaming.contentHash(of: data)
            guard AssetNaming.isFingerprintedForm(basename: basename, contentHash: hash) else {
                let reason: String
                if let embedded = AssetNaming.embeddedHash(in: basename) {
                    reason = "embedded hash \(embedded) does not match contents \(hash)"
                } else {
                    reason = "filename carries no content hash"
                }
                violations.append(AssetViolation(
                    file: relative, context: "asset filename", value: "\(basename) — \(reason)"
                ))
                continue
            }
        }

        return AssetCheckReport(
            headersPath: headersPath, armed: true, armedBy: armedRule.pattern,
            rulesExamined: rules.count, filesChecked: assetFiles.count,
            violations: violations
        )
    }
}
