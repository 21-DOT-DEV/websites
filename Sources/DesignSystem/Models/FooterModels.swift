//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Slipstream

/// Represents a footer navigation link.
/// All links open in the current tab; externality alone is not a
/// user-workflow justification for `target="_blank"` (spec 010 FR-010).
public struct FooterLink: Sendable {
    public let text: String
    public let href: String

    public init(text: String, href: String) {
        self.text = text
        self.href = href
    }
}

/// Represents a social media link with direct icon component.
public struct SocialLink: Sendable {
    public let url: String
    public let ariaLabel: String
    public let icon: AnyView
    
    /// Creates a social link with a direct icon component
    public init<Icon: View>(url: String, ariaLabel: String, icon: Icon) {
        self.url = url
        self.ariaLabel = ariaLabel
        self.icon = AnyView(icon)
    }
}

/// Represents a "Built with" attribution logo with link.
public struct BuiltWithLogo: Sendable {
    public let imagePath: String
    public let linkURL: String
    public let altText: String
    public let width: Int
    public let height: Int
    
    public init(imagePath: String, linkURL: String, altText: String = "Built with", width: Int, height: Int) {
        self.imagePath = imagePath
        self.linkURL = linkURL
        self.altText = altText
        self.width = width
        self.height = height
    }
}
