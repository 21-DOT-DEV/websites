//
//  GoogleVitalsServicesTests.swift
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

/// `PageSpeedService` and `CruxService` — request builders, response
/// parsers, and failure mapping for the two Google instruments (T010/T011).
/// The suite runs serialized because the URL-protocol stub's response queue
/// is shared state; no test touches the real network.
@Suite("Vitals — Google vitals services", .serialized)
struct VitalsGoogleVitalsServicesTests {

    private let page = "https://21.dev/packages/"
    private let origin = "https://21.dev"
    private let apiKey = "google-test-key"

    // MARK: - PageSpeed Insights request building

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

    // MARK: - PageSpeed Insights parsing

    @Test("a complete PSI response maps every lab metric, scales the score, and ignores field-data sections")
    func parsesCompletePageSpeedResponse() {
        let result = PageSpeedService.parseRunPagespeed(data: Data(GoogleVitalsFixtures.completePageSpeedFixture.utf8))

        #expect(result == .metrics(LabMetrics(
            lcpMs: 1_840,
            cls: 0.02,
            tbtMs: 120,
            fcpMs: 910,
            speedIndexMs: 1_450,
            ttfbMs: 380,
            performanceScore: 92
        )))
    }

    @Test("missing PSI audit numeric values stay null while reported values still map")
    func parsesSparsePageSpeedMetrics() {
        let data = Data(#"""
        {"lighthouseResult": {
          "categories": {"performance": {"score": 0.5}},
          "audits": {
            "largest-contentful-paint": {"numericValue": 2100.0},
            "server-response-time": {"numericValue": 450.0}
          }
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result == .metrics(LabMetrics(
            lcpMs: 2_100,
            ttfbMs: 450,
            performanceScore: 50
        )))
    }

    @Test("a PSI score of zero remains a measurement, not a missing value")
    func parsesZeroPerformanceScore() {
        let data = Data(#"""
        {"lighthouseResult": {
          "categories": {"performance": {"score": 0.0}},
          "audits": {"largest-contentful-paint": {"numericValue": 9000.0}}
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.metrics?.performanceScore == 0)
    }

    @Test("binary floating-point noise in a PSI score still rounds to the intended integer percentage")
    func roundsPerformanceScoreNoise() {
        let data = Data(#"""
        {"lighthouseResult": {
          "categories": {"performance": {"score": 0.9199999999999999}},
          "audits": {"largest-contentful-paint": {"numericValue": 900.0}}
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.metrics?.performanceScore == 92)
    }

    @Test("an out-of-range PSI score is dropped rather than amplified outside the artifact's 0–100 schema")
    func dropsOutOfRangePerformanceScore() {
        // PSI's documented scale is 0–1. Inferring that a rogue `92` is
        // already a percentage would repeat the scale-confusion bug the
        // Observatory parser explicitly avoids; multiplying it would emit
        // 9200, outside the baseline schema. Absent is the honest representation.
        let data = Data(#"""
        {"lighthouseResult": {
          "categories": {"performance": {"score": 92}},
          "audits": {"largest-contentful-paint": {"numericValue": 900.0}}
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.metrics?.lcpMs == 900)
        #expect(result.metrics?.performanceScore == nil)
    }

    @Test("a PSI runtime error fails the form factor instead of recording partial lab values")
    func parsesPageSpeedRuntimeError() {
        let data = Data(#"""
        {"lighthouseResult": {
          "runtimeError": {"code": "ERRORED_DOCUMENT_REQUEST", "message": "The document could not be loaded"},
          "categories": {"performance": {"score": 0.9}},
          "audits": {"largest-contentful-paint": {"numericValue": 900.0}}
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result == .failure("ERRORED_DOCUMENT_REQUEST: The document could not be loaded"))
    }

    @Test("the legacy NO_ERROR runtime sentinel does not fail a successful PSI report")
    func noErrorRuntimeSentinelIsNotFailure() {
        let data = Data(#"""
        {"lighthouseResult": {
          "runtimeError": {"code": "NO_ERROR", "message": ""},
          "categories": {"performance": {"score": 0.9}},
          "audits": {"largest-contentful-paint": {"numericValue": 900.0}}
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.metrics?.lcpMs == 900)
        #expect(result.metrics?.performanceScore == 90)
    }

    @Test("a PSI response without lighthouseResult is a recorded failure")
    func missingLighthouseResultFails() {
        let result = PageSpeedService.parseRunPagespeed(data: Data(#"{"id":"https://21.dev"}"#.utf8))

        #expect(result == .failure("no lighthouseResult in response"))
    }

    @Test("a PSI response without any usable lab measurement is a recorded failure")
    func noUsablePageSpeedMetricsFails() {
        let data = Data(#"""
        {"lighthouseResult": {
          "categories": {"performance": {}},
          "audits": {"largest-contentful-paint": {}}
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result == .failure("no usable lab metrics in response"))
    }

    @Test("a PSI error envelope records HTTP status, error status, and message")
    func parsesPageSpeedErrorEnvelope() {
        let data = Data(#"""
        {"error": {"code": 429, "status": "RESOURCE_EXHAUSTED",
                   "message": "Quota exceeded for quota metric 'Queries'"}}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data, httpStatus: 429)

        #expect(result == .failure("HTTP 429: RESOURCE_EXHAUSTED: Quota exceeded for quota metric 'Queries'"))
    }

    @Test("malformed PSI JSON records malformed JSON, prefixed by a non-2xx status when present")
    func malformedPageSpeedJSONFails() {
        #expect(PageSpeedService.parseRunPagespeed(data: Data("not json".utf8)) == .failure("malformed JSON"))
        #expect(
            PageSpeedService.parseRunPagespeed(data: Data("not json".utf8), httpStatus: 500)
                == .failure("HTTP 500: malformed JSON")
        )
    }

    @Test("a non-2xx PSI response without a recognized error envelope records the HTTP failure")
    func unrecognizedPageSpeedHTTPErrorFails() {
        let result = PageSpeedService.parseRunPagespeed(data: Data(#"{}"#.utf8), httpStatus: 503)
        let missingStatus = PageSpeedService.parseRunPagespeed(data: Data(#"{}"#.utf8), httpStatus: 0)

        #expect(result == .failure("HTTP 503: request failed"))
        #expect(missingStatus == .failure("no HTTP response: request failed"))
    }

    // MARK: - PageSpeed Insights async runner

    @Test("runPagespeed sends one request through the injected session and parses its response")
    func runPagespeedUsesInjectedSession() async throws {
        GoogleStubURLProtocol.reset()
        GoogleStubURLProtocol.enqueue(200, GoogleVitalsFixtures.completePageSpeedFixture)

        let result = try await PageSpeedService.runPagespeed(
            pageURL: page, strategy: .mobile, apiKey: apiKey,
            session: GoogleStubURLProtocol.session())

        #expect(result.metrics?.performanceScore == 92)
        #expect(GoogleStubURLProtocol.requestCount == 1)
    }

    @Test("a PSI transport failure becomes a form-factor failure")
    func pageSpeedTransportFailureIsRecorded() async throws {
        GoogleStubURLProtocol.reset()
        let transport = URLError(.notConnectedToInternet)
        GoogleStubURLProtocol.enqueueFailure(transport)

        let result = try await PageSpeedService.runPagespeed(
            pageURL: page, strategy: .desktop, apiKey: apiKey,
            session: GoogleStubURLProtocol.session())

        #expect(result == .failure(transport.localizedDescription))
    }

    @Test("an uncancelled PSI task records URL cancellation as a form-factor failure")
    func pageSpeedURLCancellationWithoutTaskCancellationIsRecorded() async throws {
        GoogleStubURLProtocol.reset()
        let cancellation = URLError(.cancelled)
        GoogleStubURLProtocol.enqueueFailure(cancellation)

        let result = try await PageSpeedService.runPagespeed(
            pageURL: page, strategy: .mobile, apiKey: apiKey,
            session: GoogleStubURLProtocol.session())

        #expect(result == .failure(cancellation.localizedDescription))
    }

    // MARK: - CrUX request building

    @Test("queryRecord POSTs the origin plus the five pinned metrics with header auth and no form factor")
    func buildsCruxQueryRecordRequest() throws {
        let request = try CruxService.buildQueryRecordRequest(origin: origin, apiKey: apiKey)

        #expect(request.httpMethod == "POST")
        #expect(request.url?.absoluteString == "https://chromeuxreport.googleapis.com/v1/records:queryRecord")
        #expect(request.value(forHTTPHeaderField: "X-Goog-Api-Key") == apiKey)
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(request.url?.absoluteString.contains(apiKey) == false)

        let body = try #require(request.httpBody)
        let object = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(object.keys.sorted() == ["metrics", "origin"])
        let json = try JSONDecoder().decode(EmittedCruxBody.self, from: body)
        #expect(json.origin == origin)
        #expect(json.formFactor == nil)
        #expect(json.metrics == [
            "largest_contentful_paint",
            "interaction_to_next_paint",
            "cumulative_layout_shift",
            "first_contentful_paint",
            "experimental_time_to_first_byte",
        ])
    }

    // MARK: - CrUX parsing

    @Test("an available CrUX record maps all five p75 values including string-encoded CLS")
    func parsesAvailableCruxRecord() {
        let result = CruxService.parseQueryRecord(
            data: Data(GoogleVitalsFixtures.completeCruxFixture.utf8), origin: origin)

        #expect(result.status == .available)
        #expect(result.p75 == CruxOriginResult.P75(
            lcpMs: 2_100,
            inpMs: 180,
            cls: 0.05,
            fcpMs: 900,
            ttfbMs: 600
        ))
        #expect(result.detail == nil)
    }

    @Test("a missing CrUX metric stays null without discarding the available origin record")
    func parsesSparseCruxRecord() {
        let data = Data(#"""
        {"record": {"metrics": {
          "largest_contentful_paint": {"percentiles": {"p75": 2100}},
          "cumulative_layout_shift": {"percentiles": {"p75": "0.05"}}
        }}}
        """#.utf8)

        let result = CruxService.parseQueryRecord(data: data, origin: origin)

        #expect(result.status == .available)
        #expect(result.p75?.lcpMs == 2_100)
        #expect(result.p75?.inpMs == nil)
        #expect(result.p75?.fcpMs == nil)
        #expect(result.p75?.ttfbMs == nil)
    }

    @Test("an invalid string-encoded CrUX percentile is absent rather than zero")
    func invalidCruxPercentileIsAbsent() {
        let data = Data(#"""
        {"record": {"metrics": {
          "largest_contentful_paint": {"percentiles": {"p75": 2100}},
          "cumulative_layout_shift": {"percentiles": {"p75": "not-a-number"}}
        }}}
        """#.utf8)

        let result = CruxService.parseQueryRecord(data: data, origin: origin)

        #expect(result.status == .available)
        #expect(result.p75?.cls == nil)
    }

    @Test("a zero CrUX percentile remains a measurement, not a missing value")
    func zeroCruxPercentileIsPreserved() {
        let data = Data(#"""
        {"record": {"metrics": {
          "largest_contentful_paint": {"percentiles": {"p75": 2100}},
          "cumulative_layout_shift": {"percentiles": {"p75": "0.00"}}
        }}}
        """#.utf8)

        let result = CruxService.parseQueryRecord(data: data, origin: origin)

        #expect(result.status == .available)
        #expect(result.p75?.cls == 0)
    }

    @Test("a CrUX record with none of the requested metrics is an error, not an empty measurement")
    func cruxRecordWithoutUsableMetricsIsError() {
        let result = CruxService.parseQueryRecord(data: Data(#"{"record":{"metrics":{}}}"#.utf8), origin: origin)

        #expect(result.status == .error)
        #expect(result.detail == "no usable p75 metrics in response")
    }

    @Test("a CrUX 404 is the recorded insufficient-data finding")
    func parsesCruxInsufficientData() {
        let data = Data(#"""
        {"error": {"code": 404, "status": "NOT_FOUND",
                   "message": "chrome ux report data not found"}}
        """#.utf8)

        let result = CruxService.parseQueryRecord(data: data, origin: origin, httpStatus: 404)

        #expect(result.status == .insufficient)
        #expect(result.p75 == nil)
        #expect(result.detail == "chrome ux report data not found")
    }

    @Test("a malformed CrUX 404 body still means insufficient data because the status is authoritative")
    func malformedCrux404IsStillInsufficient() {
        let result = CruxService.parseQueryRecord(data: Data("not json".utf8), origin: origin, httpStatus: 404)

        #expect(result.status == .insufficient)
        #expect(result.detail == "record not found")
    }

    @Test("a CrUX 404 without an error message keeps the machine-readable status")
    func crux404FallsBackToErrorStatus() {
        let data = Data(#"{"error":{"code":404,"status":"NOT_FOUND"}}"#.utf8)

        let result = CruxService.parseQueryRecord(data: data, origin: origin, httpStatus: 404)

        #expect(result.status == .insufficient)
        #expect(result.detail == "NOT_FOUND")
    }

    @Test("a non-404 CrUX error envelope is an error with HTTP status, error status, and message")
    func parsesCruxErrorEnvelope() {
        let data = Data(#"""
        {"error": {"code": 403, "status": "PERMISSION_DENIED",
                   "message": "Permission denied on the service."}}
        """#.utf8)

        let result = CruxService.parseQueryRecord(data: data, origin: origin, httpStatus: 403)

        #expect(result.status == .error)
        #expect(result.detail == "HTTP 403: PERMISSION_DENIED: Permission denied on the service.")
    }

    @Test("malformed CrUX JSON is an error, prefixed by a non-2xx status when present")
    func malformedCruxJSONIsError() {
        let okStatus = CruxService.parseQueryRecord(data: Data("not json".utf8), origin: origin)
        let badStatus = CruxService.parseQueryRecord(data: Data("not json".utf8), origin: origin, httpStatus: 500)

        #expect(okStatus.detail == "malformed JSON")
        #expect(badStatus.detail == "HTTP 500: malformed JSON")
    }

    @Test("a non-2xx CrUX response without a recognized error envelope records the HTTP failure")
    func unrecognizedCruxHTTPErrorIsError() {
        let result = CruxService.parseQueryRecord(data: Data(#"{}"#.utf8), origin: origin, httpStatus: 503)
        let missingStatus = CruxService.parseQueryRecord(data: Data(#"{}"#.utf8), origin: origin, httpStatus: 0)

        #expect(result.status == .error)
        #expect(result.detail == "HTTP 503: request failed")
        #expect(missingStatus.detail == "no HTTP response: request failed")
    }

    // MARK: - CrUX async runner

    @Test("queryRecord sends one request through the injected session and parses its response")
    func queryRecordUsesInjectedSession() async throws {
        GoogleStubURLProtocol.reset()
        GoogleStubURLProtocol.enqueue(200, GoogleVitalsFixtures.completeCruxFixture)

        let result = try await CruxService.queryRecord(
            origin: origin, apiKey: apiKey,
            session: GoogleStubURLProtocol.session())

        #expect(result.status == .available)
        #expect(result.p75?.inpMs == 180)
        #expect(GoogleStubURLProtocol.requestCount == 1)
    }

    @Test("a CrUX transport failure becomes an origin-level error")
    func cruxTransportFailureIsRecorded() async throws {
        GoogleStubURLProtocol.reset()
        let transport = URLError(.networkConnectionLost)
        GoogleStubURLProtocol.enqueueFailure(transport)

        let result = try await CruxService.queryRecord(
            origin: origin, apiKey: apiKey,
            session: GoogleStubURLProtocol.session())

        #expect(result.status == .error)
        #expect(result.detail == transport.localizedDescription)
    }

    @Test("an uncancelled CrUX task records URL cancellation as an origin-level error")
    func cruxURLCancellationWithoutTaskCancellationIsRecorded() async throws {
        GoogleStubURLProtocol.reset()
        let cancellation = URLError(.cancelled)
        GoogleStubURLProtocol.enqueueFailure(cancellation)

        let result = try await CruxService.queryRecord(
            origin: origin, apiKey: apiKey,
            session: GoogleStubURLProtocol.session())

        #expect(result.status == .error)
        #expect(result.detail == cancellation.localizedDescription)
    }

}
