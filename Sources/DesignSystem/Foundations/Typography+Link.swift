//
//  Typography+Link.swift
//  21-DOT-DEV/Typography+Link.swift
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Slipstream

/// Typography foundation for link content.
extension Typography {
    /// Link component for clickable text content inside sentences.
    ///
    /// Destinations are allowlisted: `#fragment`, single-`/` site paths,
    /// `http(s)` URLs with a host, and `mailto:` addresses become links;
    /// every other destination — other schemes, protocol-relative URLs,
    /// whitespace, control characters, backslashes — renders as plain text.
    /// The check runs on the raw string before `URL` conversion so
    /// normalization cannot smuggle in an unsafe scheme.
    public struct Link<Content: View>: View {
        private let destination: String?
        private let content: Content

        /// Creates a link with custom content.
        /// - Parameters:
        ///   - url: The URL to link to (optional); its string form is validated
        ///   - content: The link content
        public init(_ url: URL?, @ViewBuilder content: () -> Content) {
            self.destination = url?.absoluteString
            self.content = content()
        }

        /// Creates a link from plain text and a raw destination string —
        /// the preferred form for sentence links.
        /// - Parameters:
        ///   - title: The visible link text
        ///   - destination: The raw destination, validated against the allowlist
        public init(_ title: String, destination: String) where Content == DOMString {
            self.destination = destination
            self.content = DOMString(title)
        }

        /// Whether `raw` may become a link. Only fragment, site-path, HTTP(S),
        /// and mailto destinations qualify; malformed input and unsafe
        /// schemes remain plain text.
        static func isAllowedDestination(_ raw: String) -> Bool {
            guard !raw.isEmpty,
                  !raw.contains(where: { $0.isWhitespace }),
                  !raw.contains("\\"),
                  raw.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) })
            else {
                return false
            }
            if raw.hasPrefix("#") {
                return raw.count > 1
            }
            if raw.hasPrefix("/") {
                return !raw.hasPrefix("//")
            }
            guard let colon = raw.firstIndex(of: ":") else {
                return false
            }
            let scheme = raw[..<colon].lowercased()
            let rest = raw[raw.index(after: colon)...]
            switch scheme {
            case "http", "https":
                guard rest.hasPrefix("//") else { return false }
                let host = rest.dropFirst(2).prefix { $0 != "/" && $0 != "?" && $0 != "#" }
                return !host.isEmpty
            case "mailto":
                return !rest.isEmpty
            default:
                return false
            }
        }

        public var body: some View {
            if let destination = destination,
               Self.isAllowedDestination(destination),
               let url = URL(string: destination) {
                Slipstream.Link(url) {
                    content
                }
                .textColor(.palette(.blue, darkness: 600))
                .textDecoration(.underline)
                .modifier(ClassModifier(add: "hover:text-blue-800"))
                .focusRing()
            } else {
                Span {
                    content
                }
            }
        }
    }
}
