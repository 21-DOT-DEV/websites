//
//  AssetsCommandTests.swift
//  UtilitiesCLITests
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Testing
import Subprocess
import System

@Suite("Assets Command CLI Tests")
struct AssetsCommandTests {

    /// A scratch site: `assets/copy.js` plus a page referencing it.
    private func makeSite() throws -> URL {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("assets-cli-\(UUID().uuidString)")
        let assets = root.appendingPathComponent("assets")
        try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
        try "console.log(1)".write(
            to: assets.appendingPathComponent("copy.js"), atomically: true, encoding: .utf8)
        try """
        <html><body><script src="/assets/copy.js" defer></script></body></html>
        """.write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
        return root
    }

    private func run(_ arguments: [String]) async throws -> (Int32, String, String) {
        let result = try await Subprocess.run(
            .path(FilePath(".build/debug/util")),
            arguments: .init(arguments),
            output: .string(limit: 16384),
            error: .string(limit: 8192)
        )
        guard case .exited(let code) = result.terminationStatus else {
            Issue.record("Unexpected termination")
            return (-1, "", "")
        }
        return (Int32(code), result.standardOutput ?? "", result.standardError ?? "")
    }

    @Test("fingerprint requires --path")
    func fingerprintRequiresPath() async throws {
        let (code, _, _) = try await run(["assets", "fingerprint"])
        #expect(code != 0)
    }

    @Test("fingerprint validates the path is a directory")
    func fingerprintValidatesPath() async throws {
        let (code, _, _) = try await run(["assets", "fingerprint", "--path", "/nonexistent"])
        #expect(code != 0)
    }

    @Test("fingerprint renames the asset and rewrites the page")
    func fingerprintEndToEnd() async throws {
        let root = try makeSite()
        defer { try? FileManager.default.removeItem(at: root) }

        let (code, stdout, _) = try await run(["assets", "fingerprint", "--path", root.path])
        #expect(code == 0)
        #expect(stdout.contains("/assets/copy.js → /assets/copy-"))
        #expect(stdout.contains("Result: 1 asset(s) fingerprinted"))

        let names = try FileManager.default.contentsOfDirectory(
            atPath: root.appendingPathComponent("assets").path)
        #expect(names.count == 1)
        #expect(names[0].hasPrefix("copy-") && names[0].hasSuffix(".js"))
        let page = try String(
            contentsOf: root.appendingPathComponent("index.html"), encoding: .utf8)
        #expect(page.contains("src=\"/assets/\(names[0])\""))
    }

