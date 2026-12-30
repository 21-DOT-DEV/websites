//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// Represents a navigation link for use in headers, menus, and navigation components.
/// All links open in the current tab; externality alone is not a
/// user-workflow justification for `target="_blank"` (spec 010 FR-010).
public struct NavigationLink: Sendable {
    /// The display text for the navigation link
    public let title: String
    /// The URL or path the link points to
    public let href: String

    /// Creates a navigation link component.
    /// - Parameters:
    ///   - title: The display text for the link
    ///   - href: The URL or path the link points to
    public init(title: String, href: String) {
        self.title = title
        self.href = href
    }
}
