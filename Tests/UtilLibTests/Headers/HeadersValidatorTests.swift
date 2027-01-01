//
//  HeadersValidatorTests.swift
//  UtilitiesTests
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Testing
@testable import UtilLib

@Suite("HeadersValidator Parsing Tests")
struct HeadersParsingTests {
    
    @Test("parseHeaders extracts path patterns and headers")
    func basicParsing() throws {
        let content = """
        /static/*
          Cache-Control: public, max-age=86400
          Vary: Accept-Encoding
        
        /*
          X-Frame-Options: DENY
        """
        
        let rules = try HeadersValidator.parseHeaders(content)
        
        #expect(rules.count == 2)
        #expect(rules[0].pattern == "/static/*")
        #expect(rules[0].headers.count == 2)
        #expect(rules[1].pattern == "/*")
        #expect(rules[1].headers["X-Frame-Options"] == "DENY")
    }
    
    @Test("parseHeaders ignores comments")
    func ignoresComments() throws {
        let content = """
        # This is a comment
        /static/*
          Cache-Control: public
        # Another comment
        """
        
        let rules = try HeadersValidator.parseHeaders(content)
        
        #expect(rules.count == 1)
        #expect(rules[0].pattern == "/static/*")
    }
    
    @Test("parseHeaders ignores empty lines")
    func ignoresEmptyLines() throws {
        let content = """
        /static/*
          Cache-Control: public
        
        
        /*
          X-Frame-Options: DENY
        """
        
        let rules = try HeadersValidator.parseHeaders(content)
        
        #expect(rules.count == 2)
    }
    