    @Test("fingerprint --dry-run changes nothing")
    func fingerprintDryRun() async throws {
        let root = try makeSite()
        defer { try? FileManager.default.removeItem(at: root) }

        let (code, stdout, _) = try await run(
            ["assets", "fingerprint", "--path", root.path, "--dry-run"])
        #expect(code == 0)
        #expect(stdout.contains("dry run"))
        #expect(FileManager.default.fileExists(
            atPath: root.appendingPathComponent("assets/copy.js").path))
        let page = try String(
            contentsOf: root.appendingPathComponent("index.html"), encoding: .utf8)
        #expect(page.contains(#"src="/assets/copy.js""#))
    }

    @Test("fingerprint exits 1 and writes nothing when a plain path survives")
    func fingerprintViolationFails() async throws {
        let root = try makeSite()
        defer { try? FileManager.default.removeItem(at: root) }
        // A surviving plain-path reference in a non-rewritable attribute.
        try """
        <html><body>
        <script src="/assets/copy.js"></script>
        <div data-x="/assets/copy.js"></div>
        </body></html>
        """.write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        let (code, stdout, _) = try await run(["assets", "fingerprint", "--path", root.path])
        #expect(code == 1)
        #expect(stdout.contains("assets/copy.js"))
        #expect(FileManager.default.fileExists(
            atPath: root.appendingPathComponent("assets/copy.js").path))
    }

    @Test("fingerprint succeeds with a clear message when assets/ is absent")
    func fingerprintNoAssetsDir() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("assets-cli-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let (code, stdout, _) = try await run(["assets", "fingerprint", "--path", root.path])
        #expect(code == 0)
        #expect(stdout.contains("No assets/ directory"))
    }

    @Test("assets check exits 0 unarmed when no immutable rule covers assets")
    func checkNotArmed() async throws {
        let root = try makeSite()
        defer { try? FileManager.default.removeItem(at: root) }
        try "/assets/*\n  Cache-Control: public, max-age=3600\n"
            .write(to: root.appendingPathComponent("_headers"), atomically: true, encoding: .utf8)

        let (code, stdout, _) = try await run(["assets", "check", "--path", root.path])
        #expect(code == 0)
        #expect(stdout.contains("not armed"))
    }

    @Test("assets check defaults to <path>/_headers and fails when armed on plain names")
    func checkArmedDefaultHeaders() async throws {
        let root = try makeSite()
        defer { try? FileManager.default.removeItem(at: root) }
        try "/assets/*\n  Cache-Control: public, max-age=31536000, immutable\n"
            .write(to: root.appendingPathComponent("_headers"), atomically: true, encoding: .utf8)

        let (code, stdout, _) = try await run(["assets", "check", "--path", root.path])
        #expect(code == 1)
        #expect(stdout.contains("Armed by rule: /assets/*"))
        #expect(stdout.contains("assets/copy.js"))
    }

    @Test("assets check passes after fingerprinting when armed")
    func checkArmedAfterFingerprint() async throws {
        let root = try makeSite()
        defer { try? FileManager.default.removeItem(at: root) }
        try "/assets/*\n  Cache-Control: public, max-age=31536000, immutable\n"
            .write(to: root.appendingPathComponent("_headers"), atomically: true, encoding: .utf8)

        let (fpCode, _, _) = try await run(["assets", "fingerprint", "--path", root.path])
        #expect(fpCode == 0)

        let (code, stdout, _) = try await run(["assets", "check", "--path", root.path])
        #expect(code == 0)
        #expect(stdout.contains("content-matching fingerprints"))
    }

    @Test("assets check arms on a catch-all immutable rule too")
    func checkArmedCatchAll() async throws {
        let root = try makeSite()
        defer { try? FileManager.default.removeItem(at: root) }
        try "/*\n  Cache-Control: public, max-age=31536000, immutable\n"
            .write(to: root.appendingPathComponent("_headers"), atomically: true, encoding: .utf8)

        let (code, stdout, _) = try await run(["assets", "check", "--path", root.path])
        #expect(code == 1)
        #expect(stdout.contains("Armed by rule: /*"))
    }

    @Test("assets check honors --headers and fails on an unreadable file")
    func checkCustomHeaders() async throws {
        let root = try makeSite()
        defer { try? FileManager.default.removeItem(at: root) }

        // A custom headers file that arms the check.
        let headersPath = root.appendingPathComponent("policy.txt")
        try "/assets/*\n  Cache-Control: immutable\n"
            .write(to: headersPath, atomically: true, encoding: .utf8)
        let (code, stdout, _) = try await run(
            ["assets", "check", "--path", root.path, "--headers", headersPath.path])
        #expect(code == 1)
        #expect(stdout.contains("Armed by rule: /assets/*"))

        // Missing file → non-zero exit.
        let (missingCode, _, _) = try await run(
            ["assets", "check", "--path", root.path,
             "--headers", root.appendingPathComponent("nope").path])
        #expect(missingCode != 0)
    }

    @Test("fingerprint accepts a relative --path and rewrites the page")
    func fingerprintRelativePath() async throws {
        // The documented --path form is relative; regression coverage for
        // rename keys leaking absolute filesystem paths.
        let name = "assets-cli-rel-\(UUID().uuidString)"
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".build/\(name)")
        let assets = root.appendingPathComponent("assets")
        try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try "console.log(1)".write(
            to: assets.appendingPathComponent("copy.js"), atomically: true, encoding: .utf8)
        try """
        <html><body><script src="/assets/copy.js" defer></script></body></html>
        """.write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        let (code, stdout, _) = try await run(["assets", "fingerprint", "--path", ".build/\(name)"])
        #expect(code == 0)
        #expect(stdout.contains("/assets/copy.js → /assets/copy-"))
        #expect(!stdout.contains(root.path))

        let names = try FileManager.default.contentsOfDirectory(atPath: assets.path)
        #expect(names.count == 1)
        let page = try String(contentsOf: root.appendingPathComponent("index.html"), encoding: .utf8)
        #expect(page.contains("src=\"/assets/\(names[0])\""))
    }

    @Test("fingerprint failure prints violations without success plan lines")
    func fingerprintFailureOmitsPlanLines() async throws {
        let root = try makeSite()
        defer { try? FileManager.default.removeItem(at: root) }
        try """
        <html><body>
        <script src="/assets/copy.js"></script>
        <div data-x="/assets/copy.js"></div>
        </body></html>
        """.write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        let (code, stdout, _) = try await run(["assets", "fingerprint", "--path", root.path])
        #expect(code == 1)
        #expect(stdout.contains("❌"))
        #expect(stdout.contains("nothing was written"))
        #expect(!stdout.contains("✅"))
        #expect(!stdout.contains("asset(s) fingerprinted"))
    }

    @Test("assets check arms on an https absolute-URL rule from a real file")
    func checkArmedByAbsoluteURLRule() async throws {
        let root = try makeSite()
        defer { try? FileManager.default.removeItem(at: root) }
        try """
        https://21.dev/assets/*
          Cache-Control: public, max-age=31536000, immutable
        """.write(to: root.appendingPathComponent("_headers"), atomically: true, encoding: .utf8)

        let (code, stdout, _) = try await run(["assets", "check", "--path", root.path])
        #expect(code == 1)
        #expect(stdout.contains("Armed by rule: https://21.dev/assets/*"))
        #expect(stdout.contains("assets/copy.js"))
    }

    @Test("assets check enforces the production policy file, not the site's own")
    func checkProdPolicyFile() async throws {
        // A preview-shaped tree: the deployed _headers carries preview
        // caching (no immutable), while CI checks against the production
        // policy file — the file that decides whether the check is armed.
        let root = try makeSite()
        defer { try? FileManager.default.removeItem(at: root) }
        try "/assets/*\n  Cache-Control: public, max-age=300, stale-while-revalidate=86400\n"
            .write(to: root.appendingPathComponent("_headers"), atomically: true, encoding: .utf8)
        let prodPath = root.appendingPathComponent("_headers.prod")
        try "/assets/*\n  Cache-Control: public, max-age=31536000, immutable\n"
            .write(to: prodPath, atomically: true, encoding: .utf8)

        // The site's own headers do not arm the check.
        let (previewCode, previewOut, _) = try await run(["assets", "check", "--path", root.path])
        #expect(previewCode == 0)
        #expect(previewOut.contains("not armed"))

        // The production policy file does.
        let (prodCode, prodOut, _) = try await run(
            ["assets", "check", "--path", root.path, "--headers", prodPath.path])
        #expect(prodCode == 1)
        #expect(prodOut.contains("Armed by rule: /assets/*"))
    }

    @Test("assets check arms on a narrow /assets/copy* rule")
    func checkArmedNarrowPattern() async throws {
        let root = try makeSite()
        defer { try? FileManager.default.removeItem(at: root) }
        try "/assets/copy*\n  Cache-Control: public, max-age=31536000, immutable\n"
            .write(to: root.appendingPathComponent("_headers"), atomically: true, encoding: .utf8)

        let (code, stdout, _) = try await run(["assets", "check", "--path", root.path])
        #expect(code == 1)
        #expect(stdout.contains("Armed by rule: /assets/copy*"))
        #expect(stdout.contains("assets/copy.js"))
    }

    @Test("assets check reads repeated Cache-Control headers as Pages joins them")
    func checkArmedJoinedCacheControl() async throws {
        // Pages joins a repeated header with ", " — immutable survives even
        // though a second Cache-Control line follows it.
        let root = try makeSite()
        defer { try? FileManager.default.removeItem(at: root) }
        try """
        /assets/*
          Cache-Control: public, max-age=31536000, immutable
          Cache-Control: public
        """.write(to: root.appendingPathComponent("_headers"), atomically: true, encoding: .utf8)

        let (code, stdout, _) = try await run(["assets", "check", "--path", root.path])
        #expect(code == 1)
        #expect(stdout.contains("Armed by rule: /assets/*"))
    }
}
