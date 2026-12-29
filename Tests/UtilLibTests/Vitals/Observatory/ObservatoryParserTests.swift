//
//  ObservatoryParserTests.swift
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

/// `ObservatoryService` REST response parsers — success, `FAILED`,
/// and error-envelope fixtures mapped without touching the network
/// (T008/T009).
@Suite("Vitals — ObservatoryService parsers")
struct VitalsObservatoryParserTests {

    // MARK: Availabilities parsing (FR-001)

    @Test("availabilities parses plan, remaining tests, and region values")
    func parsesAvailabilities() throws {
        let data = Data(#"""
        {"success": true, "result": {
          "quota": {"plan": "free", "remainingTests": 5, "remainingSchedules": 1},
          "regions": [{"label": "Iowa, USA", "value": "us-central1"},
                      {"label": "South Carolina, USA", "value": "us-east1"}]
        }, "errors": [], "messages": []}
        """#.utf8)
        let availability = try ObservatoryService.parseAvailabilities(data: data)
        #expect(availability.plan == "free")
        #expect(availability.remainingTests == 5)
        #expect(availability.regions == ["us-central1", "us-east1"])
    }

    @Test("availabilities falls back to regionsPerPlan[plan] when regions is absent")
    func parsesAvailabilitiesPerPlanFallback() throws {
        let data = Data(#"""
        {"success": true, "result": {
          "quota": {"plan": "pro", "remainingTests": 40},
          "regionsPerPlan": {"pro": [{"label": "Oregon, USA", "value": "us-west1"}],
                             "free": [{"label": "Iowa, USA", "value": "us-central1"}]}
        }, "errors": []}
        """#.utf8)
        let availability = try ObservatoryService.parseAvailabilities(data: data)
        #expect(availability.regions == ["us-west1"])
    }

    @Test("availabilities error envelope throws code-plus-message")
    func parsesAvailabilitiesError() throws {
        let data = Data(#"""
        {"success": false, "errors": [{"code": 9109, "message": "Invalid access token"}], "messages": []}
        """#.utf8)
        #expect(throws: ObservatoryError.self) {
            try ObservatoryService.parseAvailabilities(data: data, httpStatus: 403)
        }
        do {
            _ = try ObservatoryService.parseAvailabilities(data: data, httpStatus: 403)
            Issue.record("expected apiError")
        } catch ObservatoryError.apiError(_, let message) {
            #expect(message.contains("9109"))
            #expect(message.contains("Invalid access token"))
        } catch {
            Issue.record("expected apiError, got \(error)")
        }
    }

    // MARK: Test trigger + poll parsing

    @Test("start-test parses the new test id from result.id")
    func parsesTestID() throws {
        let data = Data(#"{"success": true, "result": {"id": "f174e90a-fafe-4643-bbbc-4a0ed4fc8415"}, "errors": []}"#.utf8)
        #expect(try ObservatoryService.parseTestID(data: data) == "f174e90a-fafe-4643-bbbc-4a0ed4fc8415")
    }

    @Test("a complete test yields both reports' metrics, the reported region, and isComplete")
    func parsesCompleteTestResult() throws {
        let data = Data(#"""
        {"success": true, "result": {
          "id": "t1",
          "region": {"label": "Iowa, USA", "value": "us-central1"},
          "mobileReport": {"state": "COMPLETE", "lcp": 1840.0, "cls": 0.02, "tbt": 120.0,
                           "fcp": 910.0, "si": 1450.0, "ttfb": 380.0, "performanceScore": 92,
                           "jsonReportUrl": "https://api.cloudflare.com/example/mobile.json"},
          "desktopReport": {"state": "COMPLETE", "lcp": 700.0, "cls": 0.0, "tbt": 40.0,
                            "fcp": 400.0, "si": 800.0, "ttfb": 200.0, "performanceScore": 99,
                            "jsonReportUrl": "https://api.cloudflare.com/example/desktop.json"}
        }, "errors": []}
        """#.utf8)
        let result = try ObservatoryService.parseTestResult(data: data)
        #expect(result.testId == "t1")
        #expect(result.region == "us-central1")
        #expect(result.isComplete)
        #expect(result.mobile.metrics?.lcpMs == 1840)
        #expect(result.mobile.metrics?.performanceScore == 92)
        #expect(result.desktop.metrics?.ttfbMs == 200)
        #expect(result.mobile.error == nil)
        #expect(result.mobile.jsonReportUrl == "https://api.cloudflare.com/example/mobile.json")
        #expect(result.desktop.jsonReportUrl == "https://api.cloudflare.com/example/desktop.json")
    }

    @Test("the older COMPLETED spelling is terminal and yields metrics")
    func parsesCompletedSpelling() throws {
        let data = Data(#"""
        {"success": true, "result": {
          "id": "t1-completed",
          "mobileReport": {"state": "COMPLETED", "lcp": 900.0, "performanceScore": 88},
          "desktopReport": {"state": "COMPLETED", "lcp": 600.0, "performanceScore": 95}
        }, "errors": []}
        """#.utf8)
        let result = try ObservatoryService.parseTestResult(data: data)
        #expect(result.isComplete)
        #expect(result.mobile.isTerminal)
        #expect(result.mobile.metrics?.lcpMs == 900)
        #expect(result.desktop.metrics?.performanceScore == 95)
    }

    @Test("presigned report URLs are stripped to their unsigned object reference at ingestion")
    func presignedReportURLIsStripped() throws {
        // A presigned URL is a bearer credential for its object —
        // credential-shaped material the spec's data-flow rule keeps out
        // of committed artifacts, and dead weight within minutes anyway.
        let data = Data(#"""
        {"success": true, "result": {
          "id": "t1-signed",
          "mobileReport": {"state": "COMPLETE", "lcp": 900.0, "performanceScore": 88,
                           "jsonReportUrl": "https://speed-api-lighthouse-results-prod.example.r2.cloudflarestorage.com/2026/01/01/report.json?X-Amz-Algorithm=AWS4-HMAC-SHA256&X-Amz-Credential=abcdef&X-Amz-Signature=deadbeef&X-Amz-Expires=600"},
          "desktopReport": {"state": "COMPLETE", "lcp": 600.0, "performanceScore": 95,
                            "jsonReportUrl": "https://speed-api-lighthouse-results-prod.example.r2.cloudflarestorage.com/2026/01/01/report-desktop.json"}
        }, "errors": []}
        """#.utf8)
        let result = try ObservatoryService.parseTestResult(data: data)
        #expect(result.mobile.jsonReportUrl == "https://speed-api-lighthouse-results-prod.example.r2.cloudflarestorage.com/2026/01/01/report.json")
        #expect(result.mobile.jsonReportUrl?.contains("X-Amz") == false)
        // Already-unsigned references pass through untouched.
        #expect(result.desktop.jsonReportUrl == "https://speed-api-lighthouse-results-prod.example.r2.cloudflarestorage.com/2026/01/01/report-desktop.json")
        // The pure transform: query and fragment both terminate the keep.
        #expect(ObservatoryService.strippingVendorCredentials("https://a/b/c") == "https://a/b/c")
        #expect(ObservatoryService.strippingVendorCredentials("https://a/b#frag") == "https://a/b")
        #expect(ObservatoryService.strippingVendorCredentials("https://a/b?q=1#f") == "https://a/b")
        // A degenerate value that is nothing but query string strips to
        // empty — and the parser drops it to nil rather than encoding an
        // empty string that would fail artifact validation.
        #expect(ObservatoryService.strippingVendorCredentials("?X-Amz-Signature=deadbeef").isEmpty)
        let degenerate = Data(#"""
        {"success": true, "result": {
          "id": "t1-degenerate",
          "mobileReport": {"state": "COMPLETE", "lcp": 900.0, "performanceScore": 88,
                           "jsonReportUrl": "?X-Amz-Signature=deadbeef"},
          "desktopReport": {"state": "COMPLETE", "lcp": 600.0, "performanceScore": 95}
        }, "errors": []}
        """#.utf8)
        let degenerateResult = try ObservatoryService.parseTestResult(data: degenerate)
        #expect(degenerateResult.mobile.jsonReportUrl == nil)
        #expect(degenerateResult.mobile.metrics != nil)
    }

    @Test("a still-running report keeps the test incomplete without inventing metrics or errors")
    func parsesRunningTestResult() throws {
        let data = Data(#"""
        {"success": true, "result": {
          "id": "t2",
          "mobileReport": {"state": "COMPLETE", "lcp": 1840.0, "performanceScore": 92},
          "desktopReport": {"state": "RUNNING"}
        }, "errors": []}
        """#.utf8)
        let result = try ObservatoryService.parseTestResult(data: data)
        #expect(!result.isComplete)
        #expect(result.desktop.state == "RUNNING")
        #expect(result.desktop.metrics == nil)
        #expect(result.desktop.error == nil)
        #expect(result.mobile.isTerminal)
    }

    @Test("a FAILED report records code-plus-detail per form factor, never dropping the failure")
    func parsesFailedReport() throws {
        let data = Data(#"""
        {"success": true, "result": {
          "id": "t3",
          "mobileReport": {"state": "FAILED",
                           "jsonReportUrl": "https://api.cloudflare.com/example/failed.json",
                           "error": {"code": "NOT_REACHABLE", "detail": "Details: net::ERR_CONNECTION_CLOSED",
                                     "finalDisplayedUrl": "21.dev"}},
          "desktopReport": {"state": "COMPLETE", "lcp": 700.0, "performanceScore": 99}
        }, "errors": []}
        """#.utf8)
        let result = try ObservatoryService.parseTestResult(data: data)
        #expect(result.isComplete)   // both terminal — COMPLETE and FAILED
        #expect(result.mobile.state == "FAILED")
        #expect(result.mobile.metrics == nil)
        #expect(result.mobile.error == "NOT_REACHABLE: Details: net::ERR_CONNECTION_CLOSED")
        #expect(result.mobile.jsonReportUrl == "https://api.cloudflare.com/example/failed.json")
        #expect(result.desktop.metrics?.performanceScore == 99)
    }

    @Test("an explicit 'error': null does not void a complete report's metrics")
    func parsesNullErrorAsAbsent() throws {
        // An explicit "error": null decodes as absent — a report
        // carrying it still holds valid metrics.
        let data = Data(#"""
        {"success": true, "result": {
          "id": "t4",
          "mobileReport": {"state": "COMPLETE", "error": null, "lcp": 900.0, "performanceScore": 88},
          "desktopReport": {"state": "COMPLETE", "error": null, "lcp": 600.0, "performanceScore": 95}
        }, "errors": []}
        """#.utf8)
        let result = try ObservatoryService.parseTestResult(data: data)
        #expect(result.mobile.metrics?.lcpMs == 900)
        #expect(result.mobile.error == nil)
    }

    @Test("a success:false poll envelope throws the envelope's error text")
    func parsesPollErrorEnvelope() throws {
        let data = Data(#"""
        {"success": false, "errors": [{"code": 7003, "message": "No route for that URI"}], "messages": []}
        """#.utf8)
        #expect(throws: ObservatoryError.self) {
            try ObservatoryService.parseTestResult(data: data, httpStatus: 404)
        }
    }

    @Test("a blank test id is not accepted as attribution evidence")
    func blankTestIDRejected() {
        for result in [
            #"{"success":true,"result":{"id":"   "}}"#,
            #"{"success":true,"result":{"test":{"id":"   "}}}"#,
        ] {
            #expect(throws: ObservatoryError.self) {
                _ = try ObservatoryService.parseTestID(data: Data(result.utf8))
            }
        }

        let poll = Data(#"""
        {"success":true,"result":{"id":"   ","desktopReport":{"state":"COMPLETE"},"mobileReport":{"state":"COMPLETE"}}}
        """#.utf8)
        #expect(throws: ObservatoryError.self) {
            _ = try ObservatoryService.parseTestResult(data: poll)
        }
    }

    @Test("a poll result without a test id throws rather than fabricating an empty one")
    func missingTestIdThrows() {
        let data = Data(#"{"success": true, "result": {}, "errors": []}"#.utf8)
        #expect(throws: ObservatoryError.self) {
            try ObservatoryService.parseTestResult(data: data)
        }
    }

    @Test("a performanceScore of 1 records 1 — not a normalized 100")
    func parsesScoreOfOneVerbatim() throws {
        // The wire scale is a pinned 0–100; a scale heuristic that maps
        // `1` → `100` silently inverts a catastrophic score.
        let data = Data(#"""
        {"success": true, "result": {
          "id": "t5",
          "mobileReport": {"state": "COMPLETE", "lcp": 9000.0, "performanceScore": 1},
          "desktopReport": {"state": "COMPLETE", "performanceScore": 0}
        }, "errors": []}
        """#.utf8)
        let result = try ObservatoryService.parseTestResult(data: data)
        #expect(result.mobile.metrics?.performanceScore == 1)
        #expect(result.desktop.metrics?.performanceScore == 0)
    }

    @Test("success-shaped REST payloads inside failed HTTP responses are not accepted")
    func failedHTTPResponsesCannotCarrySuccessPayloads() {
        let availability = Data(#"""
        {"success": true, "result": {"quota": {"plan": "pro", "remainingTests": 3}}, "errors": []}
        """#.utf8)
        #expect(throws: ObservatoryError.self) {
            _ = try ObservatoryService.parseAvailabilities(data: availability, httpStatus: 500)
        }

        let started = Data(#"""
        {"success": true, "result": {"id": "t-http-error"}, "errors": []}
        """#.utf8)
        #expect(throws: ObservatoryError.self) {
            _ = try ObservatoryService.parseTestID(data: started, httpStatus: 500)
        }

        let poll = Data(#"""
        {"success": true, "result": {"id": "t-http-error",
          "mobileReport": {"state": "COMPLETE", "performanceScore": 90}}, "errors": []}
        """#.utf8)
        #expect(throws: ObservatoryError.self) {
            _ = try ObservatoryService.parseTestResult(data: poll, httpStatus: 500)
        }
    }

    @Test("an empty error object records no error text rather than the report state")
    func parsesEmptyErrorObject() throws {
        let data = Data(#"""
        {"success": true, "result": {
          "id": "t6",
          "mobileReport": {"state": "FAILED", "error": {}}
        }, "errors": []}
        """#.utf8)
        let result = try ObservatoryService.parseTestResult(data: data)
        #expect(result.mobile.state == "FAILED")
        #expect(result.mobile.error == nil)
    }

    @Test("empty-string error fields mean 'nothing reported', not an error")
    func parsesEmptyStringErrorFields() throws {
        for errorJSON in [#""code": """#, #""detail": """#] {
            let data = Data("""
            {"success": true, "result": {"id": "t8",
              "mobileReport": {"state": "COMPLETE", "performanceScore": 90,
                "lcp": 900.0, "error": {\(errorJSON)}}}, "errors": []}
            """.utf8)
            let result = try ObservatoryService.parseTestResult(data: data)
            #expect(result.mobile.error == nil)
            #expect(result.mobile.metrics?.lcpMs == 900)
        }
        // A real code beside an empty detail joins without the stray ":".
        let data = Data(#"""
        {"success": true, "result": {"id": "t9",
          "mobileReport": {"state": "FAILED", "error": {"code": "1001", "detail": ""}}}, "errors": []}
        """#.utf8)
        #expect(try ObservatoryService.parseTestResult(data: data).mobile.error == "1001")
    }

    @Test("an empty error object on a COMPLETE report keeps its metrics")
    func parsesCompleteWithEmptyError() throws {
        let data = Data(#"""
        {"success": true, "result": {
          "id": "t8",
          "mobileReport": {"state": "COMPLETE", "error": {}, "lcp": 900.0, "performanceScore": 88}
        }, "errors": []}
        """#.utf8)
        let result = try ObservatoryService.parseTestResult(data: data)
        #expect(result.mobile.metrics?.lcpMs == 900)
        #expect(result.mobile.error == nil)
    }

    @Test("a numeric report error code joins into the recorded error text")
    func parsesNumericErrorCode() throws {
        let data = Data(#"""
        {"success": true, "result": {
          "id": "t9",
          "mobileReport": {"state": "FAILED", "error": {"code": 1001, "detail": "boom"}}
        }, "errors": []}
        """#.utf8)
        let result = try ObservatoryService.parseTestResult(data: data)
        #expect(result.mobile.error == "1001: boom")
    }

    @Test("a code-only REST error contributes its code to the thrown message")
    func parsesCodeOnlyErrorEnvelope() {
        let data = Data(#"{"success": false, "errors": [{"code": 9109}], "messages": []}"#.utf8)
        do {
            _ = try ObservatoryService.parseAvailabilities(data: data, httpStatus: 403)
            Issue.record("expected apiError")
        } catch ObservatoryError.apiError(_, let message) {
            #expect(message.contains("9109"))
        } catch {
            Issue.record("expected apiError, got \(error)")
        }
        // Empty-string fields mean "nothing reported" — the generic
        // HTTP-status fallback wins over a blank code: message join.
        let emptyFields = Data(#"{"success": false, "errors": [{"code": "", "message": ""}]}"#.utf8)
        do {
            _ = try ObservatoryService.parseAvailabilities(data: emptyFields, httpStatus: 403)
            Issue.record("expected apiError")
        } catch ObservatoryError.apiError(_, let message) {
            #expect(message.contains("HTTP 403"))
        } catch {
            Issue.record("expected apiError, got \(error)")
        }
    }

    @Test("negative Observatory metric values are absent rather than impossible measurements")
    func negativeMetricsAreAbsent() throws {
        let data = Data(#"""
        {"success":true,"result":{"id":"t-negative",
          "mobileReport":{"state":"COMPLETE","lcp":-1,"cls":-0.1,"performanceScore":90},
          "desktopReport":{"state":"COMPLETE","lcp":100,"performanceScore":90}}}
        """#.utf8)

        let result = try ObservatoryService.parseTestResult(data: data)

        #expect(result.mobile.metrics?.lcpMs == nil)
        #expect(result.mobile.metrics?.cls == nil)
        #expect(result.desktop.metrics?.lcpMs == 100)
    }

    @Test("an out-of-range Observatory performanceScore is absent rather than corrupting the artifact scale")
    func outOfRangePerformanceScoreIsAbsent() throws {
        let data = Data(#"""
        {"success": true, "result": {
          "id": "t-out-of-range",
          "mobileReport": {"state": "COMPLETE", "performanceScore": 120},
          "desktopReport": {"state": "COMPLETE", "performanceScore": -1}
        }, "errors": []}
        """#.utf8)

        let result = try ObservatoryService.parseTestResult(data: data)

        #expect(result.mobile.metrics?.performanceScore == nil)
        #expect(result.desktop.metrics?.performanceScore == nil)
    }

    @Test("out-of-range numbers degrade to nil rather than trapping the parsers")
    func oversizedNumbers() throws {
        // 1e300 is valid JSON; `Int.init(Double)` would trap on it —
        // the "never throws" parsers must degrade instead.
        let avail = Data(#"""
        {"success": true, "result": {"quota": {"plan": "pro", "remainingTests": 1e300}}}
        """#.utf8)
        let availability = try ObservatoryService.parseAvailabilities(data: avail)
        #expect(availability.plan == "pro")
        #expect(availability.remainingTests == nil)

        let settingsData = Data(#"""
        {"data": {"viewer": {"zones": [{"settings": {"httpRequestsAdaptiveGroups":
          {"enabled": true, "availableFields": [], "maxDuration": 1e300}}}]}}}
        """#.utf8)
        let settings = try ObservatoryService.parseDatasetSettings(data: settingsData)
        #expect(settings.maxDurationSeconds == nil)
        #expect(settings.resolvedWindowDays(requested: 28) == 28)

        let edge = Data(#"""
        {"data": {"viewer": {"zones": [{"httpRequestsAdaptiveGroups":
          [{"count": 1e300, "quantiles": {"edgeTimeToFirstByteMsP50": 20.0}}]}]}}}
        """#.utf8)
        let edgeResult = ObservatoryService.parseEdgeTtfb(data: edge, host: "21.dev", windowDays: 28)
        // The overflowing count cannot be represented, and quantiles without
        // their request count are not auditable edge evidence.
        #expect(edgeResult.status == .unavailable)
        #expect(edgeResult.sampleCount == nil)
        #expect(edgeResult.p50Ms == nil)

        let poll = Data(#"""
        {"success": true, "result": {"id": "t7",
          "mobileReport": {"state": "COMPLETE", "performanceScore": 1e300}}, "errors": []}
        """#.utf8)
        #expect(try ObservatoryService.parseTestResult(data: poll)
            .mobile.metrics?.performanceScore == nil)
    }

    @Test("malformed JSON surfaces as ObservatoryError on every throwing parser")
    func malformedJSONThrowsObservatoryError() {
        let garbage = Data(#"{"truncated":"#.utf8)
        #expect(throws: ObservatoryError.self) {
            try ObservatoryService.parseAvailabilities(data: garbage)
        }
        #expect(throws: ObservatoryError.self) {
            try ObservatoryService.parseTestID(data: garbage)
        }
        #expect(throws: ObservatoryError.self) {
            try ObservatoryService.parseTestResult(data: garbage)
        }
        #expect(throws: ObservatoryError.self) {
            try ObservatoryService.parseDatasetSettings(data: garbage)
        }
    }

    @Test("a FAILED report's vendor detail is collapsed to one concise line")
    func failedReportDetailCollapsed() throws {
        let data = Data(#"""
        {"success": true, "result": {
          "id": "t5",
          "mobileReport": {"state": "FAILED",
                           "error": {"code": "NOT_REACHABLE", "detail": "first line\nsecond line   spaced"}},
          "desktopReport": {"state": "COMPLETE", "lcp": 700.0, "performanceScore": 99}
        }, "errors": []}
        """#.utf8)
        let result = try ObservatoryService.parseTestResult(data: data)
        #expect(result.mobile.error == "NOT_REACHABLE: first line second line spaced")
    }

    @Test("a pathological vendor detail is capped rather than committed whole")
    func failedReportDetailCapped() throws {
        let detail = String(repeating: "d", count: 400)
        let json = "{\"success\": true, \"result\": {\"id\": \"t6\", \"mobileReport\": {\"state\": \"FAILED\", \"error\": {\"code\": \"ERR\", \"detail\": \"\(detail)\"}}, \"desktopReport\": {\"state\": \"COMPLETE\", \"lcp\": 700.0, \"performanceScore\": 99}}, \"errors\": []}"
        let result = try ObservatoryService.parseTestResult(data: Data(json.utf8))
        let error = try #require(result.mobile.error)
        #expect(error.count == 240)
        #expect(error.hasSuffix("…"))
    }

    @Test("an error envelope's vendor message is collapsed to one concise line")
    func envelopeErrorCollapsed() throws {
        let data = Data(#"""
        {"success": false, "errors": [{"code": 9109, "message": "first line\nsecond   line"}], "messages": []}
        """#.utf8)
        do {
            _ = try ObservatoryService.parseAvailabilities(data: data, httpStatus: 403)
            Issue.record("expected apiError")
        } catch ObservatoryError.apiError(_, let message) {
            #expect(message == "9109: first line second line")
        } catch {
            Issue.record("expected apiError, got \(error)")
        }
    }
}
