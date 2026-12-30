//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Slipstream


/// A responsive header component with configurable branding and navigation links.
///
/// Provides sticky positioning with backdrop blur for modern web design.
/// The header automatically adapts between mobile and desktop layouts:
/// below 768px a script-free `<details>`/`<summary>` "Menu" disclosure holds
/// the navigation links, and at 768px and up the same ordered links render as
/// a horizontal list. Both renderings come from one `[NavigationLink]` array,
/// so link order can never drift apart, and only one is ever exposed to
/// assistive technology because the other is `display: none`.
///
/// ## Features
/// - Responsive design with mobile-first approach
/// - Sticky positioning with backdrop blur effects
/// - Keyboard-operable menu disclosure requiring no JavaScript
/// - `aria-current="page"` on the logo and links matching `currentPath`
/// - Consistent vertical rhythm using the same padding approach as working examples
///
/// ## Usage
/// ```swift
/// SiteHeader(
///     logoText: "My Site",
///     navigationLinks: [
///         NavigationLink(title: "Blog", href: "/blog/"),
///         NavigationLink(title: "P256K", href: "/packages/p256k/")
///     ],
///     currentPath: "/blog/"
/// )
/// ```
///
/// ## Implementation Notes
/// This component maximizes the use of Slipstream's type-safe APIs while maintaining
/// the exact CSS class ordering for visual consistency. Missing Slipstream APIs are
/// documented and use `ClassModifier` as a temporary solution.
///
/// ## Missing Slipstream APIs
/// The following CSS features require `ClassModifier` until Slipstream adds native support:
/// - `flex-grow` - Flex grow properties
public struct SiteHeader: View, StyleModifier {
    /// The text to display as the site logo/title
    public let logoText: String
    /// Array of navigation links to display in the header
    public let navigationLinks: [NavigationLink]
    /// The path of the page being rendered, used to mark the current page.
    /// Pass `nil` on pages that should mark nothing current (404s).
    public let currentPath: String?

    /// Creates a header with configurable branding and navigation links.
    /// - Parameters:
    ///   - logoText: The text to display as the site logo/title
    ///   - navigationLinks: Array of navigation links to display
    ///   - currentPath: The rendered page's path for `aria-current` matching
    public init(logoText: String, navigationLinks: [NavigationLink], currentPath: String? = nil) {
        self.logoText = logoText
        self.navigationLinks = navigationLinks
        self.currentPath = currentPath
    }

    // Instance-based CSS generation for the mobile menu: the open panel is
    // height-capped with internal scrolling so the pinned header can never
    // outgrow the viewport, the scroll offset grows to match while open, and
    // below ~480px of viewport height the header never sticks at all — a
    // pinned open header would cover nearly the whole screen.
    public var style: String {
        return """
        /* SiteHeader */
        @media (max-width: 767px) {
            /* The open panel takes a full-width row below the logo instead of
               sitting beside it inside the vertically-centered flex row. */
            details.site-menu[open] {
                flex-basis: 100%;
            }
            details.site-menu[open] nav {
                max-height: var(--site-menu-panel-max);
                overflow-y: auto;
            }
        }
        @media (max-width: 767px) and (max-height: 480px) {
            header:has(details.site-menu) {
                position: static !important;
            }
        }
        details.site-menu > summary::-webkit-details-marker {
            display: none;
        }
        """
    }

    public var componentName: String {
        return "SiteHeader"
    }

    /// Whether the logo link points at the current page.
    private var logoIsCurrent: Bool {
        CurrentPath.matches(href: "/", currentPath: currentPath)
    }

