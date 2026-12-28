//
//  GoogleVitalsCancellationTests.swift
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

/// Cancellation coverage for the Google services. Cancelling a task group
/// before adding its child deterministically covers preflight cancellation;
/// the gate-driven tests cancel after a request reaches the sentinel protocol,
/// covering in-flight cancellation without introducing cross-suite stub state.
@Suite("Vitals — Google vitals cancellation", .serialized)
struct VitalsGoogleVitalsCancellationTests {

    private let page = "https://21.dev/packages/"
    private let origin = "https://21.dev"
    private let apiKey = "google-test-key"

    @Test("a pre-cancelled PSI task throws before sending its request")
    func preCancelledPageSpeedDoesNotSendRequest() async {
        CancelledRequestSentinelURLProtocol.reset()

        await #expect(throws: CancellationError.self) {
            try await withThrowingTaskGroup(of: Void.self) { group in
                group.cancelAll()
                group.addTask {
                    _ = try await PageSpeedService.runPagespeed(
                        pageURL: page, strategy: .mobile, apiKey: apiKey,
                        session: CancelledRequestSentinelURLProtocol.session())
                }
                _ = try await group.next()
            }
        }

        #expect(CancelledRequestSentinelURLProtocol.requestCount == 0)
    }

    @Test("a pre-cancelled CrUX task throws before sending its request")
    func preCancelledCruxDoesNotSendRequest() async {
        CancelledRequestSentinelURLProtocol.reset()

        await #expect(throws: CancellationError.self) {
            try await withThrowingTaskGroup(of: Void.self) { group in
                group.cancelAll()
                group.addTask {
                    _ = try await CruxService.queryRecord(
                        origin: origin, apiKey: apiKey,
                        session: CancelledRequestSentinelURLProtocol.session())
                }
                _ = try await group.next()
            }
        }

        #expect(CancelledRequestSentinelURLProtocol.requestCount == 0)
    }

    @Test("a PSI task cancelled in flight throws instead of recording a gap")
    func inFlightPageSpeedCancellationPropagates() async {
        CancelledRequestSentinelURLProtocol.reset()
        let gate = CancellationGate(failure: URLError(.cancelled))
        CancelledRequestSentinelURLProtocol.suspendNextResponse(using: gate)

        let task = Task {
            try await PageSpeedService.runPagespeed(
                pageURL: page, strategy: .mobile, apiKey: apiKey,
                session: CancelledRequestSentinelURLProtocol.session())
        }
        let didStart = await gate.waitForStart()
        task.cancel()
        gate.allowResponse()

        #expect(didStart)
        await #expect(throws: CancellationError.self) {
            _ = try await task.value
        }
        #expect(CancelledRequestSentinelURLProtocol.requestCount == 1)
    }

    @Test("a CrUX task cancelled in flight throws instead of recording a gap")
    func inFlightCruxCancellationPropagates() async {
        CancelledRequestSentinelURLProtocol.reset()
        let gate = CancellationGate(failure: URLError(.cancelled))
        CancelledRequestSentinelURLProtocol.suspendNextResponse(using: gate)

        let task = Task {
            try await CruxService.queryRecord(
                origin: origin, apiKey: apiKey,
                session: CancelledRequestSentinelURLProtocol.session())
        }
        let didStart = await gate.waitForStart()
        task.cancel()
        gate.allowResponse()

        #expect(didStart)
        await #expect(throws: CancellationError.self) {
            _ = try await task.value
        }
        #expect(CancelledRequestSentinelURLProtocol.requestCount == 1)
    }
}

/// Coordinates a request that has started with a response that the test
/// releases only after cancelling the task under measurement. Polling uses
/// lock-protected state and suspending sleeps, so the test never blocks a
/// Swift concurrency worker thread while waiting for URL loading machinery.
private final class CancellationGate: Sendable {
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

/// Counts any request that escaped cancellation handling. The suite is
/// serialized because this count is shared by its tests; no other suite uses
/// this protocol.
private final class CancelledRequestSentinelURLProtocol: URLProtocol {
    nonisolated(unsafe) private(set) static var requestCount = 0
    nonisolated(unsafe) private static var responseGate: CancellationGate?

    static func reset() {
        requestCount = 0
        responseGate = nil
    }

    static func suspendNextResponse(using gate: CancellationGate) {
        responseGate = gate
    }

    static func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [CancelledRequestSentinelURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.requestCount += 1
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
        client?.urlProtocol(self, didFailWithError: URLError(.networkConnectionLost))
    }

    override func stopLoading() {}
}
