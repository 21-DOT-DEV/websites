//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Testing
import Foundation
import DesignSystem

@Suite("CurrentPath matching")
struct CurrentPathTests {

    @Test("Exact paths match regardless of trailing slash", arguments: [
        ("/", "/"),
        ("/blog", "/blog/"),
        ("/blog/", "/blog"),
        ("/packages/p256k/", "/packages/p256k/"),
        ("/packages/p256k", "/packages/p256k/")
    ])
    func exactMatches(href: String, currentPath: String) {
        #expect(CurrentPath.matches(href: href, currentPath: currentPath))
    }

    @Test("Different paths do not match", arguments: [
        ("/blog/post/", "/blog/"),
        ("/blog/", "/packages/"),
        ("/", "/blog/"),
        ("https://docs.21.dev/", "/"),
        ("https://example.com/blog/", "/blog/"),
        ("mailto:hi@21.dev", "/")
    ])
    func nonMatches(href: String, currentPath: String) {
        #expect(!CurrentPath.matches(href: href, currentPath: currentPath))
    }

    @Test("Queries, fragments, and index.html are ignored")
    func normalizedForms() {
        #expect(CurrentPath.matches(href: "/blog/?ref=nav", currentPath: "/blog/"))
        #expect(CurrentPath.matches(href: "/blog/#top", currentPath: "/blog/"))
        #expect(CurrentPath.matches(href: "/blog/index.html", currentPath: "/blog/"))
        #expect(CurrentPath.matches(href: "/blog/", currentPath: "/blog/index.html"))
    }

    @Test("nil currentPath matches nothing")
    func nilCurrentPath() {
        #expect(!CurrentPath.matches(href: "/", currentPath: nil))
        #expect(!CurrentPath.matches(href: "/blog/", currentPath: nil))
    }

    @Test("Root path does not prefix-match every page")
    func rootDoesNotMatchEverywhere() {
        #expect(!CurrentPath.matches(href: "/", currentPath: "/blog/"))
        #expect(!CurrentPath.matches(href: "/blog/", currentPath: "/"))
    }
}
