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

/// `PageSpeedService` — invalid-analysis classification, API/transport
/// failure taxonomy, and the one-shot async runner. The suite runs serialized
/// because the URL-protocol stub's response queue is shared state; no test
/// touches the real network.
@Suite("Vitals — PageSpeedService", .serialized)
struct VitalsGooglePageSpeedServiceTests {

    private let page = "https://21.dev/packages/"
    private let apiKey = "google-test-key"

    // MARK: - Invalid analyses and failures

    @Test("a PSI runtime error invalidates the analysis instead of recording partial lab values")
    func parsesPageSpeedRuntimeError() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {
          "runtimeError": {"code": "ERRORED_DOCUMENT_REQUEST", "message": "The document could not be loaded"},
          "categories": {"performance": {"score": 0.9}},
          "audits": {"largest-contentful-paint": {"numericValue": 900.0}}
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample == nil)
        #expect(result.rejectedAttempt?.kind == .invalid)
        #expect(result.rejectedAttempt?.analysisTimestamp == "2026-12-10T12:00:00Z")
        #expect(result.rejectedAttempt?.detail == "ERRORED_DOCUMENT_REQUEST: The document could not be loaded")
        #expect(result.isTransient == false)
    }

    @Test("infrastructure-like Lighthouse runtime errors are invalid but retryable")
    func transientRuntimeErrorClassification() {
        for code in ["NO_TRACING_STARTED", "PARSING_PROBLEM", "READ_FAILED", "PROTOCOL_TIMEOUT"] {
            let data = Data(#"""
            {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
             "lighthouseResult": {
              "runtimeError": {"code": "\#(code)", "message": "infrastructure failure"}
            }}
            """#.utf8)

            let result = PageSpeedService.parseRunPagespeed(data: data)

            #expect(result.rejectedAttempt?.kind == .invalid)
            #expect(result.isTransient == true)
        }
    }

    @Test("an empty Lighthouse runtime error object is malformed evidence, not a clean analysis")
    func emptyRuntimeErrorObjectInvalidates() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {
          "runtimeError": {},
          "audits": {"largest-contentful-paint": {"numericValue": 900.0}}
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample == nil)
        #expect(result.rejectedAttempt?.kind == .invalid)
        #expect(result.rejectedAttempt?.detail == "unrecognized Lighthouse runtime error")
        #expect(result.isTransient == false)
    }

    @Test("the legacy NO_ERROR runtime sentinel does not invalidate a successful PSI report")
    func noErrorRuntimeSentinelIsNotFailure() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {
          "runtimeError": {"code": "NO_ERROR", "message": ""},
          "categories": {"performance": {"score": 0.9}},
          "audits": {"largest-contentful-paint": {"numericValue": 900.0}}
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample?.metrics.lcpMs == 900)
        #expect(result.sample?.metrics.performanceScore == 90)
    }

    @Test("a PSI response without lighthouseResult is a permanent failure")
    func missingLighthouseResultFails() {
        let result = PageSpeedService.parseRunPagespeed(data: Data(#"{"id":"https://21.dev"}"#.utf8))

        #expect(result.rejectedAttempt?.kind == .failed)
        #expect(result.rejectedAttempt?.detail == "no lighthouseResult in response")
        #expect(result.isTransient == false)
    }

    @Test("conflicting PSI and Lighthouse timestamps invalidate the analysis because distinctness is ambiguous")
    func conflictingAnalysisTimestampsInvalidate() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-12T10:02:00.000Z",
         "lighthouseResult": {
           "fetchTime": "2026-12-12T10:01:59.000Z",
           "audits": {}
         }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.rejectedAttempt?.kind == .invalid)
        #expect(result.rejectedAttempt?.detail == "conflicting analysisUTCTimestamp and lighthouseResult.fetchTime")
        #expect(result.isTransient == false)
    }

    @Test("a Lighthouse result without any analysis timestamp cannot count as a distinct sample")
    func missingAnalysisTimestampIsInvalid() {
        let data = Data(#"""
        {"lighthouseResult": {
          "categories": {"performance": {"score": 0.9}},
          "audits": {"largest-contentful-paint": {"numericValue": 900.0}}
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.rejectedAttempt?.kind == .invalid)
        #expect(result.rejectedAttempt?.detail == "no analysis timestamp in response")
        #expect(result.isTransient == false)
    }

    @Test("a PSI quota error envelope records detail and is transient")
    func parsesPageSpeedErrorEnvelope() {
        let data = Data(#"""
        {"error": {"code": 429, "status": "RESOURCE_EXHAUSTED",
                   "message": "Quota exceeded for quota metric 'Queries'"}}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data, httpStatus: 429, retryAfter: 20)

        #expect(result.rejectedAttempt?.kind == .failed)
        #expect(result.rejectedAttempt?.detail == "HTTP 429: RESOURCE_EXHAUSTED: Quota exceeded for quota metric 'Queries'")
        #expect(result.isTransient == true)
        #expect(result.retryAfter == 20)
    }

    @Test("Google RPC retry statuses are canonical uppercase tokens, not case-insensitive guesses")
    func googleStatusRequiresCanonicalCase() {
        let data = Data(#"""
        {"error": {"code": 200, "status": "resource_exhausted", "message": "lowercase machine status"}}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data, httpStatus: 200)

        #expect(result.isTransient == false)
    }

    @Test("a PSI 500 carrying an ERRORED_DOCUMENT_REQUEST lighthouseError is permanent, not service overload")
    func lighthouseErrorReasonIsNotRetried() {
        let data = Data(#"""
        {"error": {
          "errors": [{"domain": "lighthouse", "reason": "lighthouseError",
                      "message": "Lighthouse returned error: ERRORED_DOCUMENT_REQUEST"}],
          "code": 500,
          "message": "Lighthouse returned error: ERRORED_DOCUMENT_REQUEST. The document could not be loaded"
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data, httpStatus: 500)

        #expect(result.rejectedAttempt?.kind == .failed)
        #expect(result.rejectedAttempt?.detail == "HTTP 500: Lighthouse returned error: ERRORED_DOCUMENT_REQUEST. The document could not be loaded")
        #expect(result.isTransient == false)
    }

    @Test("a lighthouse domain without Google's exact lighthouseError reason remains ordinary transient 5xx")
    func lighthouseDomainAloneDoesNotSuppressRetry() {
        let data = Data(#"""
        {"error": {
          "errors": [{"domain": "lighthouse", "reason": "backendError", "message": "backend failed"}],
          "code": 500,
          "message": "Backend failure"
        }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data, httpStatus: 500)

        #expect(result.rejectedAttempt?.kind == .failed)
        #expect(result.isTransient == true)
    }

    @Test("a malformed successful PSI response is permanent while a malformed 5xx response is transient")
    func malformedPageSpeedJSONClassification() {
        let permanent = PageSpeedService.parseRunPagespeed(data: Data("not json".utf8))
        let transient = PageSpeedService.parseRunPagespeed(data: Data("not json".utf8), httpStatus: 500)

        #expect(permanent.rejectedAttempt?.detail == "malformed JSON")
        #expect(permanent.isTransient == false)
        #expect(transient.rejectedAttempt?.detail == "HTTP 500: malformed JSON")
        #expect(transient.isTransient == true)
    }

    @Test("a non-2xx PSI response without a recognized error envelope records the HTTP failure")
    func unrecognizedPageSpeedHTTPErrorFails() {
        let result = PageSpeedService.parseRunPagespeed(data: Data(#"{}"#.utf8), httpStatus: 503)
        let missingStatus = PageSpeedService.parseRunPagespeed(data: Data(#"{}"#.utf8), httpStatus: 0)
        let badRequest = PageSpeedService.parseRunPagespeed(data: Data(#"{}"#.utf8), httpStatus: 400)

        #expect(result.rejectedAttempt?.detail == "HTTP 503: request failed")
        #expect(result.isTransient == true)
        #expect(missingStatus.rejectedAttempt?.detail == "no HTTP response: request failed")
        #expect(badRequest.isTransient == false)
    }

    // MARK: - One-shot async runner

    @Test("runPagespeed sends one request through the injected session and parses its response")
    func runPagespeedUsesInjectedSession() async throws {
        GoogleStubURLProtocol.reset()
        GoogleStubURLProtocol.enqueue(200, GoogleVitalsFixtures.completePageSpeedFixture)

        let result = try await PageSpeedService.runPagespeed(
            pageURL: page, strategy: .mobile, apiKey: apiKey,
            session: GoogleStubURLProtocol.session())

        #expect(result.sample?.metrics.performanceScore == 92)
        #expect(GoogleStubURLProtocol.requestCount == 1)
    }

    @Test("cache-participation metadata distinguishes executed Lighthouse failures from transport/service failures")
    func cacheParticipationMetadataIsClassified() {
        let lighthouseErrorData = Data(#"""
        {"error": {"errors": [{"domain": "lighthouse", "reason": "lighthouseError",
          "message": "Lighthouse returned error: NO_SCREENSHOTS. No screenshots were collected"}],
          "code": 500,
          "message": "Lighthouse returned error: NO_SCREENSHOTS. No screenshots were collected"}}
        """#.utf8)
        let overloadData = Data(#"""
        {"error": {"code": 503, "status": "UNAVAILABLE", "message": "backend unavailable"}}
        """#.utf8)

        let timestampedOverloadData = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "error": {"code": 503, "status": "UNAVAILABLE", "message": "backend unavailable"}}
        """#.utf8)
        let malformedTimestampOverloadData = Data(#"""
        {"analysisUTCTimestamp": "not-a-date",
         "error": {"code": 503, "status": "UNAVAILABLE", "message": "backend unavailable"}}
        """#.utf8)

        #expect(PageSpeedService.parseRunPagespeed(data: lighthouseErrorData, httpStatus: 500).cacheableLighthouseResponse == true)
        #expect(PageSpeedService.parseRunPagespeed(data: overloadData, httpStatus: 503).cacheableLighthouseResponse == false)
        #expect(PageSpeedService.parseRunPagespeed(data: timestampedOverloadData, httpStatus: 503).cacheableLighthouseResponse == true)
        // Cache spacing is conservative cache participation, not trust in
        // the malformed timestamp as measurement evidence.
        #expect(PageSpeedService.parseRunPagespeed(data: malformedTimestampOverloadData, httpStatus: 503).cacheableLighthouseResponse == true)
    }

    @Test("runPagespeed reads a seconds-form Retry-After header into the classified outcome")
    func pageSpeedRetryAfterHeaderIsPropagated() async throws {
        GoogleStubURLProtocol.reset()
        GoogleStubURLProtocol.enqueue(
            429,
            #"{"error":{"code":429,"status":"RESOURCE_EXHAUSTED","message":"Quota exceeded"}}"#,
            headers: ["Retry-After": "17"]
        )

        let outcome = try await PageSpeedService.runPagespeed(
            pageURL: page, strategy: .mobile, apiKey: apiKey,
            session: GoogleStubURLProtocol.session())

        #expect(outcome.retryAfter == 17)
        #expect(outcome.isTransient == true)
    }

    @Test("a PSI transport failure becomes a classified failed attempt")
    func pageSpeedTransportFailureIsRecorded() async throws {
        GoogleStubURLProtocol.reset()
        let transport = URLError(.networkConnectionLost)
        GoogleStubURLProtocol.enqueueFailure(transport)

        let result = try await PageSpeedService.runPagespeed(
            pageURL: page, strategy: .desktop, apiKey: apiKey,
            session: GoogleStubURLProtocol.session())

        #expect(result.rejectedAttempt?.kind == .failed)
        #expect(result.rejectedAttempt?.detail == transport.localizedDescription)
        #expect(result.isTransient == true)
    }

    @Test("an uncancelled PSI task records URL cancellation as a non-retryable failed attempt")
    func pageSpeedURLCancellationWithoutTaskCancellationIsRecorded() async throws {
        GoogleStubURLProtocol.reset()
        let cancellation = URLError(.cancelled)
        GoogleStubURLProtocol.enqueueFailure(cancellation)

        let result = try await PageSpeedService.runPagespeed(
            pageURL: page, strategy: .mobile, apiKey: apiKey,
            session: GoogleStubURLProtocol.session())

        #expect(result.rejectedAttempt?.kind == .failed)
        #expect(result.rejectedAttempt?.detail == cancellation.localizedDescription)
        #expect(result.isTransient == false)
    }

    @Test("vendor error-envelope detail is bounded concise text rather than a raw diagnostic blob")
    func errorEnvelopeDetailIsBounded() throws {
        // Real newlines and repeated spaces in the vendor prose — a literal
        // backslash-n would leave the collapse logic unexercised.
        let giantMessage = String(repeating: "quota  narrative\nwith noise ", count: 80)
        let object: [String: Any] = ["error": ["code": 429, "status": "RESOURCE_EXHAUSTED", "message": giantMessage]]
        let data = try! JSONSerialization.data(withJSONObject: object)

        let result = PageSpeedService.parseRunPagespeed(data: data, httpStatus: 429)

        let attempt = try #require(result.rejectedAttempt)
        #expect(attempt.kind == .failed)
        #expect(attempt.detail.count <= 250)
        #expect(!attempt.detail.isEmpty)
        #expect(!attempt.detail.contains("\n"))
        #expect(!attempt.detail.contains("  "))
    }

    @Test("a Lighthouse runtime-error message is bounded concise detail rather than raw vendor prose")
    func runtimeErrorDetailIsBounded() throws {
        let giantMessage = String(repeating: "document   loading\nfailed verbosely ", count: 90)
        let object: [String: Any] = [
            "analysisUTCTimestamp": "2026-12-10T12:00:00Z",
            "lighthouseResult": ["runtimeError": ["code": "ERRORED_DOCUMENT_REQUEST", "message": giantMessage]],
        ]
        let data = try! JSONSerialization.data(withJSONObject: object)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        let attempt = try #require(result.rejectedAttempt)
        #expect(attempt.kind == .invalid)
        #expect(attempt.detail.count <= 250)
        #expect(!attempt.detail.isEmpty)
        #expect(!attempt.detail.contains("\n"))
        #expect(!attempt.detail.contains("  "))
    }
}
