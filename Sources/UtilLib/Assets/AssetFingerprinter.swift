//
//  AssetFingerprinter.swift
//  Utilities
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// Errors that abort a fingerprint pass before or during writes.
public enum AssetFingerprintError: Error, LocalizedError {
    /// The output root or `assets/` directory could not be enumerated.
    case cannotEnumerate(String)

    /// A file operation failed mid-write — the tree may be partially
    /// fingerprinted; rerunning converges (see ``fingerprint(at:dryRun:)``).
    case writeFailed(String)

    public var errorDescription: String? {
        switch self {
        case .cannotEnumerate(let path):
            return "Cannot enumerate directory: \(path)"
        case .writeFailed(let detail):
            return "Write failed: \(detail)"
        }
    }
}

/// Runs the spec-017 fingerprint pass over a generated site's output.
///
/// Everything is computed and validated before anything is written (FR-006):
/// asset renames, stale-copy deletions, page rewrites, and every FR-003
/// failure are collected first; any violation means zero writes. Writes then
/// proceed hashed asset files → pages → stale hashed copies → plain files.
///
/// Hashed copies are written atomically and plain files are removed only
/// after everything else succeeds, so every interruption leaves each plain
/// asset in place and a retry recomputes the same plan — the pass converges
/// rather than stranding two hashed copies with no plain file to
/// disambiguate them. Files already in fingerprinted form still contribute
/// their de-hashed names to the rename map, so a plain reference left
/// behind by an interrupted run is found and rewritten on retry.
public enum AssetFingerprinter {

    /// One planned asset rename.
    private struct RenameOperation {
        let sourcePath: String       // absolute
        let targetPath: String       // absolute
        let sourceSitePath: String   // "/assets/…"
        let targetSitePath: String   // "/assets/…"
        /// `true` when the hashed twin already exists with identical bytes —
        /// the plain file is only removed, never copied.
        let dedupe: Bool
    }

    /// A fingerprinted-form file under `assets/`, kept for stale-copy
    /// matching (FR-005): `dehashedBasename` is its name minus the
    /// `-<8 hex>` segment and extension (`copy-<hash>.js` → `copy.js`).
    private struct FingerprintedRecord {
        let absolutePath: String
        let dehashedBasename: String
    }

    /// File types swept for plain asset paths (FR-003). `.html` files are
    /// swept structurally by ``HTMLAssetAnalyzer`` instead; `data/blog/*.md`,
    /// `_redirects`, `_headers`, and dotfiles are out of scope.
    private static let sweptExtensions: Set<String> = [
        "css", "js", "mjs", "cjs", "json", "xml", "webmanifest", "txt",
    ]

    /// Fingerprints every non-dotfile under `<output>/assets/` and rewrites
    /// HTML references to the hashed names. HTML files under `assets/` are
    /// rejected outright (FR-001) — Pages serves them at extensionless URLs
    /// that cannot survive a content-hash rename.
    /// - Parameters:
    ///   - outputPath: Generated site root (e.g. `Websites/21-dev`).
    ///   - dryRun: Compute and report the plan without writing anything.
    /// - Returns: A ``FingerprintReport``; `isSuccess == false` means
    ///   violations were found and nothing was written.
    /// - Throws: ``AssetFingerprintError`` on enumeration or write failures.
    public static func fingerprint(at outputPath: String, dryRun: Bool = false) throws -> FingerprintReport {
        let outputPath = normalizedRoot(outputPath)
        let fileManager = FileManager.default
        let assetsDir = (outputPath as NSString).appendingPathComponent("assets")
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: assetsDir, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            return FingerprintReport(assetsDirectoryPresent: false, dryRun: dryRun)
        }

        // MARK: - Compute asset plan

        let assetPaths = try enumerateFiles(under: assetsDir)
        var fingerprintedRecords: [FingerprintedRecord] = []
        var violations: [AssetViolation] = []
        var exemptDotfiles = 0
        var alreadyFingerprinted = 0
        var renameOperations: [RenameOperation] = []
        var renames: [String: String] = [:]
        var recordRenames: [String: Set<String>] = [:]

