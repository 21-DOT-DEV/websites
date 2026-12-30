//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Testing
import Foundation
@testable import _1_dev
import DesignSystem
import Slipstream
import TestUtils

/// Black-box checks over every page the 21.dev generator produces
/// (spec 010): skip link, landmarks, heading outline, current-page marking,
/// no new-tab links, and sentence-link whitespace safety. Assertions run
/// against the raw rendered HTML because an HTML parser would silently
/// repair invalid nesting.
@Suite("Site chrome — all generated 21.dev pages")
struct SiteChromeTests {

    /// Renders every route in `SiteRoutes.allPages` and returns
    /// `(path, html)` pairs sorted by path.
    private func renderedPages() throws -> [(path: String, html: String)] {
        let posts = BlogService.loadAllPosts()
        return try SiteRoutes.allPages(posts: posts)
            .sorted { $0.key < $1.key }
            .map { path, view in
                (path: String(describing: path), html: try Slipstream.renderHTML(view))
            }
    }

    /// Number of `aria-current="page"` markings expected per route.
    ///
    /// The logo marks `/`; the "Blog" and "P256K" nav links render twice
    /// (mobile disclosure + desktop list) and the matching footer link once
    /// more. Blog posts and 404 pages pass `nil` and mark nothing.
    private func expectedCurrentMarkings(for path: String) -> Int {
        switch path {
        case "index.html": return 1
        case "blog/index.html": return 3
        case "packages/index.html": return 1
        case "packages/p256k/index.html": return 3
        default: return 0
        }
    }

    // MARK: - Page skeleton

    @Test("Every page has a skip link, header, main target, nav, and footer")
    func pageSkeleton() throws {
        for (path, html) in try renderedPages() {
            #expect(html.contains("Skip to main content"),
                    "\(path): missing skip link text")
            #expect(html.contains("href=\"#main-content\""),
                    "\(path): skip link does not target #main-content")

