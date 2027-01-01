//
//  AssetFingerprinterConvergenceTests.swift
//  UtilitiesTests
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Testing
import UtilLib

@Suite("AssetFingerprinter Convergence Tests")
struct AssetFingerprinterConvergenceTests {

    // MARK: - Convergence after interrupted writes

    /// Every file under `root` as `relative-path → contents`.
    private func snapshot(_ root: URL) throws -> [String: String] {
        var files: [String: String] = [:]
        let rootPath = root.resolvingSymlinksInPath().path
        guard let enumerator = FileManager.default.enumerator(
            at: root, includingPropertiesForKeys: nil
        ) else { return [:] }
        for case let url as URL in enumerator {
            let values = try url.resourceValues(forKeys: [.isRegularFileKey])
            guard values.isRegularFile == true else { continue }
            let itemPath = url.resolvingSymlinksInPath().path
            let relative = String(itemPath.dropFirst(rootPath.count + 1))
            files[relative] = try String(contentsOf: url, encoding: .utf8)
        }
        return files
    }

    /// The shared fixture: plain `copy.js` + `site.css`, a stale hashed
    /// `copy-<old>.js`, and a page referencing both plainly.
    /// `pageSubdirectory` places the page under `pages/` so its write can
    /// be made to fail.
    private func makeConvergenceSite(pageSubdirectory: Bool = false) throws -> URL {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("assets-fp-\(UUID().uuidString)")
        let assets = root.appendingPathComponent("assets")
        try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
        try Data("new content".utf8).write(to: assets.appendingPathComponent("copy.js"))
        try Data("body{}".utf8).write(to: assets.appendingPathComponent("site.css"))
        let oldHash = AssetNaming.contentHash(of: Data("old content".utf8))
        let staleName = AssetNaming.fingerprintedName(for: "copy.js", hash: oldHash)
        try Data("old content".utf8).write(to: assets.appendingPathComponent(staleName))

        let html = """
        <html><body><script src="/assets/copy.js"></script><link href="/assets/site.css"></body></html>
        """
        let page = pageSubdirectory
            ? root.appendingPathComponent("pages/index.html")
            : root.appendingPathComponent("index.html")
        try FileManager.default.createDirectory(
            at: page.deletingLastPathComponent(), withIntermediateDirectories: true)
        try html.write(to: page, atomically: true, encoding: .utf8)
        return root
    }

    /// The tree an uninterrupted run produces for ``makeConvergenceSite``.
    private func referenceTree(pageSubdirectory: Bool = false) throws -> [String: String] {
        let root = try makeConvergenceSite(pageSubdirectory: pageSubdirectory)
        defer { cleanupFingerprintSite(root) }
        _ = try AssetFingerprinter.fingerprint(at: root.path)
        return try snapshot(root)
    }

    /// Writes the hashed twin of each plain asset beside it — the state
    /// after the copy phase completes (or partially completes).
    private func addHashedCopies(to assets: URL) throws {
        for (plain, contents) in [("copy.js", "new content"), ("site.css", "body{}")] {
            let hash = AssetNaming.contentHash(of: Data(contents.utf8))
            let hashed = AssetNaming.fingerprintedName(for: plain, hash: hash)
            try Data(contents.utf8).write(to: assets.appendingPathComponent(hashed))
        }
    }

    @Test("retry after hashed copies but before page writes converges")
    func convergesAfterCopiesBeforePages() throws {
        let reference = try referenceTree()
        let root = try makeConvergenceSite()
        defer { cleanupFingerprintSite(root) }

        // Mid-run state: hashed copies exist beside every plain file, the
        // stale copy is still present, and the page still names plain paths.
        try addHashedCopies(to: root.appendingPathComponent("assets"))

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(report.isSuccess)
        #expect(try snapshot(root) == reference)
    }

    @Test("retry after page writes but before removals converges")
    func convergesAfterPagesBeforeRemovals() throws {
        let reference = try referenceTree()
        let root = try makeConvergenceSite()
        defer { cleanupFingerprintSite(root) }

        // Mid-run state: hashed copies and the rewritten page exist; plain
        // files and the stale copy still do too.
        try addHashedCopies(to: root.appendingPathComponent("assets"))
        try reference["index.html"]!.write(
            to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(report.isSuccess)
        #expect(try snapshot(root) == reference)
    }

    @Test("retry during plain-file removal converges")
    func convergesDuringPlainRemoval() throws {
        let reference = try referenceTree()
        let root = try makeConvergenceSite()
        defer { cleanupFingerprintSite(root) }

        // Mid-run state: copy.js's plain file and the stale copy are gone;
        // site.css's plain file remains; the page is already rewritten.
        let assets = root.appendingPathComponent("assets")
        try FileManager.default.removeItem(at: assets.appendingPathComponent("copy.js"))
        let oldHash = AssetNaming.contentHash(of: Data("old content".utf8))
        let staleName = AssetNaming.fingerprintedName(for: "copy.js", hash: oldHash)
        try FileManager.default.removeItem(at: assets.appendingPathComponent(staleName))
        try addHashedCopies(to: assets)
        try reference["index.html"]!.write(
            to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(report.isSuccess)
        #expect(try snapshot(root) == reference)
    }

    @Test("a failed page write leaves every plain file for the retry")
    func writeFailureKeepsPlainFiles() throws {
        let reference = try referenceTree(pageSubdirectory: true)
        let root = try makeConvergenceSite(pageSubdirectory: true)
        defer { cleanupFingerprintSite(root) }
        let pages = root.appendingPathComponent("pages")
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: pages.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: pages.path)
        }

        #expect(throws: AssetFingerprintError.self) {
            _ = try AssetFingerprinter.fingerprint(at: root.path)
        }

        // Hashed copies were created, but every plain file and the stale
        // copy survived — the retry can still compute the same plan.
        let assets = root.appendingPathComponent("assets")
        #expect(FileManager.default.fileExists(atPath: assets.appendingPathComponent("copy.js").path))
        #expect(FileManager.default.fileExists(atPath: assets.appendingPathComponent("site.css").path))
        let newHash = AssetNaming.contentHash(of: Data("new content".utf8))
        #expect(FileManager.default.fileExists(atPath: assets.appendingPathComponent(
            AssetNaming.fingerprintedName(for: "copy.js", hash: newHash)).path))

        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: pages.path)
        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(report.isSuccess)
        #expect(try snapshot(root) == reference)
    }
}
