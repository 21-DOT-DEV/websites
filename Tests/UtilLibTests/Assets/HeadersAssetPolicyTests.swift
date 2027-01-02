//
//  HeadersAssetPolicyTests.swift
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

@Suite("HeadersAssetPolicy Tests")
struct HeadersAssetPolicyTests {

    private func rule(_ pattern: String, cacheControl: String? = nil) -> HeadersRule {
        var headers: [String: String] = [:]
        if let cacheControl { headers["Cache-Control"] = cacheControl }
        return HeadersRule(pattern: pattern, headers: headers, lineNumber: 1)
    }

    private let immutable = "public, max-age=31536000, immutable"
    private let assets = ["/assets/copy-d5698bd7.js", "/assets/sub/x-0123abcd.css"]

    @Test("an /assets/* rule with immutable arms the check")
    func assetsWildcardArms() {
        #expect(HeadersAssetPolicy.isArmed(rule: rule("/assets/*", cacheControl: immutable), assetPaths: assets))
    }

    @Test("the same rule without immutable does not arm")
    func noImmutableNotArmed() {
        #expect(!HeadersAssetPolicy.isArmed(
            rule: rule("/assets/*", cacheControl: "public, max-age=3600"), assetPaths: assets))
        #expect(!HeadersAssetPolicy.isArmed(rule: rule("/assets/*"), assetPaths: assets))
    }

    @Test("immutable matching is case-insensitive on name and value")
    func caseInsensitive() {
        let r = HeadersRule(
            pattern: "/assets/*",
            headers: ["cache-control": "PUBLIC, IMMUTABLE"],
            lineNumber: 1
        )
        #expect(HeadersAssetPolicy.isArmed(rule: r, assetPaths: assets))
    }

    @Test("a catch-all immutable rule arms — it covers assets too")
    func catchAllArms() {
        #expect(HeadersAssetPolicy.isArmed(rule: rule("/*", cacheControl: immutable), assetPaths: assets))
    }

    @Test("a broad extension glob arms only when a matching asset exists")
    func extensionGlobProbesAssets() {
        // /*.js matches /assets/*.js only if a .js asset exists.
        #expect(HeadersAssetPolicy.patternCanMatchAssetsPath("/*.js", assetPaths: assets))
        #expect(!HeadersAssetPolicy.patternCanMatchAssetsPath("/*.wasm", assetPaths: assets))
        // Synthetic probes cover the directory roots even with no assets.
        #expect(HeadersAssetPolicy.patternCanMatchAssetsPath("/*", assetPaths: []))
    }

    @Test("placeholder segments are single-segment wildcards")
    func placeholderSemantics() {
        // /:v/assets/* requires a segment before /assets — no /assets/ path matches.
        #expect(!HeadersAssetPolicy.patternCanMatchAssetsPath("/:v/assets/*", assetPaths: assets))
        // But /assets/:name matches one level under assets.
        #expect(HeadersAssetPolicy.patternCanMatchAssetsPath("/assets/:name", assetPaths: assets))
    }

    @Test("exact asset paths and absolute URLs arm correctly")
    func exactAndAbsolute() {
        #expect(HeadersAssetPolicy.patternCanMatchAssetsPath("/assets/copy-d5698bd7.js", assetPaths: assets))
        #expect(!HeadersAssetPolicy.patternCanMatchAssetsPath("/assets/", assetPaths: assets))
        #expect(HeadersAssetPolicy.patternCanMatchAssetsPath(
            "https://example.com/assets/*", assetPaths: assets))
        #expect(HeadersAssetPolicy.patternCanMatchAssetsPath(
            "//cdn.example.com/assets/*", assetPaths: assets))
    }

    @Test("patterns that cannot reach /assets/ never arm")
    func unreachablePatterns() {
        #expect(!HeadersAssetPolicy.patternCanMatchAssetsPath("/static/*", assetPaths: assets))
        #expect(!HeadersAssetPolicy.patternCanMatchAssetsPath("/img/*.png", assetPaths: assets))
        #expect(!HeadersAssetPolicy.patternCanMatchAssetsPath("assets/*", assetPaths: assets))
        #expect(!HeadersAssetPolicy.isArmed(rule: rule("/static/*", cacheControl: immutable), assetPaths: assets))
    }

    @Test("literal prefixes inside /assets/ arm without probing")
    func literalPrefixInsideAssets() {
        #expect(HeadersAssetPolicy.patternCanMatchAssetsPath("/assets/copy*", assetPaths: []))
        #expect(HeadersAssetPolicy.isArmed(
            rule: rule("/assets/copy-*", cacheControl: immutable), assetPaths: assets))
    }
}
