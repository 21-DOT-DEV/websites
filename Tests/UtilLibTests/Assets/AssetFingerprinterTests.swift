//
//  AssetFingerprinterTests.swift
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

@Suite("AssetFingerprinter Tests")
struct AssetFingerprinterTests {

    @Test("renames the asset, rewrites the page, and removes the plain file")
    func fingerprintsEndToEnd() throws {
        let root = try makeFingerprintSite()
        defer { cleanupFingerprintSite(root) }

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(report.isSuccess)
        #expect(report.assetsDirectoryPresent)
        #expect(report.assetsRenamed.count == 1)
        #expect(report.assetsRenamed[0].from == "/assets/copy.js")
        #expect(report.assetsRenamed[0].to.hasPrefix("/assets/copy-"))
        #expect(report.assetsRenamed[0].to.hasSuffix(".js"))
        #expect(report.rewrittenPages.count == 1)
        #expect(report.rewrittenPages[0].replacements == 1)

        let assets = root.appendingPathComponent("assets")
        let names = try FileManager.default.contentsOfDirectory(atPath: assets.path)
        #expect(names.count == 1)
        #expect(names[0].hasPrefix("copy-"))
        #expect(names[0].hasSuffix(".js"))
        #expect(!FileManager.default.fileExists(atPath: assets.appendingPathComponent("copy.js").path))

        let hashed = names[0]
        let page = try String(contentsOf: root.appendingPathComponent("index.html"), encoding: .utf8)
        #expect(page.contains("src=\"/assets/\(hashed)\""))
        #expect(!page.contains("/assets/copy.js\""))
    }

    @Test("is idempotent — a second run is a no-op")
    func idempotent() throws {
        let root = try makeFingerprintSite()
        defer { cleanupFingerprintSite(root) }

        _ = try AssetFingerprinter.fingerprint(at: root.path)
        let second = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(second.isSuccess)
        #expect(second.assetsRenamed.isEmpty)
        #expect(second.alreadyFingerprinted == 1)
        #expect(second.rewrittenPages.isEmpty)
        #expect(second.removedFiles.isEmpty)
    }

    @Test("dry run reports the plan without writing")
    func dryRun() throws {
        let root = try makeFingerprintSite()
        defer { cleanupFingerprintSite(root) }

        let report = try AssetFingerprinter.fingerprint(at: root.path, dryRun: true)
        #expect(report.isSuccess)
        #expect(report.assetsRenamed.count == 1)
        #expect(report.dryRun)

        // Nothing changed on disk.
        #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("assets/copy.js").path))
        let page = try String(contentsOf: root.appendingPathComponent("index.html"), encoding: .utf8)
        #expect(page.contains(#"src="/assets/copy.js""#))
    }