    public var body: some View {
        Header {
            Div {
                Div {
                    // Logo and mobile menu row
                    Div {
                        SiteHeaderLogoTitle(logoText: logoText, isCurrent: logoIsCurrent)
                        if !navigationLinks.isEmpty {
                            SiteHeaderMobileMenu(links: navigationLinks, currentPath: currentPath)
                        }
                    }
                    .display(.flex)                     // flex
                    .justifyContent(.between)   // justify-between
                    .alignItems(.center)        // items-center
                    .flexDirection(.x)          // flex-row
                    // TODO: Missing Slipstream API - using ClassModifier for flex-wrap
                    .modifier(ClassModifier(add: "flex-wrap"))

                    // Desktop navigation links
                    if !navigationLinks.isEmpty {
                        SiteHeaderDesktopNav(links: navigationLinks, currentPath: currentPath)
                    }
                }
                .display(.flex)                         // flex
                .padding(.horizontal, 32)               // px-8 equivalent (8 * 4 = 32pt)
                .flexDirection(.y)                      // flex-col
                .flexDirection(.x, condition: .startingAt(.medium)) // md:flex-row
                .alignItems(.center, condition: .startingAt(.medium)) // md:items-center
                .justifyContent(.between, condition: .startingAt(.medium)) // md:justify-between
                .padding(.horizontal, 48, condition: .startingAt(.medium)) // md:px-12
                .margin(.horizontal, .auto)                // mx-auto
                .padding(.vertical, 20)                 // py-5 equivalent (5 * 4 = 20pt)
                .position(.relative)                    // relative
                .frame(width: .full) // w-full
            }
            .frame(maxWidth: .fourXLarge)               // max-w-4xl
            .margin(.horizontal, .auto)                 // mx-auto
            .padding(.all, 16)                          // p-4 equivalent (4 * 4 = 16pt)
            .display(.flex)                             // flex
            .flexDirection(.x, condition: .startingAt(.medium)) // md:flex-row
            .justifyContent(.between)                   // justify-between
        }
        .background(Color.white.opacity(0.9))      // bg-white bg-opacity-90
        .border(Color(.gray, darkness: 200), width: 1, edges: [.bottom]) // border-b border-gray-200
        .position(.sticky)                          // sticky
        .placement(top: 0)                          // top-0
        .background(.ultraThin)                     // backdrop-blur-sm
        .zIndex(50)
    }
}

/// The logo/title component for the site header.
///
/// Renders the site logo with a link to the homepage.
/// Uses large typography for visual hierarchy while avoiding duplicate H1 tags for SEO.
private struct SiteHeaderLogoTitle: View {
    /// The text to display as the logo/title
    let logoText: String
    /// Whether the homepage is the current page
    let isCurrent: Bool

    var body: some View {
        Link(URL(string: "/")) {
            DOMString(logoText)
        }
        .fontSize(.extraExtraExtraLarge)                   // text-3xl
        .fontWeight(.bold)
        .textColor(.palette(.gray, darkness: 900))
        .currentPage(isCurrent)
        .focusRing()
    }
}

/// The mobile menu disclosure: a script-free `<details>`/`<summary>` holding
/// the same ordered links as the desktop navigation inside its own `<nav>`
/// landmark. Closed, its links are absent from the accessibility tree; open,
/// it exposes expanded state natively. Rendered only below the medium
/// breakpoint, and its panel stays in document flow so it never covers
/// focused content.
private struct SiteHeaderMobileMenu: View {
    /// The navigation links to render
    let links: [NavigationLink]
    /// The rendered page's path for `aria-current` matching
    let currentPath: String?

    var body: some View {
        Details {
            Summary("Menu")
                .fontSize(.small)                       // text-sm
                .fontWeight(.medium)                    // font-medium
                .textColor(.palette(.gray, darkness: 700))  // text-gray-700
                .textAlignment(.right)
                .padding(.vertical, 12)                     // py-3 (44px tap target)
                .padding(.horizontal, 12)               // px-3
                .pointerStyle(.pointer)
                .listStyle(.none)
                .focusRing()
            Navigation {
                List {
                    ForEach(links, id: \.href) { (link: NavigationLink) in
                        ListItem {
                            SiteHeaderNavLink(
                                title: link.title,
                                href: link.href,
                                isCurrent: CurrentPath.matches(href: link.href, currentPath: currentPath),
                                mobileMenu: true
                            )
                        }
                    }
                }
                .padding(.vertical, 8)                  // py-2 panel breathing room
                .modifier(ClassModifier(add: "border-t border-gray-200"))
            }
        }
        // TODO: Missing Slipstream API - using ClassModifier for flex-grow
        .modifier(ClassModifier(add: "flex-grow"))
        .modifier(ClassModifier(add: "site-menu"))
        .hidden(condition: .startingAt(.medium)) // md:hidden
    }
}