    @Test("parseHeaders throws for invalid header format")
    func invalidHeaderFormat() {
        let content = """
        /static/*
          InvalidHeaderWithoutColon
        """
        
        #expect(throws: HeadersError.self) {
            _ = try HeadersValidator.parseHeaders(content)
        }
    }

    @Test("parseHeaders accepts an https absolute-URL rule")
    func absoluteHTTPSRule() throws {
        let content = """
        https://example.com/assets/*
          Cache-Control: public, max-age=31536000, immutable
        /*
          X-Frame-Options: DENY
        """

        let rules = try HeadersValidator.parseHeaders(content)

        #expect(rules.count == 2)
        #expect(rules[0].pattern == "https://example.com/assets/*")
        #expect(rules[0].headers["Cache-Control"] == "public, max-age=31536000, immutable")
        #expect(rules[1].pattern == "/*")
    }

    @Test("parseHeaders rejects http and port-bearing absolute URLs")
    func invalidAbsoluteURLs() {
        for pattern in ["http://example.com/assets/*", "https://example.com:8443/assets/*"] {
            #expect(throws: HeadersError.self) {
                _ = try HeadersValidator.parseHeaders("\(pattern)\n  Cache-Control: immutable\n")
            }
        }
    }

    @Test("parseHeaders rejects a dangling colon in an absolute URL authority")
    func danglingColonAuthority() {
        #expect(throws: HeadersError.self) {
            _ = try HeadersValidator.parseHeaders("https://example.com:/assets/*\n  Cache-Control: immutable\n")
        }
    }

    @Test("parseHeaders accepts placeholder hostnames in absolute URLs")
    func placeholderHostnames() throws {
        // Cloudflare documents :placeholder segments in the host —
        // https://:project.pages.dev/* and https://:version.:project.pages.dev/*.
        for pattern in ["https://:project.pages.dev/*", "https://:version.:project.pages.dev/*"] {
            let rules = try HeadersValidator.parseHeaders("\(pattern)\n  X-Robots-Tag: noindex\n")
            #expect(rules.count == 1)
            #expect(rules[0].pattern == pattern)
            #expect(rules[0].headers["X-Robots-Tag"] == "noindex")
        }
    }

    @Test("parseHeaders joins repeated headers with a comma, keeping the first spelling")
    func repeatedHeadersJoin() throws {
        // Pages joins a header applied twice with ", " — the parser must not
        // keep only the last value.
        let content = """
        /assets/*
          Cache-Control: public, max-age=31536000, immutable
          Cache-Control: public
        """

        let rules = try HeadersValidator.parseHeaders(content)

        #expect(rules.count == 1)
        #expect(rules[0].headers.count == 1)
        #expect(rules[0].headers["Cache-Control"] == "public, max-age=31536000, immutable, public")
    }

    @Test("parseHeaders joins repeated headers across capitalization")
    func repeatedHeadersMixedCase() throws {
        let content = """
        /assets/*
          Cache-Control: public, max-age=31536000, immutable
          cache-control: public
        """

        let rules = try HeadersValidator.parseHeaders(content)

        #expect(rules[0].headers.count == 1)
        #expect(rules[0].headers["Cache-Control"] == "public, max-age=31536000, immutable, public")
    }

    @Test("parseHeaders joins repeated Link headers")
    func repeatedLinkHeaders() throws {
        // Mirrors the four Link: lines under /* in Resources/21-dev/_headers.prod.
        let content = """
        /*
          Link: </llms.txt>; rel="llms-txt"
          Link: </llms-full.txt>; rel="llms-full-txt"
          Link: </sitemap.xml>; rel="sitemap"
          Link: <https://docs.21.dev/documentation/>; rel="service-doc"; type="text/html"
        """

        let rules = try HeadersValidator.parseHeaders(content)

        #expect(rules[0].headers["Link"] == "</llms.txt>; rel=\"llms-txt\", </llms-full.txt>; rel=\"llms-full-txt\", </sitemap.xml>; rel=\"sitemap\", <https://docs.21.dev/documentation/>; rel=\"service-doc\"; type=\"text/html\"")
    }

    @Test("parseHeaders treats unindented Name: value lines as headers")
    func unindentedHeaderLine() throws {
        // Cloudflare trims every line, so indentation carries no meaning —
        // an unindented header still belongs to the current rule.
        let content = """
        /assets/*
        Cache-Control: public, max-age=31536000, immutable
        """

        let rules = try HeadersValidator.parseHeaders(content)

        #expect(rules.count == 1)
        #expect(rules[0].headers["Cache-Control"] == "public, max-age=31536000, immutable")
    }

    @Test("parseHeaders throws for an unindented line with no colon")
    func unindentedNonHeaderLine() {
        #expect(throws: HeadersError.self) {
            _ = try HeadersValidator.parseHeaders("/assets/*\nassets/*\n")
        }
    }

    @Test("parseHeaders does not mistake a header value URL for a rule")
    func urlInHeaderValue() throws {
        let content = """
        /*
          Content-Security-Policy: default-src https://example.com
        """

        let rules = try HeadersValidator.parseHeaders(content)

        #expect(rules.count == 1)
        #expect(rules[0].pattern == "/*")
        #expect(rules[0].headers["Content-Security-Policy"] == "default-src https://example.com")
    }

    @Test("parseHeaders throws for a header line before the first path")
    func headerBeforeFirstPathFails() {
        // Cloudflare's parser drops such a line and deploys the rest —
        // the header silently never applies, so validation must fail.
        #expect(throws: HeadersError.self) {
            _ = try HeadersValidator.parseHeaders("X-Custom: yes\n/assets/*\n  Cache-Control: public\n")
        }
        #expect(throws: HeadersError.self) {
            _ = try HeadersValidator.parseHeaders("  X-Frame-Options: DENY\n/assets/*\n  Cache-Control: public\n")
        }
    }

    @Test("parseHeaders ignores comments and blank lines before the first path")
    func preambleLinesAllowed() throws {
        let content = """
        # Policy file

        # Another comment
        /assets/*
          Cache-Control: public
        """

        let rules = try HeadersValidator.parseHeaders(content)

        #expect(rules.count == 1)
        #expect(rules[0].pattern == "/assets/*")
        #expect(rules[0].headers["Cache-Control"] == "public")
    }
}

@Suite("HeadersValidator Production Rules Tests")
struct ProductionRulesTests {
    
    @Test("validate requires X-Frame-Options in prod")
    func requiresXFrameOptions() throws {
        let content = """
        /*
          X-Content-Type-Options: nosniff
          Referrer-Policy: strict-origin-when-cross-origin
        """
        
        let result = try HeadersValidator.validate(content, environment: .prod)
        
        #expect(result.isValid == false)
        #expect(result.errors.contains { $0.code == "MISSING_HEADER" && $0.message.contains("X-Frame-Options") })
    }
    
    @Test("validate requires X-Content-Type-Options in prod")
    func requiresXContentTypeOptions() throws {
        let content = """
        /*
          X-Frame-Options: DENY
          Referrer-Policy: strict-origin-when-cross-origin
        """
        
        let result = try HeadersValidator.validate(content, environment: .prod)
        
        #expect(result.isValid == false)
        #expect(result.errors.contains { $0.code == "MISSING_HEADER" && $0.message.contains("X-Content-Type-Options") })
    }
    
    @Test("validate requires Referrer-Policy in prod")
    func requiresReferrerPolicy() throws {
        let content = """
        /*
          X-Frame-Options: DENY
          X-Content-Type-Options: nosniff
        """
        
        let result = try HeadersValidator.validate(content, environment: .prod)
        
        #expect(result.isValid == false)
        #expect(result.errors.contains { $0.code == "MISSING_HEADER" && $0.message.contains("Referrer-Policy") })
    }
    
