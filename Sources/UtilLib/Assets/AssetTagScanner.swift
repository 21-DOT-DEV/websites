//
//  AssetTagScanner.swift
//  Utilities
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// One attribute found by ``AssetTagScanner``: its lowercased name and the
/// byte range of its value inside the scanned UTF-8 document (quotes excluded).
public struct ScannedAttribute: Sendable, Equatable {
    /// Lowercased attribute name (`src`, `href`, …).
    public let name: String

    /// Byte range of the attribute value in the scanned document.
    public let valueRange: Range<Int>

    public init(name: String, valueRange: Range<Int>) {
        self.name = name
        self.valueRange = valueRange
    }
}

/// A purpose-built byte scanner that locates attribute values inside real
/// HTML tags so `src`/`href` rewrites can be applied without re-serializing
/// the document (FR-002).
///
/// SwiftSoup supplies the authoritative candidate and failure sets but exposes
/// no source offsets, so this scanner only *positions* rewrites: it walks the
/// markup token stream — skipping comments, doctypes, raw-text/RCDATA element
/// bodies, and CDATA — and records the byte range of every attribute value.
/// The caller cross-checks the scanner's `src`/`href` candidate count against
/// SwiftSoup's and fails the build on any disagreement, and a post-write check
/// additionally requires the rewritten document's visible text and reference
/// set to be unchanged — equal counts alone cannot prove the same references
/// were found (entity decoding and parser differences can swap which one was
/// counted), so a scanner misclassification can never silently rewrite
/// visible text.
///
/// Element coverage mirrors SwiftSoup's tokeniser: `script`, `style`,
/// `title`, `textarea`, `iframe`, `noembed`, `noframes`, and `xmp` bodies are
/// skipped as text (matching SwiftSoup's RCDATA/script-data states),
/// `plaintext` ends scanning, and inside `svg`/`math` foreign content none of
/// those rules apply — matching how the HTML parser treats foreign elements.
public enum AssetTagScanner {

    /// Tags whose content the HTML parser treats as text outside foreign
    /// content — no markup is recognized inside them.
    private static let rawTextTags: Set<String> = [
        "script", "style", "title", "textarea",
        "iframe", "noembed", "noframes", "xmp",
    ]

    /// Tags that open foreign content, where raw-text rules and self-closing
    /// semantics change.
    private static let foreignTags: Set<String> = ["svg", "math"]

    /// Scans UTF-8 HTML bytes for attribute values.
    /// - Parameter utf8: Raw file contents.
    /// - Returns: Every attribute with a value, in document order.
    public static func scan(_ utf8: [UInt8]) -> [ScannedAttribute] {
        var scanner = Scanner(bytes: utf8)
        return scanner.run()
    }

    /// Whether `name` is one of the attributes the fingerprint pass rewrites.
    /// - Parameter name: Lowercased attribute name.
    /// - Returns: `true` for `src` and `href`.
    public static func isRewritableAttribute(_ name: String) -> Bool {
        name == "src" || name == "href"
    }

    private struct Scanner {
        let bytes: [UInt8]
        var index = 0
        var foreignDepth = 0
        var attributes: [ScannedAttribute] = []

        var count: Int { bytes.count }

        mutating func run() -> [ScannedAttribute] {
            scanData()
            return attributes
        }

        // MARK: - Data state

        /// Scans character data, dispatching on `<`.
        private mutating func scanData() {
            while index < count {
                guard bytes[index] == UInt8(ascii: "<") else {
                    index += 1
                    continue
                }
                if match("<!--") {
                    skipComment()
                } else if match("<![CDATA[") {
                    skipCDATASection()
                } else if match("<!") {
                    skipMarkupDeclaration()
                } else if match("<?") {
                    skipBogusComment()
                } else if match("</") {
                    if index + 2 < count, isASCIILetter(bytes[index + 2]) {
                        parseEndTag()
                    } else {
                        skipBogusComment()
                    }
                } else if index + 1 < count, isASCIILetter(bytes[index + 1]) {
                    parseStartTag()
                } else {
                    index += 1 // stray `<` is literal text
                }
            }
        }

        /// Returns whether `literal`'s ASCII bytes occur at `index`.
        private func match(_ literal: String) -> Bool {
            let literalBytes = Array(literal.utf8)
            guard index + literalBytes.count <= count else { return false }
            return bytes[index..<(index + literalBytes.count)].elementsEqual(literalBytes)
        }

