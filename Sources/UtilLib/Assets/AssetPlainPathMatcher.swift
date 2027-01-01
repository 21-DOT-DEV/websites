//
//  AssetPlainPathMatcher.swift
//  Utilities
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// Finds plain (pre-fingerprint) asset paths inside arbitrary text — HTML
/// attribute values, inline `<script>`/`<style>` bodies, and the swept
/// CSS/JS/JSON/XML/webmanifest/`.txt` file types (FR-003).
///
/// A **needle** is an old asset path with its leading slash removed
/// (`/assets/copy.js` → `assets/copy.js`), so one needle covers root-relative,
/// `./`-relative, `../`-relative, absolute-URL, `srcset`, and query-string
/// spellings. Matching requires a boundary on both sides: the character
/// before must not continue a filename (`myassets/copy.js` and `.assets/x`
/// do not match) and the character after must not continue the filename or
/// descend into a subpath (`copy.js.map`, `copy.jsx`, and `copy.js/x` do not
/// match). A run of `.` characters is transparent to the right boundary, so
/// a sentence-final `assets/copy.js.` or `assets/copy.js...` still matches —
/// only a filename character or `/` after the periods blocks the match.
///
/// Text is searched in its *detection* form: valid `%XX` triplets are
/// percent-decoded (browsers fetch the decoded path, so
/// `/assets/My%20Guide.pdf` references `assets/My Guide.pdf`) and `\/`
/// becomes `/` (JSON's optional solidus escape, which every JSON parser —
/// and WHATWG URL parsing for `\` in special schemes — decodes). Both
/// transforms only ever add detections, never remove a literal one.
///
/// Known accepted gap: a *nested* `…/assets/` directory (for example
/// `data/assets/copy.js`) matches the needle — distinguishing it from a
/// reference to the root `assets/` would need URL-aware parsing this sweep
/// deliberately avoids. No such directory exists in generated output.
public enum AssetPlainPathMatcher {

    /// Needles for a set of renamed site-relative asset paths.
    /// - Parameter sitePaths: Old root-relative paths (`/assets/…`).
    /// - Returns: Boundary-matchable needles (`assets/…`), deduplicated.
    public static func needles(forSitePaths sitePaths: [String]) -> [String] {
        var seen = Set<String>()
        var needles: [String] = []
        for path in sitePaths {
            guard path.hasPrefix("/") else { continue }
            let needle = String(path.dropFirst())
            if seen.insert(needle).inserted { needles.append(needle) }
        }
        return needles.sorted()
    }

    /// Every distinct needle occurring in `text` with valid boundaries.
    /// - Parameters:
    ///   - text: The content to search (already entity-decoded for HTML
    ///     attribute values and inline bodies).
    ///   - needles: Values from ``needles(forSitePaths:)``.
    /// - Returns: Matched needles, sorted.
    public static func hits(in text: String, needles: [String]) -> [String] {
        let detection = detectionText(text)
        let haystack = detection.text
        let encoded = detection.encodedCharacters
        var found = Set<String>()
        for needle in needles where !needle.isEmpty {
            var searchStart = haystack.startIndex
            while let range = haystack.range(of: needle, options: [], range: searchStart..<haystack.endIndex) {
                let hasBefore = range.lowerBound > haystack.startIndex
                let beforeIndex = hasBefore ? haystack.index(before: range.lowerBound) : haystack.startIndex
                // A run of *literal* periods is punctuation, not a filename
                // continuation: `copy.js.` and `copy.js...` name `copy.js`,
                // while `copy.js.map`, `copy.js./x`, and the encoded
                // `copy.js%2E` still do not.
                var afterIndex = range.upperBound
                while afterIndex < haystack.endIndex {
                    let position = haystack.distance(from: haystack.startIndex, to: afterIndex)
                    if haystack[afterIndex] == ".", !(encoded?[position] ?? false) {
                        afterIndex = haystack.index(after: afterIndex)
                    } else {
                        break
                    }
                }
                let beforeEncoded = hasBefore
                    ? (encoded?[haystack.distance(from: haystack.startIndex, to: beforeIndex)] ?? false)
                    : false
                let afterEncoded = afterIndex < haystack.endIndex
                    ? (encoded?[haystack.distance(from: haystack.startIndex, to: afterIndex)] ?? false)
                    : false
                if isLeftBoundary(hasBefore ? haystack[beforeIndex] : nil, encoded: beforeEncoded),
                   isRightBoundary(afterIndex < haystack.endIndex ? haystack[afterIndex] : nil, encoded: afterEncoded) {
                    found.insert(needle)
                }
                searchStart = range.upperBound
            }
        }
        return found.sorted()
    }

