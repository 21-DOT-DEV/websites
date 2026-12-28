//
//  BaselineScope.swift
//  UtilLib
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// A page-selection error detected before credentials or network use.
public enum BaselineScopeError: Error, Equatable, CustomStringConvertible, Sendable {
    /// `--max-pages` must select at least the promoted origin root.
    case invalidMaxPages(Int)
    /// `--url` was supplied without a usable replacement list.
    case emptyExplicitURLList
    /// One explicit URL is malformed or forbidden by the contract.
    case invalidExplicitURL(String, reason: String)
    /// One explicit URL duplicates an earlier entry semantically.
    case duplicateExplicitURL(String)
    /// A sitemap needed for discovery is absent, unreadable, entry-less,
    /// or contains URLs outside the site it describes.
    case unusableSitemap(SiteName, reason: String)

    public var description: String {
        switch self {
        case .invalidMaxPages(let count):
            "--max-pages must be at least 1 (got \(count))"
        case .emptyExplicitURLList:
            "--url requires at least one page URL"
        case .invalidExplicitURL(let url, let reason):
            "invalid --url '\(VitalsURLValidation.redactingUserinfo(in: url))': \(reason)"
        case .duplicateExplicitURL(let url):
            "duplicate --url '\(VitalsURLValidation.redactingUserinfo(in: url))'"
        case .unusableSitemap(let site, let reason):
            "unusable sitemap for \(site.rawValue): \(reason)"
        }
    }
}

/// The validated page and origin scope for one baseline run.
///
/// The artifact's scope is global, not per-site: explicit `--url` input keeps
/// its input order across origins, while discovery concatenates the selected
/// sites in `SiteName` order with each site's root promoted before its
/// sitemap entries. This type performs no file I/O. The caller supplies
/// sitemap text it chose to read, so `--write-pending` can use the same
/// pure validation for its terminal-only preview without saving pages.
public struct BaselineScope: Equatable, Sendable {
    /// How the scope was selected.
    public enum Source: Equatable, Sendable {
        /// An exact `--url` replacement list.
        case explicit
        /// Origin roots plus generated sitemap entries.
        case discovery(sites: [SiteName], maxPages: Int)
    }

    /// The default per-site page cap used by the authoritative baseline.
    public static let defaultMaxPagesPerSite = 10

    /// The selection mode that produced this scope.
    public let source: Source
    /// Covered origins in first-use order. Explicit input infers these from
    /// its URLs; discovery uses the selected sites in selection order.
    public let origins: [String]
    /// Pages to measure in global artifact order.
    public let pages: [String]
    /// Whether the user narrowed the authoritative two-site/default-cap run.
    public let isNarrowed: Bool
    /// Non-secret operator notices, currently root-only sitemap fallbacks.
    public let notices: [String]

    /// Creates a validated scope value. Use the static resolvers so
    /// invariants are checked consistently.
    private init(
        source: Source,
        origins: [String],
        pages: [String],
        isNarrowed: Bool,
        notices: [String] = []
    ) {
        self.source = source
        self.origins = origins
        self.pages = pages
        self.isNarrowed = isNarrowed
        self.notices = notices
    }

