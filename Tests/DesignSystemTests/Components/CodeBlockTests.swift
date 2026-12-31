//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Testing
import Foundation
import DesignSystem
import Slipstream
import TestUtils

/// Unit tests for `CodeBlock` and its `CodeSampleHTML` renderer (spec 011).
/// Assertions run against the raw rendered HTML: an HTML parser would
/// silently repair the whitespace and nesting this spec cares about.
struct CodeBlockTests {

    // MARK: - Fixtures

    /// A representative highlighted sample: indentation, a blank line,
    /// repeated spaces, a string with escapes, and a keyword inside an
    /// identifier (`wallet` contains `let`).
    private let sampleLines: [CodeLine] = [
        CodeLine(text: "import P256K", style: .normal, highlights: [
            CodeHighlight(text: "import", style: .keyword)
        ]),
        CodeLine(text: "", style: .normal),
        CodeLine(text: "    let wallet = \"let it be\"  // note", style: .normal, highlights: [
            CodeHighlight(text: "let", style: .keyword),
            CodeHighlight(text: "\"let it be\"", style: .string)
        ])
    ]

    private func sampleHTML() throws -> String {
        try TestUtils.renderHTML(CodeBlock(lines: sampleLines, label: "Test code sample"))
    }

    /// Extracts the inner HTML of the first `<pre>…</pre>` element.
    private func preContent(_ html: String) -> String? {
        guard let start = html.range(of: "<pre"),
              let openEnd = html.range(of: ">", range: start.upperBound..<html.endIndex),
              let close = html.range(of: "</pre>", range: openEnd.upperBound..<html.endIndex) else {
            return nil
        }
        return String(html[openEnd.upperBound..<close.lowerBound])
    }

    /// Decodes the entities `CodeSampleHTML.escape` emits, in safe order
    /// (`&amp;` last so `&amp;lt;` round-trips to the literal text `&lt;`).
    private func decodeEntities(_ string: String) -> String {
        string
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&nbsp;", with: "\u{00A0}")
            .replacingOccurrences(of: "&amp;", with: "&")
    }

