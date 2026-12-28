//
//  ObservatoryLiveVerificationTests.swift
//  UtilLibTests
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Synchronization
import Testing
import UtilLib

/// Manual live proof for Cloudflare Observatory behavior that fixtures and
/// documentation cannot settle: terminal-state spelling, real duration,
/// whether two simultaneous starts are accepted, and how monthly quota is
/// consumed. Skipped unless `RUN_LIVE_CLOUDFLARE_CHECK=1`; credentials are
/// resolved through `CredentialStore` and never printed.
@Suite("Vitals — live Observatory verification", .serialized)
struct VitalsObservatoryLiveVerificationTests {

    /// Starts two real tests together, then collects them through the same
    /// two-phase coordinator production uses. The operation seams wrap the
    /// production service so raw report states can be inspected without
    /// changing the coordinator's behavior. Override the two measured pages
    /// with comma-separated `LIVE_OBSERVATORY_TEST_URLS` when needed.
    @Test(
        "live two-test Observatory behavior proof",
        .enabled(
            if: ProcessInfo.processInfo.environment["RUN_LIVE_CLOUDFLARE_CHECK"] == "1",
            "live Cloudflare check — set RUN_LIVE_CLOUDFLARE_CHECK=1 (starts two real Observatory tests and consumes quota)"
        )
    )
    func liveTwoTestObservatoryProof() async throws {
        let environment = ProcessInfo.processInfo.environment
        let token = try await CredentialStore.resolve(.cloudflareAPIToken)
        let zoneID = try await CredentialStore.resolve(.cloudflareZoneID)
        let pages = try livePages(environment: environment)

        let before = try await ObservatoryService.fetchAvailability(zoneID: zoneID, token: token)
        let recorder = ObservatoryLiveRecorder()
        let coordinator = ObservatoryMeasurementCoordinator(
            zoneID: zoneID,
            token: token,
            startOperation: { page in
                try await ObservatoryService.startTest(
                    zoneID: zoneID,
                    pageURL: page,
                    region: ObservatoryService.defaultRegion,
                    token: token
                )
            },
            collectOperation: { page, testID in
                let result = try await ObservatoryService.fetchTest(
                    zoneID: zoneID,
                    pageURL: page,
                    testID: testID,
                    token: token
                )
                recorder.record(result)
                return result
            }
        )

        let startedAt = Date()
        let startReport = try await coordinator.start(pages: pages)
        guard startReport.failedResults.isEmpty, startReport.deferredPages.isEmpty,
              startReport.startedTests.count == pages.count else {
            throw LiveCloudflareProofFailure(
                "two simultaneous Observatory starts were not both accepted: "
                    + "started=\(startReport.startedTests.count), "
                    + "deferred=\(startReport.deferredPages.count), "
                    + "failed=\(startReport.failedResults.count)"
            )
        }

        let collected = try await coordinator.collect(startReport.startedTests)
        let duration = Date().timeIntervalSince(startedAt)
        let after = try await ObservatoryService.fetchAvailability(zoneID: zoneID, token: token)

        let states = recorder.terminalStateSummary
        #expect(!states.isEmpty, "the live collection seam recorded no report states")
        #expect(
            states.allSatisfy { ["COMPLETE", "COMPLETED", "FAILED"].contains($0) },
            "unexpected live Observatory terminal state spelling: \(states)"
        )
        #expect(
            collected.allSatisfy { $0.error == nil },
            "live Observatory collection did not reach terminal test state: \(collected.map(\.error))"
        )

        guard let remainingBefore = before.remainingTests,
              let remainingAfter = after.remainingTests else {
            throw LiveCloudflareProofFailure(
                "availabilities did not report remainingTests both before and after the live tests"
            )
        }
        let consumed = remainingBefore - remainingAfter
        #expect(
            consumed > 0,
            "two live Observatory tests consumed no reported quota (before \(remainingBefore), after \(remainingAfter))"
        )

        print(
            "Observatory live proof: states=\(states), duration=\(Int(duration.rounded()))s, "
                + "simultaneousStarts=accepted, quota \(remainingBefore)→\(remainingAfter) "
                + "(consumed \(consumed) for 2 tests)"
        )
    }

    private func livePages(environment: [String: String]) throws -> [String] {
        if let configured = environment["LIVE_OBSERVATORY_TEST_URLS"] {
            let pages = configured.split(separator: ",").map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines)
            }.filter { !$0.isEmpty }
            if pages.count == 2 { return pages }
            throw LiveCloudflareProofFailure(
                "LIVE_OBSERVATORY_TEST_URLS must contain exactly two comma-separated page URLs"
            )
        }
        return ["https://21.dev/", "https://docs.21.dev/"]
    }
}

private final class ObservatoryLiveRecorder: Sendable {
    private let states = Mutex<[String]>([])

    func record(_ result: ObservatoryTestResult) {
        guard result.isComplete else { return }
        states.withLock {
            $0.append(result.mobile.state)
            $0.append(result.desktop.state)
        }
    }

    var terminalStateSummary: [String] {
        states.withLock { Array(Set($0)).sorted() }
    }
}

private struct LiveCloudflareProofFailure: Error, CustomStringConvertible {
    let description: String

    init(_ description: String) {
        self.description = description
    }
}
