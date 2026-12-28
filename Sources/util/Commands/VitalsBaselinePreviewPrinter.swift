//
//  VitalsBaselinePreviewPrinter.swift
//  util
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import UtilLib

/// Terminal-only page-list preview for `util vitals baseline --write-pending`.
///
/// The preview deliberately revalidates each local sitemap rather than using
/// the scope's root-only fallback: a preview that silently showed the fallback
/// root would look like knowledge of pages the command has not actually found.
enum VitalsBaselinePreviewPrinter {
    static func print(
        scope: BaselineScope,
        readSitemap: (SiteName) -> String?,
        writeStderr: (String) -> Void
    ) {
        if case .explicit = scope.source {
            writeStderr("Page preview: \(scope.pages.count) \(pluralized(scope.pages.count, one: "page", many: "pages")), \(scope.pages.count) Observatory \(pluralized(scope.pages.count, one: "test", many: "tests"))")
            for page in scope.pages {
                writeStderr("  \(page)")
            }
            return
        }

        guard case .discovery(let sites, let maxPages) = scope.source else { return }
        var knownPages: [(SiteName, [String])] = []
        var unavailableSites: [SiteName] = []
        for selected in sites {
            if let xml = readSitemap(selected),
               let previewScope = try? BaselineScope.discovery(
                   sites: [selected],
                   maxPages: maxPages,
                   sitemapXML: [selected: xml],
                   requireUsableSitemaps: true
               ) {
                knownPages.append((selected, previewScope.pages))
            } else {
                unavailableSites.append(selected)
            }
        }

        let knownCount = knownPages.reduce(0) { $0 + $1.1.count }
        if unavailableSites.isEmpty {
            writeStderr("Page preview: \(knownCount) \(pluralized(knownCount, one: "page", many: "pages")), \(knownCount) Observatory \(pluralized(knownCount, one: "test", many: "tests"))")
        } else {
            writeStderr("Page preview: \(knownCount) \(pluralized(knownCount, one: "page", many: "pages")) found locally, \(knownCount) Observatory \(pluralized(knownCount, one: "test", many: "tests")) for known pages; total Observatory test count unavailable")
        }
        for (selected, pages) in knownPages {
            writeStderr("\(selected.rawValue):")
            for page in pages {
                writeStderr("  \(page)")
            }
        }
        for selected in unavailableSites {
            writeStderr("\(selected.rawValue): page list unavailable: generate the site first")
        }
    }

    private static func pluralized(_ count: Int, one: String, many: String) -> String {
        count == 1 ? one : many
    }
}