    /// Strips tags and decodes entities — approximates `textContent`.
    private func textContent(of html: String) -> String {
        decodeEntities(html.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression))
    }

    // MARK: - .sample appearance

    @Test("Sample panel emits pre>code scroll region with copy markers")
    func samplePanelStructure() throws {
        let html = try sampleHTML()

        #expect(html.contains("data-code-block"))
        #expect(html.contains("bg-[#1c1e28]"))
        #expect(html.contains("<pre"))
        #expect(html.contains("<code>"))
        #expect(html.contains("tabindex=\"0\""))
        #expect(html.contains("role=\"region\""))
        #expect(html.contains("aria-label=\"Test code sample\""))
        #expect(html.contains("overflow-x-auto"))
        #expect(html.contains("focus-visible:ring-2"))
        #expect(html.contains("focus-visible:ring-white"))
    }

    @Test("Copy control is hidden until enhancement and never focusable")
    func copyControlHiddenByDefault() throws {
        let html = try sampleHTML()

        // The strip wrapper carries `hidden` and no class attribute at all —
        // a display utility on the same element would defeat [hidden].
        #expect(html.contains("<div hidden>"))
        // The button itself carries `hidden` plus only non-display classes.
        #expect(html.contains("hidden data-copy-button"))
        #expect(html.contains("type=\"button\""))
        #expect(html.contains("role=\"status\""))
        // Status region starts empty.
        #expect(html.contains("<span role=\"status\" class=\"flex-1 min-w-0 text-gray-400 text-xs\"></span>"))
        // No inline event handlers anywhere (production CSP forbids them).
        #expect(!html.contains("onclick"))
        #expect(!html.contains("oninput"))
    }

    @Test("Copy button exposes a content-naming accessible name")
    func copyButtonAccessibleName() throws {
        let html = try sampleHTML()

        #expect(html.contains("Copy&nbsp;"))
        #expect(html.contains("<span class=\"sr-only\">Test code sample</span>"))
        // Icon is decorative and unfocusable; inline-block keeps it beside
        // "Copy" (preflight makes bare SVGs display:block — it would
        // otherwise drop to its own line inside the button).
        #expect(html.contains("aria-hidden=\"true\" focusable=\"false\""))
        #expect(html.contains("inline-block"))
    }

    // MARK: - .command appearance

    @Test("Command panel wraps instead of scrolling and emits no region semantics")
    func commandPanelStructure() throws {
        let html = try TestUtils.renderHTML(
            CodeBlock(command: ".package(url: \"https://example.com/x\", .upToNextMinor(from: \"1.0.0\"))",
                      label: "Swift Package Manager install command")
        )

        #expect(html.contains("data-code-block"))
        #expect(html.contains("bg-gray-50"))
        #expect(html.contains("border-gray-200"))
        #expect(html.contains("whitespace-pre-wrap"))
        #expect(html.contains("[overflow-wrap:anywhere]"))
        // No scroll region: the command <pre> must not be a tab stop.
        #expect(!html.contains("tabindex=\"0\""))
        #expect(!html.contains("role=\"region\""))
        #expect(!html.contains("overflow-x-auto"))
        // Copy control still present and hidden.
        #expect(html.contains("data-copy-button"))
        #expect(html.contains("<div hidden>"))
        #expect(html.contains("sr-only\">Swift Package Manager install command</span>"))
    }

    @Test("Command text is escaped inside code")
    func commandEscapesText() throws {
        let html = try TestUtils.renderHTML(
            CodeBlock(command: "echo \"a & <b>\"", label: "Test command")
        )
        // `&`, `<`, `>` are entity-escaped; `"` is legal literal text content.
        #expect(html.contains("echo \"a &amp; &lt;b&gt;\""))
        #expect(!html.contains("<b>"))
    }

    @Test("Command whitespace round-trips through the structured path")
    func commandWhitespacePreserved() throws {
        // The .command appearance uses structured `Code`, not RawHTML — pin
        // that repeated spaces and tabs survive serialization (FR-006).
        let command = "a  b\tc"
        let html = try TestUtils.renderHTML(CodeBlock(command: command, label: "L"))
        let content = try #require(preContent(html))
        let inner = content
            .replacingOccurrences(of: "^<code>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "</code>$", with: "", options: .regularExpression)
        #expect(textContent(of: inner) == command)
        #expect(inner.contains("  "))
        #expect(inner.contains("\t"))
    }

    // MARK: - FR-006: valid pre>code structure

    @Test("pre>code contains no p, br, or div elements")
    func preContainsNoFlowElements() throws {
        let html = try sampleHTML()
        let content = try #require(preContent(html))
        #expect(!content.contains("<p"))
        #expect(!content.contains("<br"))
        #expect(!content.contains("<div"))
    }

    @Test("Visible text round-trips byte-identically to the authored lines")
    func visibleTextRoundTrips() throws {
        let html = try sampleHTML()
        let content = try #require(preContent(html))
        // `<code>` wraps the spans; strip the code tag itself then tags.
        let inner = content
            .replacingOccurrences(of: "^<code>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "</code>$", with: "", options: .regularExpression)
        let expected = sampleLines.map(\.text).joined(separator: "\n")
        #expect(textContent(of: inner) == expected)
    }

    @Test("Whitespace, blank lines, tabs, and Unicode survive rendering")
    func whitespacePreserved() throws {
        let lines = [
            CodeLine(text: "func café(π: Int) {", style: .normal),
            CodeLine(text: "", style: .normal),
            CodeLine(text: "\treturn  π  +  1", style: .normal), // tab + repeated spaces
            CodeLine(text: "}", style: .normal)
        ]
        let html = try TestUtils.renderHTML(CodeBlock(lines: lines, label: "Unicode sample"))
        let content = try #require(preContent(html))
        let inner = content
            .replacingOccurrences(of: "^<code>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "</code>$", with: "", options: .regularExpression)
        #expect(textContent(of: inner) == lines.map(\.text).joined(separator: "\n"))
        // The literal tab and double space must appear in the markup itself —
        // a collapsing serializer would have eaten them before the browser.
        #expect(inner.contains("\t"))
        #expect(inner.contains("  "))
    }

    // MARK: - FR-007: whole-word highlighting

    @Test("Highlight never splits a longer identifier")
    func wholeWordHighlighting() throws {
        // `let` appears as a keyword, inside `wallet`, and inside a string.
        let html = try TestUtils.renderHTML(CodeBlock(lines: sampleLines, label: "L"))
        let keywordClass = CodeHighlightStyle.keyword.cssClass

        // `let` gets the keyword class exactly once: the real keyword. The
        // `let` inside `wallet` is not a whole-word match, and the `let`
        // inside the string literal is covered by the string span.
        let keywordSpans = html.components(separatedBy: "<span class=\"\(keywordClass)\">let</span>").count - 1
        #expect(keywordSpans == 1)

        // `wallet` stays inside one base span — no span boundary may split it.
        #expect(html.contains("wallet"))
        #expect(!html.contains("wal</span>"))
        #expect(!html.contains("let</span>et"))
    }

    @Test("Highlight skips identifier-internal occurrences before the real keyword")
    func wholeWordSkipsEarlierIdentifierMatch() throws {
        // "let" first occurs inside "wallet"; the keyword highlight must
        // claim the later whole-word occurrence, not split the identifier.
        let lines = [
            CodeLine(text: "wallet let x = 1", style: .normal, highlights: [
                CodeHighlight(text: "let", style: .keyword)
            ])
        ]
        let html = try TestUtils.renderHTML(CodeBlock(lines: lines, label: "L"))
        let keywordClass = CodeHighlightStyle.keyword.cssClass

        #expect(html.contains("wallet </span><span class=\"\(keywordClass)\">let</span>"))
        #expect(!html.contains("wal</span>"))
    }

    @Test("Underscore counts as an identifier character for word boundaries")
    func wholeWordUnderscoreBoundary() throws {
        // "let" inside "my_let" is preceded by "_" — an identifier character —
        // so the highlight must claim the standalone "let" instead.
        let lines = [
            CodeLine(text: "my_let let x = 1", style: .normal, highlights: [
                CodeHighlight(text: "let", style: .keyword)
            ])
        ]
        let html = try TestUtils.renderHTML(CodeBlock(lines: lines, label: "L"))
        let keywordClass = CodeHighlightStyle.keyword.cssClass

        #expect(html.contains("_let </span><span class=\"\(keywordClass)\">let</span>"))
        #expect(!html.contains("my_</span>"))
    }

    @Test("Punctuation-edged highlight matches against word characters")
    func wholeWordPunctuationEdge() throws {
        // ".utf8" starts with punctuation, so the "y" in "array" cannot glue
        // it into a larger word — the member suffix still highlights.
        let lines = [
            CodeLine(text: "let x = array.utf8", style: .normal, highlights: [
                CodeHighlight(text: ".utf8", style: .property)
            ])
        ]
        let html = try TestUtils.renderHTML(CodeBlock(lines: lines, label: "L"))
        let propertyClass = CodeHighlightStyle.property.cssClass

        #expect(html.contains("array</span><span class=\"\(propertyClass)\">.utf8</span>"))
    }

    @Test("Punctuation-edged highlight still respects an identifier edge")
    func wholeWordPunctuationEdgeRightBoundary() throws {
        // ".utf8" ends in an identifier character, so ".utf8x" must not
        // match — the "x" glues onto the needle's word-character edge.
        let lines = [
            CodeLine(text: "let x = array.utf8x", style: .normal, highlights: [
                CodeHighlight(text: ".utf8", style: .property)
            ])
        ]
        let html = try TestUtils.renderHTML(CodeBlock(lines: lines, label: "L"))
        let propertyClass = CodeHighlightStyle.property.cssClass

        #expect(!html.contains("<span class=\"\(propertyClass)\">.utf8</span>"))
        // A wrong match would split the segment; the text must stay whole.
        #expect(html.contains("array.utf8x</span>"))
    }

    @Test("Hostile sample text is escaped and round-trips losslessly")
    func hostileTextEscaped() throws {
        let lines = [
            CodeLine(text: "let x = \"<script>alert(1)</script>\" & 'q' `tick` ${v}", style: .normal, highlights: [
                CodeHighlight(text: "let", style: .keyword)
            ])
        ]
        let html = try TestUtils.renderHTML(CodeBlock(lines: lines, label: "Hostile"))
        let content = try #require(preContent(html))
        let inner = content
            .replacingOccurrences(of: "^<code>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "</code>$", with: "", options: .regularExpression)

        #expect(inner.contains("&lt;script&gt;"))
        #expect(inner.contains("&amp;"))
        #expect(inner.contains("&quot;"))
        #expect(!inner.contains("<script>"))
        #expect(textContent(of: inner) == lines[0].text)
    }

    @Test("Unmatched and overlapping highlights degrade to base style losslessly")
    func unmatchedHighlightsDegrade() throws {
        let lines = [
            CodeLine(text: "abc abc", style: .normal, highlights: [
                CodeHighlight(text: "abc", style: .keyword),   // matches first occurrence
                CodeHighlight(text: "zzz", style: .string),    // no match — skipped
                CodeHighlight(text: "abc", style: .type)       // claims second occurrence
            ])
        ]
        let html = try TestUtils.renderHTML(CodeBlock(lines: lines, label: "Degrade"))
        let content = try #require(preContent(html))
        let inner = content
            .replacingOccurrences(of: "^<code>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "</code>$", with: "", options: .regularExpression)

        #expect(textContent(of: inner) == "abc abc")
        // Both occurrences highlighted with their respective styles.
        #expect(inner.contains("<span class=\"\(CodeHighlightStyle.keyword.cssClass)\">abc</span>"))
        #expect(inner.contains("<span class=\"\(CodeHighlightStyle.type.cssClass)\">abc</span>"))
    }

    @Test("Highlight order in markup follows position, not authored order")
    func highlightOrdering() throws {
        let lines = [
            CodeLine(text: "first second", style: .normal, highlights: [
                CodeHighlight(text: "second", style: .type),
                CodeHighlight(text: "first", style: .keyword)
            ])
        ]
        let html = try TestUtils.renderHTML(CodeBlock(lines: lines, label: "Order"))
        let keywordRange = html.range(of: CodeHighlightStyle.keyword.cssClass)
        let typeRange = html.range(of: CodeHighlightStyle.type.cssClass)
        #expect(keywordRange != nil && typeRange != nil)
        #expect(keywordRange!.lowerBound < typeRange!.lowerBound)
    }

    @Test("Repeated highlight words don't swallow a match between them")
    func duplicateHighlightWordsKeepIntermediateHighlight() throws {
        // Both "foo" entries share a first-match position; the second must
        // claim the later occurrence without jumping the cursor past "X".
        let lines = [
            CodeLine(text: "foo X foo", style: .normal, highlights: [
                CodeHighlight(text: "foo", style: .keyword),
                CodeHighlight(text: "X", style: .string),
                CodeHighlight(text: "foo", style: .type)
            ])
        ]
        let html = try TestUtils.renderHTML(CodeBlock(lines: lines, label: "L"))
        let keyword = CodeHighlightStyle.keyword.cssClass
        let string = CodeHighlightStyle.string.cssClass
        let type = CodeHighlightStyle.type.cssClass

        #expect(html.contains("<span class=\"\(keyword)\">foo</span>"))
        #expect(html.contains("<span class=\"\(string)\">X</span>"))
        #expect(html.contains("<span class=\"\(type)\">foo</span>"))

        let keywordRange = try #require(html.range(of: keyword))
        let stringRange = try #require(html.range(of: string))
        let typeRange = try #require(html.range(of: type))
        #expect(keywordRange.lowerBound < stringRange.lowerBound)
        #expect(stringRange.lowerBound < typeRange.lowerBound)
    }

    @Test("A word first seen inside a claimed string can't hide the real match")
    func highlightInsideStringDoesNotHideLaterMatch() throws {
        // "sign" and "key" first occur inside the string literal, but their
        // highlights target `.sign` and `(key)` after it. Placement must
        // re-search from the cursor, not from each word's first occurrence.
        let text = "let sig = \"key to sign\".sign(key)"
        let lines = [
            CodeLine(text: text, style: .normal, highlights: [
                CodeHighlight(text: "let", style: .keyword),
                CodeHighlight(text: "\"key to sign\"", style: .string),
                CodeHighlight(text: "sign", style: .function),
                CodeHighlight(text: "key", style: .type)
            ])
        ]
        let html = try TestUtils.renderHTML(CodeBlock(lines: lines, label: "L"))

        #expect(html.contains("<span class=\"\(CodeHighlightStyle.keyword.cssClass)\">let</span>"))
        // The needle's quotes are escaped like any other source text.
        #expect(html.contains("<span class=\"\(CodeHighlightStyle.string.cssClass)\">&quot;key to sign&quot;</span>"))
        #expect(html.contains("<span class=\"\(CodeHighlightStyle.function.cssClass)\">sign</span>"))
        #expect(html.contains("<span class=\"\(CodeHighlightStyle.type.cssClass)\">key</span>"))

        let content = try #require(preContent(html))
        let inner = content
            .replacingOccurrences(of: "^<code>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "</code>$", with: "", options: .regularExpression)
        #expect(textContent(of: inner) == text)
    }

    @Test("Emitted highlight text keeps the source's encoding, not the needle's")
    func matchedSlicePreservesSourceEncoding() throws {
        // `range(of:)` matches canonically equivalent text: the line stores
        // "e" + combining acute (decomposed) while the needle stores é
        // (precomposed). The page must show — and therefore copy — the
        // bytes the author wrote.
        let lines = [
            CodeLine(text: "cafe\u{0301} resume", style: .normal, highlights: [
                CodeHighlight(text: "caf\u{00E9}", style: .keyword)
            ])
        ]
        let html = try TestUtils.renderHTML(CodeBlock(lines: lines, label: "L"))

        // `contains` matches canonically too, so compare literal UTF-16
        // code units — only a byte-exact check distinguishes the forms.
        let nsHTML = html as NSString
        #expect(nsHTML.range(of: "cafe\u{0301}", options: .literal).location != NSNotFound)
        #expect(nsHTML.range(of: "caf\u{00E9}", options: .literal).location == NSNotFound)

        let content = try #require(preContent(html))
        let inner = content
            .replacingOccurrences(of: "^<code>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "</code>$", with: "", options: .regularExpression)
        #expect(textContent(of: inner) == "cafe\u{0301} resume")
    }

    // MARK: - Copy payload fidelity

    @Test("Rendered markup textContent equals the authored source for hostile input")
    func renderedTextEqualsAuthoredSource() throws {
        let lines = [
            CodeLine(text: "  indent", style: .normal),
            CodeLine(text: "", style: .normal),
            CodeLine(text: "tab\there & \"quotes\" <tag>", style: .normal, highlights: [
                CodeHighlight(text: "here", style: .keyword)
            ])
        ]
        let html = try TestUtils.renderHTML(CodeBlock(lines: lines, label: "Payload"))
        let content = try #require(preContent(html))
        let inner = content
            .replacingOccurrences(of: "^<code>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "</code>$", with: "", options: .regularExpression)
        #expect(textContent(of: inner) == lines.map(\.text).joined(separator: "\n"))
    }
}
