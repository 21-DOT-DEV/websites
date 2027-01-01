//
//  AssetCheckerTests.swift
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

@Suite("AssetChecker Tests")
struct AssetCheckerTests {

    /// Builds a scratch site: `assets/` with the given files plus a `_headers`.
    private func makeSite(
        assets: [String: String],
        headers: String
    ) throws -> URL {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("assets-check-\(UUID().uuidString)")
        let assetsDir = root.appendingPathComponent("assets")
        try FileManager.default.createDirectory(at: assetsDir, withIntermediateDirectories: true)
        for (name, contents) in assets {
            try Data(contents.utf8).write(to: assetsDir.appendingPathComponent(name))
        }
        try headers.write(to: root.appendingPathComponent("_headers"), atomically: true, encoding: .utf8)
        return root
    }

    private func cleanup(_ root: URL) {
        try? FileManager.default.removeItem(at: root)
    }

    private let immutableHeaders = """
    /*
      X-Frame-Options: DENY
    /assets/*
      Cache-Control: public, max-age=31536000, immutable
    """

    @Test("armed check fails on a plain asset filename")
    func armedPlainFails() throws {
        let root = try makeSite(assets: ["copy.js": "console.log(1)"], headers: immutableHeaders)
        defer { cleanup(root) }

        let report = try AssetChecker.check(at: root.path, headersPath: root.appendingPathComponent("_headers").path)
        #expect(report.armed)
        #expect(report.armedBy == "/assets/*")
        #expect(!report.isSuccess)
        #expect(report.violations.contains {
            $0.file == "assets/copy.js" && $0.value.contains("copy.js")
        })
    }

    @Test("armed check passes on a content-matching fingerprinted name")
    func armedFingerprintedPasses() throws {
        let contents = "console.log(1)"
        let hash = AssetNaming.contentHash(of: Data(contents.utf8))
        let name = AssetNaming.fingerprintedName(for: "copy.js", hash: hash)
        let root = try makeSite(assets: [name: contents], headers: immutableHeaders)
        defer { cleanup(root) }

        let report = try AssetChecker.check(at: root.path, headersPath: root.appendingPathComponent("_headers").path)
        #expect(report.armed)
        #expect(report.isSuccess)
        #expect(report.filesChecked == 1)
    }

    @Test("armed check fails when the embedded hash does not match contents")
    func armedHashMismatch() throws {
        let root = try makeSite(
            assets: ["copy-00000000.js": "console.log(1)"], headers: immutableHeaders)
        defer { cleanup(root) }

        let report = try AssetChecker.check(at: root.path, headersPath: root.appendingPathComponent("_headers").path)
        #expect(report.armed)
        #expect(!report.isSuccess)
        #expect(report.violations.contains { $0.value.contains("does not match") })
    }

    @Test("not armed without an immutable directive on an assets rule")
    func notArmedWithoutImmutable() throws {
        let headers = """
        /assets/*
          Cache-Control: public, max-age=3600
        """
        let root = try makeSite(assets: ["copy.js": "x"], headers: headers)
        defer { cleanup(root) }

        let report = try AssetChecker.check(at: root.path, headersPath: root.appendingPathComponent("_headers").path)
        #expect(!report.armed)
        #expect(report.isSuccess)   // nothing to check — filenames may stay plain
        #expect(report.violations.isEmpty)
    }

    @Test("not armed when immutable applies only to non-asset paths")
    func notArmedForOtherPaths() throws {
        let headers = """
        /static/*
          Cache-Control: public, max-age=31536000, immutable
        /docs/*.pdf
          Cache-Control: immutable
        """
        let root = try makeSite(assets: ["copy.js": "x"], headers: headers)
        defer { cleanup(root) }

        let report = try AssetChecker.check(at: root.path, headersPath: root.appendingPathComponent("_headers").path)
        #expect(!report.armed)
    }

    @Test("missing headers file throws")
    func missingHeadersThrows() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("assets-check-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { cleanup(root) }

        #expect(throws: AssetCheckError.self) {
            try AssetChecker.check(at: root.path, headersPath: root.appendingPathComponent("_headers").path)
        }
    }

    @Test("dotfiles under assets are not checked")
    func dotfilesSkipped() throws {
        let root = try makeSite(assets: [".DS_Store": "junk"], headers: immutableHeaders)
        defer { cleanup(root) }

        let report = try AssetChecker.check(at: root.path, headersPath: root.appendingPathComponent("_headers").path)
        #expect(report.armed)
        #expect(report.isSuccess)
        #expect(report.filesChecked == 0)
    }
}
