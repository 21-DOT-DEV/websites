//
//  HTMLAssetAnalyzerTests.swift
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

@Suite("HTMLAssetAnalyzer Tests")
struct HTMLAssetAnalyzerTests {

    private let renames = ["/assets/copy.js": "/assets/copy-d5698bd7.js"]

    @Test("rewrites src and href values that exactly match a renamed path")
    func rewritesExactMatches() throws {
        let html = """
        <html><head>
        <script src="/assets/copy.js" defer></script>
        <link href="/assets/copy.js" rel="preload">
        </head><body><a href="/other">x</a></body></html>
        """
        let plan = try HTMLAssetAnalyzer.plan(html: html, renames: renames, file: "index.html")
        #expect(plan.violations.isEmpty)
        #expect(plan.rewriteCount == 2)
        let rewritten = try #require(plan.rewrittenHTML)
        #expect(rewritten.contains(#"src="/assets/copy-d5698bd7.js""#))
        #expect(rewritten.contains(#"href="/assets/copy-d5698bd7.js""#))
        #expect(rewritten.contains(#"href="/other""#))
        // Byte-preserving: the document equals the source with exactly the
        // two attribute values substituted — nothing else moved.
        #expect(rewritten == html.replacingOccurrences(
            of: "/assets/copy.js", with: "/assets/copy-d5698bd7.js"))
    }

    @Test("leaves already-fingerprinted and unrelated values alone")
    func unrelatedValues() throws {
        let html = #"<script src="/assets/copy-d5698bd7.js"></script><img src="/img/x.png">"#
        let plan = try HTMLAssetAnalyzer.plan(html: html, renames: renames, file: "index.html")
        #expect(plan.violations.isEmpty)
        #expect(plan.rewriteCount == 0)
        #expect(plan.rewrittenHTML == nil)
    }

    @Test("near-miss spellings are violations, not rewrites")
    func nearMissViolations() throws {
        let html = """
        <script src="/assets/copy.js?v=1"></script>
        <img src="assets/copy.js">
        <div data-url="/assets/copy.js"></div>
        <img srcset="/assets/copy.js 1x">
        """
        let plan = try HTMLAssetAnalyzer.plan(html: html, renames: renames, file: "index.html")
        #expect(plan.rewrittenHTML == nil)
        #expect(plan.rewriteCount == 0)
        // Every occurrence is reported with its file, context, and value.
        #expect(plan.violations.count == 4)
        for violation in plan.violations {
            #expect(violation.file == "index.html")
            #expect(violation.value == "assets/copy.js")
        }
        #expect(plan.violations.contains { $0.context.contains("attribute src") })
        #expect(plan.violations.contains { $0.context.contains("attribute data-url") })
        #expect(plan.violations.contains { $0.context.contains("attribute srcset") })
    }

    @Test("inline script and style bodies are swept for plain paths")
    func inlineBodies() throws {
        let html = """
        <script>const u = "/assets/copy.js";</script>
        <style>@import "/assets/copy.js";</style>
        """
        let plan = try HTMLAssetAnalyzer.plan(html: html, renames: renames, file: "page.html")
        #expect(plan.rewrittenHTML == nil)
        #expect(plan.violations.count == 2)
        #expect(plan.violations.allSatisfy { $0.context.contains("inline") })
    }

    @Test("markup-looking text inside script is body content, not an attribute")
    func scriptRawText() throws {
        // The fake anchor inside the script body is swept as inline-script
        // text (FR-003); it must not surface as an attribute candidate —
        // a scanner misparse would add a "reference scan" disagreement.
        let html = #"<script>var fake = "<a href='/assets/copy.js'>";</script>"#
        let plan = try HTMLAssetAnalyzer.plan(html: html, renames: renames, file: "index.html")
        #expect(plan.rewriteCount == 0)
        #expect(plan.rewrittenHTML == nil)
        #expect(plan.violations.count == 1)
        #expect(plan.violations[0].context.contains("inline <script>"))
    }

    @Test("a real script src rewrites while fake markup in another body survives")
    func scriptBodyUntouched() throws {
        let html = #"<script>var fake = "<a href='/other.js'>";</script>"#
            + #"<script src="/assets/copy.js"></script>"#
        let plan = try HTMLAssetAnalyzer.plan(html: html, renames: renames, file: "index.html")
        #expect(plan.violations.isEmpty)
        #expect(plan.rewriteCount == 1)
        let rewritten = try #require(plan.rewrittenHTML)
        #expect(rewritten.contains("var fake = \"<a href='/other.js'>\";"))
        #expect(rewritten.contains(#"src="/assets/copy-d5698bd7.js""#))
    }

    @Test("inline SVG content does not break attribute scanning")
    func inlineSVG() throws {
        let html = """
        <body><svg viewBox="0 0 1 1"><path d="M0 0"/><use href="#i"/></svg>
        <script src="/assets/copy.js"></script></body>
        """
        let plan = try HTMLAssetAnalyzer.plan(html: html, renames: renames, file: "index.html")
        #expect(plan.violations.isEmpty)
        #expect(plan.rewriteCount == 1)
    }

    @Test("comments and raw-text elements are not candidates or violations")
    func nonMarkupIgnored() throws {
        let html = """
        <!-- <script src="/assets/copy.js"></script> -->
        <title>/assets/copy.js</title>
        <textarea>/assets/copy.js</textarea>
        """
        let plan = try HTMLAssetAnalyzer.plan(html: html, renames: renames, file: "index.html")
        #expect(plan.violations.isEmpty)
        #expect(plan.rewriteCount == 0)
    }

    @Test("scanner/parser disagreement fails closed as a violation")
    func disagreementFailsClosed() throws {
        // Inside <select> the HTML parser drops non-option markup, so
        // SwiftSoup never sees this anchor — but the byte scanner does.
        // The candidate sets disagree → violation, no rewrite.
        let html = #"<select><option>a</option><a href="/assets/copy.js"></a></select>"#
        let plan = try HTMLAssetAnalyzer.plan(html: html, renames: renames, file: "index.html")
        #expect(plan.rewrittenHTML == nil)
        #expect(plan.violations.contains { $0.context == "reference scan" })
    }

    @Test("post-write guard fails when a plain reference survives")
    func postWritePlainReferenceSurvives() throws {
        // &#46; decodes to "." for SwiftSoup — so it counts the script src
        // as a candidate — but not for the byte scanner, which compares raw
        // bytes. Inside <select> SwiftSoup drops the anchor the scanner
        // counts. The counts agree, the wrong reference is rewritten, and
        // the script's plain path survives the rewrite.
        let html = #"<script src="/assets/copy&#46;js"></script><select><option>a</option><a href="/assets/copy.js"></a></select>"#
        let plan = try HTMLAssetAnalyzer.plan(html: html, renames: renames, file: "index.html")
        #expect(plan.rewrittenHTML == nil)
        #expect(plan.violations.contains {
            $0.context == "post-write validation" && $0.value.contains("plain reference survived")
        })
    }

    @Test("post-write guard fails when visible text changes")
    func postWriteVisibleTextChanges() throws {
        // Same decode divergence; here the scanner's "reference" sits inside
        // a CDATA section SwiftSoup treats as text — rewriting it changes
        // the visible text, and the script's plain path also survives.
        let html = #"<script src="/assets/copy&#46;js"></script><p><![CDATA[>Use <a href="/assets/copy.js"> here]]></p>"#
        let plan = try HTMLAssetAnalyzer.plan(html: html, renames: renames, file: "index.html")
        #expect(plan.rewrittenHTML == nil)
        #expect(plan.violations.contains {
            $0.context == "post-write validation" && $0.value.contains("visible text changed")
        })
    }

    @Test("template content is ordinary markup — refs inside are rewritten")
    func templateContent() throws {
        // SwiftSoup has no template-content fragment: <template> children are
        // normal elements, so the scanner and parser agree and the rewrite
        // applies inside the template too.
        let html = #"<template><a href="/assets/copy.js">x</a></template>"#
        let plan = try HTMLAssetAnalyzer.plan(html: html, renames: renames, file: "index.html")
        #expect(plan.violations.isEmpty)
        #expect(plan.rewriteCount == 1)
        #expect(plan.rewrittenHTML?.contains(#"href="/assets/copy-d5698bd7.js""#) == true)
    }

    @Test("no renames means no scan work and no violations")
    func emptyRenames() throws {
        let html = #"<script src="/assets/copy.js"></script>"#
        let plan = try HTMLAssetAnalyzer.plan(html: html, renames: [:], file: "index.html")
        #expect(plan.violations.isEmpty)
        #expect(plan.rewriteCount == 0)
    }

    @Test("visible text that merely looks like a reference is untouched")
    func visibleTextUntouched() throws {
        // Text content is never an attribute — `src="/assets/copy.js"` inside
        // a paragraph must not be rewritten (and is not an FR-003 failure:
        // the sweep covers attributes, inline bodies, and swept files).
        let html = #"<p>Use src="/assets/copy.js" to load the button script.</p>"#
        let plan = try HTMLAssetAnalyzer.plan(html: html, renames: renames, file: "index.html")
        #expect(plan.violations.isEmpty)
        #expect(plan.rewriteCount == 0)
        #expect(plan.rewrittenHTML == nil)
    }

    @Test("visible text is preserved by rewrites")
    func visibleTextPreserved() throws {
        let html = """
        <html><body><p>copy.js is nice</p>
        <script src="/assets/copy.js"></script></body></html>
        """
        let plan = try HTMLAssetAnalyzer.plan(html: html, renames: renames, file: "index.html")
        #expect(plan.violations.isEmpty)
        let rewritten = try #require(plan.rewrittenHTML)
        // The visible text "copy.js is nice" must survive untouched — only
        // the attribute value changed.
        #expect(rewritten.contains("<p>copy.js is nice</p>"))
    }
}
