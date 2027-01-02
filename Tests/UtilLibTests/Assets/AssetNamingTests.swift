//
//  AssetNamingTests.swift
//  UtilitiesTests
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Testing
import UtilLib

@Suite("AssetNaming Tests")
struct AssetNamingTests {

    @Test("contentHash is eight lowercase hex characters")
    func hashFormat() {
        let hash = AssetNaming.contentHash(of: Data("copy".utf8))
        #expect(hash.count == 8)
        #expect(hash.allSatisfy { $0.isHexDigit && !$0.isUppercase })
    }

    @Test("contentHash is deterministic and content-sensitive")
    func hashDeterministic() {
        #expect(AssetNaming.contentHash(of: Data("a".utf8))
            == AssetNaming.contentHash(of: Data("a".utf8)))
        #expect(AssetNaming.contentHash(of: Data("a".utf8))
            != AssetNaming.contentHash(of: Data("b".utf8)))
    }

    @Test("fingerprintedName inserts the hash before the final extension")
    func insertsBeforeExtension() {
        #expect(AssetNaming.fingerprintedName(for: "copy.js", hash: "d5698bd7")
            == "copy-d5698bd7.js")
        #expect(AssetNaming.fingerprintedName(for: "a.min.js", hash: "0123abcd")
            == "a.min-0123abcd.js")
    }

    @Test("fingerprintedName handles extensionless and dot-leading names")
    func edgeNames() {
        #expect(AssetNaming.fingerprintedName(for: "LICENSE", hash: "d5698bd7")
            == "LICENSE-d5698bd7")
        // A leading dot is not an extension separator.
        #expect(AssetNaming.fingerprintedName(for: ".well-known", hash: "d5698bd7")
            == ".well-known-d5698bd7")
    }

    @Test("embeddedHash extracts the last -<8 hex> segment before the extension")
    func embeddedHashExtraction() {
        #expect(AssetNaming.embeddedHash(in: "copy-d5698bd7.js") == "d5698bd7")
        #expect(AssetNaming.embeddedHash(in: "copy-deadbeef-12345678.js") == "12345678")
        #expect(AssetNaming.embeddedHash(in: "LICENSE-d5698bd7") == "d5698bd7")
    }

    @Test("embeddedHash rejects non-fingerprinted shapes")
    func embeddedHashRejects() {
        #expect(AssetNaming.embeddedHash(in: "copy.js") == nil)
        #expect(AssetNaming.embeddedHash(in: "copy-d5698bd.js") == nil)      // 7 hex
        #expect(AssetNaming.embeddedHash(in: "copy-d5698bd70.js") == nil)    // 9 hex
        #expect(AssetNaming.embeddedHash(in: "copy-D5698BD7.js") == nil)     // uppercase
        #expect(AssetNaming.embeddedHash(in: "copy-d5698bdg.js") == nil)     // non-hex
        #expect(AssetNaming.embeddedHash(in: "-d5698bd7.js") == nil)         // empty name
        #expect(AssetNaming.embeddedHash(in: "d5698bd7.js") == nil)          // no hyphen
    }

    @Test("isFingerprintedForm requires the embedded hash to match contents")
    func formRequiresContentMatch() {
        let data = Data("payload".utf8)
        let hash = AssetNaming.contentHash(of: data)
        let good = AssetNaming.fingerprintedName(for: "copy.js", hash: hash)
        #expect(AssetNaming.isFingerprintedForm(basename: good, contentHash: hash))
        #expect(!AssetNaming.isFingerprintedForm(
            basename: AssetNaming.fingerprintedName(for: "copy.js", hash: "00000000"),
            contentHash: hash
        ))
        #expect(!AssetNaming.isFingerprintedForm(basename: "copy.js", contentHash: hash))
    }

    @Test("dehashedBasename strips the hash segment")
    func dehash() {
        #expect(AssetNaming.dehashedBasename("copy-d5698bd7.js") == "copy.js")
        #expect(AssetNaming.dehashedBasename("a.min-0123abcd.js") == "a.min.js")
        #expect(AssetNaming.dehashedBasename("LICENSE-d5698bd7") == "LICENSE")
        #expect(AssetNaming.dehashedBasename("copy.js") == nil)
        // Fingerprinted *shape* is enough — contents are the caller's check.
        #expect(AssetNaming.dehashedBasename("copy-00000000.js") == "copy.js")
    }

    @Test("isDotfile detects leading-dot basenames only")
    func dotfiles() {
        #expect(AssetNaming.isDotfile(".DS_Store"))
        #expect(AssetNaming.isDotfile(".foo.js"))
        #expect(!AssetNaming.isDotfile("copy.js"))
        #expect(!AssetNaming.isDotfile("foo.bar.js"))
    }
}