    /// Resolve an exact `--url` replacement list. Input order is preserved,
    /// origins are inferred from first use, no roots are added, and query
    /// strings remain meaningful. Exact duplicates are rejected together
    /// with equivalent authority spellings and the root with/without-slash
    /// pair; non-root trailing slashes remain distinct page spellings.
    public static func explicit(urls: [String]) throws -> BaselineScope {
        guard !urls.isEmpty else { throw BaselineScopeError.emptyExplicitURLList }

        var seenPages = Set<String>()
        var origins: [String] = []
        var seenOrigins = Set<String>()
        for url in urls {
            if URLComponents(string: url)?.fragment != nil {
                throw BaselineScopeError.invalidExplicitURL(
                    url,
                    reason: "fragments are client-local and cannot be measured"
                )
            }
            guard VitalsURLValidation.isValidHTTPURL(url) else {
                throw BaselineScopeError.invalidExplicitURL(
                    url,
                    reason: "must be an absolute HTTP(S) URL without userinfo"
                )
            }
            guard let originKey = VitalsURLValidation.canonicalHTTPPageOriginKey(url),
                  let site = SiteName.allCases.first(where: {
                      VitalsURLValidation.canonicalHTTPOriginKey($0.baseURL) == originKey
                  }) else {
                throw BaselineScopeError.invalidExplicitURL(
                    url,
                    reason: "must belong to https://21.dev or https://docs.21.dev"
                )
            }
            guard let pageKey = VitalsURLValidation.canonicalHTTPPageKey(url) else {
                throw BaselineScopeError.invalidExplicitURL(url, reason: "could not derive a stable page identity")
            }
            guard seenPages.insert(pageKey).inserted else {
                throw BaselineScopeError.duplicateExplicitURL(url)
            }
            if seenOrigins.insert(originKey).inserted {
                origins.append(site.baseURL)
            }
        }

        return BaselineScope(
            source: .explicit,
            origins: origins,
            pages: urls,
            isNarrowed: true
        )
    }

    /// Resolve origin-root-plus-sitemap discovery for the selected sites.
    ///
    /// `requireUsableSitemaps` is the authoritative-output rule: a missing,
    /// unreadable, entry-less, or internally invalid sitemap is a preflight
    /// error. For any other destination the same condition falls back to the
    /// site's root alone and records a notice — strictness follows where the
    /// artifact lands, not how the output option was spelled — because a
    /// narrowed artifact is an experiment and the narrowing is never silent.
    public static func discovery(
        sites: [SiteName],
        maxPages: Int,
        sitemapXML: [SiteName: String],
        requireUsableSitemaps: Bool
    ) throws -> BaselineScope {
        guard maxPages >= 1 else { throw BaselineScopeError.invalidMaxPages(maxPages) }
        let requestedSites = sites.isEmpty ? Array(SiteName.allCases) : sites
        let selectedSites = SiteName.allCases.filter { requestedSites.contains($0) }
        var pages: [String] = []
        var notices: [String] = []

        for site in selectedSites {
            let validation = validateSitemap(sitemapXML[site], for: site)
            switch validation {
            case .usable(let xml):
                pages.append(contentsOf: SitemapPageSet.pageSet(
                    sitemapXML: xml,
                    fallbackOrigin: site.baseURL,
                    maxPages: maxPages
                ))
            case .unusable(let reason):
                if requireUsableSitemaps {
                    throw BaselineScopeError.unusableSitemap(site, reason: reason)
                }
                pages.append(site.baseURL)
                notices.append(
                    "sitemap for \(site.rawValue) is \(reason); measuring the origin root alone"
                )
            }
        }

        let narrowed = selectedSites != Array(SiteName.allCases)
            || maxPages != defaultMaxPagesPerSite
        return BaselineScope(
            source: .discovery(sites: selectedSites, maxPages: maxPages),
            origins: selectedSites.map(\.baseURL),
            pages: pages,
            isNarrowed: narrowed,
            notices: notices
        )
    }

    private enum SitemapValidation: Equatable {
        case usable(String)
        case unusable(String)
    }

    private static func validateSitemap(_ xml: String?, for site: SiteName) -> SitemapValidation {
        guard let xml else { return .unusable("missing or unreadable") }
        let entries = SitemapPageSet.extractURLs(from: xml)
        guard !entries.isEmpty else { return .unusable("entry-less") }
        let siteOriginKey = VitalsURLValidation.canonicalHTTPOriginKey(site.baseURL)
        for entry in entries {
            guard VitalsURLValidation.isValidHTTPURL(entry),
                  URLComponents(string: entry)?.fragment == nil,
                  let entryOrigin = VitalsURLValidation.canonicalHTTPPageOriginKey(entry),
                  entryOrigin == siteOriginKey else {
                return .unusable(
                    "contains the invalid or out-of-site URL '\(VitalsURLValidation.redactingUserinfo(in: entry))'"
                )
            }
        }
        return .usable(xml)
    }
}