    @Test("validate passes with all required prod headers")
    func validProdHeaders() throws {
        let content = """
        /*
          X-Frame-Options: DENY
          X-Content-Type-Options: nosniff
          Referrer-Policy: strict-origin-when-cross-origin
        """
        
        let result = try HeadersValidator.validate(content, environment: .prod)
        
        #expect(result.isValid == true)
        #expect(result.errors.isEmpty)
    }
}

@Suite("HeadersValidator Dev Environment Tests")
struct DevEnvironmentTests {
    
    @Test("validate dev does not require security headers")
    func devNoRequiredHeaders() throws {
        let content = """
        /*
          Cache-Control: no-store
        """
        
        let result = try HeadersValidator.validate(content, environment: .dev)
        
        #expect(result.isValid == true)
    }
    
    @Test("validate dev warns about missing security headers")
    func devWarnsAboutMissingHeaders() throws {
        let content = """
        /*
          Cache-Control: no-store
        """
        
        let result = try HeadersValidator.validate(content, environment: .dev)
        
        #expect(result.isValid == true)
        #expect(result.warnings.count > 0)
    }
}

@Suite("HeadersValidator Glob Content-Type Warning Tests")
struct GlobContentTypeWarningTests {
    
    @Test("validate warns when glob pattern sets Content-Type")
    func warnsGlobContentType() throws {
        let content = """
        /*.txt
          Content-Type: text/plain; charset=utf-8
        /*
          X-Frame-Options: DENY
          X-Content-Type-Options: nosniff
          Referrer-Policy: strict-origin-when-cross-origin
        """
        
        let result = try HeadersValidator.validate(content, environment: .prod)
        
        #expect(result.isValid == true)
        #expect(result.warnings.contains { $0.contains("*.txt") && $0.contains("Content-Type") })
    }
    
    @Test("validate does not warn for explicit path with Content-Type")
    func noWarningForExplicitPath() throws {
        let content = """
        /robots.txt
          Content-Type: text/plain; charset=utf-8
        /*
          X-Frame-Options: DENY
          X-Content-Type-Options: nosniff
          Referrer-Policy: strict-origin-when-cross-origin
        """
        
        let result = try HeadersValidator.validate(content, environment: .prod)
        
        #expect(result.isValid == true)
        #expect(!result.warnings.contains { $0.contains("Content-Type") })
    }
    
    @Test("validate does not warn when glob Content-Type is suppressed")
    func suppressedGlobContentType() throws {
        let content = """
        # cfpages-ignore: glob-content-type (DocC markdown files)
        /data/documentation/**/*.md
          Content-Type: text/markdown; charset=utf-8
        /*
          X-Frame-Options: DENY
          X-Content-Type-Options: nosniff
          Referrer-Policy: strict-origin-when-cross-origin
        """
        
        let result = try HeadersValidator.validate(content, environment: .prod)
        
        #expect(result.isValid == true)
        #expect(!result.warnings.contains { $0.contains("Content-Type") })
    }
}

@Suite("HeadersRule Tests")
struct HeadersRuleTests {
    
    @Test("HeadersRule stores pattern and headers")
    func basicRule() {
        let rule = HeadersRule(
            pattern: "/*",
            headers: ["X-Frame-Options": "DENY", "Cache-Control": "no-store"],
            lineNumber: 5
        )
        
        #expect(rule.pattern == "/*")
        #expect(rule.headers.count == 2)
        #expect(rule.lineNumber == 5)
    }
    
    @Test("HeadersRule hasHeader checks for header presence")
    func hasHeader() {
        let rule = HeadersRule(
            pattern: "/*",
            headers: ["X-Frame-Options": "DENY"],
            lineNumber: 1
        )
        
        #expect(rule.hasHeader("X-Frame-Options") == true)
        #expect(rule.hasHeader("X-Content-Type-Options") == false)
    }
}

@Suite("HeadersEnvironment Tests")
struct HeadersEnvironmentTests {
    
    @Test("HeadersEnvironment has prod and dev cases")
    func allCases() {
        let environments = HeadersEnvironment.allCases
        
        #expect(environments.count == 2)
        #expect(environments.contains(.prod))
        #expect(environments.contains(.dev))
    }
    
    @Test("HeadersEnvironment raw values match expected")
    func rawValues() {
        #expect(HeadersEnvironment.prod.rawValue == "prod")
        #expect(HeadersEnvironment.dev.rawValue == "dev")
    }
}
