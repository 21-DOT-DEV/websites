//
//  BaselineScopeTests.swift
//  UtilLibTests
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Testing
import UtilLib

/// `BaselineScope` — the preflight boundary where malformed URLs, accidental
/// narrowing, duplicate pages, and unusable discovery input are rejected
/// before credentials or network quota can be consumed.
@Suite("Vitals — BaselineScope")
struct VitalsBaselineScopeTests {

    @Test("explicit URLs preserve global input order and infer origins by first use")
    func explicitScopePreservesInputAndInfersOrigins() throws {
        let urls = [
            "https://docs.21.dev/documentation/utilities/",
            "https://21.dev/",
            "https://docs.21.dev/documentation/designsystem/",
        ]

        let scope = try BaselineScope.explicit(urls: urls)
        #expect(scope.pages == urls)
        #expect(scope.origins == ["https://docs.21.dev", "https://21.dev"])
        #expect(scope.source == .explicit)
        #expect(scope.isNarrowed)
    }

    @Test("explicit URLs do not add roots and query strings remain meaningful")
    func explicitQueriesRemainMeaningful() throws {
        let urls = [
            "https://21.dev/search?q=a",
            "https://21.dev/search?q=b",
        ]

        let scope = try BaselineScope.explicit(urls: urls)
        #expect(scope.pages == urls)
        #expect(scope.origins == ["https://21.dev"])
    }

    @Test("explicit URLs reject malformed, credential-bearing, fragment, and out-of-zone input")
    func explicitRejectsInvalidURLs() {
        let cases = [
            "not-a-url",
            "https://user@21.dev/",
            "https://21.dev/#fragment",
            "https://example.com/",
        ]
        for url in cases {
            #expect(throws: BaselineScopeError.self, "\(url) must not enter measurement scope") {
                _ = try BaselineScope.explicit(urls: [url])
            }
        }
    }

    @Test("explicit duplicate detection covers exact, root-slash, case, and default-port spellings")
    func explicitRejectsDuplicates() {
        let duplicatePairs = [
            ("https://21.dev/", "https://21.dev/"),
            ("https://21.dev", "https://21.dev/"),
            ("https://21.dev/page", "https://21.dev:443/page"),
            ("https://21.dev/page", "HTTPS://21.DEV/page"),
            // The root pair collapses independently of the query: both
            // spellings send the same request target.
            ("https://21.dev?x=1", "https://21.dev/?x=1"),
            // A trailing empty `?` carries no query, so it cannot
            // distinguish a page from its query-free spelling.
            ("https://21.dev", "https://21.dev?"),
            ("https://21.dev/path", "https://21.dev/path?"),
        ]
        for (first, second) in duplicatePairs {
            #expect(throws: BaselineScopeError.self, "\(first) plus \(second) must not duplicate a target") {
                _ = try BaselineScope.explicit(urls: [first, second])
            }
        }
    }

    @Test("non-root trailing slashes and query-only roots remain distinct explicit pages")
    func explicitDistinctSpellingsRemainDistinct() throws {
        let scope = try BaselineScope.explicit(urls: [
            "https://21.dev/page",
            "https://21.dev/page/",
            "https://21.dev/?x=1",
        ])
        #expect(scope.pages.count == 3)
    }

    @Test("discovery promotes each root, follows sitemap order, deduplicates the root pair, and caps per site")
    func discoveryOrdersRootsThenSitemapEntries() throws {
        let devXML = sitemap([
            "https://21.dev/",
            "https://21.dev:443/",
            "https://21.dev/a",
            "https://21.dev/b",
        ])
        let docsXML = sitemap([
            "https://docs.21.dev/documentation/a",
            "https://docs.21.dev/documentation/b",
        ])

        let scope = try BaselineScope.discovery(
            sites: [.dev21, .docs21dev],
            maxPages: 2,
            sitemapXML: [.dev21: devXML, .docs21dev: docsXML],
            requireUsableSitemaps: true
        )

        #expect(scope.pages == [
            "https://21.dev",
            "https://21.dev/a",
            "https://docs.21.dev",
            "https://docs.21.dev/documentation/a",
        ])
        #expect(scope.origins == ["https://21.dev", "https://docs.21.dev"])
        #expect(scope.isNarrowed)
    }

    @Test("the full two-site default-cap discovery scope is not marked narrowed")
    func fullDiscoveryIsNotNarrowed() throws {
        let xml = sitemap(["https://21.dev/a"])
        let docsXML = sitemap(["https://docs.21.dev/documentation/a"])
        let scope = try BaselineScope.discovery(
            sites: [],
            maxPages: BaselineScope.defaultMaxPagesPerSite,
            sitemapXML: [.dev21: xml, .docs21dev: docsXML],
            requireUsableSitemaps: true
        )

        #expect(scope.source == .discovery(
            sites: [.dev21, .docs21dev],
            maxPages: BaselineScope.defaultMaxPagesPerSite
        ))
        #expect(!scope.isNarrowed)
    }

    @Test("a single-site discovery scope is narrowed even at the default cap")
    func singleSiteDiscoveryIsNarrowed() throws {
        let scope = try BaselineScope.discovery(
            sites: [.dev21],
            maxPages: BaselineScope.defaultMaxPagesPerSite,
            sitemapXML: [.dev21: sitemap(["https://21.dev/a"])],
            requireUsableSitemaps: true
        )
        #expect(scope.isNarrowed)
    }

    @Test("strict discovery rejects missing, entry-less, invalid, and out-of-site sitemaps")
    func strictDiscoveryRejectsUnusableSitemaps() {
        let cases: [[SiteName: String]] = [
            [:],
            [.dev21: sitemap([])],
            [.dev21: sitemap(["not-a-url"])],
            [.dev21: sitemap(["https://docs.21.dev/documentation/a"])],
        ]
        for xml in cases {
            #expect(throws: BaselineScopeError.self) {
                _ = try BaselineScope.discovery(
                    sites: [.dev21],
                    maxPages: 10,
                    sitemapXML: xml,
                    requireUsableSitemaps: true
                )
            }
        }
    }

    @Test("non-strict discovery falls back to the root alone and records the narrowing notice")
    func nonStrictDiscoveryFallsBackToRootWithNotice() throws {
        let scope = try BaselineScope.discovery(
            sites: [.dev21],
            maxPages: 10,
            sitemapXML: [.dev21: sitemap([])],
            requireUsableSitemaps: false
        )

        #expect(scope.pages == ["https://21.dev"])
        #expect(scope.notices.count == 1)
        #expect(scope.notices[0].contains("origin root alone"))
    }

    @Test("max-pages below one is a scope configuration error before file or network work")
    func invalidMaxPagesRejected() {
        #expect(throws: BaselineScopeError.invalidMaxPages(0)) {
            _ = try BaselineScope.discovery(
                sites: [.dev21],
                maxPages: 0,
                sitemapXML: [.dev21: sitemap(["https://21.dev/a"])],
                requireUsableSitemaps: true
            )
        }
    }

    private func sitemap(_ urls: [String]) -> String {
        let entries = urls.map { "  <url><loc>\($0)</loc></url>" }.joined(separator: "\n")
        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
        \(entries)
        </urlset>
        """
    }
}
