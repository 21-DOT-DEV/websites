//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// A call-to-action button component for various sections.
/// All links open in the current tab; externality alone is not a
/// user-workflow justification for `target="_blank"` (spec 010 FR-010).
public struct CTAButton: Sendable {
    public let text: String
    public let href: String
    public let style: ButtonStyle

    public init(text: String, href: String, style: ButtonStyle = .primary) {
        self.text = text
        self.href = href
        self.style = style
    }
}
