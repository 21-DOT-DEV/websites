//
//  SiteChrome.swift
//  21-DOT-DEV/SiteChrome.swift
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Slipstream
import DesignSystem

/// The shared page skeleton for every 21.dev page: skip link, header,
/// `<main id="main-content">`, and footer in that order (spec 010 FR-006).
///
/// `currentPath` is required but optional-valued: pages pass their own path so
/// the logo, header navigation, and footer links can mark the current page
/// with `aria-current="page"`; 404 pages pass `nil` explicitly so nothing is
/// marked current.
public struct SiteChrome<Content: View>: View {
    /// The rendered page's path for `aria-current` matching, or `nil`.
    public let currentPath: String?
    private let content: Content

    /// Creates the site chrome around page content.
    /// - Parameters:
    ///   - currentPath: The rendered page's path for `aria-current` matching
    ///   - content: The page's main content, rendered inside `<main>`
    public init(currentPath: String?, @ViewBuilder content: () -> Content) {
        self.currentPath = currentPath
        self.content = content()
    }

    public var body: some View {
        // Skip link: first focusable element on every page. Hidden until
        // keyboard focus, then fixed-positioned above all other content.
        // z-[60] must exceed the sticky header's z-50 or the header's blurred
        // backdrop paints over the focused link (equal z-index: later DOM wins).
        Link(URL(string: "#main-content")) {
            DOMString("Skip to main content")
        }
        .modifier(ClassModifier(add: """
            sr-only focus:not-sr-only focus:fixed focus:top-4 focus:left-4 \
            focus:z-[60] focus:bg-gray-900 focus:text-white focus:px-4 \
            focus:py-2 focus:rounded-md
            """))

        SiteDefaults.header(currentPath: currentPath)

        DocumentMain {
            content
        }
        .modifier(AttributeModifier("id", value: "main-content"))
        .modifier(AttributeModifier("tabindex", value: "-1"))
        // No scroll margin here: `scroll-padding-top` on <html> (style.base.css)
        // already offsets every scroll-into-view — skip target, header links,
        // and fragment navigation — past the sticky header.

        SiteDefaults.footer(currentPath: currentPath)
    }
}
