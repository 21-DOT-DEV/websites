//
//  AssetNaming.swift
//  Utilities
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import CryptoKit
import Foundation

/// Content-hash naming for files under a generated site's `assets/` directory.
///
/// A **fingerprinted filename** is a basename of the form
/// `<name>-<8 lowercase hex characters>.<ext>` — or `<name>-<8 lowercase hex
/// characters>` when the file has no extension — whose embedded hash equals
/// the SHA-256 of the file's own contents (spec 017 FR-001). Files already in
/// that form are left in place; everything else is renamed into it.
public enum AssetNaming {

    /// Number of lowercase hex characters kept from the SHA-256 digest.
    public static let hashLength = 8

    /// SHA-256 of `data`, truncated to the first ``hashLength`` lowercase hex characters.
    /// - Parameter data: Raw file contents.
    /// - Returns: Eight lowercase hexadecimal characters.
    public static func contentHash(of data: Data) -> String {
        SHA256.hash(data: data)
            .prefix(hashLength / 2)
            .map { String(format: "%02x", $0) }
            .joined()
    }

    /// The fingerprinted form of `basename` carrying `hash`.
    ///
    /// The hash is inserted before the final extension: `copy.js` becomes
    /// `copy-<hash>.js`, `a.min.js` becomes `a.min-<hash>.js`, and an
    /// extensionless file takes a bare `-<hash>` suffix (`LICENSE` becomes
    /// `LICENSE-<hash>`).
    /// - Parameters:
    ///   - basename: File name without any directory component.
    ///   - hash: The content hash to embed (``contentHash(of:)``).
    /// - Returns: The fingerprinted basename.
    public static func fingerprintedName(for basename: String, hash: String) -> String {
        guard let dot = basename.lastIndex(of: "."), dot != basename.startIndex else {
            return basename + "-" + hash
        }
        return String(basename[..<dot]) + "-" + hash + String(basename[dot...])
    }

    /// The `-<8 lowercase hex>` segment embedded in a fingerprinted-form
    /// basename, or `nil` when the basename is not in that form.
    ///
    /// The name portion must be non-empty and may itself contain hyphens and
    /// hex-looking text — only the *last* `-<8 hex>` segment before the final
    /// extension counts, so `copy-deadbeef-12345678.js` embeds `12345678`.
    /// - Parameter basename: File name without any directory component.
    /// - Returns: The eight embedded hex characters, or `nil`.
    public static func embeddedHash(in basename: String) -> String? {
        var stem = basename
        if let dot = basename.lastIndex(of: "."), dot != basename.startIndex {
            stem = String(basename[..<dot])
        }
        // <name> + "-" + 8 hex → at least 10 characters, name non-empty.
        guard stem.count >= hashLength + 2 else { return nil }
        let tail = stem.suffix(hashLength + 1)
        guard tail.first == "-" else { return nil }
        let hashPart = tail.dropFirst()
        guard hashPart.count == hashLength, hashPart.allSatisfy(isLowerHexDigit) else { return nil }
        return String(hashPart)
    }

    /// Whether `basename` is in fingerprinted form *and* its embedded hash
    /// equals `contentHash` — the predicate idempotence rests on (FR-004).
    /// - Parameters:
    ///   - basename: File name without any directory component.
    ///   - contentHash: The file's own ``contentHash(of:)``.
    /// - Returns: `true` when the file must be left in place.
    public static func isFingerprintedForm(basename: String, contentHash: String) -> Bool {
        guard let embedded = embeddedHash(in: basename) else { return false }
        return embedded == contentHash
    }

    /// `basename` minus its `-<8 hex>` segment — the form a stale hashed copy
    /// of a plain file takes (`copy-<hash>.js` → `copy.js`,
    /// `LICENSE-<hash>` → `LICENSE`).
    ///
    /// Returns `nil` when `basename` is not in fingerprinted *shape* — the
    /// embedded-hash-vs-contents check is the caller's job (FR-005 requires
    /// the hash to match the file's own contents before deletion).
    /// - Parameter basename: File name without any directory component.
    /// - Returns: The de-hashed basename, or `nil`.
    public static func dehashedBasename(_ basename: String) -> String? {
        guard embeddedHash(in: basename) != nil else { return nil }
        if let dot = basename.lastIndex(of: "."), dot != basename.startIndex {
            return String(basename[..<dot].dropLast(hashLength + 1)) + String(basename[dot...])
        }
        return String(basename.dropLast(hashLength + 1))
    }

    /// Whether a basename is a dotfile — never served, never hashed (FR-001).
    /// - Parameter basename: File name without any directory component.
    /// - Returns: `true` when the name starts with `.`.
    public static func isDotfile(_ basename: String) -> Bool {
        basename.hasPrefix(".")
    }

    /// ASCII lowercase hex digit (`0-9`, `a-f`).
    private static func isLowerHexDigit(_ character: Character) -> Bool {
        (character >= "0" && character <= "9") || (character >= "a" && character <= "f")
    }
}
