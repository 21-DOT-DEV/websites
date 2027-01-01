//
//  AssetFingerprinterTestSupport.swift
//  UtilLibTests
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// A scratch site root: `assets/` plus one HTML page referencing the asset.
func makeFingerprintSite(
    assetName: String = "copy.js",
    assetContents: String = "console.log(1)",
    pageHTML: String? = nil
) throws -> URL {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("assets-fp-\(UUID().uuidString)")
    let assets = root.appendingPathComponent("assets")
    try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
    try Data(assetContents.utf8).write(to: assets.appendingPathComponent(assetName))
    let html = pageHTML ?? """
    <html><body><script src="/assets/\(assetName)" defer></script></body></html>
    """
    try html.write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
    return root
}

func cleanupFingerprintSite(_ root: URL) {
    try? FileManager.default.removeItem(at: root)
}

/// A scratch site root populated with `files` (output-relative paths →
/// contents), plus a minimal `index.html` when the map doesn't provide
/// one. For fixtures `makeFingerprintSite`'s single-asset shape can't
/// express — multi-asset trees and swept-file contents.
func makeFingerprintTree(files: [String: String]) throws -> URL {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("assets-fp-\(UUID().uuidString)")
    for (path, contents) in files {
        let file = root.appendingPathComponent(path)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try contents.write(to: file, atomically: true, encoding: .utf8)
    }
    if files["index.html"] == nil {
        try "<html><body></body></html>".write(
            to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
    }
    return root
}
