//
//  AssetFingerprinterEdgeCaseTests.swift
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

@Suite("AssetFingerprinter Edge Case Tests")
struct AssetFingerprinterEdgeCaseTests {

    // MARK: - Reference forms and edge filenames

    @Test("an HTML file under assets/ fails the pass — pages belong outside assets/")
    func htmlUnderAssetsFails() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("assets-fp-\(UUID().uuidString)")
        let assets = root.appendingPathComponent("assets")
        try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
        defer { cleanupFingerprintSite(root) }
        try Data("console.log(1)".utf8).write(to: assets.appendingPathComponent("copy.js"))
        // An HTML file inside assets/ referencing a sibling asset.
        try """
        <html><body><a href="/assets/copy.js">x</a></body></html>
        """.write(to: assets.appendingPathComponent("widget.html"), atomically: true, encoding: .utf8)
        try """
        <html><body><script src="/assets/copy.js"></script></body></html>
        """.write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(!report.isSuccess)
        #expect(report.violations.contains {
            $0.file == "assets/widget.html" && $0.value.contains("under assets/")
        })
        // Nothing was written — no hashed copies, plain files untouched.
        #expect(FileManager.default.fileExists(atPath: assets.appendingPathComponent("copy.js").path))
        #expect(FileManager.default.fileExists(atPath: assets.appendingPathComponent("widget.html").path))
        let names = try FileManager.default.contentsOfDirectory(atPath: assets.path)
        #expect(names.sorted() == ["copy.js", "widget.html"])
    }

    @Test("a self-contained HTML file under assets/ still fails the pass")
    func selfContainedHTMLUnderAssetsFails() throws {
        // No asset references at all — the ban is on the file's location,
        // not on whether it would need a rewrite: Pages serves it at
        // extensionless URLs that change on every fingerprint.
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("assets-fp-\(UUID().uuidString)")
        let assets = root.appendingPathComponent("assets")
        try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
        defer { cleanupFingerprintSite(root) }
        try Data("console.log(1)".utf8).write(to: assets.appendingPathComponent("copy.js"))
        try "<html><body>static</body></html>"
            .write(to: assets.appendingPathComponent("widget.html"), atomically: true, encoding: .utf8)
        try "<html><body></body></html>"
            .write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(!report.isSuccess)
        #expect(report.violations.contains {
            $0.file == "assets/widget.html" && $0.value.contains("under assets/")
        })
        #expect(FileManager.default.fileExists(atPath: assets.appendingPathComponent("widget.html").path))
    }

    @Test("HTML in a subdirectory of assets/ fails the pass")
    func nestedHTMLUnderAssetsFails() throws {
        // widget/index.html is served at /assets/widget/ — renaming it
        // breaks folder-style inbound links just the same.
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("assets-fp-\(UUID().uuidString)")
        let widget = root.appendingPathComponent("assets/widget")
        try FileManager.default.createDirectory(at: widget, withIntermediateDirectories: true)
        defer { cleanupFingerprintSite(root) }
        try Data("console.log(1)".utf8).write(to: root.appendingPathComponent("assets/copy.js"))
        try "<html><body>static</body></html>"
            .write(to: widget.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
        try "<html><body></body></html>"
            .write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(!report.isSuccess)
        #expect(report.violations.contains {
            $0.file == "assets/widget/index.html" && $0.value.contains("under assets/")
        })
        #expect(FileManager.default.fileExists(atPath: widget.appendingPathComponent("index.html").path))
    }

    @Test("an already-fingerprinted-looking HTML file under assets/ still fails")
    func hashedNameHTMLUnderAssetsFails() throws {
        // The ban runs before the fingerprinted-form skip, so a page whose
        // name already looks hashed is caught too. The hash must be the
        // real content hash — a lookalike name would be treated as a plain
        // file and the test would pass even with the checks swapped.
        let html = "<html><body>static</body></html>"
        let hash = AssetNaming.contentHash(of: Data(html.utf8))
        let hashedName = AssetNaming.fingerprintedName(for: "widget.html", hash: hash)
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("assets-fp-\(UUID().uuidString)")
        let assets = root.appendingPathComponent("assets")
        try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
        defer { cleanupFingerprintSite(root) }
        try Data("console.log(1)".utf8).write(to: assets.appendingPathComponent("copy.js"))
        try html.write(to: assets.appendingPathComponent(hashedName), atomically: true, encoding: .utf8)
        try "<html><body></body></html>"
            .write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(!report.isSuccess)
        #expect(report.violations.contains {
            $0.file == "assets/\(hashedName)" && $0.value.contains("under assets/")
        })
    }

    @Test("an .HTM file under assets/ fails the pass in any capitalization")
    func uppercaseHTMUnderAssetsFails() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("assets-fp-\(UUID().uuidString)")
        let assets = root.appendingPathComponent("assets")
        try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
        defer { cleanupFingerprintSite(root) }
        try Data("console.log(1)".utf8).write(to: assets.appendingPathComponent("copy.js"))
        try "<html><body>static</body></html>"
            .write(to: assets.appendingPathComponent("widget.HTM"), atomically: true, encoding: .utf8)
        try "<html><body></body></html>"
            .write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(!report.isSuccess)
        #expect(report.violations.contains {
            $0.file == "assets/widget.HTM" && $0.value.contains("under assets/")
        })
    }

    @Test("JSON solidus escapes and percent-encoded paths fail the pass")
    func escapedReferencesFail() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("assets-fp-\(UUID().uuidString)")
        let assets = root.appendingPathComponent("assets")
        try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
        defer { cleanupFingerprintSite(root) }
        try Data("console.log(1)".utf8).write(to: assets.appendingPathComponent("copy.js"))
        try Data("pdf".utf8).write(to: assets.appendingPathComponent("My Guide.pdf"))
        try """
        <html><body>
        <script type="application/ld+json">{"url":"\\/assets\\/copy.js"}</script>
        <a href="/assets/My%20Guide.pdf">pdf</a>
        <script src="/assets/copy.js"></script>
        </body></html>
        """.write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(!report.isSuccess)
        #expect(report.violations.contains { $0.value == "assets/copy.js" })
        #expect(report.violations.contains { $0.value == "assets/My Guide.pdf" })
        // Nothing was written.
        #expect(FileManager.default.fileExists(atPath: assets.appendingPathComponent("copy.js").path))
        #expect(FileManager.default.fileExists(atPath: assets.appendingPathComponent("My Guide.pdf").path))
    }

    @Test("assets whose names contain each other both fingerprint correctly")
    func nameContainmentPairs() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("assets-fp-\(UUID().uuidString)")
        let assets = root.appendingPathComponent("assets")
        try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
        defer { cleanupFingerprintSite(root) }
        // `copy.js` is a substring of `copy.jsx` — boundary rules must keep
        // their references distinct.
        try Data("a".utf8).write(to: assets.appendingPathComponent("copy.js"))
        try Data("b".utf8).write(to: assets.appendingPathComponent("copy.jsx"))
        try """
        <html><body>
        <script src="/assets/copy.js"></script>
        <script src="/assets/copy.jsx" type="text/babel"></script>
        </body></html>
        """.write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(report.isSuccess)
        #expect(report.assetsRenamed.count == 2)

        let names = try FileManager.default.contentsOfDirectory(atPath: assets.path).sorted()
        #expect(names.count == 2)
        #expect(names.contains { $0.hasPrefix("copy-") && $0.hasSuffix(".js") })
        #expect(names.contains { $0.hasPrefix("copy-") && $0.hasSuffix(".jsx") })

        let page = try String(contentsOf: root.appendingPathComponent("index.html"), encoding: .utf8)
        for rename in report.assetsRenamed {
            #expect(page.contains(rename.to))
        }
        #expect(!page.contains("/assets/copy.js\""))
        #expect(!page.contains("/assets/copy.jsx\""))
    }

    @Test("a fingerprinted-shape file whose hash does not match is renamed, never deleted")
    func wrongHashLookalikeKept() throws {
        let contents = "lookalike contents"
        let realHash = AssetNaming.contentHash(of: Data(contents.utf8))
        let wrongHash = realHash == "deadbeef" ? "00000000" : "deadbeef"
        let lookalikeName = "copy-\(wrongHash).js"

        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("assets-fp-\(UUID().uuidString)")
        let assets = root.appendingPathComponent("assets")
        try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
        defer { cleanupFingerprintSite(root) }
        try Data("new content".utf8).write(to: assets.appendingPathComponent("copy.js"))
        try Data(contents.utf8).write(to: assets.appendingPathComponent(lookalikeName))
        try """
        <html><body>
        <script src="/assets/copy.js"></script>
        <script src="/assets/\(lookalikeName)"></script>
        </body></html>
        """.write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        let report = try AssetFingerprinter.fingerprint(at: root.path)
        #expect(report.isSuccess)

        // The lookalike is treated as a plain file and renamed with its
        // full stem kept — it is never deleted as a stale copy.
        let names = try FileManager.default.contentsOfDirectory(atPath: assets.path).sorted()
        #expect(names.count == 2)
        #expect(names.contains { $0.hasPrefix("copy-deadbeef-") || $0.hasPrefix("copy-00000000-") })
        #expect(!names.contains(lookalikeName))
        let page = try String(contentsOf: root.appendingPathComponent("index.html"), encoding: .utf8)
        #expect(report.assetsRenamed.count == 2)
        #expect(!page.contains("/assets/\(lookalikeName)\""))
    }

    @Test("a relative site path produces site-relative rename keys")
    func relativePathInput() throws {
        // The documented --path form is relative; without normalization the
        // rename keys would leak absolute filesystem paths and every
        // rewrite would silently miss.
        let name = "assets-fp-rel-\(UUID().uuidString)"
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".build/\(name)")
        let assets = root.appendingPathComponent("assets")
        try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
        defer { cleanupFingerprintSite(root) }
        try Data("console.log(1)".utf8).write(to: assets.appendingPathComponent("copy.js"))
        try """
        <html><body><script src="/assets/copy.js"></script></body></html>
        """.write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        let report = try AssetFingerprinter.fingerprint(at: ".build/\(name)")
        #expect(report.isSuccess)
        #expect(report.assetsRenamed.count == 1)
        #expect(report.assetsRenamed[0].from == "/assets/copy.js")
        #expect(report.assetsRenamed[0].to.hasPrefix("/assets/copy-"))

        let page = try String(contentsOf: root.appendingPathComponent("index.html"), encoding: .utf8)
        #expect(page.contains(report.assetsRenamed[0].to))
        #expect(!FileManager.default.fileExists(atPath: assets.appendingPathComponent("copy.js").path))
    }
}
