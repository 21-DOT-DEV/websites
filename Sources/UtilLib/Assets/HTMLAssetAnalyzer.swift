//
//  HTMLAssetAnalyzer.swift
//  Utilities
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import SwiftSoup

/// The outcome of analyzing one HTML file for asset references.
public struct HTMLAssetPlan: Sendable {
    /// The rewritten document when rewrites applied and validated; `nil`
    /// when the file needed no changes or validation failed.
    public let rewrittenHTML: String?

    /// Number of `src`/`href` attribute values rewritten.
    public let rewriteCount: Int

    /// Plain-path references and consistency failures found in this file.
    public let violations: [AssetViolation]

    public init(rewrittenHTML: String?, rewriteCount: Int, violations: [AssetViolation]) {
        self.rewrittenHTML = rewrittenHTML
        self.rewriteCount = rewriteCount
        self.violations = violations
    }
}

/// Per-file analysis for the fingerprint pass: SwiftSoup supplies the
/// authoritative candidate and failure sets while ``AssetTagScanner``
/// positions the byte-level rewrites (plan.md approach item 1).
///
/// Rewrite candidates are `src`/`href` attribute values that *exactly* equal
/// a renamed asset's old root-relative path. Every other plain-path
/// occurrence — any other attribute, `srcset`, query/absolute/relative
/// spellings, and inline `<script>`/`<style>` bodies — is an FR-003
/// violation. The scanner and SwiftSoup must agree on the candidate set or
/// the build fails, and a post-write check requires the visible text to be
/// identical, so scanner misclassification fails closed rather than
/// corrupting content.
public enum HTMLAssetAnalyzer {

    /// Analyzes `html` against a rename map.
    /// - Parameters:
    ///   - html: Raw file contents.
    ///   - renames: Old site-relative asset path → new site-relative path
    ///     (`/assets/copy.js` → `/assets/copy-d5698bd7.js`).
    ///   - file: Path relative to the output root, for violation reporting.
    /// - Returns: A plan carrying the rewritten document (when applicable)
    ///   and every violation found.
    /// - Throws: SwiftSoup parse errors.
    public static func plan(html: String, renames: [String: String], file: String) throws -> HTMLAssetPlan {
        let utf8 = Array(html.utf8)
        let needles = AssetPlainPathMatcher.needles(forSitePaths: Array(renames.keys))
        let document = try SwiftSoup.parse(html)
        let originalText = try document.text()

        var candidates: [String: Int] = [:]
        var violations: [AssetViolation] = []

        for element in try document.getAllElements().array() {
            let tag = element.tagName().lowercased()
            if let attributes = element.getAttributes() {
                for attribute in attributes {
                    let key = attribute.getKey().lowercased()
                    let value = attribute.getValue()
                    if AssetTagScanner.isRewritableAttribute(key), renames[value] != nil {
                        candidates[value, default: 0] += 1
                    } else {
                        collectViolations(
                            in: value, needles: needles,
                            file: file, context: "attribute \(key) on <\(tag)>",
                            into: &violations
                        )
                    }
                }
            }
            if tag == "script" || tag == "style" {
                collectViolations(
                    in: element.data(), needles: needles,
                    file: file, context: "inline <\(tag)> body",
                    into: &violations
                )
            }
        }

        // Position the rewrites: the byte scanner must find exactly the
        // candidate set SwiftSoup reported, per path.
        var scannerCounts: [String: Int] = [:]
        var rewriteSites: [(range: Range<Int>, replacement: String)] = []
        for site in AssetTagScanner.scan(utf8)
        where AssetTagScanner.isRewritableAttribute(site.name) {
            let value = String(decoding: utf8[site.valueRange], as: UTF8.self)
            if let replacement = renames[value] {
                scannerCounts[value, default: 0] += 1
                rewriteSites.append((site.valueRange, replacement))
            }
        }

        if candidates != scannerCounts {
            violations.append(AssetViolation(
                file: file,
                context: "reference scan",
                value: "SwiftSoup candidates \(candidates) disagree with byte scanner \(scannerCounts)"
            ))
        }

        var rewrittenHTML: String? = nil
        var rewriteCount = 0
        if violations.isEmpty, !rewriteSites.isEmpty {
            rewriteSites.sort { $0.range.lowerBound > $1.range.lowerBound }
            var bytes = utf8
            for site in rewriteSites {
                bytes.replaceSubrange(site.range, with: site.replacement.utf8)
            }
            let candidate = String(decoding: bytes, as: UTF8.self)
            do {
                let rewritten = try SwiftSoup.parse(candidate)
                var reasons: [String] = []
                if try rewritten.text() != originalText {
                    reasons.append("visible text changed")
                }
                if hasRemainingPlainReferences(in: rewritten, renames: renames) {
                    reasons.append("plain reference survived")
                }
                if reasons.isEmpty {
                    rewrittenHTML = candidate
                    rewriteCount = rewriteSites.count
                } else {
                    violations.append(AssetViolation(
                        file: file,
                        context: "post-write validation",
                        value: reasons.joined(separator: " and ")
                    ))
                }
            } catch {
                violations.append(AssetViolation(
                    file: file,
                    context: "post-write validation",
                    value: "rewritten document does not parse: \(error.localizedDescription)"
                ))
            }
        }

        return HTMLAssetPlan(rewrittenHTML: rewrittenHTML, rewriteCount: rewriteCount, violations: violations)
    }

    /// Records a violation for every needle hit in `text`.
    private static func collectViolations(
        in text: String, needles: [String],
        file: String, context: String, into violations: inout [AssetViolation]
    ) {
        for needle in AssetPlainPathMatcher.hits(in: text, needles: needles) {
            violations.append(AssetViolation(file: file, context: context, value: needle))
        }
    }

    /// Whether any `src`/`href` attribute in `document` still equals a plain
    /// asset path — the post-write counterpart of the candidate check.
    private static func hasRemainingPlainReferences(in document: Document, renames: [String: String]) -> Bool {
        guard let elements = try? document.getAllElements().array() else { return true }
        for element in elements {
            guard let attributes = element.getAttributes() else { continue }
            for attribute in attributes {
                let key = attribute.getKey().lowercased()
                if AssetTagScanner.isRewritableAttribute(key), renames[attribute.getValue()] != nil {
                    return true
                }
            }
        }
        return false
    }
}
