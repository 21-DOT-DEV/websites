//
//  GoogleVitalsRequestTests.swift
//  UtilLibTests
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
import UtilLib

/// `PageSpeedService` request construction — endpoint, enum, timeout,
/// credential-placement, cache-policy, and measured-URL encoding behavior.
@Suite("Vitals — PageSpeedService requests")
struct VitalsGooglePageSpeedRequestTests {

    private let page = "https://21.dev/packages/"
    private let apiKey = "google-test-key"

    // MARK: - Request building

    @Test("runPagespeed GETs the canonical endpoint with uppercase enum values and header auth")
    func buildsRunPagespeedRequest() throws {
        let request = try PageSpeedService.buildRunPagespeedRequest(
            pageURL: page, strategy: .mobile, apiKey: apiKey)

        #expect(request.httpMethod == "GET")
        let url = try #require(request.url)
        #expect(url.scheme == "https")
        #expect(url.host == "pagespeedonline.googleapis.com")
        #expect(url.path == "/pagespeedonline/v5/runPagespeed")
        #expect(request.value(forHTTPHeaderField: "X-Goog-Api-Key") == apiKey)
        #expect(!url.absoluteString.contains(apiKey))

        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let queryItems = try #require(components.queryItems)
        #expect(queryItems.map(\.name).sorted() == ["category", "strategy", "url"])
        #expect(queryItems.first(where: { $0.name == "url" })?.value == page)
        #expect(queryItems.first(where: { $0.name == "strategy" })?.value == "MOBILE")
        #expect(queryItems.filter { $0.name == "category" }.map(\.value) == ["PERFORMANCE"])
        #expect(queryItems.first(where: { $0.name == "key" }) == nil)
    }

    @Test("rejecting a credential-bearing PSI page URL does not echo the password in the error")
    func invalidCredentialURLDoesNotEchoPassword() {
        let password = "super-secret-password"
        do {
            _ = try PageSpeedService.buildRunPagespeedRequest(
                pageURL: "https://user:\(password)@21.dev/",
                strategy: .mobile,
                apiKey: apiKey
            )
            Issue.record("credential-bearing page URL unexpectedly built")
        } catch {
            #expect(error.localizedDescription.contains(password) == false)
        }
    }

    @Test("the PSI request exceeds Google's 120-second analysis ceiling and bypasses local cache")
    func pageSpeedRequestTimeoutAndCachePolicy() throws {
        let request = try PageSpeedService.buildRunPagespeedRequest(
            pageURL: page, strategy: .mobile, apiKey: apiKey)

        #expect(request.timeoutInterval == 150)
        #expect(request.cachePolicy == .reloadIgnoringLocalCacheData)
    }

    @Test("the default PSI session carries the same timeout ceiling and no persistent URL cache")
    func pageSpeedDefaultSessionPolicy() {
        let configuration = PageSpeedService.defaultSession.configuration

        #expect(configuration.timeoutIntervalForRequest == 150)
        #expect(configuration.timeoutIntervalForResource == 150)
        #expect(configuration.urlCache == nil)
    }

    @Test("each PageSpeed strategy emits its documented uppercase wire value")
    func pageSpeedStrategyWireValues() throws {
        for (strategy, wire) in [
            (PageSpeedService.Strategy.mobile, "MOBILE"),
            (.desktop, "DESKTOP"),
        ] {
            let request = try PageSpeedService.buildRunPagespeedRequest(
                pageURL: page, strategy: strategy, apiKey: apiKey)
            let url = try #require(request.url)
            let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
            #expect(components.queryItems?.first(where: { $0.name == "strategy" })?.value == wire)
        }
    }

    @Test("malformed or non-HTTP PSI page URLs fail construction before consuming quota")
    func invalidPageURLFailsConstruction() {
        for invalid in [
            "", "not-a-url", "ftp://21.dev/", "https://", "https://user:pass@21.dev/",
            "https://21.dev/has space", "https://21.dev/\u{0A}",
            "https://21.dev/%GG", "https://exa%20mple.com/", "https://exa%2fmple.com/",
            "https://21.dev:65536/", "https://21.dev:99999999999999999999/",
        ] {
            #expect(throws: GoogleVitalsError.self) {
                _ = try PageSpeedService.buildRunPagespeedRequest(
                    pageURL: invalid, strategy: .mobile, apiKey: apiKey)
            }
        }
    }

    @Test("literal plus signs in the measured page URL stay percent-encoded in the outer query")
    func encodesPlusSignsInPageURL() throws {
        let plusPage = "https://21.dev/c++?x=1+2&y=a+b"
        let encoded = "https%3A%2F%2F21.dev%2Fc%2B%2B%3Fx%3D1%2B2%26y%3Da%2Bb"

        let request = try PageSpeedService.buildRunPagespeedRequest(
            pageURL: plusPage, strategy: .mobile, apiKey: apiKey)

        let url = try #require(request.url)
        #expect(url.absoluteString.contains("url=\(encoded)"))
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        #expect(components.queryItems?.first(where: { $0.name == "url" })?.value == plusPage)
    }
}
