//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Slipstream

/// Represents the type of code block to display in the hero section.
public enum CodeBlockType: Sendable {
    /// Simple code block with an array of code lines
    case simple([CodeLine])
    /// Tabbed code block component
    case tabbed(TabbedCodeBlock)
}

/// A hero section component featuring a 2-column grid layout with product information and code sample.
/// 
/// Designed for product pages where showcasing code usage is important. The left column contains
/// product details and call-to-action, while the right column displays a syntax-highlighted code example.
/// The layout is responsive, stacking vertically on mobile and displaying side-by-side on larger screens.
/// 
/// ## Features
/// - Responsive 2-column grid layout
/// - Icon + title combination support
/// - Sponsor attribution support
/// - Syntax-highlighted code block (simple or tabbed)
/// - Customizable CTA button
/// 
/// ## Usage
/// ```swift
/// // Simple code block
/// CodeHeroSection(
///     icon: "🔐",
///     title: "P256K",
///     headline: "Enhance Your Swift Development for Bitcoin Apps",
///     description: "Seamlessly integrate, test, and utilize secp256k1...",
///     sponsorText: "Proudly sponsored by Geyser",
///     ctaButton: CTAButton(text: "Get Started", href: "https://docs.21.dev/", style: .primary),
///     codeBlock: .simple([
///         CodeLine(text: "// Swift Package", style: .comment),
///         CodeLine(text: "import ", style: .keyword, highlights: [CodeHighlight(text: "P256K", style: .type)])
///     ])
/// )
/// 
/// // Tabbed code block
/// CodeHeroSection(
///     icon: "🔐",
///     title: "P256K",
///     headline: "Enhance Your Swift Development for Bitcoin Apps",
///     description: "Seamlessly integrate, test, and utilize secp256k1...",
///     sponsorText: "Proudly sponsored by Geyser",
///     ctaButton: CTAButton(text: "Get Started", href: "https://docs.21.dev/", style: .primary),
///     codeBlock: .tabbed(TabbedCodeBlock(tabs: [
///         CodeTab(title: "ECDSA", codeLines: [...]),
///         CodeTab(title: "Schnorr", codeLines: [...])
///     ]))
/// )
/// ```
public struct CodeHeroSection: View {
    /// Optional icon to display next to the title
    public let icon: String?
    /// The product/section title
    public let title: String
    /// Main headline text
    public let headline: String
    /// Description content (as a View)
    private let descriptionView: AnyView
    /// Optional sponsor attribution text
    public let sponsorText: String?
    /// Optional sponsor logo components
    public let sponsorLogos: [SponsorLogo]
    /// Call-to-action button
    public let ctaButton: CTAButton
    /// Type of code block to display (simple or tabbed)
    public let codeBlock: CodeBlockType
    /// Stored tabs for CSS generation (nil for simple code blocks)
    public let tabs: Tabs?
    
    // Generate tabs for tabbed code blocks - uses actual tab data
    private static func buildTabs(from tabbedBlock: TabbedCodeBlock) -> Tabs {
        return Tabs(id: "code-hero", tabs: tabbedBlock.tabs.map { tab in
            Tab(tab.title) {
                CodeBlock(lines: tab.codeLines, label: "\(tab.title) code sample")
                    .margin(.top, 16) // mt-4
            }
        }, label: "Code examples")
    }
    
    /// Creates a new CodeHeroSection with a plain text description.
    ///
    /// - Parameters:
    ///   - icon: Optional icon to display next to title
    ///   - title: Main title text
    ///   - headline: Hero headline text
    ///   - description: Plain text description below headline
    ///   - sponsorText: Optional sponsor attribution text
    ///   - sponsorLogos: Array of sponsor logo views
    ///   - ctaButton: Call-to-action button configuration
    ///   - codeBlock: Type of code block to display (simple or tabbed)
    public init(
        icon: String? = nil,
        title: String,
        headline: String,
        description: String,
        sponsorText: String? = nil,
        sponsorLogos: [SponsorLogo] = [],
        ctaButton: CTAButton,
        codeBlock: CodeBlockType
    ) {
        self.icon = icon
        self.title = title
        self.headline = headline
        self.descriptionView = AnyView(Paragraph(description))
        self.sponsorText = sponsorText
        self.sponsorLogos = sponsorLogos
        self.ctaButton = ctaButton
        self.codeBlock = codeBlock
        
        // Generate tabs for tabbed code blocks, nil for simple blocks
        switch codeBlock {
        case .tabbed(let tabbedBlock):
            self.tabs = Self.buildTabs(from: tabbedBlock)
        case .simple:
            self.tabs = nil
        }
    }
    
    /// Creates a new CodeHeroSection with a rich view-based description.
    ///
    /// - Parameters:
    ///   - icon: Optional icon to display next to title
    ///   - title: Main title text
    ///   - headline: Hero headline text
    ///   - description: ViewBuilder closure for rich description content (supports links, formatting, etc.)
    ///   - sponsorText: Optional sponsor attribution text
    ///   - sponsorLogos: Array of sponsor logo views
    ///   - ctaButton: Call-to-action button configuration
    ///   - codeBlock: Type of code block to display (simple or tabbed)
    public init(
        icon: String? = nil,
        title: String,
        headline: String,
        @ViewBuilder description: () -> some View,
        sponsorText: String? = nil,
        sponsorLogos: [SponsorLogo] = [],
        ctaButton: CTAButton,
        codeBlock: CodeBlockType
    ) {
        self.icon = icon
        self.title = title
        self.headline = headline
        // Capture the view result before wrapping to avoid Sendable issues
        let descriptionContent = description()
        self.descriptionView = AnyView(Paragraph { descriptionContent })
        self.sponsorText = sponsorText
        self.sponsorLogos = sponsorLogos
        self.ctaButton = ctaButton
        self.codeBlock = codeBlock
        
        // Generate tabs for tabbed code blocks, nil for simple blocks
        switch codeBlock {
        case .tabbed(let tabbedBlock):
            self.tabs = Self.buildTabs(from: tabbedBlock)
        case .simple:
            self.tabs = nil
        }
    }
    