            guard let skipRange = html.range(of: "Skip to main content"),
                  let headerRange = html.range(of: "<header") else {
                Issue.record("\(path): skip link must precede the header")
                continue
            }
            #expect(skipRange.lowerBound < headerRange.lowerBound,
                    "\(path): skip link must be the first focusable element")

            #expect(html.contains("<main"), "\(path): missing <main> landmark")
            #expect(html.contains("id=\"main-content\""),
                    "\(path): <main> missing id=\"main-content\"")
            #expect(html.contains("tabindex=\"-1\""),
                    "\(path): <main> missing tabindex=\"-1\"")
            #expect(html.contains("<header"), "\(path): missing <header> landmark")
            #expect(html.contains("<footer"), "\(path): missing <footer> landmark")
            #expect(html.contains("<nav"), "\(path): missing <nav> landmark")
        }
    }

    // MARK: - Heading outline

    @Test("Every page has exactly one H1 and no skipped heading levels")
    func headingOutline() throws {
        for (path, html) in try renderedPages() {
            let levels = headingLevels(in: html)
            #expect(levels.filter { $0 == 1 }.count == 1,
                    "\(path): expected exactly one <h1>, found \(levels.filter { $0 == 1 }.count)")
            for (previous, next) in zip(levels, levels.dropFirst()) {
                #expect(next <= previous + 1,
                        "\(path): heading level jumps from h\(previous) to h\(next)")
            }
        }
    }

    @Test("Every footer has exactly four H2 column titles")
    func footerHeadings() throws {
        for (path, html) in try renderedPages() {
            guard let footer = footerSection(of: html) else {
                Issue.record("\(path): missing <footer> element")
                continue
            }
            let h2Count = footer.components(separatedBy: "<h2").count - 1
            #expect(h2Count == 4,
                    "\(path): expected 4 footer <h2> titles, found \(h2Count)")
        }
    }

    // MARK: - Current page marking

    @Test("aria-current=page appears only on links matching the page path")
    func currentPageMarking() throws {
        for (path, html) in try renderedPages() {
            let count = html.components(separatedBy: "aria-current=\"page\"").count - 1
            #expect(count == expectedCurrentMarkings(for: path),
                    "\(path): expected \(expectedCurrentMarkings(for: path)) aria-current markings, found \(count)")
        }
    }

    // MARK: - New-tab policy

    @Test("No page emits target=_blank")
    func noNewTabLinks() throws {
        for (path, html) in try renderedPages() {
            #expect(!html.contains("target=\"_blank\""),
                    "\(path): target=\"_blank\" found — new tabs need an approved exception under spec 010, FR-010.")
        }
    }

    // MARK: - Sentence links

    @Test("No whitespace appears between inline content and punctuation")
    func noWhitespaceBeforePunctuation() throws {
        // Two serializer shapes put a stray space before punctuation:
        //   </a> .          — whitespace then a bare punctuation text node
        //   </a>\n<span>.  — whitespace, then an inline element wrapping
        //                     the punctuation (what a block-container
        //                     Sentence regression produces)
        // Requiring whitespace after the closing tag keeps the correct
        // </a><span>.</span> adjacency from matching.
        let patterns: [Regex<Substring>] = [
            /<\/(?:a|span|em|strong|b|i)>\s+[.,;:!?)\]]/,
            /<\/(?:a|span|em|strong|b|i)>\s+<(?:a|span|em|strong|b|i)\b[^>]*>\s*[.,;:!?)\]]/
        ]
        for (path, html) in try renderedPages() {
            for pattern in patterns {
                #expect(html.firstMatch(of: pattern) == nil,
                        "\(path): whitespace between inline content and punctuation")
            }
        }
    }

    @Test("No paragraph nests inside phrasing-only or paragraph elements")
    func noNestedParagraphs() throws {
        // Phrasing-content parents may never contain a <p> at any depth.
        // <a> is handled separately: block content inside a flow-context
        // link is valid, but a <p> directly inside <a> is the shape
        // Typography.Link { Text(...) } produces and must not return.
        // `(?:(?!</TAG>)[\s\S])*` consumes up to the first close tag, so a
        // <p> inside that span is genuinely nested; [\s\S] spans newlines.
        let anchorRegex = /<a\b[^>]*>\s*<p\b/
        let paraRegex = /<p\b[^>]*>(?:(?!<\/p>)[\s\S])*<p\b/
        let phrasingParents = ["h1", "h2", "h3", "h4", "h5", "h6",
                               "span", "summary", "label", "button", "strong", "em"]
        let phrasingRegexes = try phrasingParents.map {
            try Regex("<\($0)\\b[^>]*>(?:(?!</\($0)>)[\\s\\S])*<p\\b")
        }
        for (path, html) in try renderedPages() {
            #expect(html.firstMatch(of: anchorRegex) == nil,
                    "\(path): <p> directly inside <a>")
            #expect(html.firstMatch(of: paraRegex) == nil,
                    "\(path): <p> nested inside <p>")
            for regex in phrasingRegexes {
                #expect(html.firstMatch(of: regex) == nil,
                        "\(path): <p> nested inside a phrasing-only element")
            }
        }
    }

    @Test("Migrated sentence links render underlined")
    func sentenceLinksUnderlined() throws {
        let pages = try renderedPages()
        guard let p256k = pages.first(where: { $0.path == "packages/p256k/index.html" })?.html else {
            Issue.record("packages/p256k/index.html not rendered")
            return
        }

        // The six links migrated to Typography.Link on the P256K page.
        // Each migrated link label → expected anchor count. "Install via
        // SPM" appears in two FAQ answers; the rest appear once. Matching
        // <a ...>label</a> directly avoids false hits inside JSON-LD.
        let labels: [(text: String, count: Int)] = [
            ("Install via SPM", 2),
            ("Migrating to P256K", 1),
            ("documentation site", 1),
            ("GitHub repository", 1),
            ("libsecp256k1", 1)
        ]
        var checked = 0
        // Capture-compare instead of escaping the label into the pattern:
        // the whole inner text must equal the label, as before.
        let anchorText = /<a\b[^>]*>([\s\S]*?)<\/a>/
        for (label, expectedCount) in labels {
            let matches = p256k.matches(of: anchorText).filter { String($0.1) == label }
            #expect(matches.count == expectedCount,
                    "expected \(expectedCount) anchor(s) for '\(label)', found \(matches.count)")
            for match in matches {
                #expect(match.0.contains("underline"),
                        "link '\(label)' is missing the underline cue")
                checked += 1
            }
        }
        #expect(checked == 6, "expected 6 underlined sentence links, checked \(checked)")
    }

    // MARK: - Icon semantics

    @Test("Every SVG icon is hidden from assistive technology")
    func decorativeIcons() throws {
        // FR-005: icons are decorative — aria-hidden and unfocusable — or a
        // labelled image. Every icon on the site is decorative today; adding
        // a labelled image is a deliberate act that updates this test.
        let svgTag = /<svg\b[^>]*>/
        for (path, html) in try renderedPages() {
            let matches = html.matches(of: svgTag)
            #expect(!matches.isEmpty, "\(path): expected at least one SVG icon")
            for match in matches {
                let tag = String(match.0)
                #expect(tag.contains("aria-hidden=\"true\""),
                        "\(path): SVG missing aria-hidden=\"true\": \(tag)")
                #expect(tag.contains("focusable=\"false\""),
                        "\(path): SVG missing focusable=\"false\": \(tag)")
            }
        }
    }

    // MARK: - Structured data consistency

    @Test("P256K FAQ JSON-LD answer matches the visible answer text")
    func faqSchemaMatchesVisibleText() throws {
        let pages = try renderedPages()
        guard let p256k = pages.first(where: { $0.path == "packages/p256k/index.html" })?.html else {
            Issue.record("packages/p256k/index.html not rendered")
            return
        }

        let answerText = try faqAnswerText(html: p256k, question: "What happened to the ZKP module?")
        #expect(!answerText.isEmpty, "FAQPage JSON-LD missing the ZKP answer")

        // Strip tags and normalize whitespace, then confirm the schema
        // answer appears verbatim in the visible page text.
        let visible = p256k
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        let expected = answerText
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        #expect(visible.contains(expected),
                "JSON-LD answer diverges from visible text: \(expected)")
    }

    // MARK: - Helpers

    /// Ordered heading levels (`<h1>` → 1 … `<h6>` → 6) in document order.
    private func headingLevels(in html: String) -> [Int] {
        html.matches(of: /<h([1-6])[\s>]/)
            .compactMap { Int($0.1) }
    }

    /// The inner HTML of the first `<footer>…</footer>` element.
    private func footerSection(of html: String) -> String? {
        guard let start = html.range(of: "<footer"),
              let end = html.range(of: "</footer>", range: start.upperBound..<html.endIndex) else {
            return nil
        }
        return String(html[start.lowerBound..<end.upperBound])
    }

    /// Extracts `acceptedAnswer.text` for `question` from the page's
    /// `FAQPage` JSON-LD blocks.
    private func faqAnswerText(html: String, question: String) throws -> String {
        let scriptPattern = /<script[^>]*type="application\/ld\+json"[^>]*>([\s\S]*?)<\/script>/

        for match in html.matches(of: scriptPattern) {
            let json = String(match.1)
            guard let data = json.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) else { continue }

            for node in jsonNodes(object) where isFAQPage(node) {
                guard let entities = node["mainEntity"] as? [[String: Any]] else { continue }
                for entity in entities where entity["name"] as? String == question {
                    if let text = (entity["acceptedAnswer"] as? [String: Any])?["text"] as? String {
                        return text
                    }
                }
            }
        }
        return ""
    }

    /// Flattens a JSON-LD payload into schema nodes, descending into
    /// `@graph` arrays — the site emits its entities that way.
    private func jsonNodes(_ object: Any) -> [[String: Any]] {
        switch object {
        case let dict as [String: Any]:
            var nodes = [dict]
            if let graph = dict["@graph"] as? [Any] {
                nodes += graph.flatMap { jsonNodes($0) }
            }
            return nodes
        case let array as [Any]:
            return array.flatMap { jsonNodes($0) }
        default:
            return []
        }
    }

    private func isFAQPage(_ node: [String: Any]) -> Bool {
        if let type = node["@type"] as? String { return type == "FAQPage" }
        if let types = node["@type"] as? [String] { return types.contains("FAQPage") }
        return false
    }
}
