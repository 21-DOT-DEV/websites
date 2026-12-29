//
//  GoogleVitalsLiveVerificationTests.swift
//  UtilLibTests
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Testing
import UtilLib

/// Manual live proof for the Google measurement assumptions that fixtures
/// cannot prove. These tests are skipped unless `RUN_LIVE_GOOGLE_CHECK=1`;
/// when enabled they resolve the real Google key through `CredentialStore`,
/// never print it, and make only a small number of API calls. The PSI proof
/// intentionally waits through the one-minute server-cache window, so it is
/// a maintainer-run verification rather than part of the default suite.
@Suite("Vitals — live Google verification", .serialized)
struct VitalsGoogleLiveVerificationTests {

    private static let cacheSpacingSeconds: TimeInterval = 61

    /// Proves the cache fact the coordinator relies on — a request spaced
    /// from the repeated response's completion by the coordinator's
    /// conservative 61-second policy is distinct evidence — while
    /// reporting what an immediate repeat does. Replay is probabilistic
    /// across Google's distributed frontends, not guaranteed: immediate
    /// repeats have been observed both carrying the byte-identical
    /// analysis instant and re-analyzing fresh within the nominal cache
    /// window (verified 2026-12-29). The asymmetry is safe in both
    /// directions — a replay is a cache convenience, a fresh analysis is
    /// never a threat — so the immediate behavior is an observation, not
    /// an invariant. Override the measured page with `LIVE_PSI_TEST_URL`
    /// when a lighter authorized page is preferable; the default is the
    /// production site's small home page. This costs three PSI API calls
    /// — up to three fresh analyses when nothing replays — and can take
    /// several minutes if Lighthouse itself is slow.
    @Test(
        "live PSI cache observation and spaced-evidence proof",
        .enabled(
            if: ProcessInfo.processInfo.environment["RUN_LIVE_GOOGLE_CHECK"] == "1",
            "live Google check — set RUN_LIVE_GOOGLE_CHECK=1 (uses real API quota and waits through the PSI cache window)"
        )
    )
    func livePageSpeedCacheAndDistinctnessProof() async throws {
        let environment = ProcessInfo.processInfo.environment
        let apiKey = try await CredentialStore.resolve(.googleAPIKey)
        let page = environment["LIVE_PSI_TEST_URL"] ?? "https://21.dev/"

        let first = try await requireSample(
            PageSpeedService.runPagespeed(
                pageURL: page, strategy: .mobile, apiKey: apiKey
            ),
            label: "initial PSI analysis"
        )
        let immediate = try await requireSample(
            PageSpeedService.runPagespeed(
                pageURL: page, strategy: .mobile, apiKey: apiKey
            ),
            label: "immediate repeated PSI analysis"
        )
        let repeatedCompletedAt = Date()

        let firstInstant = try requireAnalysisInstant(
            first.analysisTimestamp,
            label: "initial PSI analysis"
        )
        let immediateInstant = try requireAnalysisInstant(
            immediate.analysisTimestamp,
            label: "immediate repeated PSI analysis"
        )
        // Observation, not a gate: replay is probabilistic across
        // Google's distributed frontends. An immediate repeat may carry
        // the first analysis instant (cache hit) or a fresh one (miss)
        // — neither direction is guaranteed, and neither threatens the
        // measurement, whose samples are always spaced.
        print(
            "PSI immediate-replay observation: replayed=\(immediateInstant == firstInstant)"
        )

        let elapsed = Date().timeIntervalSince(repeatedCompletedAt)
        let remaining = Self.cacheSpacingSeconds - elapsed
        if remaining > 0 {
            try await Task.sleep(for: .milliseconds(Int64((remaining * 1_000).rounded(.up))))
        }

        let spaced = try await requireSample(
            PageSpeedService.runPagespeed(
                pageURL: page, strategy: .mobile, apiKey: apiKey
            ),
            label: "cache-spaced PSI analysis"
        )
        let spacedInstant = try requireAnalysisInstant(
            spaced.analysisTimestamp,
            label: "cache-spaced PSI analysis"
        )
        // The invariant the measurement depends on: the spaced request is
        // distinct evidence from everything that came before it — the
        // first analysis and the immediate repeat alike, since the 61
        // seconds are counted from the repeat's completion.
        #expect(
            spacedInstant != firstInstant,
            "the PSI request spaced by 61 seconds still carried the first analysis instant"
        )
        #expect(
            spacedInstant != immediateInstant,
            "the PSI request spaced by 61 seconds still carried the immediate analysis instant"
        )

        // Timestamp-distinctness is necessary but not sufficient. Report the
        // stronger observation for operator review without failing the proof:
        // genuine stability and a timestamp-changing replay are not separable
        // from the client side.
        print(
            "PSI spaced-evidence comparison: matchesFirst=\(sameEvidenceApartFromTimestamp(spaced, first)), "
                + "matchesImmediate=\(sameEvidenceApartFromTimestamp(spaced, immediate))"
        )
    }

    /// Parses real CrUX records for all three queried populations on an
    /// eligible origin and proves that a no-data origin produces exactly the
    /// canonical machine-readable 404 shape treated as `insufficient`.
    /// Override `LIVE_CRUX_ORIGIN` with another eligible origin if needed;
    /// override `LIVE_CRUX_MISSING_ORIGIN` with a controlled no-data origin
    /// when available.
    @Test(
        "live CrUX form-factor parsing and canonical no-data proof",
        .enabled(
            if: ProcessInfo.processInfo.environment["RUN_LIVE_GOOGLE_CHECK"] == "1",
            "live Google check — set RUN_LIVE_GOOGLE_CHECK=1 (uses real API quota)"
        )
    )
    func liveCruxPopulationAndCanonicalNoDataProof() async throws {
        let environment = ProcessInfo.processInfo.environment
        let apiKey = try await CredentialStore.resolve(.googleAPIKey)
        let origin = environment["LIVE_CRUX_ORIGIN"] ?? "https://web.dev"
        var sawAvailableRecord = false

        for formFactor in [CruxOriginResult.FormFactor.all, .phone, .desktop] {
            let outcome = try await CruxService.queryRecord(
                origin: origin,
                formFactor: formFactor,
                apiKey: apiKey
            )
            let result = try requireNonError(outcome, label: "\(formFactor.rawValue) CrUX query")
            #expect(result.origin == origin)
            #expect(result.formFactor == formFactor)

            if result.status == .available {
                sawAvailableRecord = true
                #expect(
                    result.collectionPeriod != nil,
                    "an available live CrUX record omitted its collection-period provenance"
                )
                #expect(
                    [
                        result.p75?.lcpMs,
                        result.p75?.inpMs,
                        result.p75?.cls,
                        result.p75?.fcpMs,
                        result.p75?.ttfbMs,
                    ].contains { $0 != nil },
                    "an available live CrUX record contained no usable p75 metric"
                )
            }
        }

        #expect(
            sawAvailableRecord,
            "the configured live CrUX origin had no available aggregate, phone, or desktop record"
        )

        let missingOrigin = environment["LIVE_CRUX_MISSING_ORIGIN"]
            ?? "https://vitals-no-data-21-dev-check.example.com"
        let missingOutcome = try await CruxService.queryRecord(
            origin: missingOrigin,
            formFactor: .all,
            apiKey: apiKey
        )
        switch missingOutcome.result.status {
        case .insufficient:
            break
        case .available:
            throw LiveGoogleProofFailure("the configured no-data origin unexpectedly had CrUX data")
        case .error:
            throw LiveGoogleProofFailure(
                "the canonical no-data CrUX query errored: \(missingOutcome.result.detail ?? "no detail")"
            )
        }
    }

    /// Compare the live responses using the same retained evidence vector
    /// the coordinator fingerprints. This is observational output, not an
    /// assertion: exact repetition after cache spacing is evidence to review,
    /// not proof by itself that the measurement run is invalid.
    private func sameEvidenceApartFromTimestamp(
        _ lhs: PageSpeedRunEvidence,
        _ rhs: PageSpeedRunEvidence
    ) -> Bool {
        PageSpeedEvidenceDistinctness.sameEvidenceApartFromTimestamp(lhs, rhs)
    }

    private func requireAnalysisInstant(_ timestamp: String, label: String) throws -> Date {
        let integral = ISO8601DateFormatter()
        if let date = integral.date(from: timestamp) { return date }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: timestamp) { return date }
        throw LiveGoogleProofFailure("\(label) carried invalid ISO8601 timestamp '\(timestamp)'")
    }

    private func requireSample(
        _ outcome: PageSpeedAttemptOutcome,
        label: String
    ) throws -> PageSpeedRunEvidence {
        if let sample = outcome.sample { return sample }
        throw LiveGoogleProofFailure(
            "\(label) was rejected: \(outcome.rejectedAttempt?.detail ?? "no detail")"
        )
    }

    private func requireNonError(
        _ outcome: CruxQueryOutcome,
        label: String
    ) throws -> CruxOriginResult {
        guard outcome.result.status != .error else {
            throw LiveGoogleProofFailure(
                "\(label) errored: \(outcome.result.detail ?? "no detail")"
            )
        }
        return outcome.result
    }
}

private struct LiveGoogleProofFailure: Error, CustomStringConvertible {
    var description: String

    init(_ description: String) {
        self.description = description
    }
}