    /// Convenience initializer for simple code blocks with plain text description.
    public init(
        icon: String? = nil,
        title: String,
        headline: String,
        description: String,
        sponsorText: String? = nil,
        sponsorLogos: [SponsorLogo] = [],
        ctaButton: CTAButton,
        codeLines: [CodeLine]
    ) {
        self.init(
            icon: icon,
            title: title,
            headline: headline,
            description: description,
            sponsorText: sponsorText,
            sponsorLogos: sponsorLogos,
            ctaButton: ctaButton,
            codeBlock: .simple(codeLines)
        )
    }
    
    /// Convenience initializer for simple code blocks with rich view-based description.
    public init(
        icon: String? = nil,
        title: String,
        headline: String,
        @ViewBuilder description: () -> some View,
        sponsorText: String? = nil,
        sponsorLogos: [SponsorLogo] = [],
        ctaButton: CTAButton,
        codeLines: [CodeLine]
    ) {
        self.init(
            icon: icon,
            title: title,
            headline: headline,
            description: description,
            sponsorText: sponsorText,
            sponsorLogos: sponsorLogos,
            ctaButton: ctaButton,
            codeBlock: .simple(codeLines)
        )
    }
    
    public var body: some View {
        Section {
            Div {
                // 2-column grid container
                Div {
                    // Left column - Product information
                    Div {
                        // Icon + Title row
                        Div {
                            if let icon = icon {
                                Span(icon)
                                    .fontSize(.extraExtraLarge) // text-2xl
                                    .margin(.right, 8) // mr-2
                            }
                            
                            H1(title)
                                .fontSize(.fourXLarge) // text-4xl
                                .fontWeight(.bold)
                                .textColor(.palette(.gray, darkness: 900))
                        }
                        .display(.flex)
                        .alignItems(.center)
                        .margin(.bottom, 16) // mb-4
                        
                        // Main headline
                        H2(headline)
                            .fontSize(.extraExtraExtraLarge) // text-3xl
                            .fontWeight(.bold)
                            .textColor(.palette(.gray, darkness: 900))
                            .margin(.bottom, 24) // mb-6
                        
                        // Description
                        descriptionView
                            .fontSize(.extraLarge) // text-xl
                            .textColor(.palette(.gray, darkness: 600))
                            .margin(.bottom, 24) // mb-6
                        
                        // Optional sponsor text and/or logos
                        if let sponsor = sponsorText, !sponsorLogos.isEmpty {
                            // Show both text and logos together
                            Div {
                                Text(sponsor)
                                    .textColor(.palette(.gray, darkness: 600))
                                    .margin(.right, 8) // mr-2
                                
                                // Display sponsor logos
                                Div {
                                    ForEach(sponsorLogos.indices, id: \.self) { index in
                                        Div {
                                            sponsorLogos[index].logoView()
                                        }
                                        .margin(.right, 8) // mr-2
                                    }
                                }
                                .display(.flex)
                                .alignItems(.center)
                            }
                            .display(.flex)
                            .alignItems(.center)
                            // TODO: Missing Slipstream API - using ClassModifier for flex-wrap
                            // (sponsor row overflows a 320px viewport without it — spec 011 SC-002)
                            .modifier(ClassModifier(add: "flex-wrap"))
                            .margin(.bottom, 32) // mb-8
                        } else if !sponsorLogos.isEmpty {
                            // Show just logos
                            Div {
                                ForEach(sponsorLogos.indices, id: \.self) { index in
                                    Div {
                                        sponsorLogos[index].logoView()
                                    }
                                    .margin(.right, 8) // mr-2
                                }
                            }
                            .display(.flex)
                            .alignItems(.center)
                            .margin(.bottom, 32) // mb-8
                        } else if let sponsor = sponsorText {
                            // Show just text
                            Paragraph {
                                Span(sponsor.replacingOccurrences(of: " by ", with: " by "))
                                    .textColor(.palette(.gray, darkness: 600))
                                if sponsor.contains(" by ") {
                                    let parts = sponsor.components(separatedBy: " by ")
                                    if parts.count == 2 {
                                        Strong(parts[1])
                                    }
                                }
                            }
                            .textColor(.palette(.gray, darkness: 600))
                            .margin(.bottom, 32) // mb-8
                        }
                        
                        // CTA Button
                        CTAButtonView(button: ctaButton)
                    }
                    
                    // Right column - Code block
                    switch codeBlock {
                    case .simple(let lines):
                        CodeBlock(lines: lines, label: "\(title) code sample")
                    case .tabbed:
                        // Use stored tabs with wrapper for styling consistency
                        if let tabs = tabs {
                            Div {
                                tabs
                            }
                            .modifier(ClassModifier(add: "w-full border-white/10 lg:border lg:p-10 lg:rounded-3xl"))
                        }
                    }
                }
                // TODO: Missing Slipstream Grid API - using ClassModifier
                .modifier(ClassModifier(add: "grid grid-cols-1 lg:grid-cols-2 gap-12 items-center"))
            }
            .frame(maxWidth: .sixXLarge) // max-w-6xl
            .margin(.horizontal, .auto) // mx-auto
            .padding(.horizontal, 16) // px-4
            .padding(.horizontal, 24, condition: .startingAt(.small)) // sm:px-6
            .padding(.horizontal, 32, condition: .startingAt(.large)) // lg:px-8
        }
        .padding(.vertical, 80) // py-20
    }
}
