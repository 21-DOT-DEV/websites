//
//  AssetTagScannerTests.swift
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

@Suite("AssetTagScanner Tests")
struct AssetTagScannerTests {

    /// Scans `html` and returns `name=value` strings in document order.
    private func attributes(in html: String) -> [String] {
        let utf8 = Array(html.utf8)
        return AssetTagScanner.scan(utf8).map { site in
            site.name + "=" + String(decoding: utf8[site.valueRange], as: UTF8.self)
        }
    }

    @Test("records src and href values with byte ranges")
    func basicAttributes() {
        let html = #"<html><head><script src="/assets/copy.js" defer></script>"#
            + #"<link href='/style.css' rel="stylesheet"></head></html>"#
        let found = attributes(in: html)
        #expect(found == ["src=/assets/copy.js", "href=/style.css", "rel=stylesheet"])

        // Ranges must address the value bytes exactly (quotes excluded).
        let utf8 = Array(html.utf8)
        let src = AssetTagScanner.scan(utf8).first { $0.name == "src" }!
        #expect(String(decoding: utf8[src.valueRange], as: UTF8.self) == "/assets/copy.js")
    }

    @Test("unquoted values are recorded; valueless attributes carry no value")
    func unquotedAndValueless() {
        // `download`/`disabled` have no value — nothing to position a rewrite
        // on, so they produce no ScannedAttribute.
        let found = attributes(in: #"<a href=/x.html download disabled>y</a>"#)
        #expect(found == ["href=/x.html"])

        // An unquoted value still yields an exact byte range.
        let utf8 = Array(#"<a href=/x.html download disabled>y</a>"#.utf8)
        let href = AssetTagScanner.scan(utf8).first { $0.name == "href" }!
        #expect(String(decoding: utf8[href.valueRange], as: UTF8.self) == "/x.html")
    }

    @Test("comments, doctypes, CDATA, and bogus comments hide markup")
    func nonMarkupSkipped() {
        let html = """
        <!DOCTYPE html><!-- <a href="/in-comment.js"> -->
        <![CDATA[<a href="/in-cdata.js">]]>
        <?pi <a href="/in-pi.js"> >
        <a href="/real.js">x</a>
        """
        #expect(attributes(in: html) == ["href=/real.js"])
    }

    @Test("abrupt comment forms do not swallow the document")
    func abruptComments() {
        #expect(attributes(in: "<!--><a href='/x.js'>") == ["href=/x.js"])
        #expect(attributes(in: "<!---><a href='/x.js'>") == ["href=/x.js"])
        #expect(attributes(in: "<!-- c --!><a href='/x.js'>") == ["href=/x.js"])
    }

    @Test("raw-text elements hide markup inside script/style/title/textarea")
    func rawTextElements() {
        let html = """
        <script>var s = "<a href='/in-script.js'>";</script>
        <style>a[href='/in-style.css'] { color: red; }</style>
        <title><a href='/in-title.js'></title>
        <textarea><a href='/in-textarea.js'></textarea>
        <a href='/real.js'>x</a>
        """
        #expect(attributes(in: html) == ["href=/real.js"])
    }

    @Test("iframe, noembed, noframes, and xmp bodies are raw text; noscript is not")
    func extendedRawTextSet() {
        let hidden = """
        <iframe><a href='/in-iframe.js'></iframe>
        <noembed><a href='/in-noembed.js'></noembed>
        <noframes><a href='/in-noframes.js'></noframes>
        <xmp><a href='/in-xmp.js'></xmp>
        """
        #expect(attributes(in: hidden).isEmpty)
        // noscript parses as normal markup — its anchors are real candidates.
        #expect(attributes(in: "<noscript><a href='/in-noscript.js'></noscript>")
            == ["href=/in-noscript.js"])
    }

    @Test("plaintext ends all scanning")
    func plaintext() {
        #expect(attributes(in: "<plaintext><a href='/never.js'>").isEmpty)
    }

    @Test("svg/math foreign content keeps markup scannable")
    func foreignContent() {
        // Self-closing SVG children must not open raw-text state, and tags
        // inside <svg> remain real markup for attribute scanning.
        let html = """
        <svg viewBox="0 0 1 1"><path d="M0 0"/><use href="#icon"/></svg>
        <math><mi>x</mi></math>
        <script src="/assets/copy.js"></script>
        """
        let found = attributes(in: html)
        #expect(found.contains("href=#icon"))
        #expect(found.contains("src=/assets/copy.js"))
    }

    @Test("script inside svg does not trigger raw-text skipping of the page")
    func scriptInsideSVG() {
        // In foreign content <script> is an SVG element; the HTML raw-text
        // rule does not apply, so a later real script tag is still scanned.
        let html = "<svg><script>var x = 1;</script></svg><script src='/a.js'></script>"
        #expect(attributes(in: html).contains("src=/a.js"))
    }

    @Test("self-closing script still opens script data")
    func selfClosingScript() {
        // HTML ignores the self-closing flag on script — the body is raw text.
        let html = #"<script src="/a.js"/><p>after</p><script>var t="<b>";</script>"#
        let found = attributes(in: html)
        #expect(found == ["src=/a.js"])
    }

    @Test("end-tag attributes are discarded")
    func endTagAttributes() {
        #expect(attributes(in: #"</div href="/ignored.js"><a href="/kept.js">"#)
            == ["href=/kept.js"])
    }

    @Test("case-insensitive tag and attribute names")
    func caseInsensitive() {
        let found = attributes(in: #"<SCRIPT SRC="/a.js"></SCRIPT><A HREF='/b.js'>"#)
        #expect(found == ["src=/a.js", "href=/b.js"])
    }

    @Test("isRewritableAttribute covers only src and href")
    func rewritableSet() {
        #expect(AssetTagScanner.isRewritableAttribute("src"))
        #expect(AssetTagScanner.isRewritableAttribute("href"))
        #expect(!AssetTagScanner.isRewritableAttribute("srcset"))
        #expect(!AssetTagScanner.isRewritableAttribute("data-src"))
        #expect(!AssetTagScanner.isRewritableAttribute("poster"))
    }

    @Test("unterminated constructs consume the rest without crashing")
    func unterminated() {
        // EOF inside a tag still emits the parsed attribute — matching the
        // HTML tokenizer, which emits the tag at EOF.
        #expect(attributes(in: "<a href='/x.js'") == ["href=/x.js"])
        #expect(attributes(in: "<script>var x = '").isEmpty)        // unterminated script
        #expect(attributes(in: "<!-- never closed <a href='/x.js'>").isEmpty)
    }
}
