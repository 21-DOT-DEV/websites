//
//  ObservatoryOrchestrationTests.swift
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
import Synchronization
import Testing
import UtilLib

/// `ObservatoryService` asynchronous orchestration — chiefly
/// `fetchEdgeTtfb`'s settings probe → window resolution → data query flow
/// (FR-004), plus REST-runner cancellation behavior. Tests use a
/// `URLProtocol` stub so no real network is touched. The suite runs
/// serialized because the stub's response queue is shared state.
@Suite("Vitals — ObservatoryService fetchEdgeTtfb", .serialized)
struct VitalsObservatoryOrchestrationTests {

    private let zone = "023e105f4ecef8ad9ca31a8372d0c353"
    private let token = "cf-token"

    @Test("a disabled dataset short-circuits before the data query")
    func settingsDisabledSkipsDataQuery() async throws {
        StubURLProtocol.reset()
        StubURLProtocol.enqueue(200, #"""
        {"data": {"viewer": {"zones": [{"settings": {"httpRequestsAdaptiveGroups":
          {"enabled": false, "availableFields": []}}}]}}}
        """#)
        let result = try await ObservatoryService.fetchEdgeTtfb(
            zoneID: zone, host: "21.dev", token: token, session: StubURLProtocol.session())
        #expect(result.status == .unavailable)
        #expect(result.detail?.contains("not enabled") == true)
        // Nothing was queried — `windowDays` records 0, not the request.
        #expect(result.windowDays == 0)
        #expect(StubURLProtocol.requestCount == 1)
    }

    @Test("a field list lacking the timing names still sends the data query")
    func reportedFieldsDoNotGate() async throws {
        StubURLProtocol.reset()
        StubURLProtocol.enqueue(200, #"""
        {"data": {"viewer": {"zones": [{"settings": {"httpRequestsAdaptiveGroups":
          {"enabled": true, "availableFields": ["sum_requests"]}}}]}}}
        """#)
        StubURLProtocol.enqueue(200, #"""
        {"data": {"viewer": {"zones": [{"httpRequestsAdaptiveGroups":
          [{"count": 10, "quantiles": {"edgeTimeToFirstByteMsP50": 100.0}}]}]}}}
        """#)
        let result = try await ObservatoryService.fetchEdgeTtfb(
            zoneID: zone, host: "21.dev", token: token, session: StubURLProtocol.session())
        // `availableFields` is diagnostic-only — the data query's own
        // verdict stands in for any inferred field absence.
        #expect(result.status == .available)
        #expect(StubURLProtocol.requestCount == 2)
    }

    @Test("an invalid edge host is rejected before settings or data queries consume quota")
    func invalidEdgeHostPreflightsWithoutQueries() async {
        StubURLProtocol.reset()
        await #expect(throws: ObservatoryError.self) {
            _ = try await ObservatoryService.fetchEdgeTtfb(
                zoneID: zone, host: "21 dev", token: token, session: StubURLProtocol.session())
        }
        #expect(StubURLProtocol.requestCount == 0)
    }

    @Test("a window beyond the artifact's maximum throws before any query is sent")
    func oversizedWindowPreflightsWithoutQueries() async {
        StubURLProtocol.reset()
        await #expect(throws: ObservatoryError.windowDaysExceedsMaximum(29)) {
            _ = try await ObservatoryService.fetchEdgeTtfb(
                zoneID: zone, host: "21.dev", windowDays: 29, token: token,
                session: StubURLProtocol.session())
        }
        #expect(StubURLProtocol.requestCount == 0, "no quota may be spent on a window that can never be stored")
    }

    @Test("task cancellation aborts the edge run rather than recording a fabricated gap")
    func cancellationPropagates() async {
        // Cancellation on the probe and on the data query alike must
        // surface as `CancellationError` — a cancelled baseline run
        // shouldn't write an `unavailable` row for a host that was
        // never given the chance to answer. The gate holds the response
        // until the measuring task itself is cancelled, matching how
        // real URLSession cancellation is observed.
        StubURLProtocol.reset()
        let probeGate = ObservatoryCancellationGate(failure: URLError(.cancelled))
        StubURLProtocol.suspendNextResponse(using: probeGate)
        let probeTask = Task {
            try await ObservatoryService.fetchEdgeTtfb(
                zoneID: zone, host: "21.dev", token: token, session: StubURLProtocol.session())
        }
        #expect(await probeGate.waitForStart())
        probeTask.cancel()
        probeGate.allowResponse()
        await #expect(throws: CancellationError.self) {
            _ = try await probeTask.value
        }
    }

    @Test("URL cancellation in an uncancelled task is recorded as a measurement failure, not run cancellation")
    func urlCancellationWithoutTaskCancellationIsRecorded() async throws {
        // Only task cancellation may abort the run: a URL-level
        // cancellation observed without it is measurement evidence —
        // the same semantic `PageSpeedService` and the REST runners pin.
        // A probe-level cancellation degrades to a recorded probe note
        // with the data query still attempted.
        StubURLProtocol.reset()
        StubURLProtocol.enqueueFailure(URLError(.cancelled))
        StubURLProtocol.enqueue(200, #"""
        {"data": {"viewer": {"zones": [{"httpRequestsAdaptiveGroups":
          [{"count": 10, "quantiles": {"edgeTimeToFirstByteMsP50": 100.0}}]}]}}}
        """#)
        let probeResult = try await ObservatoryService.fetchEdgeTtfb(
            zoneID: zone, host: "21.dev", token: token, session: StubURLProtocol.session())
        #expect(probeResult.status == .available)
        #expect(probeResult.detail?.contains("settings probe") == true)

        // A data-query cancellation in an uncancelled task records
        // `unavailable` rather than aborting the whole run.
        StubURLProtocol.reset()
        StubURLProtocol.enqueue(200, #"""
        {"data": {"viewer": {"zones": [{"settings": {"httpRequestsAdaptiveGroups":
          {"enabled": true, "availableFields": []}}}]}}}
        """#)
        StubURLProtocol.enqueueFailure(URLError(.cancelled))
        let queryResult = try await ObservatoryService.fetchEdgeTtfb(
            zoneID: zone, host: "21.dev", token: token, session: StubURLProtocol.session())
        #expect(queryResult.status == .unavailable)
        #expect(queryResult.detail?.isEmpty == false)
    }

    @Test("a probe note joined with a capped vendor detail stays within the artifact's detail cap")
    func joinedDetailStaysWithinCap() async throws {
        // The probe note and the GraphQL-error detail are each bounded,
        // but their composite can overflow the artifact's 240-character
        // cap — and an over-cap detail fails artifact encoding, taking the
        // run's whole evidence with it.
        StubURLProtocol.reset()
        StubURLProtocol.enqueueFailure(URLError(.cancelled))
        let longMessage = String(repeating: "m", count: 400)
        StubURLProtocol.enqueue(200, "{\"data\": null, \"errors\": [{\"message\": \"" + longMessage + "\"}]}")
        let result = try await ObservatoryService.fetchEdgeTtfb(
            zoneID: zone, host: "21.dev", token: token, session: StubURLProtocol.session())
        #expect(result.status == .unavailable)
        let detail = try #require(result.detail)
        #expect(detail.count <= 240)
        // The refusal the row exists to record leads the composite; when
        // the cap saturates, truncation sacrifices the probe note — window
        // context — ahead of it.
        #expect(detail.hasPrefix(String(repeating: "m", count: 100)))
        #expect(throws: Never.self) {
            _ = try VitalsJSON.encoder.encode(result)
        }
    }

    @Test("the probe note follows the primary detail even when its own text saturates the cap")
    func probeNoteFollowsPrimaryDetail() async throws {
        // The measurement outcome is the primary evidence; the settings-
        // probe note is context about window resolution. A probe failure
        // prepended ahead of a short refusal would eat the whole detail
        // cap and hide the reason the row is unavailable.
        StubURLProtocol.reset()
        StubURLProtocol.enqueueFailure(VerboseTransportError.make( String(repeating: "p", count: 300)))
        StubURLProtocol.enqueue(200, #"{"data": {"viewer": {"zones": [{"httpRequestsAdaptiveGroups": []}]}}}"#)
        let result = try await ObservatoryService.fetchEdgeTtfb(
            zoneID: zone, host: "21.dev", token: token, session: StubURLProtocol.session())
        #expect(result.status == .unavailable)
        let detail = try #require(result.detail)
        #expect(detail.count <= 240)
        #expect(detail.hasPrefix("no data"))
        #expect(detail.contains("settings probe failed"))
        #expect(throws: Never.self) {
            _ = try VitalsJSON.encoder.encode(result)
        }
    }

    @Test("the plan-fields note follows the primary detail when the query refuses")
    func fieldsNoteFollowsPrimaryDetail() async throws {
        // The same priority order governs the plan-fields note: refusal
        // text first, supporting evidence after.
        StubURLProtocol.reset()
        StubURLProtocol.enqueue(200, #"""
        {"data": {"viewer": {"zones": [{"settings": {"httpRequestsAdaptiveGroups":
          {"enabled": true, "availableFields": ["avg_edgeTimeToFirstByteMs"],
           "maxDuration": 259200, "notOlderThan": 2592000}}}]}}}
        """#)
        StubURLProtocol.enqueue(200, "{\"data\": null, \"errors\": [{\"message\": \"" + String(repeating: "m", count: 400) + "\"}]}")
        let result = try await ObservatoryService.fetchEdgeTtfb(
            zoneID: zone, host: "21.dev", token: token, session: StubURLProtocol.session())
        #expect(result.status == .unavailable)
        let detail = try #require(result.detail)
        #expect(detail.count <= 240)
        #expect(detail.hasPrefix(String(repeating: "m", count: 100)))
        #expect(throws: Never.self) {
            _ = try VitalsJSON.encoder.encode(result)
        }
    }

    @Test("a transport-failure composite keeps the query failure ahead of the probe note")
    func transportFailureKeepsPrimaryFirst() async throws {
        // Both legs failing is the catch-path join: the data-query failure
        // explains the unavailable row, so it leads the composite even
        // though the settings probe failed first in time.
        StubURLProtocol.reset()
        StubURLProtocol.enqueueFailure(VerboseTransportError.make( "probe-" + String(repeating: "p", count: 200)))
        StubURLProtocol.enqueueFailure(VerboseTransportError.make( "query-" + String(repeating: "q", count: 200)))
        let result = try await ObservatoryService.fetchEdgeTtfb(
            zoneID: zone, host: "21.dev", token: token, session: StubURLProtocol.session())
        #expect(result.status == .unavailable)
        let detail = try #require(result.detail)
        #expect(detail.count <= 240)
        #expect(detail.hasPrefix("query-"))
        #expect(throws: Never.self) {
            _ = try VitalsJSON.encoder.encode(result)
        }
    }

    @Test("a poll response for a different test id is rejected as attribution corruption")
    func pollTestIDMismatchRejected() async {
        StubURLProtocol.reset()
        StubURLProtocol.enqueue(200, #"""
        {"success":true,"result":{"id":"somebody-elses-test",
          "desktopReport":{"state":"COMPLETE","performanceScore":90},
          "mobileReport":{"state":"COMPLETE","performanceScore":90}}}
        """#)

        await #expect(throws: ObservatoryError.self) {
            _ = try await ObservatoryService.fetchTest(
                zoneID: zone, pageURL: "https://21.dev/", testID: "requested-test",
                token: token, session: StubURLProtocol.session())
        }
    }

    @Test("HTTP 429 becomes a typed rate limit carrying Retry-After")
    func startTestRateLimitCarriesRetryAfter() async {
        StubURLProtocol.reset()
        StubURLProtocol.enqueue(429, #"""
        {"success":false,"errors":[{"code":1001,"message":"too many test starts"}]}
        """#, headers: ["Retry-After": "7"])

        do {
            _ = try await ObservatoryService.startTest(
                zoneID: zone, pageURL: "https://21.dev/", region: "us-central1",
                token: token, session: StubURLProtocol.session())
            Issue.record("expected rateLimited")
        } catch ObservatoryError.rateLimited(let retryAfter, let detail) {
            #expect(retryAfter == 7)
            #expect(detail.contains("too many test starts"))
        } catch {
            Issue.record("expected rateLimited, got \(error)")
        }
    }

    @Test("a cancelled REST availability request throws rather than surfacing as an API failure")
    func restAvailabilityCancellationPropagates() async {
        StubURLProtocol.reset()
        let gate = ObservatoryCancellationGate(failure: URLError(.cancelled))
        StubURLProtocol.suspendNextResponse(using: gate)

        let task = Task {
            try await ObservatoryService.fetchAvailability(
                zoneID: zone,
                token: token,
                session: StubURLProtocol.session()
            )
        }
        let didStart = await gate.waitForStart()
        task.cancel()
        gate.allowResponse()

        #expect(didStart)
        await #expect(throws: CancellationError.self) {
            _ = try await task.value
        }
    }

    @Test("a failed settings probe still sends the data query at the requested window")
    func settingsFailureProceedsAtRequestedWindow() async throws {
        StubURLProtocol.reset()
        StubURLProtocol.enqueue(200, #"{"data": null, "errors": [{"message": "denied"}]}"#)
        StubURLProtocol.enqueue(200, #"""
        {"data": {"viewer": {"zones": [{"httpRequestsAdaptiveGroups": [{
          "count": 10, "quantiles": {"edgeTimeToFirstByteMsP50": 100.0}}]}]}}}
        """#)
        let reference = try #require(ISO8601DateFormatter().date(from: "2026-11-23T12:00:00Z"))
        let result = try await ObservatoryService.fetchEdgeTtfb(
            zoneID: zone, host: "21.dev", token: token,
            session: StubURLProtocol.session(), referenceDate: reference)
        #expect(result.status == .available)
        #expect(result.windowDays == 28)
        #expect(StubURLProtocol.requestCount == 2)
        // The probe failure is recorded, not silently swallowed.
        #expect(result.detail?.contains("settings probe") == true)
        let since = try #require(StubURLProtocol.lastVariable("since"))
        #expect((27...29).contains(Self.wholeDays(between: since, and: reference)))
    }

    @Test("a plan limit clamps the window the data query emits")
    func clampedWindowPropagatesToDataQuery() async throws {
        StubURLProtocol.reset()
        StubURLProtocol.enqueue(200, #"""
        {"data": {"viewer": {"zones": [{"settings": {"httpRequestsAdaptiveGroups":
          {"enabled": true, "availableFields":
            ["sum_requests", "avg_edgeTimeToFirstByteMs"],
           "maxDuration": 259200, "notOlderThan": 2592000}}}]}}}
        """#)
        StubURLProtocol.enqueue(200, #"{"data": {"viewer": {"zones": [{"httpRequestsAdaptiveGroups": []}]}}}"#)
        let reference = try #require(ISO8601DateFormatter().date(from: "2026-11-23T12:00:00Z"))
        let result = try await ObservatoryService.fetchEdgeTtfb(
            zoneID: zone, host: "21.dev", token: token,
            session: StubURLProtocol.session(), referenceDate: reference)
        #expect(result.windowDays == 3)
        #expect(StubURLProtocol.requestCount == 2)
        // Only the plan's timing fields ride the detail — appended
        // after the reason, non-timing names filtered out.
        let detail = try #require(result.detail)
        #expect(detail.hasSuffix("plan reports timing fields: avg_edgeTimeToFirstByteMs"))
        #expect(!detail.contains("sum_requests"))
        // Emitted `since` sits ~3 whole days back — a slack band so the
        // test holds regardless of how day-boundary alignment is fixed.
        let since = try #require(StubURLProtocol.lastVariable("since"))
        #expect((2...4).contains(Self.wholeDays(between: since, and: reference)))
    }

    @Test("a plan field list without timing fields records a bounded note, not the names")
    func fieldsNoteReportsNoneWhenNoTimingFields() async throws {
        StubURLProtocol.reset()
        StubURLProtocol.enqueue(200, #"""
        {"data": {"viewer": {"zones": [{"settings": {"httpRequestsAdaptiveGroups":
          {"enabled": true, "availableFields": ["sum_requests"]}}}]}}}
        """#)
        StubURLProtocol.enqueue(200, #"{"data": {"viewer": {"zones": [{"httpRequestsAdaptiveGroups": []}]}}}"#)
        let result = try await ObservatoryService.fetchEdgeTtfb(
            zoneID: zone, host: "21.dev", token: token,
            session: StubURLProtocol.session())
        let detail = try #require(result.detail)
        #expect(detail.hasSuffix("plan reports none of the queried timing fields"))
        #expect(!detail.contains("sum_requests"))
    }

    @Test("a sub-day requested window skips both calls and records unavailable")
    func subDayWindowSkipsBothQueries() async throws {
        for window in [0, -1] {
            StubURLProtocol.reset()
            let result = try await ObservatoryService.fetchEdgeTtfb(
                zoneID: zone, host: "21.dev", windowDays: window,
                token: token, session: StubURLProtocol.session())
            #expect(result.status == .unavailable)
            #expect(result.windowDays == 0)
            #expect(result.detail == "the requested window is below one day")
            #expect(StubURLProtocol.requestCount == 0)
        }
    }

    @Test("the configured zone ID never reaches recorded vendor detail")
    func zoneIDIsScrubbedFromVendorDetail() async throws {
        // The plan-gate error quotes the zone identifier back verbatim —
        // recorded as evidence it would carry a resolved credential into
        // the committed artifact, which the spec's data-flow rule forbids.
        StubURLProtocol.reset()
        StubURLProtocol.enqueue(200, #"""
        {"data": {"viewer": {"zones": [{"settings": {"httpRequestsAdaptiveGroups":
          {"enabled": true, "availableFields": ["quantiles_originResponseDurationMs"]}}}]}}}
        """#)
        StubURLProtocol.enqueue(200, """
        {"errors": [{"message": "zone '\(zone)' does not have access to the field 'edgetimetofirstbytemsp99' from the path"}], "data": {"viewer": {"zones": []}}}
        """)
        let result = try await ObservatoryService.fetchEdgeTtfb(
            zoneID: zone, host: "21.dev", token: token, session: StubURLProtocol.session())
        #expect(result.status == .unavailable)
        #expect(result.detail?.contains(zone) == false)
        #expect(result.detail?.contains("<zone>") == true)
        // The reason survives the redaction — scrubbed, not silenced.
        #expect(result.detail?.contains("does not have access") == true)
    }

    @Test("a settings-probe vendor error quoting the zone ID is scrubbed end to end")
    func settingsProbeErrorIsScrubbed() async throws {
        // The probe path composes through two caps, so this pins the
        // wiring rather than cap arithmetic: vendor text carrying the ID
        // must reach the artifact scrubbed, with the reason intact.
        StubURLProtocol.reset()
        let filler = String(repeating: "x", count: 100)
        StubURLProtocol.enqueue(200, """
        {"data": null, "errors": [{"message": "\(filler) zone '\(zone)' in path \(filler)"}]}
        """)
        StubURLProtocol.enqueue(200, #"""
        {"data": {"viewer": {"zones": [{"httpRequestsAdaptiveGroups": [{
          "count": 10, "quantiles": {"edgeTimeToFirstByteMsP50": 100.0}}]}]}}}
        """#)
        let result = try await ObservatoryService.fetchEdgeTtfb(
            zoneID: zone, host: "21.dev", token: token, session: StubURLProtocol.session())
        #expect(result.status == .available)
        #expect(result.detail?.contains("settings probe") == true)
        #expect(result.detail?.contains(zone) == false)
        #expect(result.detail?.contains("023e105f") == false)
        #expect(result.detail?.contains("<zone>") == true)
    }

    /// Whole UTC days between a `yyyy-MM-dd` string and a timestamp.
    static func wholeDays(between dateString: String, and date: Date) -> Int {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        guard let day = formatter.date(from: dateString) else { return -1 }
        return Int(date.timeIntervalSince(day) / 86_400)
    }
}

/// Coordinates a started stub request with a failure released only after
/// the task under measurement has been cancelled.
private final class ObservatoryCancellationGate: Sendable {
    let failure: URLError

    private struct State {
        var started = false
        var response: (@Sendable () -> Void)?
    }

    private let state = Mutex(State())

    init(failure: URLError) {
        self.failure = failure
    }

    private var isStarted: Bool {
        state.withLock { $0.started }
    }

    func requestStarted(response: @escaping @Sendable () -> Void) {
        state.withLock {
            $0.started = true
            $0.response = response
        }
    }

    func waitForStart() async -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + .seconds(5)
        while clock.now < deadline {
            if isStarted { return true }
            try? await Task.sleep(for: .milliseconds(1))
        }
        return isStarted
    }

    func allowResponse() {
        let response = state.withLock { state -> (@Sendable () -> Void)? in
            let response = state.response
            state.response = nil
            return response
        }
        response?()
    }
}

/// A transport failure whose description length the test controls —
/// system `URLError` descriptions are fixed short strings, useless for
/// exercising cap-overflow composition. `NSError` with an explicit
/// localized description survives the URLSession error bridge, which a
/// pure Swift `LocalizedError`'s text does not.
private enum VerboseTransportError {
    static func make(_ text: String) -> Error {
        NSError(domain: "VitalsTests", code: 1, userInfo: [NSLocalizedDescriptionKey: text])
    }
}

/// A FIFO `URLProtocol` — replies with the queued `(status, JSON)`
/// responses and records request bodies so tests can assert call
/// count and emitted GraphQL variables with no real network.
private final class StubURLProtocol: URLProtocol {
    // `nonisolated(unsafe)` is sound here only because the suite carries
    // `.serialized` — the queue, counter, and body log are shared mutable
    // state by design, and no test may run while a stub request is live.
    private enum Stub {
        case http(status: Int, body: Data, headers: [String: String])
        case failure(Error)
    }
    nonisolated(unsafe) private static var responses: [Stub] = []
    nonisolated(unsafe) private static var responseGate: ObservatoryCancellationGate?
    nonisolated(unsafe) private(set) static var requestCount = 0
    nonisolated(unsafe) private(set) static var bodies: [LoggedBody] = []

    static func reset() {
        responses = []; responseGate = nil; requestCount = 0; bodies = []
    }

    static func suspendNextResponse(using gate: ObservatoryCancellationGate) {
        responseGate = gate
    }

    static func enqueue(_ status: Int, _ json: String, headers: [String: String] = [:]) {
        responses.append(.http(status: status, body: Data(json.utf8), headers: headers))
    }

    /// Queue a transport-level failure instead of an HTTP response.
    static func enqueueFailure(_ error: Error) {
        responses.append(.failure(error))
    }

    /// The named GraphQL variable from the most recent request body.
    static func lastVariable(_ name: String) -> String? {
        bodies.last?.variables?[name]
    }

    static func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let next = Self.responses.isEmpty
            ? Stub.http(status: 500, body: Data(#"{"errors":[{"message":"unstubbed"}]}"#.utf8), headers: [:])
            : Self.responses.removeFirst()
        Self.requestCount += 1
        if let logged = try? JSONDecoder().decode(LoggedBody.self, from: requestBody(request)) {
            Self.bodies.append(logged)
        }
        if let gate = Self.responseGate {
            Self.responseGate = nil
            // nonisolated(unsafe) is required at this seam: the closure
            // deliberately fires the client callback from the test thread,
            // which the compiler cannot verify against URL loading machinery.
            nonisolated(unsafe) let unsafeSelf = self
            gate.requestStarted {
                unsafeSelf.client?.urlProtocol(unsafeSelf, didFailWithError: gate.failure)
            }
            return
        }
        switch next {
        case .failure(let error):
            client?.urlProtocol(self, didFailWithError: error)
        case .http(let status, let body, let headers):
            if let url = request.url,
               let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: headers) {
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            }
            client?.urlProtocol(self, didLoad: body)
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    override func stopLoading() {}

    /// The `{variables}` slice of an emitted request body, logged per
    /// call for `lastVariable` assertions.
    struct LoggedBody: Decodable {
        var variables: [String: String]?
    }

    /// `httpBody` can migrate to `httpBodyStream` inside URLSession —
    /// read whichever carries the payload.
    private func requestBody(_ request: URLRequest) -> Data {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return Data() }
        var data = Data()
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 16_384)
        defer { buffer.deallocate() }
        stream.open()
        defer { stream.close() }
        while stream.hasBytesAvailable {
            let read = stream.read(buffer, maxLength: 16_384)
            guard read > 0 else { break }
            data.append(buffer, count: read)
        }
        return data
    }
}