        /// Skips `<!-- … -->`; an unterminated comment consumes the rest.
        /// Handles the abrupt empty-comment forms `<!-->` and `<!--->` plus
        /// the `--!>` close, all valid per the HTML comment states.
        private mutating func skipComment() {
            index += 4
            // Abrupt closers: `<!-->` and `<!--->`.
            if index < count, bytes[index] == UInt8(ascii: ">") {
                index += 1
                return
            }
            if index + 1 < count, bytes[index] == UInt8(ascii: "-"),
               bytes[index + 1] == UInt8(ascii: ">") {
                index += 2
                return
            }
            while index + 2 < count {
                if bytes[index] == UInt8(ascii: "-"), bytes[index + 1] == UInt8(ascii: "-"),
                   bytes[index + 2] == UInt8(ascii: ">") {
                    index += 3
                    return
                }
                if bytes[index] == UInt8(ascii: "-"), bytes[index + 1] == UInt8(ascii: "-"),
                   bytes[index + 2] == UInt8(ascii: "!"), index + 3 < count,
                   bytes[index + 3] == UInt8(ascii: ">") {
                    index += 4
                    return
                }
                index += 1
            }
            index = count
        }

        /// Skips a CDATA section: `]]>` inside foreign content, first `>`
        /// elsewhere (where `<![CDATA[` is a bogus comment per HTML).
        private mutating func skipCDATASection() {
            index += 9
            if foreignDepth > 0 {
                while index + 2 < count {
                    if bytes[index] == UInt8(ascii: "]"), bytes[index + 1] == UInt8(ascii: "]"),
                       bytes[index + 2] == UInt8(ascii: ">") {
                        index += 3
                        return
                    }
                    index += 1
                }
            } else {
                skipPastGreaterThan()
                return
            }
            index = count
        }

        /// Skips `<!…>` markup declarations (doctype and friends) to the
        /// first `>`.
        private mutating func skipMarkupDeclaration() {
            index += 2
            skipPastGreaterThan()
        }

        /// Skips a bogus comment (`<?…`, `</` + non-letter) to the first `>`.
        private mutating func skipBogusComment() {
            index += 2
            skipPastGreaterThan()
        }

        /// Advances past the next `>` or to EOF.
        private mutating func skipPastGreaterThan() {
            while index < count, bytes[index] != UInt8(ascii: ">") {
                index += 1
            }
            if index < count { index += 1 }
        }

        // MARK: - Tags

        /// Parses a start tag: `<name attr…>`, recording attribute value
        /// ranges, then handles raw-text and foreign-content transitions.
        private mutating func parseStartTag() {
            index += 1 // consume '<'
            let name = parseTagName()
            let selfClosing = parseAttributes(record: true)

            if foreignDepth > 0 {
                if AssetTagScanner.foreignTags.contains(name), !selfClosing {
                    foreignDepth += 1
                }
                return
            }
            if AssetTagScanner.rawTextTags.contains(name) {
                // The self-closing flag is ignored on these HTML elements —
                // `<script/>` still opens a script-data section.
                skipRawTextElement(named: name)
            } else if name == "plaintext" {
                index = count // the rest of the document is text
            } else if AssetTagScanner.foreignTags.contains(name), !selfClosing {
                foreignDepth += 1
            }
        }

        /// Parses an end tag `</name …>`: tracks foreign-content depth and
        /// consumes the tag, discarding any attributes (the HTML parser
        /// ignores them).
        private mutating func parseEndTag() {
            index += 2 // consume '</'
            let name = parseTagName()
            _ = parseAttributes(record: false)
            if foreignDepth > 0, AssetTagScanner.foreignTags.contains(name) {
                foreignDepth -= 1
            }
        }

        /// Consumes a tag name starting at `index` and returns it lowercased.
        private mutating func parseTagName() -> String {
            let start = index
            while index < count, !isTagNameEnd(bytes[index]) {
                index += 1
            }
            return lowercasedASCII(bytes[start..<index])
        }