    /// Needles for asset paths spelled relative to a swept file's own
    /// folder — the sibling-reference forms (`helper.js`, `./helper.js`,
    /// `../img/a.png`, `url(font.woff2)`) that contain no `assets/`
    /// component and so escape ``needles(forSitePaths:)`` (FR-003).
    ///
    /// Only meaningful for swept files under `assets/`; returns `[]` for
    /// any other path and for `.txt` files, which cannot load a
    /// neighbour. Three exemptions keep bare-name needles from firing on
    /// prose: a file never gets a needle for itself (its de-hashed name
    /// counts as itself, so `app-<hash>.js` is exempt from `app.js`); an
    /// extensionless asset (`LICENSE`) requires an explicit path spelling
    /// (`./LICENSE`, `../LICENSE`) so the bare word cannot match a
    /// licence comment; and only the canonical relative spelling is
    /// generated — roundabout spellings that resolve to the same file
    /// (`../../a/y.js` for `../y.js`'s target) are an accepted miss.
    /// - Parameters:
    ///   - filePath: The swept file's output-relative path
    ///     (`assets/js/app.js`).
    ///   - assetSitePaths: Old root-relative asset paths (`/assets/…`),
    ///     the same values ``needles(forSitePaths:)`` consumes.
    /// - Returns: Boundary-matchable relative needles, sorted.
    public static func relativeNeedles(
        forFileAt filePath: String,
        assetSitePaths: [String]
    ) -> [String] {
        guard filePath.hasPrefix("assets/"),
              (filePath as NSString).pathExtension.lowercased() != "txt" else { return [] }
        let fileRelative = String(filePath.dropFirst("assets/".count))
        let fileDirectory = (fileRelative as NSString).deletingLastPathComponent
        let fileSelf = dehashedPath(fileRelative)
        var needles = Set<String>()
        for sitePath in assetSitePaths {
            guard sitePath.hasPrefix("/assets/") else { continue }
            let assetRelative = String(sitePath.dropFirst("/assets/".count))
            guard dehashedPath(assetRelative) != fileSelf else { continue }
            let relative = relativePath(from: fileDirectory, to: assetRelative)
            if (assetRelative as NSString).pathExtension.isEmpty, !relative.contains("/") {
                needles.insert("./" + relative)
            } else {
                needles.insert(relative)
            }
        }
        return needles.sorted()
    }

    /// `path` with a fingerprinted `-<8 hex>` basename segment removed —
    /// `js/app-<hash>.js` → `js/app.js`; unchanged when not in that form.
    private static func dehashedPath(_ path: String) -> String {
        let directory = (path as NSString).deletingLastPathComponent
        let basename = (path as NSString).lastPathComponent
        guard let dehashed = AssetNaming.dehashedBasename(basename) else { return path }
        return directory.isEmpty || directory == "." ? dehashed : directory + "/" + dehashed
    }

    /// The canonical relative path from assets-relative directory `dir`
    /// (`""` at the assets root) to assets-relative asset `target`.
    private static func relativePath(from dir: String, to target: String) -> String {
        let dirParts = dir.split(separator: "/")
        let targetDirParts = (target as NSString).deletingLastPathComponent
            .split(separator: "/")
        var common = 0
        while common < dirParts.count && common < targetDirParts.count
            && dirParts[common] == targetDirParts[common] {
            common += 1
        }
        let ascent = String(repeating: "../", count: dirParts.count - common)
        let descent = target.split(separator: "/").dropFirst(common).joined(separator: "/")
        return ascent + descent
    }

