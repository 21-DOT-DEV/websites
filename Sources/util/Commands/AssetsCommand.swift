//
//  AssetsCommand.swift
//  util
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import ArgumentParser
import Foundation
import UtilLib

struct AssetsCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "assets",
        abstract: "Content-hash asset filenames and verify the headers policy",
        subcommands: [Fingerprint.self, Check.self],
        defaultSubcommand: Fingerprint.self
    )
}

extension AssetsCommand {
    /// Renames every non-dotfile under `<output>/assets/` to its
    /// content-hashed form and rewrites `src`/`href` references in generated
    /// HTML. Fails the build when any plain asset path survives — in HTML
    /// attributes, inline `<script>`/`<style>` bodies, or swept CSS/JS/JSON/
    /// XML/webmanifest/`.txt` files (spec 017 FR-003).
    struct Fingerprint: ParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "fingerprint",
            abstract: "Rename assets to content-hashed filenames and rewrite references"
        )

        @Option(name: .long, help: "Site output directory containing an assets/ folder")
        var path: String

        @Flag(name: .long, help: "Preview changes without modifying files")
        var dryRun: Bool = false

        mutating func validate() throws {
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory),
                  isDirectory.boolValue else {
                throw ValidationError("Path does not exist or is not a directory: \(path)")
            }
        }

        mutating func run() throws {
            print("Fingerprinting assets in \(path)...\(dryRun ? " (dry run)" : "")")
            print()

            let report = try AssetFingerprinter.fingerprint(at: path, dryRun: dryRun)

            guard report.assetsDirectoryPresent else {
                print("No assets/ directory found — nothing to fingerprint")
                return
            }

            // Plan lines describe what would happen — printing them on a
            // failed run would read like partial success, so they appear
            // only for dry runs and successful writes. Dry-run lines use
            // "would" verbs because nothing was written.
            if dryRun || report.isSuccess {
                for rename in report.assetsRenamed {
                    print(dryRun
                        ? "  would rename \(rename.from) → \(rename.to)"
                        : "✅ \(rename.from) → \(rename.to)")
                }
                for file in report.removedFiles {
                    print(dryRun ? "  would remove \(file)" : "🗑️  removed \(file)")
                }
                if report.alreadyFingerprinted > 0 || report.exemptDotfiles > 0 {
                    print("⏭️  \(report.alreadyFingerprinted) already fingerprinted, \(report.exemptDotfiles) dotfile(s) exempt")
                }
                if !report.rewrittenPages.isEmpty {
                    let replacements = report.rewrittenPages.reduce(0) { $0 + $1.replacements }
                    let pages = report.rewrittenPages.count
                    print(dryRun
                        ? "  would rewrite \(replacements) reference\(replacements == 1 ? "" : "s") across \(pages) page\(pages == 1 ? "" : "s")"
                        : "📝 Rewrote \(replacements) reference\(replacements == 1 ? "" : "s") across \(pages) page\(pages == 1 ? "" : "s")")
                }
            }

            for violation in report.violations {
                print("❌ \(violation.file) (\(violation.context)): \(violation.value)")
            }
            if !report.violations.isEmpty { print() }

            if dryRun {
                print("Result: dry run — \(report.assetsRenamed.count) asset(s) would be renamed, \(report.removedFiles.count) file(s) removed")
                if report.isSuccess { return }
            } else if report.isSuccess {
                print("Result: \(report.assetsRenamed.count) asset(s) fingerprinted")
                return
            }

            print("Result: \(report.violations.count) violation\(report.violations.count == 1 ? "" : "s") — nothing was written")
            throw ExitCode.failure
        }
    }

    /// Verifies that every non-dotfile under `<output>/assets/` carries a
    /// content-matching fingerprinted name — but only when the headers file
    /// actually arms the check (spec 017 FR-008). Armed means a `_headers`
    /// rule matching an `/assets/` path sets `immutable` in `Cache-Control`;
    /// without that rule the filenames can stay plain.
    struct Check: ParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "check",
            abstract: "Fail when assets lack content-hashed names and headers cache them immutable"
        )

        @Option(name: .long, help: "Site output directory containing an assets/ folder")
        var path: String

        @Option(name: .long, help: "Headers file to evaluate (default: <path>/_headers)")
        var headers: String?

        mutating func validate() throws {
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory),
                  isDirectory.boolValue else {
                throw ValidationError("Path does not exist or is not a directory: \(path)")
            }
        }

        mutating func run() throws {
            let headersPath = headers
                ?? (path as NSString).appendingPathComponent("_headers")
            print("Checking asset filenames in \(path) against \(headersPath)...")
            print()

            let report = try AssetChecker.check(at: path, headersPath: headersPath)

            guard report.armed else {
                print("Result: not armed — no \(headersPath) rule matching /assets/ sets immutable")
                return
            }
            print("Armed by rule: \(report.armedBy ?? "?")")

            for violation in report.violations {
                print("❌ \(violation.file) (\(violation.context)): \(violation.value)")
            }
            if !report.violations.isEmpty { print() }

            print("Checked: \(report.filesChecked) asset file\(report.filesChecked == 1 ? "" : "s") across \(report.rulesExamined) header rule\(report.rulesExamined == 1 ? "" : "s")")
            if report.isSuccess {
                print("Result: all assets carry content-matching fingerprints ✓")
            } else {
                print("Result: \(report.violations.count) violation\(report.violations.count == 1 ? "" : "s")")
                throw ExitCode.failure
            }
        }
    }
}
