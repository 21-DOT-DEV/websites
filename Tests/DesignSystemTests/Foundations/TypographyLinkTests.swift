//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Testing
import Foundation
import DesignSystem
import Slipstream
import TestUtils

@Suite("Typography.Link destination allowlist")
struct TypographyLinkTests {

    // MARK: - Destination allowlist (rendered)

    // Rendering covers both gates: the destination allowlist and the
    // URL(string:) conversion — a destination that passes one but fails the
    // other still comes out as plain text.

    @Test("Allowed destinations produce links", arguments: [
        "#installation",
        "#a",
        "/",
        "/blog/",
        "/packages/p256k/",
        "/docs/guide#section",
        "https://example.com",
        "https://example.com/path?query=1#frag",
        "http://example.com",
        "HTTP://EXAMPLE.COM",
        "Https://Example.Com/Path",
        "mailto:hello@21.dev",
        "mailto:a@b.co"
    ])
    func allowedDestinations(raw: String) throws {
        let html = try TestUtils.renderHTML(Typography.Link("link text", destination: raw))
        #expect(html.contains("<a"), "expected link for: \(raw)")
        #expect(html.contains("href="), "expected href for: \(raw)")
        #expect(html.contains("link text"))
    }

    @Test("Rejected destinations stay plain text", arguments: [
        "",
        " ",
        "  /blog/",
        "/blog post",
        "javascript:alert(1)",
        "JaVaScRiPt:alert(1)",
        "JAVASCRIPT:alert(1)",
        "data:text/html,<script>alert(1)</script>",
        "vbscript:msgbox(1)",
        "ftp://example.com/file",
        "//evil.example.com",
        "https://",
        "http:///path-only",
        "http:example.com",
        "mailto:",
        "#",
        "# ",
        "\\\\evil.example.com",
        "/blog\\..\\admin",
        "java\tscript:alert(1)",
        "java\nscript:alert(1)",
        "https://exa mple.com",
        "notaurl"
    ])
    func rejectedDestinations(raw: String) throws {
        let html = try TestUtils.renderHTML(Typography.Link("link text", destination: raw))
        #expect(!html.contains("<a"), "expected plain text for: \(raw)")
        #expect(!html.contains("href="), "unexpected href for: \(raw)")
        #expect(html.contains("link text"))
    }

    // MARK: - Rendering

    @Test("Allowed destination renders an underlined link")
    func rendersAllowedLink() throws {
        let view = Typography.Link("Read the docs", destination: "https://docs.21.dev/")
        let html = try TestUtils.renderHTML(view)

        #expect(html.contains("<a"))
        #expect(html.contains("href=\"https://docs.21.dev/\""))
        #expect(html.contains("Read the docs"))
        #expect(html.contains("underline"))
        #expect(!html.contains("target=\"_blank\""))
    }

    @Test("Rejected destination renders plain unstyled text")
    func rejectedRendersPlainText() throws {
        let view = Typography.Link("Click here", destination: "javascript:alert(1)")
        let html = try TestUtils.renderHTML(view)

        #expect(!html.contains("<a"))
        #expect(!html.contains("href="))
        #expect(html.contains("Click here"))
        #expect(!html.contains("underline"))
    }

    @Test("Protocol-relative destination is rejected")
    func protocolRelativeRejected() throws {
        let view = Typography.Link("External", destination: "//evil.example.com")
        let html = try TestUtils.renderHTML(view)

        #expect(!html.contains("<a"))
        #expect(html.contains("External"))
    }

    @Test("Link title text is HTML-escaped")
    func titleIsEscaped() throws {
        let view = Typography.Link("<script>alert('x')</script>", destination: "/safe/")
        let html = try TestUtils.renderHTML(view)

        #expect(!html.contains("<script>alert"))
        #expect(html.contains("&lt;script&gt;"))
    }

    @Test("URL-based initializer validates the absolute string")
    func urlInitializerValidates() throws {
        let good = Typography.Link(URL(string: "https://example.com")!) {
            DOMString("Example")
        }
        let goodHTML = try TestUtils.renderHTML(good)
        #expect(goodHTML.contains("<a"))

        let bad = Typography.Link(URL(string: "javascript:alert(1)")!) {
            DOMString("Bad")
        }
        let badHTML = try TestUtils.renderHTML(bad)
        #expect(!badHTML.contains("<a"))
        #expect(badHTML.contains("Bad"))
    }
}
