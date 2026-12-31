//
//  TabbedCodeBlock.swift
//  DesignSystem
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Slipstream

/// A view component that displays multiple code blocks in tabbed interface.
///
/// This component creates an interactive tabbed interface where users can switch between
/// different code examples. Each tab contains a separate code block with syntax highlighting.
public struct TabbedCodeBlock: View {
    /// The tabs to display
    public let tabs: [CodeTab]
    
    /// Creates a new TabbedCodeBlock.
    ///
    /// - Parameter tabs: An array of CodeTab objects representing each tab
    public init(tabs: [CodeTab]) {
        self.tabs = tabs
    }
    
    public var body: some View {
        Div {
            Tabs(id: "code-hero", tabs: tabs.map { tab in
                Tab(tab.title) {
                    CodeBlock(lines: tab.codeLines, label: "\(tab.title) code sample")
                        .margin(.top, 16) // mt-4
                }
            }, label: "Code examples")
        }
        .modifier(ClassModifier(add: "w-full border-white/10 lg:border lg:p-10 lg:rounded-3xl"))
    }
}
