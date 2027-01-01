//
//  HeadersAssetPolicy.swift
//  Utilities
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// Decides whether a `_headers` file arms `util assets check` (FR-008).
///
/// The check is armed when a rule's path pattern can match a path under
/// `/assets/` **and** its `Cache-Control` contains `immutable` — the
/// invariant the fingerprint pass exists to protect. Patterns follow
/// Cloudflare Pages glob semantics: `*` is a splat crossing path segments,
/// `:placeholder` segments are single-segment wildcards, and absolute-URL
/// patterns are judged on their path part. Ambiguous cases err toward armed.
public enum HeadersAssetPolicy {

    /// Whether `rule` arms the assets check.
    /// - Parameters:
    ///   - rule: A parsed `_headers` rule.
    ///   - assetPaths: Site-relative paths of files under `/assets/`
    ///     (`/assets/copy-d5698bd7.js`), used to probe broad patterns.
    /// - Returns: `true` when the rule can put `immutable` on an asset.
    public static func isArmed(rule: HeadersRule, assetPaths: [String]) -> Bool {
        guard cacheControlContainsImmutable(rule) else { return false }
        return patternCanMatchAssetsPath(rule.pattern, assetPaths: assetPaths)
    }

    /// Whether `pattern` can match some path under `/assets/`.
    ///
    /// Evaluation is two-stage: the pattern's literal prefix (text before
    /// the first `*` or `:`) must be compatible with `/assets/` — either
    /// inside it (narrower patterns like `/assets/copy*` always count) or a
    /// prefix of it — and broad patterns are then verified by compiling the
    /// glob and probing `/assets/` paths, so `/*.js` arms only when a `.js`
    /// asset actually exists while `/:x/assets/*` does not arm at all.
    /// - Parameters:
    ///   - pattern: A `_headers` path pattern.
    ///   - assetPaths: Site-relative `/assets/…` paths to probe with.
    /// - Returns: `true` when the pattern can match under `/assets/`.
    public static func patternCanMatchAssetsPath(_ pattern: String, assetPaths: [String]) -> Bool {
        var path = pattern
        // Absolute-URL patterns are judged on their path part.
        if let schemeEnd = path.range(of: "://") {
            let rest = path[schemeEnd.upperBound...]
            guard let slash = rest.firstIndex(of: "/") else { return false }
            path = String(rest[slash...])
        } else if path.hasPrefix("//") {
            let rest = path.dropFirst(2)
            guard let slash = rest.firstIndex(of: "/") else { return false }
            path = String(rest[slash...])
        }
        guard path.hasPrefix("/") else { return false }

        guard let wildcard = path.firstIndex(where: { $0 == "*" || $0 == ":" }) else {
            // Exact pattern — arms only when it names a file under /assets/.
            return path.hasPrefix("/assets/") && path != "/assets/"
        }

        let literalPrefix = String(path[..<wildcard])
        guard literalPrefix.hasPrefix("/assets/") || "/assets/".hasPrefix(literalPrefix) else {
            return false
        }
        // A literal prefix already inside /assets/ can only match asset paths.
        if literalPrefix.hasPrefix("/assets/") { return true }

        // Broad pattern — compile the glob and probe real and synthetic
        // /assets/ paths; uncompilable patterns err toward armed.
        guard let regex = compileGlob(path) else { return true }
        let probes = ["/assets/", "/assets/x"] + assetPaths
        return probes.contains { path in
            regex.firstMatch(in: path, range: NSRange(path.startIndex..., in: path)) != nil
        }
    }

    /// Whether the rule's `Cache-Control` value contains `immutable`.
    /// - Parameter rule: A parsed `_headers` rule.
    /// - Returns: `true` when an immutable directive is present.
    static func cacheControlContainsImmutable(_ rule: HeadersRule) -> Bool {
        rule.headers
            .first { $0.key.lowercased() == "cache-control" }?
            .value.lowercased().contains("immutable") == true
    }

    /// Compiles a Pages-style path glob to a regex: `*` → `.*` (crosses
    /// segments), `:placeholder` → `[^/]+` (one segment), everything else
    /// literal. Anchored at both ends.
    private static func compileGlob(_ pattern: String) -> NSRegularExpression? {
        var regex = "\\A"
        var index = pattern.startIndex
        while index < pattern.endIndex {
            let character = pattern[index]
            if character == "*" {
                regex += ".*"
                index = pattern.index(after: index)
            } else if character == ":",
                      let nameStart = pattern.index(index, offsetBy: 1, limitedBy: pattern.endIndex),
                      nameStart < pattern.endIndex,
                      isPlaceholderStart(pattern[nameStart]) {
                var nameEnd = nameStart
                while nameEnd < pattern.endIndex, isPlaceholderCharacter(pattern[nameEnd]) {
                    nameEnd = pattern.index(after: nameEnd)
                }
                regex += "[^/]+"
                index = nameEnd
            } else {
                regex += NSRegularExpression.escapedPattern(for: String(character))
                index = pattern.index(after: index)
            }
        }
        regex += "\\z"
        return try? NSRegularExpression(pattern: regex)
    }

    /// Whether a character can start a placeholder name (`:[A-Za-z]…`).
    private static func isPlaceholderStart(_ character: Character) -> Bool {
        character.isASCII && character.isLetter
    }

    /// Whether a character can continue a placeholder name (`\w`).
    private static func isPlaceholderCharacter(_ character: Character) -> Bool {
        character.isASCII && (character.isLetter || character.isNumber || character == "_")
    }
}
