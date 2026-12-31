//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Testing
import Foundation
@testable import _1_dev
import DesignSystem
import Slipstream
import TestUtils

/// Black-box checks for spec 011 across every generated 21.dev page:
/// copy controls and the deferred copy script must appear together —
/// controls without the script are dead buttons, the script without
/// controls is wasted bytes (FR-008).
@Suite("Code copy — all generated 21.dev pages")
struct CodeCopyTests {

    private let copyScriptPath = "/assets/copy.js"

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

    private func count(_ needle: String, in html: String) -> Int {
        html.components(separatedBy: needle).count - 1
    }

    // MARK: - FR-008: controls ⟺ script, both directions

    @Test("Every page loads copy.js exactly when it renders copy controls")
    func controlsImplyScript() throws {
        for (path, html) in try renderedPages() {
            let buttons = count("data-copy-button", in: html)
            let scriptRefs = count("src=\"\(copyScriptPath)\"", in: html)
            if buttons > 0 {
                #expect(scriptRefs == 1,
                        "\(path): \(buttons) copy control(s) but \(scriptRefs) script reference(s)")
            } else {
                #expect(scriptRefs == 0,
                        "\(path): copy script referenced with no copy controls")
            }
        }
    }

    @Test("The copy script reference is deferred and same-origin")
    func scriptIsDeferred() throws {
        for (path, html) in try renderedPages() {
            guard html.contains("data-copy-button") else { continue }
            #expect(html.contains("<script src=\"\(copyScriptPath)\" defer>"),
                    "\(path): copy.js must be a deferred same-origin script")
        }
    }

    // MARK: - P256K page shape

    @Test("P256K renders five panels: two scroll regions, three wrapping commands")
    func p256kPanelShape() throws {
        let pages = try renderedPages()
        guard let p256k = pages.first(where: { $0.path == "packages/p256k/index.html" })?.html else {
            Issue.record("packages/p256k/index.html not rendered")
            return
        }

        // 2 hero code tabs + 3 install options.
        #expect(count("data-code-block", in: p256k) == 5)
        #expect(count("data-copy-button", in: p256k) == 5)
        #expect(count("role=\"status\"", in: p256k) == 5)

        // Only the two .sample panels are keyboard-scroll regions.
        #expect(count("role=\"region\"", in: p256k) == 2)
        #expect(count("tabindex=\"0\"", in: p256k) == 2)
        #expect(count("whitespace-pre-wrap", in: p256k) == 3)
        #expect(count("overflow-wrap:anywhere", in: p256k) == 3)
    }

    @Test("Every pre>code block on P256K contains no p, br, or div")
    func preCodeValidity() throws {
        let pages = try renderedPages()
        guard let p256k = pages.first(where: { $0.path == "packages/p256k/index.html" })?.html else {
            Issue.record("packages/p256k/index.html not rendered")
            return
        }

        // Scan each <pre>…</pre> span for flow content (FR-006).
        var searchStart = p256k.startIndex
        var blocks = 0
        while let open = p256k.range(of: "<pre", range: searchStart..<p256k.endIndex),
              let gt = p256k.range(of: ">", range: open.upperBound..<p256k.endIndex),
              let close = p256k.range(of: "</pre>", range: gt.upperBound..<p256k.endIndex) {
            let inner = String(p256k[gt.upperBound..<close.lowerBound])
            #expect(!inner.contains("<p"), "<p> inside <pre>")
            #expect(!inner.contains("<br"), "<br> inside <pre>")
            #expect(!inner.contains("<div"), "<div> inside <pre>")
            blocks += 1
            searchStart = close.upperBound
        }
        #expect(blocks == 5, "expected 5 <pre> blocks, scanned \(blocks)")
    }

    @Test("Every copy control stays hidden with no inline handlers on every page")
    func controlsHiddenEverywhere() throws {
        for (path, html) in try renderedPages() {
            let buttons = count("data-copy-button", in: html)
            guard buttons > 0 else { continue }
            // One class-free hidden wrapper per panel, and every button
            // itself carries `hidden` — a single hidden panel must not
            // satisfy the check for its siblings.
            #expect(count("<div hidden>", in: html) == buttons,
                    "\(path): expected \(buttons) hidden strip wrapper(s), found \(count("<div hidden>", in: html))")
            #expect(count("hidden data-copy-button", in: html) == buttons,
                    "\(path): expected all \(buttons) copy button(s) hidden")
            #expect(!html.contains("onclick"),
                    "\(path): inline event handler found — production CSP forbids it")
        }
    }

    // MARK: - copy.js source checks (SC-004)

    @Test("copy.js exists, stays under 2KB, and meets its contract")
    func copyScriptSource() throws {
        // Tests run with the package root as working directory.
        let url = URL(fileURLWithPath: "Resources/21-dev/assets/copy.js")
        let source = try String(contentsOf: url, encoding: .utf8)

        #expect(source.utf8.count < 2048,
                "copy.js is \(source.utf8.count) bytes raw — SC-004 caps it at 2KB")
        #expect(source.contains("navigator.clipboard"))
        #expect(source.contains("writeText"))
        // The payload must be the panel's <code> textContent — copying any
        // wider subtree would leak button/status text into the clipboard.
        #expect(source.contains("writeText(code.textContent)"))
        #expect(source.contains("data-copy-button"))
        #expect(source.contains("data-code-block"))
        #expect(source.contains("role=\"status\""))
        // Controls are revealed by removing `hidden`, never by adding classes.
        #expect(source.contains("removeAttribute(\"hidden\")"))
        // Non-goals: no deprecated fallback, no inline-handler generation.
        #expect(!source.contains("execCommand"))
        #expect(!source.contains("onclick"))
    }
}