        for absolutePath in assetPaths {
            let relativePath = relativePath(of: absolutePath, under: assetsDir)
            let basename = (absolutePath as NSString).lastPathComponent
            guard !hasDotComponent(relativePath) else {
                exemptDotfiles += 1
                continue
            }
            // Pages under assets/ can never be fingerprinted safely:
            // Cloudflare serves them at extensionless and folder URLs
            // (`/assets/widget`, `/assets/widget/`) that spell no filename,
            // so inbound links — including bookmarks and other sites —
            // would break on every content change. Check before the
            // fingerprinted-form skip so already-hashed pages are caught.
            let pathExtension = (absolutePath as NSString).pathExtension.lowercased()
            if pathExtension == "html" || pathExtension == "htm" {
                violations.append(AssetViolation(
                    file: "assets/" + relativePath, context: "asset file",
                    value: "HTML under assets/ — pages belong outside assets/"
                ))
                continue
            }
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: absolutePath)) else {
                violations.append(AssetViolation(
                    file: "assets/" + relativePath,
                    context: "asset file",
                    value: "unreadable"
                ))
                continue
            }
            let hash = AssetNaming.contentHash(of: data)
            if AssetNaming.isFingerprintedForm(basename: basename, contentHash: hash) {
                alreadyFingerprinted += 1
                if let dehashed = AssetNaming.dehashedBasename(basename) {
                    fingerprintedRecords.append(FingerprintedRecord(
                        absolutePath: absolutePath, dehashedBasename: dehashed
                    ))
                    // The de-hashed name still names a real asset: a plain
                    // reference to it is rewritten to this hashed path,
                    // which is what lets a retry converge.
                    let directory = (relativePath as NSString).deletingLastPathComponent
                    let plainRelativePath = directory.isEmpty
                        ? dehashed : directory + "/" + dehashed
                    recordRenames["/assets/" + plainRelativePath, default: []]
                        .insert("/assets/" + relativePath)
                }
                continue
            }

            let targetName = AssetNaming.fingerprintedName(for: basename, hash: hash)
            let targetPath = (absolutePath as NSString).deletingLastPathComponent
                + "/" + targetName
            let targetRelativePath = (relativePath as NSString).deletingLastPathComponent
                .isEmpty
                ? targetName
                : (relativePath as NSString).deletingLastPathComponent + "/" + targetName
            let sourceSitePath = "/assets/\(relativePath)"
            let targetSitePath = "/assets/\(targetRelativePath)"

            var dedupe = false
            var targetIsDirectory: ObjCBool = false
            if fileManager.fileExists(atPath: targetPath, isDirectory: &targetIsDirectory) {
                if targetIsDirectory.boolValue {
                    violations.append(AssetViolation(
                        file: "assets/" + relativePath, context: "asset rename",
                        value: "target \(targetSitePath) is a directory"
                    ))
                    continue
                }
                guard let targetData = try? Data(contentsOf: URL(fileURLWithPath: targetPath)) else {
                    violations.append(AssetViolation(
                        file: "assets/" + relativePath, context: "asset rename",
                        value: "cannot read existing \(targetSitePath)"
                    ))
                    continue
                }
                guard targetData == data else {
                    violations.append(AssetViolation(
                        file: "assets/" + relativePath, context: "asset rename",
                        value: "\(targetSitePath) already exists with different contents"
                    ))
                    continue
                }
                dedupe = true
            }

            renameOperations.append(RenameOperation(
                sourcePath: absolutePath,
                targetPath: targetPath,
                sourceSitePath: sourceSitePath,
                targetSitePath: targetSitePath,
                dedupe: dedupe
            ))
            renames[sourceSitePath] = targetSitePath
        }

        // Already-fingerprinted assets fill rename entries the plain-file
        // pass could not produce. A plain file renamed this run keeps its
        // computed target authoritative — its fingerprinted records are
        // either the dedupe target or stale copies FR-005 removes, so they
        // never compete. With no plain file present, exactly one
        // fingerprinted copy may claim a de-hashed name; two or more make
        // references to it ambiguous and fail the build.
        for plainSitePath in recordRenames.keys.sorted() {
            let currentSitePaths = recordRenames[plainSitePath]!
            if renames[plainSitePath] != nil { continue }
            if currentSitePaths.count > 1 {
                for currentSitePath in currentSitePaths.sorted() {
                    violations.append(AssetViolation(
                        file: String(currentSitePath.dropFirst()), context: "asset filename",
                        value: "ambiguous — multiple fingerprinted copies de-hash to \(plainSitePath)"
                    ))
                }
            } else if let currentSitePath = currentSitePaths.first {
                renames[plainSitePath] = currentSitePath
            }
        }

        // MARK: - Stale-copy cleanup (FR-005)

        // Fingerprinted-form files whose de-hashed basename equals a plain
        // file's basename *in the same directory*, excluding each plain
        // file's computed target — a retry must never delete what it produced.
        var stalePaths: Set<String> = []
        for operation in renameOperations {
            let sourceDirectory = (operation.sourcePath as NSString).deletingLastPathComponent
            let sourceBasename = (operation.sourcePath as NSString).lastPathComponent
            for record in fingerprintedRecords {
                guard record.dehashedBasename == sourceBasename,
                      (record.absolutePath as NSString).deletingLastPathComponent == sourceDirectory,
                      record.absolutePath != operation.targetPath else { continue }
                stalePaths.insert(record.absolutePath)
            }
        }

        // MARK: - Reference sweep and rewrite planning

        let needles = AssetPlainPathMatcher.needles(forSitePaths: Array(renames.keys))
        var rewrittenPages: [PageRewrite] = []
        var pagePlans: [(absolutePath: String, html: String)] = []

        for entry in try HTMLFileWalker.findHTMLFiles(in: outputPath) {
            // Pages under assets/ already failed in the asset loop above;
            // skip them here so each file produces one clear error.
            guard !entry.relativePath.hasPrefix("assets/") else { continue }
            guard let html = try? String(contentsOfFile: entry.absolutePath, encoding: .utf8) else {
                violations.append(AssetViolation(
                    file: entry.relativePath, context: "HTML file", value: "unreadable"
                ))
                continue
            }
            do {
                let plan = try HTMLAssetAnalyzer.plan(html: html, renames: renames, file: entry.relativePath)
                violations.append(contentsOf: plan.violations)
                if let rewritten = plan.rewrittenHTML {
                    pagePlans.append((entry.absolutePath, rewritten))
                    rewrittenPages.append(PageRewrite(file: entry.relativePath, replacements: plan.rewriteCount))
                }
            } catch {
                violations.append(AssetViolation(
                    file: entry.relativePath, context: "HTML file",
                    value: "unparseable: \(error.localizedDescription)"
                ))
            }
        }

        // Swept file types anywhere in the output — including under assets/
        // itself, where an asset naming a sibling's plain path fails (FR-003).
        // Files under assets/ also get needles for sibling-relative spellings
        // (`./helper.js`, `../img/a.png`) that contain no `assets/` component.
        let assetSitePaths = Array(renames.keys)
        for absolutePath in try enumerateFiles(under: outputPath) {
            let ext = (absolutePath as NSString).pathExtension.lowercased()
            guard sweptExtensions.contains(ext) else { continue }
            let relative = relativePath(of: absolutePath, under: outputPath)
            guard !hasDotComponent(relative) else { continue }
            guard let text = try? String(contentsOfFile: absolutePath, encoding: .utf8) else {
                violations.append(AssetViolation(
                    file: relative, context: "swept file", value: "not valid UTF-8"
                ))
                continue
            }
            let fileNeedles = needles + AssetPlainPathMatcher.relativeNeedles(
                forFileAt: relative, assetSitePaths: assetSitePaths)
            for needle in AssetPlainPathMatcher.hits(in: text, needles: fileNeedles) {
                violations.append(AssetViolation(
                    file: relative, context: "file content", value: needle
                ))
            }
        }

        let report = FingerprintReport(
            assetsDirectoryPresent: true,
            assetsRenamed: renameOperations.map {
                AssetRename(from: $0.sourceSitePath, to: $0.targetSitePath)
            },
            alreadyFingerprinted: alreadyFingerprinted,
            exemptDotfiles: exemptDotfiles,
            removedFiles: (renameOperations.filter(\.dedupe).map { relativePath(of: $0.sourcePath, under: outputPath) }
                + stalePaths.map { relativePath(of: $0, under: outputPath) }).sorted(),
            rewrittenPages: rewrittenPages,
            violations: violations,
            dryRun: dryRun
        )
        guard report.isSuccess, !dryRun else { return report }

        // MARK: - Writes: hashed files → pages → stale copies → plain files (FR-006)

        do {
            // Hashed copies are written atomically and plain files are
            // removed only at the very end, so every interruption leaves
            // each plain asset in place and a retry recomputes the same
            // plan — the pass converges instead of stranding two hashed
            // copies with no plain file to disambiguate them.
            for operation in renameOperations where !operation.dedupe {
                let data = try Data(contentsOf: URL(fileURLWithPath: operation.sourcePath))
                try data.write(to: URL(fileURLWithPath: operation.targetPath), options: .atomic)
            }
            for plan in pagePlans {
                try plan.html.write(toFile: plan.absolutePath, atomically: true, encoding: .utf8)
            }
            for stalePath in stalePaths {
                try fileManager.removeItem(atPath: stalePath)
            }
            for operation in renameOperations {
                try fileManager.removeItem(atPath: operation.sourcePath)
            }
        } catch {
            throw AssetFingerprintError.writeFailed(error.localizedDescription)
        }

        return report
    }

    /// Recursively lists every regular file under `directory`, including
    /// dotfiles — callers apply their own hidden-file policy (FR-001 exempts
    /// dotfiles from hashing and from the plain-path sweep). An unreadable
    /// item fails the enumeration rather than being silently skipped, so a
    /// permission problem cannot hide assets from the pass.
    /// - Parameter directory: Root to enumerate.
    /// - Returns: Absolute file paths.
    /// - Throws: ``AssetFingerprintError/cannotEnumerate(_:)``.
    static func enumerateFiles(under directory: String) throws -> [String] {
        let fileManager = FileManager.default
        var enumerationError: Error?
        guard let enumerator = fileManager.enumerator(
            at: URL(fileURLWithPath: directory),
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [],
            errorHandler: { _, error in
                if enumerationError == nil { enumerationError = error }
                return false
            }
        ) else {
            throw AssetFingerprintError.cannotEnumerate(directory)
        }
        var files: [String] = []
        for case let fileURL as URL in enumerator {
            let path = fileURL.path
            guard (try? fileURL.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else {
                continue
            }
            files.append(path)
        }
        if let enumerationError {
            throw AssetFingerprintError.cannotEnumerate(
                "\(directory): \(enumerationError.localizedDescription)")
        }
        return files.sorted()
    }

    /// The absolute, symlink-resolved form of a site output root.
    ///
    /// Enumeration returns absolute paths and every site-relative path is
    /// computed against this prefix, so callers must normalize first — a
    /// relative `--path` would otherwise leak filesystem paths into rename
    /// keys and sweep needles, skipping every rewrite while reporting
    /// success.
    static func normalizedRoot(_ path: String) -> String {
        URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
            .resolvingSymlinksInPath().path
    }

    /// Path of `absolutePath` relative to `root`, with `/` separators.
    ///
    /// Symlinks are resolved on both sides first: directory enumerators
    /// return URL-standardized paths (`/var/…` becomes `/private/var/…` on
    /// macOS), so an unresolved prefix drop would misalign.
    static func relativePath(of absolutePath: String, under root: String) -> String {
        let resolvedAbsolute = (absolutePath as NSString).resolvingSymlinksInPath
        let resolvedRoot = (root as NSString).resolvingSymlinksInPath
        let prefix = resolvedRoot.hasSuffix("/") ? resolvedRoot : resolvedRoot + "/"
        guard resolvedAbsolute.hasPrefix(prefix) else { return absolutePath }
        return String(resolvedAbsolute.dropFirst(prefix.count))
    }

    /// Whether any `/`-separated component of a root-relative path starts
    /// with `.` — dotfiles and dot-directories are never served (FR-001).
    /// Delegates to ``AssetNaming/isDotfile(_:)`` so the basename rule has
    /// one definition.
    static func hasDotComponent(_ relativePath: String) -> Bool {
        relativePath.split(separator: "/").contains { AssetNaming.isDotfile(String($0)) }
    }
}
