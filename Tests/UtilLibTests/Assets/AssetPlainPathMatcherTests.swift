//
//  AssetPlainPathMatcherTests.swift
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

@Suite("AssetPlainPathMatcher Tests")
struct AssetPlainPathMatcherTests {

    private let needles = AssetPlainPathMatcher.needles(forSitePaths: [
        "/assets/copy.js", "/assets/sub/x.css",
    ])

    @Test("needles strip the leading slash and deduplicate")
    func needleDerivation() {
        #expect(needles == ["assets/copy.js", "assets/sub/x.css"])
        #expect(AssetPlainPathMatcher.needles(forSitePaths: [
            "/assets/copy.js", "/assets/copy.js", "no-leading-slash", "/assets/copy.js",
        ]) == ["assets/copy.js"])
    }

    @Test("hits covers root-relative, relative, absolute-URL, and query spellings")
    func spellingCoverage() {
        let text = """
        src="/assets/copy.js" href='./assets/copy.js' url(../assets/copy.js)
        https://example.com/assets/copy.js data-x="assets/copy.js?v=2#frag"
        srcset="/assets/sub/x.css 1x, /assets/sub/x.css 2x"
        """
        #expect(AssetPlainPathMatcher.hits(in: text, needles: needles)
            == ["assets/copy.js", "assets/sub/x.css"])
    }

    @Test("filename-continuation characters block matches on both sides")
    func boundaryBlocking() {
        let text = """
        myassets/copy.js .assets/copy.js assets/copy.js.map assets/copy.jsx
        assets/copy.js/x assets/sub/x.css~ assets/sub/x.css%20
        """
        #expect(AssetPlainPathMatcher.hits(in: text, needles: needles).isEmpty)
    }

    @Test("non-ASCII neighbors continue the path and block matches")
    func nonASCIIBoundary() {
        // `copy.jsé` and `caféassets/…` name different files — the non-ASCII
        // character continues the filename, so neither is a plain reference.
        #expect(AssetPlainPathMatcher.hits(in: "assets/copy.jsé caféassets/copy.js", needles: needles).isEmpty)
        // A `/` before the needle still delimits regardless of what precedes it.
        #expect(AssetPlainPathMatcher.hits(in: "/assets/copy.js", needles: needles) == ["assets/copy.js"])
    }

    @Test("non-ASCII punctuation and whitespace delimit rather than continue")
    func nonASCIIDelimiters() {
        // Curly quotes and an em dash around a path are prose punctuation,
        // not filename characters — the reference still counts.
        let text = "\u{201C}/assets/copy.js\u{201D} and /assets/copy.js\u{2014}end"
        #expect(AssetPlainPathMatcher.hits(in: text, needles: needles) == ["assets/copy.js"])
        // A non-ASCII letter still continues the filename.
        #expect(AssetPlainPathMatcher.hits(in: "/assets/copy.js\u{00E9}", needles: needles).isEmpty)
    }

    @Test("a run of periods after a needle is sentence punctuation, not a filename")
    func periodBoundaries() {
        // Sentence-final periods — including an ellipsis — still name the file.
        #expect(AssetPlainPathMatcher.hits(in: "see /assets/copy.js.", needles: needles) == ["assets/copy.js"])
        #expect(AssetPlainPathMatcher.hits(in: "see /assets/copy.js...", needles: needles) == ["assets/copy.js"])
        #expect(AssetPlainPathMatcher.hits(in: #"("/assets/copy.js.")"#, needles: needles) == ["assets/copy.js"])
        // A filename character or `/` after the periods still blocks.
        let blocked = """
        assets/copy.js.map assets/copy.js.txt assets/copy.js.1 assets/copy.js./x
        """
        #expect(AssetPlainPathMatcher.hits(in: blocked, needles: needles).isEmpty)
    }

    @Test("percent-encoded spellings of a plain path are detected")
    func percentDecodedHits() {
        let spaced = AssetPlainPathMatcher.needles(forSitePaths: ["/assets/My Guide.pdf"])
        // Browsers fetch the decoded path, so the encoded spelling references
        // the same file.
        #expect(AssetPlainPathMatcher.hits(
            in: #"href="/assets/My%20Guide.pdf""#, needles: spaced) == ["assets/My Guide.pdf"])
        #expect(AssetPlainPathMatcher.hits(
            in: "fetch('/assets%2Fcopy.js')", needles: needles) == ["assets/copy.js"])
        // An invalid percent triplet is left alone and cannot hide a match.
        #expect(AssetPlainPathMatcher.hits(
            in: "50% off — assets/copy.js", needles: needles) == ["assets/copy.js"])
    }

    @Test("a fully percent-encoded URL still names the asset")
    func fullyEncodedURL() {
        // Every octet of the URL is encoded — the decoded slashes are still
        // path separators, so `…%2Fassets%2Fguide.pdf` references
        // `assets/guide.pdf` and must not slip past the sweep.
        let guide = AssetPlainPathMatcher.needles(forSitePaths: ["/assets/guide.pdf"])
        #expect(AssetPlainPathMatcher.hits(
            in: #"redirect=?url=https%3A%2F%2F21.dev%2Fassets%2Fguide.pdf"#,
            needles: guide) == ["assets/guide.pdf"])
        // The encoded separator also works mid-path.
        #expect(AssetPlainPathMatcher.hits(
            in: #"fetch('https://x.dev%2Fassets%2Fcopy.js')"#, needles: needles)
            == ["assets/copy.js"])
    }

    @Test("JSON solidus escapes are unescaped before matching")
    func solidusUnescapedHits() {
        // JSONEncoder and friends emit \/ for /; every JSON parser decodes it.
        let jsonLD = #"{"url":"https:\/\/example.com\/assets\/copy.js"}"#
        #expect(AssetPlainPathMatcher.hits(in: jsonLD, needles: needles) == ["assets/copy.js"])
        let js = #"const u = "\/assets\/copy.js";"#
        #expect(AssetPlainPathMatcher.hits(in: js, needles: needles) == ["assets/copy.js"])
    }

    @Test("delimiters allow matches")
    func delimiterBoundaries() {
        let text = #"("/assets/copy.js") '/assets/copy.js' =/assets/copy.js?x=1#frag end"#
        #expect(AssetPlainPathMatcher.hits(in: text, needles: needles) == ["assets/copy.js"])
    }

    @Test("empty needles and empty text produce no hits")
    func emptyInputs() {
        #expect(AssetPlainPathMatcher.hits(in: "anything", needles: []).isEmpty)
        #expect(AssetPlainPathMatcher.hits(in: "", needles: needles).isEmpty)
    }

    private let relativeAssets = [
        "/assets/copy.js", "/assets/js/helper.js", "/assets/img/a.png",
        "/assets/js/module.wasm", "/assets/LICENSE",
    ]

    @Test("relativeNeedles spells each asset relative to the file's folder")
    func relativeNeedlesDerivation() {
        // assets/js/app.js → helper.js (same dir), ../img/a.png (parent's
        // child), ../copy.js and ../LICENSE (parent dir), module.wasm.
        #expect(AssetPlainPathMatcher.relativeNeedles(
            forFileAt: "assets/js/app.js", assetSitePaths: relativeAssets)
            == ["../LICENSE", "../copy.js", "../img/a.png", "helper.js", "module.wasm"])
        // assets/app.js sits at the assets root — no ascent needed, and
        // the extensionless LICENSE still requires its ./ spelling.
        #expect(AssetPlainPathMatcher.relativeNeedles(
            forFileAt: "assets/app.js", assetSitePaths: relativeAssets)
            == ["./LICENSE", "copy.js", "img/a.png", "js/helper.js", "js/module.wasm"])
        // Deeper file climbs twice for the assets root.
        #expect(AssetPlainPathMatcher.relativeNeedles(
            forFileAt: "assets/js/deep/x.js", assetSitePaths: ["/assets/copy.js"])
            == ["../../copy.js"])
    }

    @Test("relativeNeedles exempts the file itself, plain and hashed")
    func relativeNeedlesSelfExemption() {
        // app.js never gets a needle for itself — a "// app.js" comment
        // must not fail the build.
        #expect(AssetPlainPathMatcher.relativeNeedles(
            forFileAt: "assets/js/app.js",
            assetSitePaths: ["/assets/js/app.js", "/assets/js/helper.js"])
            == ["helper.js"])
        // app-<hash>.js de-hashes to app.js, so it is exempt too.
        #expect(AssetPlainPathMatcher.relativeNeedles(
            forFileAt: "assets/js/app-0123abcd.js",
            assetSitePaths: ["/assets/js/app.js", "/assets/js/helper.js"])
            == ["helper.js"])
    }

    @Test("relativeNeedles requires a path spelling for extensionless assets")
    func relativeNeedlesExtensionless() {
        // Bare "LICENSE" would match licence comments; "./LICENSE" still
        // catches the ./LICENSE spelling — ../LICENSE is a different
        // needle, generated for files in subdirectories.
        #expect(AssetPlainPathMatcher.relativeNeedles(
            forFileAt: "assets/app.js", assetSitePaths: ["/assets/LICENSE"])
            == ["./LICENSE"])
        #expect(AssetPlainPathMatcher.relativeNeedles(
            forFileAt: "assets/js/app.js", assetSitePaths: ["/assets/LICENSE"])
            == ["../LICENSE"])
        // An extensionless asset in a subdirectory already spells a path.
        #expect(AssetPlainPathMatcher.relativeNeedles(
            forFileAt: "assets/js/app.js", assetSitePaths: ["/assets/fonts/LICENSE"])
            == ["../fonts/LICENSE"])
    }

    @Test("relativeNeedles is empty outside assets/ and for .txt files")
    func relativeNeedlesScope() {
        #expect(AssetPlainPathMatcher.relativeNeedles(
            forFileAt: "static/style.css", assetSitePaths: relativeAssets).isEmpty)
        #expect(AssetPlainPathMatcher.relativeNeedles(
            forFileAt: "app.js", assetSitePaths: relativeAssets).isEmpty)
        #expect(AssetPlainPathMatcher.relativeNeedles(
            forFileAt: "assets/credits.txt", assetSitePaths: relativeAssets).isEmpty)
    }
}