    @Test("deletes a stale hashed copy when the plain file returns with new content")
    func staleCopyDeleted() throws {
        let root = try makeFingerprintSite(assetContents: "new content")
        defer { cleanupFingerprintSite(root) }

        // A fingerprinted-form file holding *old* content — valid shape and
        // matching its own hash, so FR-005 deletes it.
        let oldHash = AssetNaming.contentHash(of: Data("old content".utf8))
        let staleName = AssetNaming.fingerprintedName(for: "copy.js", hash: oldHash)
        try Data("old content".utf8)
            .write(to: root.appendingPathComponent("assets/\(staleName)"))

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(report.isSuccess)
        #expect(report.removedFiles.contains("assets/\(staleName)"))
        #expect(!FileManager.default.fileExists(
            atPath: root.appendingPathComponent("assets/\(staleName)").path))

        // Exactly one hashed copy of the *new* content remains.
        let names = try FileManager.default.contentsOfDirectory(
            atPath: root.appendingPathComponent("assets").path)
        #expect(names.count == 1)
        #expect(names[0] != staleName)

        // The page was rewritten to the fresh target, never the stale copy.
        let page = try String(contentsOf: root.appendingPathComponent("index.html"), encoding: .utf8)
        #expect(page.contains(report.assetsRenamed[0].to))
        #expect(!page.contains(staleName))
    }

    @Test("a plain reference to an already-fingerprinted asset is rewritten")
    func healsPlainReferenceToFingerprintedAsset() throws {
        // The state an interrupted run leaves behind: the hashed file
        // exists, the plain file is gone, and the page still names the
        // plain path. The retry must converge, not report a clean no-op.
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("assets-fp-\(UUID().uuidString)")
        let assets = root.appendingPathComponent("assets")
        try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
        defer { cleanupFingerprintSite(root) }

        let contents = Data("console.log(1)".utf8)
        let hash = AssetNaming.contentHash(of: contents)
        let hashedName = AssetNaming.fingerprintedName(for: "copy.js", hash: hash)
        try contents.write(to: assets.appendingPathComponent(hashedName))
        try """
        <html><body><script src="/assets/copy.js" defer></script></body></html>
        """.write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(report.isSuccess)
        #expect(report.assetsRenamed.isEmpty)
        #expect(report.alreadyFingerprinted == 1)
        #expect(report.rewrittenPages.count == 1)

        let page = try String(contentsOf: root.appendingPathComponent("index.html"), encoding: .utf8)
        #expect(page.contains("/assets/\(hashedName)"))
        #expect(!page.contains("/assets/copy.js\""))
    }

    @Test("two fingerprinted copies de-hashing to one plain name fail")
    func ambiguousFingerprintedCopies() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("assets-fp-\(UUID().uuidString)")
        let assets = root.appendingPathComponent("assets")
        try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
        defer { cleanupFingerprintSite(root) }

        // copy-<h1>.js and copy-<h2>.js are both valid fingerprinted files
        // with different contents — references to /assets/copy.js cannot
        // tell which asset they mean.
        for contents in ["one", "two"] {
            let hash = AssetNaming.contentHash(of: Data(contents.utf8))
            let name = AssetNaming.fingerprintedName(for: "copy.js", hash: hash)
            try Data(contents.utf8).write(to: assets.appendingPathComponent(name))
        }
        try "<html><body></body></html>"
            .write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(!report.isSuccess)
        #expect(report.violations.contains {
            $0.context == "asset filename" && $0.value.contains("ambiguous")
        })
    }

    @Test("an unreadable subdirectory fails enumeration instead of being skipped")
    func unreadableSubdirectoryFails() throws {
        let root = try makeFingerprintSite()
        defer { cleanupFingerprintSite(root) }
        let locked = root.appendingPathComponent("assets/locked")
        try FileManager.default.createDirectory(at: locked, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: locked.appendingPathComponent("hidden.js"))
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: locked.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path)
        }

        #expect(throws: AssetFingerprintError.self) {
            _ = try AssetFingerprinter.fingerprint(at: root.path)
        }
    }

    @Test("dedupes when the hashed twin already exists with identical contents")
    func dedupeIdenticalTwin() throws {
        let root = try makeFingerprintSite()
        defer { cleanupFingerprintSite(root) }

        let hash = AssetNaming.contentHash(of: Data("console.log(1)".utf8))
        let twinName = AssetNaming.fingerprintedName(for: "copy.js", hash: hash)
        try Data("console.log(1)".utf8)
            .write(to: root.appendingPathComponent("assets/\(twinName)"))

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(report.isSuccess)
        // The plain file is removed; the twin is kept, not duplicated.
        #expect(report.removedFiles.contains("assets/copy.js"))
        let names = try FileManager.default.contentsOfDirectory(
            atPath: root.appendingPathComponent("assets").path)
        #expect(names == [twinName])
        let page = try String(contentsOf: root.appendingPathComponent("index.html"), encoding: .utf8)
        #expect(page.contains("/assets/\(twinName)"))
    }

    @Test("keeps a fingerprinted twin with different contents as a violation")
    func conflictingTwin() throws {
        let root = try makeFingerprintSite()
        defer { cleanupFingerprintSite(root) }

        // Occupy the computed target name with different bytes — a real
        // content hash can never collide, so this state signals corruption.
        let hash = AssetNaming.contentHash(of: Data("console.log(1)".utf8))
        let targetName = AssetNaming.fingerprintedName(for: "copy.js", hash: hash)
        try Data("different".utf8)
            .write(to: root.appendingPathComponent("assets/\(targetName)"))

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(!report.isSuccess)
        #expect(report.violations.contains {
            $0.context == "asset rename" && $0.value.contains("different contents")
        })
        // Nothing was written.
        #expect(FileManager.default.fileExists(
            atPath: root.appendingPathComponent("assets/copy.js").path))
    }

    @Test("dotfiles under assets/ are exempt")
    func dotfilesExempt() throws {
        let root = try makeFingerprintSite()
        defer { cleanupFingerprintSite(root) }
        try Data("x".utf8).write(to: root.appendingPathComponent("assets/.DS_Store"))

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(report.isSuccess)
        #expect(report.exemptDotfiles == 1)
        #expect(FileManager.default.fileExists(
            atPath: root.appendingPathComponent("assets/.DS_Store").path))
    }

    @Test("missing assets directory is a successful no-op")
    func missingAssetsDir() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("assets-fp-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { cleanupFingerprintSite(root) }

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(report.isSuccess)
        #expect(!report.assetsDirectoryPresent)
        #expect(report.assetsRenamed.isEmpty)
    }

    @Test("a surviving plain-path reference fails the whole pass before writes")
    func violationBlocksAllWrites() throws {
        let root = try makeFingerprintSite(pageHTML: """
        <html><body>
        <script src="/assets/copy.js"></script>
        <div data-url="/assets/copy.js"></div>
        </body></html>
        """)
        defer { cleanupFingerprintSite(root) }

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(!report.isSuccess)
        #expect(report.violations.contains { $0.value == "assets/copy.js" })

        // FR-006: compute+validate before writing — the plain file and the
        // page are both untouched.
        #expect(FileManager.default.fileExists(
            atPath: root.appendingPathComponent("assets/copy.js").path))
        let names = try FileManager.default.contentsOfDirectory(
            atPath: root.appendingPathComponent("assets").path)
        #expect(names == ["copy.js"])
        let page = try String(contentsOf: root.appendingPathComponent("index.html"), encoding: .utf8)
        #expect(page.contains(#"src="/assets/copy.js""#))
    }

    @Test("a plain path inside any swept file type fails the pass", arguments: [
        "css", "js", "mjs", "cjs", "json", "xml", "webmanifest", "txt",
    ])
    func sweptFileViolation(_ ext: String) throws {
        let root = try makeFingerprintSite()
        defer { cleanupFingerprintSite(root) }
        // An unrelated file of each swept type naming the asset's plain path.
        try "const u = '/assets/copy.js';".write(
            to: root.appendingPathComponent("app.\(ext)"), atomically: true, encoding: .utf8)

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(!report.isSuccess)
        #expect(report.violations.contains {
            $0.file == "app.\(ext)" && $0.value == "assets/copy.js"
        })
        #expect(FileManager.default.fileExists(
            atPath: root.appendingPathComponent("assets/copy.js").path))
    }

    @Test("a swept file under assets/ naming a sibling asset fails the pass")
    func sweptAssetNamesSibling() throws {
        let root = try makeFingerprintSite()
        defer { cleanupFingerprintSite(root) }
        // A helper script shipped alongside the assets still names the
        // plain path — the sweep covers files under assets/ too.
        try "import '/assets/copy.js';".write(
            to: root.appendingPathComponent("assets/helper.js"), atomically: true, encoding: .utf8)

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(!report.isSuccess)
        #expect(report.violations.contains {
            $0.file == "assets/helper.js" && $0.value == "assets/copy.js"
        })
        #expect(FileManager.default.fileExists(
            atPath: root.appendingPathComponent("assets/copy.js").path))
    }

    @Test("a swept file under assets/ fails on a ./-relative sibling reference")
    func sweptAssetDotRelativeSibling() throws {
        let root = try makeFingerprintTree(files: [
            "assets/js/app.js": "import './helper.js';",
            "assets/js/helper.js": "export const x = 1;",
        ])
        defer { cleanupFingerprintSite(root) }

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(!report.isSuccess)
        #expect(report.violations.contains {
            $0.file == "assets/js/app.js" && $0.value == "helper.js"
        })
    }

    @Test("a swept CSS file under assets/ fails on a bare url() sibling reference")
    func sweptAssetBareURLSibling() throws {
        let root = try makeFingerprintTree(files: [
            "assets/css/site.css": "a{background:url(font.woff2)}",
            "assets/css/font.woff2": "wOF2",
        ])
        defer { cleanupFingerprintSite(root) }

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(!report.isSuccess)
        #expect(report.violations.contains {
            $0.file == "assets/css/site.css" && $0.value == "font.woff2"
        })
    }

    @Test("a swept file under assets/ fails on a ../-relative sibling reference")
    func sweptAssetDotDotRelative() throws {
        let root = try makeFingerprintTree(files: [
            "assets/js/app.js": "import '../img/a.png';",
            "assets/img/a.png": "png",
        ])
        defer { cleanupFingerprintSite(root) }

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(!report.isSuccess)
        #expect(report.violations.contains {
            $0.file == "assets/js/app.js" && $0.value == "../img/a.png"
        })
    }

    @Test("a swept file under assets/ fails on a new URL() sibling reference")
    func sweptAssetNewURLSibling() throws {
        // The WASM-loader spelling: bare filename inside new URL().
        let root = try makeFingerprintTree(files: [
            "assets/js/app.js": "const u = new URL('module.wasm', import.meta.url);",
            "assets/js/module.wasm": "wasm",
        ])
        defer { cleanupFingerprintSite(root) }

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(!report.isSuccess)
        #expect(report.violations.contains {
            $0.file == "assets/js/app.js" && $0.value == "module.wasm"
        })
    }

    @Test("a swept file under assets/ may mention its own name")
    func sweptAssetSelfNameAllowed() throws {
        let root = try makeFingerprintTree(files: [
            "assets/helper.js": "// helper.js — entry point\nconsole.log(1)",
        ])
        defer { cleanupFingerprintSite(root) }

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(report.isSuccess)
        #expect(report.assetsRenamed.count == 1)
    }

    @Test("an extensionless asset's bare name in a sibling does not fail")
    func sweptAssetExtensionlessBareAllowed() throws {
        let root = try makeFingerprintTree(files: [
            "assets/app.js": "// see LICENSE for terms\nconsole.log(1)",
            "assets/LICENSE": "MIT",
        ])
        defer { cleanupFingerprintSite(root) }

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(report.isSuccess)
        #expect(report.assetsRenamed.count == 2)
    }

    @Test("a .txt file under assets/ may list sibling filenames")
    func sweptTxtAssetListsSiblings() throws {
        let root = try makeFingerprintTree(files: [
            "assets/credits.txt": "Fonts: font.woff2, icons.png",
            "assets/font.woff2": "wOF2",
            "assets/icons.png": "png",
        ])
        defer { cleanupFingerprintSite(root) }

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(report.isSuccess)
        #expect(report.assetsRenamed.count == 3)
    }

    @Test("extensionless and nested assets get hashed names in place")
    func nestedAndExtensionless() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("assets-fp-\(UUID().uuidString)")
        let sub = root.appendingPathComponent("assets/sub")
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        defer { cleanupFingerprintSite(root) }
        try Data("lic".utf8).write(to: root.appendingPathComponent("assets/LICENSE"))
        try Data("css".utf8).write(to: sub.appendingPathComponent("x.css"))
        try """
        <html><body><link href="/assets/sub/x.css"><a href="/assets/LICENSE">l</a></body></html>
        """.write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(report.isSuccess)
        #expect(report.assetsRenamed.count == 2)
        #expect(report.assetsRenamed.contains {
            $0.from == "/assets/LICENSE" && $0.to.hasPrefix("/assets/LICENSE-") && !$0.to.contains(".")
        })
        #expect(report.assetsRenamed.contains {
            $0.from == "/assets/sub/x.css" && $0.to.hasPrefix("/assets/sub/x-") && $0.to.hasSuffix(".css")
        })

        let page = try String(contentsOf: root.appendingPathComponent("index.html"), encoding: .utf8)
        #expect(!page.contains("/assets/sub/x.css\""))
        #expect(!page.contains("/assets/LICENSE\""))
    }
}
