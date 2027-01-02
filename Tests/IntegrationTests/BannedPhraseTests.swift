//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Testing
import Foundation
import SwiftSoup
@testable import _1_dev
import Slipstream

/// Regression gate for spec 016's claims policy: generated pages must not
/// carry the phrases the spec lists. The two lists quote the spec verbatim —
/// adding a phrase requires a spec edit first; every other claim is the
/// audit's job (spec 016 T029/T021), not this test's.
///
/// Each page is parsed once with SwiftSoup and split into plain-text pieces —
/// visible text, every attribute value (meta descriptions included), and each
/// decoded string inside the page's JSON-LD — so a phrase split by inline
/// markup still matches while attribute and structured-data text stays
/// covered. Script bodies and comments are not text nodes, so they are not
/// scanned; JSON-LD is covered through its decoded strings instead.
@Suite("Banned phrases — all generated 21.dev pages")
struct BannedPhraseTests {

    /// FR-015 phrases, quoted verbatim from spec.md. "seamless" is listed on
    /// its own — not "seamless integration" — so "Seamlessly" is caught too.
    /// Matched as case-insensitive substrings after whitespace collapse.
    private static let fr015Phrases = [
        "actively maintained",
        "extensively tested",
        "comprehensive test coverage",
        "seamless",
        "heavily reviewed",
        "widely used",
    ]

    /// FR-016 endorsement phrase. Matched on whole words so "entrusted by"
    /// passes. Enforced on every page, including P256K — it is never wrapped
    /// in `withKnownIssue`.
    private static let fr016Phrases = ["trusted by"]

    /// The P256K page still carries pre-rewrite claims; spec 016 PR 7
    /// (T016/T021) cleans them and removes the `withKnownIssue` wrapper —
    /// which itself fails once no issue is recorded, forcing the removal.
    private static let p256kPath = "packages/p256k/index.html"

    /// Approved exceptions. Each names exactly one page path and one exact
    /// sentence within it — never a phrase site-wide. An exception removes
    /// its sentence from a piece before matching, so a listed phrase passes
    /// only inside that sentence. FR-015 exceptions need owner approval and
    /// evidence recorded in spec 016 research.md; FR-016 endorsement
    /// exceptions need the project owner's written approval there; a neutral
    /// use (e.g. "not trusted by default") needs only a short reason. An
    /// exception with no reason or matching nothing on its page fails the
    /// suite. Empty today: current violations are fixed by PR 1b or
    /// known-issue'd on the P256K page until PR 7.
    private static let approvedExceptions: [ApprovedException] = []

    /// One approved exception: a single rendered page path and the exact
    /// sentence inside it that may contain a listed phrase.
    private struct ApprovedException {
        /// Rendered route path, e.g. `"index.html"` or `"packages/p256k/index.html"`.
        let path: String
        /// The permitted sentence as visible text.
        let sentence: String
        /// Why the exception holds — see `approvedExceptions` for what each
        /// list requires.
        let reason: String
    }

    /// Renders every route in `SiteRoutes.allPages` and returns
    /// `(path, html)` pairs sorted by path.
    private func renderedPages() throws -> [(path: String, html: String)] {
        let posts = BlogService.loadAllPosts()
        return try SiteRoutes.allPages(posts: posts)
            .sorted { $0.key < $1.key }
            .map { path, view in
                (path: String(describing: path), html: try Slipstream.renderHTML(view))
            }
    }

    @Test("FR-015 vague-claim phrases appear only inside approved exceptions")
    func fr015Claims() throws {
        let pages = try renderedPages()
        for page in pages where page.path != Self.p256kPath {
            assertNoListedPhrases(Self.fr015Phrases, wholeWord: false, list: "FR-015", in: page)
        }

        guard let p256k = pages.first(where: { $0.path == Self.p256kPath }) else {
            Issue.record("\(Self.p256kPath) not rendered")
            return
        }
        withKnownIssue("P256K page claims cleanup is scheduled in spec 016 PR 7") {
            assertNoListedPhrases(Self.fr015Phrases, wholeWord: false, list: "FR-015", in: p256k)
        }
    }

    @Test("FR-016 endorsement phrases appear only inside approved exceptions")
    func fr016Endorsements() throws {
        for page in try renderedPages() {
            assertNoListedPhrases(Self.fr016Phrases, wholeWord: true, list: "FR-016", in: page)
        }
    }