        /// Parses attributes until `>` or EOF.
        /// - Parameter record: `true` for start tags (values recorded),
        ///   `false` for end tags (parsed for structure only).
        /// - Returns: Whether the tag was self-closing (`/>`).
        private mutating func parseAttributes(record: Bool) -> Bool {
            while index < count {
                skipHTMLSpace()
                guard index < count else { break }
                let byte = bytes[index]
                if byte == UInt8(ascii: ">") {
                    index += 1
                    return false
                }
                if byte == UInt8(ascii: "/") {
                    if index + 1 < count, bytes[index + 1] == UInt8(ascii: ">") {
                        index += 2
                        return true
                    }
                    index += 1 // stray slash — tolerated parse error
                    continue
                }
                let nameStart = index
                while index < count, !isAttributeNameEnd(bytes[index]) {
                    index += 1
                }
                let name = lowercasedASCII(bytes[nameStart..<index])
                skipHTMLSpace()
                var valueRange: Range<Int>? = nil
                if index < count, bytes[index] == UInt8(ascii: "=") {
                    index += 1
                    skipHTMLSpace()
                    if index < count {
                        let quote = bytes[index]
                        if quote == UInt8(ascii: "\"") || quote == UInt8(ascii: "'") {
                            index += 1
                            let valueStart = index
                            while index < count, bytes[index] != quote {
                                index += 1
                            }
                            valueRange = valueStart..<index
                            if index < count { index += 1 } // closing quote
                        } else {
                            let valueStart = index
                            while index < count,
                                  !isHTMLSpace(bytes[index]),
                                  bytes[index] != UInt8(ascii: ">") {
                                index += 1
                            }
                            valueRange = valueStart..<index
                        }
                    }
                }
                if record, let valueRange {
                    attributes.append(ScannedAttribute(name: name, valueRange: valueRange))
                }
            }
            return false // EOF inside a tag — tag simply ends
        }

        /// Skips a raw-text/RCDATA element body through its matching end tag.
        /// An unterminated body consumes the rest of the document.
        private mutating func skipRawTextElement(named name: String) {
            let nameBytes = Array(name.utf8)
            var search = index
            while search + 2 + nameBytes.count <= count {
                guard bytes[search] == UInt8(ascii: "<"), bytes[search + 1] == UInt8(ascii: "/") else {
                    search += 1
                    continue
                }
                let nameStart = search + 2
                let nameEnd = nameStart + nameBytes.count
                if nameEnd <= count,
                   asciiCaseInsensitiveEqual(bytes[nameStart..<nameEnd], nameBytes),
                   nameEnd == count || isHTMLSpace(bytes[nameEnd])
                       || bytes[nameEnd] == UInt8(ascii: "/") || bytes[nameEnd] == UInt8(ascii: ">") {
                    index = search // parse the end tag normally from "</"
                    parseEndTag()
                    return
                }
                search = nameStart
            }
            index = count
        }

        // MARK: - Byte helpers

        private func isTagNameEnd(_ byte: UInt8) -> Bool {
            isHTMLSpace(byte) || byte == UInt8(ascii: "/") || byte == UInt8(ascii: ">")
        }

        private func isAttributeNameEnd(_ byte: UInt8) -> Bool {
            isHTMLSpace(byte) || byte == UInt8(ascii: "/")
                || byte == UInt8(ascii: "=") || byte == UInt8(ascii: ">")
        }

        private func isHTMLSpace(_ byte: UInt8) -> Bool {
            byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0C || byte == 0x0D
        }

        private func isASCIILetter(_ byte: UInt8) -> Bool {
            (byte >= UInt8(ascii: "a") && byte <= UInt8(ascii: "z"))
                || (byte >= UInt8(ascii: "A") && byte <= UInt8(ascii: "Z"))
        }

        private mutating func skipHTMLSpace() {
            while index < count, isHTMLSpace(bytes[index]) {
                index += 1
            }
        }

        /// Lowercases ASCII A–Z; all other bytes pass through unchanged.
        private func lowercasedASCII(_ slice: ArraySlice<UInt8>) -> String {
            String(decoding: slice.map { byte in
                byte >= UInt8(ascii: "A") && byte <= UInt8(ascii: "Z") ? byte + 32 : byte
            }, as: UTF8.self)
        }

        /// ASCII case-insensitive equality against already-lowercase `target`.
        private func asciiCaseInsensitiveEqual(_ slice: ArraySlice<UInt8>, _ target: [UInt8]) -> Bool {
            guard slice.count == target.count else { return false }
            return zip(slice, target).allSatisfy { byte, expected in
                let lower = byte >= UInt8(ascii: "A") && byte <= UInt8(ascii: "Z") ? byte + 32 : byte
                return lower == expected
            }
        }
    }
}
