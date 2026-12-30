//
//  CurrentPath.swift
//  21-DOT-DEV/CurrentPath.swift
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// Matches site-chrome links (logo, header navigation, footer links) against
/// the path of the page being rendered.
///
/// Matching is exact after normalization — queries, fragments, and a trailing
/// `index.html` are ignored, and trailing slashes collapse — so `/blog` and
/// `/blog/` are the same destination while `/blog/post/` never matches
/// `/blog/`. A `nil` current path (404 pages) matches nothing.
public enum CurrentPath {
    /// Whether `href` points at `currentPath`.
    /// - Parameters:
    ///   - href: The link destination, normally a site path such as `/blog/`.
    ///   - currentPath: The rendered page's path, or `nil` on pages that
    ///     should mark nothing current.
    /// - Returns: `true` when the normalized destinations are equal.
    public static func matches(href: String, currentPath: String?) -> Bool {
        guard let currentPath else { return false }
        return normalize(href) == normalize(currentPath)
    }

    /// Reduces a path or href to its comparable form.
    static func normalize(_ raw: String) -> String {
        var path = raw
        if let cut = path.firstIndex(where: { $0 == "?" || $0 == "#" }) {
            path = String(path[..<cut])
        }
        if path.hasSuffix("index.html") {
            path = String(path.dropLast("index.html".count))
        }
        if path.count > 1, path.hasSuffix("/") {
            path.removeLast()
        }
        return path
    }
}
