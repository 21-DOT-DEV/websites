//
//  Typography+Sentence.swift
//  21-DOT-DEV/Typography+Sentence.swift
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Slipstream

/// Typography foundation for sentence content.
extension Typography {
    /// A paragraph for sentence text that may contain inline links.
    ///
    /// Emits a plain `<p>` with no styling of its own so it inherits the
    /// surrounding context. The element choice is load-bearing: the HTML
    /// serializer pretty-prints children of block containers such as `<div>`
    /// onto separate lines, and those line breaks become stray spaces before
    /// punctuation; `<p>` children serialize inline. Never nest a `Sentence`
    /// inside another paragraph.
    public struct Sentence<Content: View>: View {
        private let content: Content

        /// Creates a sentence with custom content.
        /// - Parameter content: Inline content — text and `Typography.Link`s
        public init(@ViewBuilder content: () -> Content) {
            self.content = content()
        }

        public var body: some View {
            Slipstream.Paragraph {
                content
            }
        }
    }
}