    @Test("approved exceptions carry a reason and still match their page")
    func exceptionsAreLive() throws {
        let pages = try renderedPages()
        for exception in Self.approvedExceptions {
            #expect(!exception.reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    "exception on \(exception.path) has no reason")
            #expect(!normalized(exception.sentence).trimmingCharacters(in: .whitespaces).isEmpty,
                    "exception on \(exception.path) has a blank sentence")
            guard let page = pages.first(where: { $0.path == exception.path }) else {
                Issue.record("exception path \(exception.path) is not a rendered page")
                continue
            }
            let sentence = normalized(exception.sentence)
            #expect(pieces(for: page.html, path: page.path).contains { $0.contains(sentence) },
                    "exception sentence no longer appears on \(exception.path): \"\(exception.sentence)\"")
        }
    }

    // MARK: - Coverage and matcher units

    /// The suite's coverage claim is "every generated page" — a broken
    /// blog-directory resolution would silently shrink that set, so at
    /// least one post route must render.
    @Test("rendered pages include every loaded blog post")
    func blogPostsRender() throws {
        let posts = BlogService.loadAllPosts()
        #expect(!posts.isEmpty,
                "BlogService.loadAllPosts() returned no posts — the blog directory may not resolve")
        let pages = try renderedPages()
        for post in posts {
            #expect(pages.contains { $0.path == "blog/\(post.metadata.slug)/index.html" },
                    "missing route for blog post \(post.metadata.slug)")
        }
    }

    /// Each extraction channel gets a distinct phrase so losing one —
    /// e.g. the JSON-LD selector — fails here even though real pages
    /// still trip the known-issue counts.
    @Test("page pieces cover visible text, attributes, and JSON-LD strings")
    func piecesCoverEverySurface() {
        let html = """
        <html><head>
        <title>synthetic</title>
        <meta name="description" content="heavily reviewed description">
        <script type="application/ld+json">
        {"@type":"FAQPage","mainEntity":[{"name":"Q","acceptedAnswer":{"text":"seamless integration answer"}}]}
        </script>
        </head><body>
        <p>widely <strong>used</strong> across platforms</p>
        <a href="/x" title="comprehensive test coverage link">link</a>
        </body></html>
        """
        let pieces = pieces(for: html, path: "synthetic.html")
        #expect(pieces.contains { $0.contains("widely used") },
                "visible text piece missing — phrase split by inline markup must still match")
        #expect(pieces.contains { $0.contains("heavily reviewed") },
                "attribute piece missing — meta description is not covered")
        #expect(pieces.contains { $0.contains("comprehensive test coverage") },
                "attribute piece missing — element attributes are not covered")
        #expect(pieces.contains { $0.contains("seamless integration") },
                "JSON-LD string piece missing — structured data is not covered")
    }

    /// FR-016's whole-word rule and FR-015's case folding are exercised
    /// on synthetic inputs: no rendered page currently contains "trusted
    /// by" inside a larger word or a capitalized banned phrase outside
    /// the P256K known issues, so the page scan alone cannot catch a
    /// regression in either.
    @Test("matcher units: whole-word boundaries, normalization, exception scrubbing")
    func matcherUnits() {
        let embedded = normalized("entrusted by the community")
        let embeddedRange = embedded.range(of: "trusted by")!
        #expect(!isWholeWordMatch(embeddedRange, in: embedded),
                "\"trusted by\" inside \"entrusted by\" must not count as a whole-word match")

        let standalone = normalized("trusted by developers")
        let standaloneRange = standalone.range(of: "trusted by")!
        #expect(isWholeWordMatch(standaloneRange, in: standalone))

        #expect(normalized("Seamlessly\n\tINTEGRATE   now") == "seamlessly integrate now",
                "normalization must collapse whitespace and case-fold")

        let exception = ApprovedException(path: "x.html", sentence: "Widely Used Tools", reason: "unit test")
        let scrubbed = removingApproved([exception], from: normalized("prefix Widely   Used Tools suffix"))
        #expect(!scrubbed.contains("widely used tools"))
        #expect(scrubbed.contains("\u{FFFC}"),
                "exception sentence must be replaced by U+FFFC so neighbors cannot merge into a phrase")
    }

    // MARK: - Page surfaces

    /// The plain-text pieces of one rendered page: visible text, every
    /// attribute value, and each decoded string in the page's JSON-LD.
    /// Whitespace is collapsed and case folded so matching is uniform;
    /// entities are already decoded by SwiftSoup and `JSONSerialization`.
    private func pieces(for html: String, path: String) -> [String] {
        guard let document = try? SwiftSoup.parse(html) else {
            Issue.record("\(path): SwiftSoup failed to parse the rendered HTML")
            return []
        }

        var pieces: [String] = []

        let jsonScripts: [Element]
        do {
            jsonScripts = try document.select("script[type=\"application/ld+json\"]").array()
        } catch {
            Issue.record("\(path): JSON-LD script selection failed: \(error.localizedDescription)")
            jsonScripts = []
        }
        for script in jsonScripts {
            do {
                let json = try JSONSerialization.jsonObject(with: Data(script.data().utf8))
                pieces += strings(in: json)
            } catch {
                Issue.record("\(path): JSON-LD block failed to parse: \(error.localizedDescription)")
            }
        }

        do {
            pieces.append(try document.text())
        } catch {
            Issue.record("\(path): visible-text extraction failed: \(error.localizedDescription)")
        }

        let elements: [Element]
        do {
            elements = try document.getAllElements().array()
        } catch {
            Issue.record("\(path): element enumeration failed: \(error.localizedDescription)")
            elements = []
        }
        for element in elements {
            for attribute in element.getAttributes()?.asList() ?? [] {
                pieces.append(attribute.getValue())
            }
        }

        return pieces
            .map(normalized)
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    /// Every string value inside a decoded JSON object, recursively —
    /// covers `@graph` arrays and nested answer objects.
    private func strings(in json: Any) -> [String] {
        switch json {
        case let text as String:
            [text]
        case let list as [Any]:
            list.flatMap(strings)
        case let object as [String: Any]:
            object.values.flatMap(strings)
        default:
            []
        }
    }

    // MARK: - Matching

    /// Fails once per listed phrase that occurs in `page` outside an approved
    /// exception. `wholeWord` additionally requires non-word characters on
    /// both sides of the match.
    private func assertNoListedPhrases(_ phrases: [String], wholeWord: Bool, list: String, in page: (path: String, html: String)) {
        let exceptions = Self.approvedExceptions.filter { $0.path == page.path }
        let pagePieces = pieces(for: page.html, path: page.path)
        for phrase in phrases {
            let needle = normalized(phrase)
            guard !needle.isEmpty else { continue }
            var unexcused = 0
            for piece in pagePieces {
                let scrubbed = removingApproved(exceptions, from: piece)
                var cursor = scrubbed.startIndex
                while let range = scrubbed.range(of: needle, range: cursor..<scrubbed.endIndex) {
                    cursor = range.upperBound
                    if wholeWord && !isWholeWordMatch(range, in: scrubbed) { continue }
                    unexcused += 1
                }
            }
            #expect(unexcused == 0,
                    "\(page.path): \(list) phrase \"\(phrase)\" appears \(unexcused) time(s) outside approved exceptions")
        }
    }

    /// Whole-word check: the characters bordering the match must not be
    /// letters, numbers, or underscores — so "trusted by" does not match
    /// inside "entrusted by".
    private func isWholeWordMatch(_ range: Range<String.Index>, in text: String) -> Bool {
        func isWord(_ ch: Character) -> Bool { ch.isLetter || ch.isNumber || ch == "_" }
        let before = range.lowerBound > text.startIndex
            ? text[text.index(before: range.lowerBound)] : " "
        let after = range.upperBound < text.endIndex ? text[range.upperBound] : " "
        return !isWord(before) && !isWord(after)
    }

    /// Removes every approved exception sentence from `text`, replacing each
    /// with U+FFFC so surrounding words cannot merge into a new phrase.
    private func removingApproved(_ exceptions: [ApprovedException], from text: String) -> String {
        exceptions.reduce(text) { text, exception in
            text.replacingOccurrences(of: normalized(exception.sentence), with: "\u{FFFC}")
        }
    }

    /// Collapses every whitespace run to one space and lowercases — the
    /// shared normal form for pieces, phrases, and exception sentences.
    /// Collapsing means a phrase split across a line break cannot hide.
    private func normalized(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .lowercased()
    }
}
