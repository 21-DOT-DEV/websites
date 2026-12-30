//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Slipstream

/// A gallery component for displaying organization/app icons in a responsive grid.
/// Uses fixed container sizing to ensure visual consistency across different logo aspect ratios.
public struct IconGallery: View {
    public let items: [ContentItem]
    
    /// Creates an icon gallery with an array of organization items.
    /// - Parameter items: Array of ContentItem items representing organizations/apps
    public init(items: [ContentItem]) {
        self.items = items
    }
    
    private func iconItem(_ item: ContentItem) -> some View {
        Div {
            if let urlString = item.link, let url = URL(string: urlString) {
                Link(url) {
                    iconContent(item)
                }
                .ariaLabel(item.title)
                .focusRing()
            } else {
                iconContent(item)
            }
        }
    }
    
    private func iconContent(_ item: ContentItem) -> some View {
        Div {
            item.icon
                .decorative()
                .cornerRadius(.extraExtraLarge)
        }
        .display(.flex)
        .alignItems(.center)
        .justifyContent(.center)
        .frame(width: 128, height: 128)
        .padding(.all, 20)
        .modifier(ClassModifier(add: "w-32 h-32 p-5 flex items-center justify-center"))
    }
    
    public var body: some View {
        Div {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                iconItem(item)
            }
        }
        // gap-4 below sm: two 128px frames plus a 32px gap leave zero slack
        // at 320px viewports (spec 010 FR-011).
        .modifier(ClassModifier(add: "grid grid-cols-2 gap-4 sm:gap-8 sm:grid-cols-3 md:grid-cols-4 lg:grid-cols-5"))
    }
}
