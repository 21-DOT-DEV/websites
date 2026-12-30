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

@Suite("Typography.Sentence")
struct TypographySentenceTests {

    @Test("Sentence emits a paragraph with inline children")
    func sentenceRendersParagraph() throws {
        let view = Typography.Sentence {
            Span("See the ")
            Typography.Link("install guide", destination: "#installation")
            Span(" for details.")
        }
        let html = try TestUtils.renderHTML(view)

        #expect(html.contains("<p>"))
        #expect(html.contains("</p>"))
        #expect(html.contains("href=\"#installation\""))
    }

    @Test("Sentence children serialize inline — no whitespace before punctuation")
    func sentenceHasNoStrayWhitespace() throws {
        let view = Typography.Sentence {
            Span("To get started, ")
            Typography.Link("Install via SPM", destination: "#installation")
            Span(".")
        }
        let html = try TestUtils.renderHTML(view)

        // The link and the punctuation-bearing span must be adjacent —
        // a block container would pretty-print a newline/space between
        // them, which browsers collapse into a stray space before the period.
        #expect(html.contains("</a><span>.</span>"))
        #expect(!html.contains("</a> ."))
        #expect(!html.contains("</a>\n"))
    }

    @Test("Sentence emits no styling of its own")
    func sentenceIsUnstyled() throws {
        let view = Typography.Sentence {
            Span("Plain sentence text.")
        }
        let html = try TestUtils.renderHTML(view)

        // A bare <p> — no class or style attributes on the paragraph itself.
        #expect(html.contains("<p>"))
        #expect(!html.contains("<p class="))
        #expect(!html.contains("<p style="))
    }
}