    /// Whether `character` can sit immediately before a needle. Anything
    /// that could continue a filename — letters, digits, and the filename
    /// punctuation `. - _ ~ % +` — blocks the match, as does any other
    /// character produced by percent-decoding (encoded octets are part of
    /// the URL's filename token, never delimiters). `/` always allows the
    /// match — it is the path separator whether written literally or as
    /// `%2F`, so `https%3A%2F%2Fhost%2Fassets%2Fcopy.js` still names
    /// `assets/copy.js`.
    private static func isLeftBoundary(_ character: Character?, encoded: Bool) -> Bool {
        guard let character else { return true }
        if character == "/" { return true }
        return !encoded && !isFilenameCharacter(character)
    }

    /// Whether `character` can sit immediately after a needle — same rule,
    /// plus `/` blocks (a needle followed by a path separator addresses a
    /// different file).
    private static func isRightBoundary(_ character: Character?, encoded: Bool) -> Bool {
        guard let character else { return true }
        return !encoded && character != "/" && !isFilenameCharacter(character)
    }

    /// ASCII characters that can continue a filename or URL path segment.
    /// Non-ASCII letters, numbers, and combining marks continue a Unicode
    /// filename (`assets/copy.jsé` names a different file), while non-ASCII
    /// punctuation and whitespace are delimiters — curly quotes and em
    /// dashes around a path do not block the match.
    private static func isFilenameCharacter(_ character: Character) -> Bool {
        guard character.isASCII else {
            return character.isLetter || character.isNumber || isMark(character)
        }
        return character.isLetter || character.isNumber
            || character == "." || character == "-" || character == "_"
            || character == "~" || character == "%" || character == "+"
    }

    /// Whether `character` contains a Unicode combining mark — part of a
    /// decomposed letter (e + U+0301) rather than a delimiter.
    private static func isMark(_ character: Character) -> Bool {
        character.unicodeScalars.contains {
            switch $0.properties.generalCategory {
            case .nonspacingMark, .spacingMark, .enclosingMark: return true
            default: return false
            }
        }
    }

    /// The text as URL/JSON consumers see it: valid `%XX` triplets are
    /// percent-decoded (browsers fetch the decoded path) and `\/` becomes
    /// `/` (JSON's optional solidus escape). Alongside the decoded text it
    /// reports, per character, whether that character contains bytes
    /// produced by percent-decoding — encoded octets are part of the URL's
    /// filename token and therefore always count as filename-continuing at
    /// a match boundary, so `x.css%20` names `x.css ` rather than `x.css`.
    /// Decoding works on UTF-8 bytes — safe because every byte inspected
    /// (`%`, `\`, `/`, hex digits) is ASCII and cannot appear inside a
    /// multi-byte sequence — and `nil` flags degrade to unencoded
    /// boundaries when the result is not valid UTF-8.
    private static func detectionText(_ text: String) -> (text: String, encodedCharacters: [Bool]?) {
        let bytes = Array(text.utf8)
        var output: [UInt8] = []
        var encodedBytes: [Bool] = []
        output.reserveCapacity(bytes.count)
        encodedBytes.reserveCapacity(bytes.count)
        var index = 0
        while index < bytes.count {
            let byte = bytes[index]
            if byte == 0x5C, index + 1 < bytes.count, bytes[index + 1] == 0x2F {
                output.append(0x2F)
                encodedBytes.append(false)
                index += 2
            } else if byte == 0x25, index + 2 < bytes.count,
                      let high = hexValue(bytes[index + 1]),
                      let low = hexValue(bytes[index + 2]) {
                output.append(high << 4 | low)
                encodedBytes.append(true)
                index += 3
            } else {
                output.append(byte)
                encodedBytes.append(false)
                index += 1
            }
        }
        guard let decoded = String(bytes: output, encoding: .utf8) else {
            return (String(decoding: output, as: UTF8.self), nil)
        }
        var flags: [Bool] = []
        flags.reserveCapacity(decoded.count)
        var offset = 0
        for character in decoded {
            let length = String(character).utf8.count
            flags.append(encodedBytes[offset..<(offset + length)].contains(true))
            offset += length
        }
        return (decoded, flags)
    }

    /// The value of an ASCII hex digit byte, or `nil`.
    private static func hexValue(_ byte: UInt8) -> UInt8? {
        switch byte {
        case 0x30...0x39: return byte - 0x30
        case 0x41...0x46: return byte - 0x41 + 10
        case 0x61...0x66: return byte - 0x61 + 10
        default: return nil
        }
    }
}
