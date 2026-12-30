//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Slipstream

/// A social media link view component that handles different rendering modes.
/// Supports SVG icons, text-based links, and custom SVG content.
/// Links open in the current tab — externality alone is not a
/// user-workflow justification for `target="_blank"` (spec 010 FR-010).
public struct SocialLinkView: View {
    let socialLink: SocialLink

    public init(socialLink: SocialLink) {
        self.socialLink = socialLink
    }

    public var body: some View {
        Link(URL(string: socialLink.url)) {
            linkContent
        }
        .modifier(ClassModifier(add: commonStyling))
        .ariaLabel(socialLink.ariaLabel)
        .focusRing()
    }

    @ViewBuilder
    private var linkContent: some View {
        socialLink.icon
            .decorative()
            .modifier(ClassModifier(add: "h-6 w-6 fill-current"))
    }

    private var commonStyling: Set<String> {
        ["text-gray-400", "hover:text-white", "transition-colors"]
    }
}
