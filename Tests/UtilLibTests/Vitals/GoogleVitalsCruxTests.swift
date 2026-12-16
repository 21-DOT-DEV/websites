//
//  GoogleVitalsCruxTests.swift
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

/// `CruxService` — form-factor-aware request building, canonical 404
/// recognition, provenance parsing, and one-shot failure classification.
/// The suite runs serialized because the URL-protocol stub's response queue
/// is shared state; no test touches the real network.
@Suite("Vitals — CruxService", .serialized)
struct VitalsGoogleCruxServiceTests {

    private let origin = "https://21.dev"
    private let apiKey = "google-test-key"

    // MARK: - Request building

    @Test("queryRecord POSTs the canonical endpoint with header auth and no secret in the URL")
    func buildsCruxQueryRecordRequest() throws {
        let request = try CruxService.buildQueryRecordRequest(origin: origin, apiKey: apiKey)

        #expect(request.httpMethod == "POST")
        let url = try #require(request.url)
        #expect(url.absoluteString == "https://chromeuxreport.googleapis.com/v1/records:queryRecord")
        #expect(request.value(forHTTPHeaderField: "X-Goog-Api-Key") == apiKey)
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(!url.absoluteString.contains(apiKey))
        #expect(request.timeoutInterval == 30)

        let body = try #require(request.httpBody)
        let object = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(Set(object.keys) == ["metrics", "origin"])
        #expect(object["origin"] as? String == origin)
        #expect(object["formFactor"] == nil)
        #expect(object["key"] == nil)
        let metrics = try #require(object["metrics"] as? [String])
        #expect(metrics == [
            "largest_contentful_paint",
            "interaction_to_next_paint",
            "cumulative_layout_shift",
            "first_contentful_paint",
            "experimental_time_to_first_byte",
            "form_factors",
        ])
    }

    @Test("the default CrUX session uses a short lookup timeout and no persistent URL cache")
    func cruxDefaultSessionPolicy() {
        let configuration = CruxService.defaultSession.configuration

        #expect(configuration.timeoutIntervalForRequest == 30)
        #expect(configuration.timeoutIntervalForResource == 30)
        #expect(configuration.urlCache == nil)
    }

    @Test("malformed or non-HTTP CrUX origins fail construction before consuming quota")
    func invalidCruxOriginFailsConstruction() {
        for invalid in [
            "", "not-an-origin", "ftp://21.dev", "https://", "https://user:pass@21.dev",
            "https://21.dev/page", "https://21.dev/?x=1", "https://21.dev/#fragment",
            "https://21.dev/has space", "https://21.dev/\u{0A}",
        ] {
            #expect(throws: GoogleVitalsError.self) {
                _ = try CruxService.buildQueryRecordRequest(
                    origin: invalid, apiKey: apiKey)
            }
        }
    }

    @Test("the root-path spelling of an origin remains valid while deeper paths do not")
    func rootSlashOriginIsValid() throws {
        _ = try CruxService.buildQueryRecordRequest(origin: "https://21.dev/", apiKey: apiKey)
        #expect(throws: GoogleVitalsError.self) {
            _ = try CruxService.buildQueryRecordRequest(origin: "https://21.dev/docs", apiKey: apiKey)
        }
    }

    @Test("the all-device CrUX query omits formFactor while phone and desktop emit uppercase values")
    func cruxFormFactorWireValues() throws {
        let all = try CruxService.buildQueryRecordRequest(origin: origin, formFactor: .all, apiKey: apiKey)
        let phone = try CruxService.buildQueryRecordRequest(origin: origin, formFactor: .phone, apiKey: apiKey)
        let desktop = try CruxService.buildQueryRecordRequest(origin: origin, formFactor: .desktop, apiKey: apiKey)

        func bodyObject(_ request: URLRequest) throws -> [String: Any] {
            let body = try #require(request.httpBody)
            return try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        }

        #expect(try Set(bodyObject(all).keys) == ["metrics", "origin"])
        #expect(try Set(bodyObject(phone).keys) == ["metrics", "origin", "formFactor"])
        #expect(try Set(bodyObject(desktop).keys) == ["metrics", "origin", "formFactor"])
        #expect(try bodyObject(all)["formFactor"] == nil)
        #expect(try bodyObject(phone)["formFactor"] as? String == "PHONE")
        #expect(try bodyObject(desktop)["formFactor"] as? String == "DESKTOP")

        // Device mix belongs only to the aggregate query — a form-factor-
        // restricted query would merely restate the restriction.
        let phoneMetrics = try #require(bodyObject(phone)["metrics"] as? [String])
        #expect(!phoneMetrics.contains("form_factors"))
    }

    // MARK: - Successful parsing

    @Test("an available aggregate CrUX record maps p75 values, collection dates, and device mix")
    func parsesAvailableCruxRecord() {
        let outcome = CruxService.parseQueryRecord(
            data: Data(GoogleVitalsFixtures.completeCruxFixture.utf8), origin: origin)
        let result = outcome.result

        #expect(result.origin == origin)
        #expect(result.formFactor == .all)
        #expect(result.status == .available)
        #expect(result.p75 == CruxOriginResult.P75(
            lcpMs: 2_100,
            inpMs: 180,
            cls: 0.05,
            fcpMs: 900,
            ttfbMs: 600
        ))
        #expect(result.collectionPeriod == CruxOriginResult.CollectionPeriod(
            firstDate: "2026-11-10",
            lastDate: "2026-12-07"
        ))
        #expect(result.deviceMix == CruxOriginResult.DeviceMix(desktop: 0.4, phone: 0.55, tablet: 0.05))
        #expect(result.detail == nil)
        #expect(outcome.isTransient == false)
    }

    @Test("a phone CrUX record carries its population and no aggregate device mix")
    func parsesPhoneCruxRecord() {
        let outcome = CruxService.parseQueryRecord(
            data: Data(GoogleVitalsFixtures.completeCruxFixture.utf8),
            origin: origin,
            formFactor: .phone
        )

        #expect(outcome.result.formFactor == .phone)
        #expect(outcome.result.status == .available)
        #expect(outcome.result.deviceMix == nil)
        #expect(outcome.result.collectionPeriod?.firstDate == "2026-11-10")
    }

    @Test("CrUX metric zeroes remain measurements while malformed percentile values stay null")
    func cruxZeroAndMalformedPercentiles() {
        let data = Data(#"""
        {"record": {
          "metrics": {
            "largest_contentful_paint": {"percentiles": {"p75": 0}},
            "interaction_to_next_paint": {"percentiles": {"p75": "not a number"}},
            "cumulative_layout_shift": {"percentiles": {"p75": "0"}}
          }
        }}
        """#.utf8)

        let outcome = CruxService.parseQueryRecord(data: data, origin: origin)

        #expect(outcome.result.status == .available)
        #expect(outcome.result.p75?.lcpMs == 0)
        #expect(outcome.result.p75?.cls == 0)
        #expect(outcome.result.p75?.inpMs == nil)
    }

    @Test("one malformed CrUX metric entry does not poison unrelated valid p75 values")
    func malformedCruxMetricDoesNotPoisonUnrelatedMetrics() {
        let data = Data(#"""
        {"record": {"metrics": {
          "largest_contentful_paint": {"percentiles": {"p75": 1800}},
          "interaction_to_next_paint": "vendor shape drift",
          "cumulative_layout_shift": {"percentiles": {"p75": "0.02"}}
        }}}
        """#.utf8)

        let outcome = CruxService.parseQueryRecord(data: data, origin: origin)

        #expect(outcome.result.status == .available)
        #expect(outcome.result.p75?.lcpMs == 1_800)
        #expect(outcome.result.p75?.inpMs == nil)
        #expect(outcome.result.p75?.cls == 0.02)
    }

    @Test("malformed optional CrUX provenance is omitted rather than corrupting the artifact")
    func malformedOptionalProvenanceIsOmitted() {
        let data = Data(#"""
        {"record": {
          "collectionPeriod": {
            "firstDate": {"year": 2026, "month": 2, "day": 30},
            "lastDate": {"year": 2026, "month": 12, "day": 7}
          },
          "metrics": {
            "largest_contentful_paint": {"percentiles": {"p75": 1800}},
            "form_factors": {"fractions": {"desktop": 0.8, "phone": 0.8}}
          }
        }}
        """#.utf8)

        let outcome = CruxService.parseQueryRecord(data: data, origin: origin)

        #expect(outcome.result.status == .available)
        #expect(outcome.result.p75?.lcpMs == 1_800)
        #expect(outcome.result.collectionPeriod == nil)
        #expect(outcome.result.deviceMix == nil)
    }

    @Test("wrong-shaped optional CrUX provenance is omitted without discarding valid p75 metrics")
    func wrongShapedOptionalProvenanceIsOmitted() {
        let data = Data(#"""
        {"record": {
          "collectionPeriod": "not an object",
          "metrics": {
            "largest_contentful_paint": {"percentiles": {"p75": 1800}},
            "form_factors": {"fractions": {"desktop": "0.8", "phone": true, "tablet": []}}
          }
        }}
        """#.utf8)

        let outcome = CruxService.parseQueryRecord(data: data, origin: origin)

        #expect(outcome.result.status == .available)
        #expect(outcome.result.p75?.lcpMs == 1_800)
        #expect(outcome.result.collectionPeriod == nil)
        #expect(outcome.result.deviceMix == nil)
    }

    @Test("a CrUX record without usable p75 metrics is a permanent measurement error")
    func cruxRecordWithoutUsableMetricsIsError() {
        let outcome = CruxService.parseQueryRecord(
            data: Data(#"{"record":{"metrics":{}}}"#.utf8), origin: origin)

        #expect(outcome.result.status == .error)
        #expect(outcome.result.detail == "no usable p75 metrics in response")
        #expect(outcome.isTransient == false)
    }

    // MARK: - Canonical insufficient-data recognition

    @Test("CrUX's canonical JSON NOT_FOUND body means insufficient data even if message prose changes")
    func canonicalCrux404IsInsufficient() {
        let data = Data(#"""
        {"error": {"code": 404, "status": "NOT_FOUND",
                   "message": "Google reworded this prose"}}
        """#.utf8)

        let outcome = CruxService.parseQueryRecord(data: data, origin: origin, httpStatus: 404)

        #expect(outcome.result.status == .insufficient)
        #expect(outcome.result.detail == "Google reworded this prose")
        #expect(outcome.isTransient == false)
    }

    @Test("CrUX's canonical JSON NOT_FOUND body remains insufficient when it omits message prose")
    func messagelessCanonicalCrux404IsInsufficient() {
        let outcome = CruxService.parseQueryRecord(
            data: Data(#"{"error":{"code":404,"status":"NOT_FOUND"}}"#.utf8),
            origin: origin,
            httpStatus: 404
        )

        #expect(outcome.result.status == .insufficient)
        #expect(outcome.result.detail == "chrome ux report data not found")
        #expect(outcome.isTransient == false)
    }

    @Test("a malformed 404 body is a measurement error, not CrUX's no-data finding")
    func malformedCrux404IsError() {
        let outcome = CruxService.parseQueryRecord(data: Data("not json".utf8), origin: origin, httpStatus: 404)

        #expect(outcome.result.status == .error)
        #expect(outcome.result.detail == "HTTP 404: malformed JSON")
    }

    @Test("Google's generic HTML 404 page is a measurement error, not CrUX's no-data finding")
    func htmlCrux404IsError() {
        let html = "<html><title>404</title><body>The requested URL was not found on this server</body></html>"
        let outcome = CruxService.parseQueryRecord(data: Data(html.utf8), origin: origin, httpStatus: 404)

        #expect(outcome.result.status == .error)
        #expect(outcome.result.detail == "HTTP 404: malformed JSON")
    }

    @Test("a parseable 404 with the wrong machine shape remains an error")
    func wrongShapeCrux404IsError() {
        let data = Data(#"""
        {"error": {"code": 404, "status": "SOMETHING_ELSE",
                   "message": "chrome ux report data not found"}}
        """#.utf8)

        let outcome = CruxService.parseQueryRecord(data: data, origin: origin, httpStatus: 404)

        #expect(outcome.result.status == .error)
        #expect(outcome.result.detail == "HTTP 404: unrecognized 404 response")
    }

    @Test("a 404 whose NOT_FOUND status carries the wrong numeric code is not the canonical no-data shape")
    func wrongCodeCrux404IsError() {
        let data = Data(#"""
        {"error": {"code": 500, "status": "NOT_FOUND",
                   "message": "chrome ux report data not found"}}
        """#.utf8)

        let outcome = CruxService.parseQueryRecord(data: data, origin: origin, httpStatus: 404)

        #expect(outcome.result.status == .error)
        #expect(outcome.result.detail == "HTTP 404: unrecognized 404 response")
    }

    @Test("a 404 whose NOT_FOUND status omits the numeric code is not the canonical no-data shape")
    func codelessCrux404IsError() {
        let data = Data(#"""
        {"error": {"status": "NOT_FOUND",
                   "message": "chrome ux report data not found"}}
        """#.utf8)

        let outcome = CruxService.parseQueryRecord(data: data, origin: origin, httpStatus: 404)

        #expect(outcome.result.status == .error)
        #expect(outcome.result.detail == "HTTP 404: unrecognized 404 response")
    }

    // MARK: - Other error classification

    @Test("a CrUX permission error envelope is permanent")
    func parsesCruxPermissionErrorEnvelope() {
        let data = Data(#"""
        {"error": {"code": 403, "status": "PERMISSION_DENIED",
                   "message": "Chrome UX Report API has not been used"}}
        """#.utf8)

        let outcome = CruxService.parseQueryRecord(data: data, origin: origin, httpStatus: 403)

        #expect(outcome.result.status == .error)
        #expect(outcome.result.detail == "HTTP 403: PERMISSION_DENIED: Chrome UX Report API has not been used")
        #expect(outcome.isTransient == false)
    }

    @Test("negative CrUX percentile values are malformed and cannot back an available record")
    func negativeCruxPercentilesAreAbsent() {
        let data = Data(#"""
        {"record": {"metrics": {
          "largest_contentful_paint": {"percentiles": {"p75": -1}}
        }}}
        """#.utf8)

        let outcome = CruxService.parseQueryRecord(data: data, origin: origin)

        #expect(outcome.result.status == .error)
        #expect(outcome.result.detail == "no usable p75 metrics in response")
    }

    @Test("a CrUX quota error envelope is transient and preserves Retry-After metadata")
    func parsesCruxQuotaErrorEnvelope() {
        let data = Data(#"""
        {"error": {"code": 429, "status": "RESOURCE_EXHAUSTED",
                   "message": "Quota exceeded"}}
        """#.utf8)

        let outcome = CruxService.parseQueryRecord(
            data: data, origin: origin, httpStatus: 429, retryAfter: 45)

        #expect(outcome.result.status == .error)
        #expect(outcome.isTransient == true)
        #expect(outcome.retryAfter == 45)
    }

    @Test("malformed CrUX JSON is permanent on success but transient behind a 5xx status")
    func malformedCruxJSONClassification() {
        let okStatus = CruxService.parseQueryRecord(data: Data("not json".utf8), origin: origin)
        let badStatus = CruxService.parseQueryRecord(data: Data("not json".utf8), origin: origin, httpStatus: 500)

        #expect(okStatus.result.detail == "malformed JSON")
        #expect(okStatus.isTransient == false)
        #expect(badStatus.result.detail == "HTTP 500: malformed JSON")
        #expect(badStatus.isTransient == true)
    }

    @Test("a non-2xx CrUX response without a recognized error envelope records the HTTP failure")
    func unrecognizedCruxHTTPErrorIsError() {
        let result = CruxService.parseQueryRecord(data: Data(#"{}"#.utf8), origin: origin, httpStatus: 503)
        let missingStatus = CruxService.parseQueryRecord(data: Data(#"{}"#.utf8), origin: origin, httpStatus: 0)

        #expect(result.result.status == .error)
        #expect(result.result.detail == "HTTP 503: request failed")
        #expect(result.isTransient == true)
        #expect(missingStatus.result.detail == "no HTTP response: request failed")
        #expect(missingStatus.isTransient == false)
    }

    // MARK: - One-shot async runner

    @Test("queryRecord sends one request through the injected session and parses its response")
    func queryRecordUsesInjectedSession() async throws {
        CruxStubURLProtocol.reset()
        CruxStubURLProtocol.enqueue(200, GoogleVitalsFixtures.completeCruxFixture)

        let outcome = try await CruxService.queryRecord(
            origin: origin, apiKey: apiKey,
            session: CruxStubURLProtocol.session())

        #expect(outcome.result.status == .available)
        #expect(outcome.result.p75?.inpMs == 180)
        #expect(CruxStubURLProtocol.requestCount == 1)
    }

    @Test("queryRecord reads a seconds-form Retry-After header into the classified outcome")
    func cruxRetryAfterHeaderIsPropagated() async throws {
        CruxStubURLProtocol.reset()
        CruxStubURLProtocol.enqueue(
            429,
            #"{"error":{"code":429,"status":"RESOURCE_EXHAUSTED","message":"Quota exceeded"}}"#,
            headers: ["Retry-After": "23"]
        )

        let outcome = try await CruxService.queryRecord(
            origin: origin, apiKey: apiKey,
            session: CruxStubURLProtocol.session())

        #expect(outcome.retryAfter == 23)
        #expect(outcome.isTransient == true)
    }

    @Test("queryRecord reads an HTTP-date Retry-After header")
    func cruxRetryAfterHTTPDateIsPropagated() async throws {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        let headerDate = formatter.string(from: Date().addingTimeInterval(30))
        CruxStubURLProtocol.reset()
        CruxStubURLProtocol.enqueue(
            429,
            #"{"error":{"code":429,"status":"RESOURCE_EXHAUSTED","message":"Quota exceeded"}}"#,
            headers: ["Retry-After": headerDate]
        )

        let outcome = try await CruxService.queryRecord(
            origin: origin, apiKey: apiKey,
            session: CruxStubURLProtocol.session())

        #expect(outcome.retryAfter != nil)
        #expect(outcome.retryAfter ?? 0 > 0)
        #expect(outcome.retryAfter ?? 31 <= 30)
    }

    @Test("a CrUX transport failure becomes a classified origin-level error")
    func cruxTransportFailureIsRecorded() async throws {
        CruxStubURLProtocol.reset()
        let transport = URLError(.networkConnectionLost)
        CruxStubURLProtocol.enqueueFailure(transport)

        let outcome = try await CruxService.queryRecord(
            origin: origin, apiKey: apiKey,
            session: CruxStubURLProtocol.session())

        #expect(outcome.result.status == .error)
        #expect(outcome.result.detail == transport.localizedDescription)
        #expect(outcome.isTransient == true)
    }

    @Test("an uncancelled CrUX task records URL cancellation as a non-retryable error")
    func cruxURLCancellationWithoutTaskCancellationIsRecorded() async throws {
        CruxStubURLProtocol.reset()
        let cancellation = URLError(.cancelled)
        CruxStubURLProtocol.enqueueFailure(cancellation)

        let outcome = try await CruxService.queryRecord(
            origin: origin, apiKey: apiKey,
            session: CruxStubURLProtocol.session())

        #expect(outcome.result.status == .error)
        #expect(outcome.result.detail == cancellation.localizedDescription)
        #expect(outcome.isTransient == false)
    }
}