/// The desktop navigation list inside its own `<nav>` landmark. Rendered only
/// at the medium breakpoint and up; the mobile `<details>` menu covers
/// smaller screens, so exactly one navigation landmark is ever exposed.
private struct SiteHeaderDesktopNav: View {
    /// The navigation links to render
    let links: [NavigationLink]
    /// The rendered page's path for `aria-current` matching
    let currentPath: String?

    var body: some View {
        Navigation {
            List {
                ForEach(links, id: \.href) { (link: NavigationLink) in
                    ListItem {
                        SiteHeaderNavLink(
                            title: link.title,
                            href: link.href,
                            isCurrent: CurrentPath.matches(href: link.href, currentPath: currentPath)
                        )
                    }
                }
            }
            .display(.flex)                             // flex
            .flexDirection(.x)                          // flex-row
            .alignItems(.center)                        // items-center
            .justifyContent(.end)                       // justify-end
        }
        .hidden()                                   // hidden
        .display(.flex, condition: .startingAt(.medium)) // md:flex
        .flexDirection(.x, condition: .startingAt(.medium)) // md:flex-row
        .alignItems(.center, condition: .startingAt(.medium)) // md:items-center
        .justifyContent(.end, condition: .startingAt(.medium)) // md:justify-end
        .padding(.bottom, 0, condition: .startingAt(.medium)) // md:pb-0
    }
}

/// A navigation link component for the header.
///
/// Handles both internal and external links with proper styling and responsive behavior.
/// Links adapt their display and padding based on screen size, showing as block elements
/// on mobile and inline-block on desktop with increased horizontal padding.
/// The `mobileMenu` variant renders the larger tap targets used inside the
/// mobile disclosure.
///
/// ## Features
/// - Responsive padding that increases on larger screens
/// - Hover effects with color transitions
/// - `aria-current="page"` plus underline on the current page's link
/// - Keyboard-visible focus ring
private struct SiteHeaderNavLink: View {
    /// The display text for the link
    let title: String
    /// The URL or path the link points to
    let href: String
    /// Whether this link points at the current page
    let isCurrent: Bool
    /// Whether this link renders inside the mobile menu disclosure
    var mobileMenu: Bool = false

    var body: some View {
        if mobileMenu {
            baseLink
                .display(.block)                            // block
                .padding(.horizontal, 16)                   // px-4
                .padding(.vertical, 12)                     // py-3 (44px tap target)
        } else {
            baseLink
                .display(.block)                            // block
                .display(.inlineBlock, condition: .startingAt(.medium)) // md:inline-block
                .padding(.horizontal, 12, condition: .startingAt(.medium)) // md:px-3 (3 * 4 = 12pt)
                .padding(.horizontal, 24, condition: .startingAt(.large)) // lg:px-6 (6 * 4 = 24pt)
                .padding(.horizontal, 8)                    // px-2 equivalent (2 * 4 = 8pt)
                .padding(.vertical, 8)                      // py-2 equivalent (2 * 4 = 8pt)
        }
    }

    private var baseLink: some View {
        Link(title, destination: URL(string: href))
            .fontSize(.small)                       // text-sm
            .textColor(.palette(.gray, darkness: 700))  // text-gray-700
            .fontWeight(.medium)                        // font-medium
            .textColor(.palette(.orange, darkness: 500), condition: .hover)
            .transition(.colors)
            .currentPage(isCurrent)
            .focusRing()
    }
}
