//
//  GoogleVitalsServices.swift
//  UtilLib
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

// MARK: - GoogleVitalsError

/// Errors from constructing Google PageSpeed Insights or Chrome UX Report
/// requests. HTTP and API failures are represented in measurement outcomes
/// rather than thrown, so a partial baseline remains representable.
public enum GoogleVitalsError: Error, Equatable, Sendable, LocalizedError {
    /// A fixed API endpoint or measured page URL could not be represented as a URL.
    case invalidURL(String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL(let url): return "Cannot build Google vitals request for URL: \(url)"
        }
    }
}

// MARK: - Measurement outcome types

/// How a rejected measurement attempt relates to retrying. Rate limiting is
/// a kind of transient failure, but a distinct one: quota windows pace on
/// the order of a minute or longer, while transport and overload failures
/// recover in seconds — and a key that has exhausted its quota must stop
/// being sent traffic rather than be retried forever.
public enum RejectionClass: String, Sendable, Equatable {
    /// Retrying is never worthwhile — input, credential, or page failure.
    case permanent
    /// Retryable, but not rate limiting — transport or service overload.
    case transient
    /// Retryable rate limiting — HTTP 429 or Google's `RESOURCE_EXHAUSTED`.
    case rateLimited

    /// Whether any bounded retry may be worthwhile.
    public var isTransient: Bool { self != .permanent }
}

/// The result of one PSI HTTP attempt. The service remains a one-shot
/// primitive: it classifies the attempt as retryable or permanent, but a
/// measurement coordinator owns any retry, spacing, and deduplication policy.
public enum PageSpeedAttemptOutcome: Equatable, Sendable {
    /// A timestamped, non-fatal Lighthouse analysis that may contribute
    /// whatever finite metric values it validly produced. The coordinator —
    /// not this one-shot outcome — proves timestamp and exact-evidence distinctness.
    case sample(PageSpeedRunEvidence)
    /// The attempt was rejected. A non-`permanent` classification means a
    /// bounded retry may be worthwhile; it never means success is guaranteed.
    /// `retryAfter` is the server-supplied delay when Google emitted one.
    /// `cacheableLighthouseResponse` means the exact response may participate
    /// in the same server-side analysis cache as a successful run, even when
    /// the error payload carries no usable timestamp.
    case rejected(
        PageSpeedRejectedAttempt,
        classification: RejectionClass,
        retryAfter: TimeInterval?,
        cacheableLighthouseResponse: Bool = false
    )

    /// The accepted sample, when this outcome is `.sample`.
    public var sample: PageSpeedRunEvidence? {
        if case .sample(let sample) = self { sample } else { nil }
    }

    /// The rejection record, when this outcome is `.rejected`.
    public var rejectedAttempt: PageSpeedRejectedAttempt? {
        if case .rejected(let attempt, _, _, _) = self { attempt } else { nil }
    }

    /// Whether the rejection is classified as potentially transient.
    public var isTransient: Bool {
        if case .rejected(_, let classification, _, _) = self { classification.isTransient } else { false }
    }

    /// The rejection's retry classification, when this outcome is `.rejected`.
    public var rejectionClass: RejectionClass? {
        if case .rejected(_, let classification, _, _) = self { classification } else { nil }
    }

    /// Server-supplied retry delay, when present.
    public var retryAfter: TimeInterval? {
        if case .rejected(_, _, let retryAfter, _) = self { retryAfter } else { nil }
    }

    /// Whether the exact response may be replayed by PSI's server-side
    /// analysis cache.
    public var cacheableLighthouseResponse: Bool {
        switch self {
        case .sample:
            return true
        case .rejected(_, _, _, let cacheableLighthouseResponse):
            return cacheableLighthouseResponse
        }
    }
}

/// One CrUX query outcome plus the transport classification the measurement
/// layer needs. The artifact itself remains ``CruxOriginResult``; retry
/// metadata is execution evidence, not measurement data.
public struct CruxQueryOutcome: Equatable, Sendable {
    /// The artifact-shaped query result.
    public let result: CruxOriginResult
    /// How the failure relates to retrying; `.permanent` for successful or
    /// unrecoverable outcomes.
    public let rejectionClass: RejectionClass
    /// Server-supplied retry delay, when present.
    public let retryAfter: TimeInterval?

    /// Whether a bounded retry may be worthwhile.
    public var isTransient: Bool { rejectionClass.isTransient }

    /// Creates a classified CrUX query outcome.
    public init(result: CruxOriginResult, rejectionClass: RejectionClass = .permanent, retryAfter: TimeInterval? = nil) {
        self.result = result
        self.rejectionClass = rejectionClass
        self.retryAfter = retryAfter
    }
}

// MARK: - PageSpeedService

/// Client for Google's PageSpeed Insights `runPagespeed` instrument. The
/// service intentionally reads only Lighthouse lab data: PSI's field-data
/// sections are ignored because CrUX is queried directly.
public enum PageSpeedService {
    /// The canonical v5 endpoint documented by Google's API discovery schema.
    public static let endpoint = "https://pagespeedonline.googleapis.com/pagespeedonline/v5/runPagespeed"

    /// PSI's own analysis can occupy up to 120 seconds. The default session
    /// allows a small network margin and disables client-local caching so a
    /// repeated measurement can never be satisfied locally instead of by PSI.
    public static let defaultSession: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 150
        configuration.timeoutIntervalForResource = 150
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }()

    /// Lighthouse test execution strategy, using the API's documented
    /// uppercase wire values.
    public enum Strategy: String, Codable, Sendable {
        case mobile = "MOBILE"
        case desktop = "DESKTOP"
    }

    /// Build the authenticated `runPagespeed` GET request. The Google API key
    /// travels only in the `X-Goog-Api-Key` header, never in the URL, so it
    /// cannot leak through captured URLs or ordinary request logs. The measured
    /// page URL is strictly percent-encoded so literal `+` characters survive
    /// form-style query decoding.
    ///
    /// - Parameters:
    ///   - pageURL: Public page URL passed to PSI as the `url` query value.
    ///   - strategy: Mobile or desktop Lighthouse execution strategy.
    ///   - apiKey: Google API key with the PageSpeed Insights API enabled.
    /// - Throws: `GoogleVitalsError.invalidURL` if the endpoint cannot be represented
    ///   or the measured page URL is not an absolute HTTP(S) URL without userinfo.
    public static func buildRunPagespeedRequest(
        pageURL: String, strategy: Strategy, apiKey: String
    ) throws -> URLRequest {
        guard var components = URLComponents(string: endpoint) else {
            throw GoogleVitalsError.invalidURL(endpoint)
        }
        guard GoogleWire.isValidHTTPURL(pageURL),
              let encodedPageURL = pageURL.addingPercentEncoding(
                withAllowedCharacters: GoogleWire.unreserved) else {
            throw GoogleVitalsError.invalidURL(GoogleWire.redactingUserinfo(in: pageURL))
        }
        components.percentEncodedQueryItems = [
            URLQueryItem(name: "url", value: encodedPageURL),
            URLQueryItem(name: "strategy", value: strategy.rawValue),
            URLQueryItem(name: "category", value: "PERFORMANCE"),
        ]
        guard let url = components.url else {
            throw GoogleVitalsError.invalidURL(components.string ?? endpoint)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 150
        request.setValue(apiKey, forHTTPHeaderField: "X-Goog-Api-Key")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.cachePolicy = .reloadIgnoringLocalCacheData
        return request
    }

    /// Parse one `runPagespeed` response into a classified attempt outcome.
    ///
    /// Fatal runtime errors invalidate the analysis. Otherwise a Lighthouse
    /// result is accepted even when individual metric audits are absent or
    /// errored: each metric contributes independently, warnings are preserved
    /// verbatim, and missing values remain `nil` rather than contaminating
    /// unrelated measurements. An accepted response must carry an analysis
    /// timestamp because that timestamp is the only defense against counting
    /// PSI's server-side cache as a fresh measurement.
    public static func parseRunPagespeed(
        data: Data,
        httpStatus: Int = 200,
        retryAfter: TimeInterval? = nil
    ) -> PageSpeedAttemptOutcome {
        let metadata = try? JSONDecoder().decode(RunPagespeedResponseMetadata.self, from: data)
        let response: RunPagespeedResponse
        do {
            response = try JSONDecoder().decode(RunPagespeedResponse.self, from: data)
        } catch {
            let rawAnalysisTimestamp = metadata?.analysisUTCTimestamp?.nilIfEmpty
            let validAnalysisTimestamp = rawAnalysisTimestamp.flatMap {
                VitalsISO8601.isValidTimestamp($0) ? $0 : nil
            }
            let hasLighthouseResult = metadata?.hasLighthouseResult == true
            let invalidLighthouseEvidence = hasLighthouseResult || validAnalysisTimestamp != nil
            return rejection(
                kind: invalidLighthouseEvidence ? .invalid : .failed,
                analysisTimestamp: validAnalysisTimestamp,
                detail: GoogleWire.detail(httpStatus: httpStatus, message: "malformed JSON"),
                httpStatus: httpStatus,
                retryAfter: retryAfter,
                cacheableLighthouseResponse: hasLighthouseResult || rawAnalysisTimestamp != nil
            )
        }

        let rawAnalysisTimestamp = response.analysisUTCTimestamp?.nilIfEmpty
        let errorEvidenceTimestamp = rawAnalysisTimestamp.flatMap {
            VitalsISO8601.isValidTimestamp($0) ? $0 : nil
        }

        if let apiError = response.error {
            return rejection(
                kind: .failed,
                analysisTimestamp: errorEvidenceTimestamp,
                detail: GoogleWire.detail(
                    httpStatus: httpStatus,
                    message: apiError.detail ?? "request failed"
                ),
                httpStatus: httpStatus,
                googleStatus: apiError.status,
                retryAfter: retryAfter,
                transientOverride: apiError.isLighthouseError
                    ? isTransientRuntimeError(apiError.lighthouseRuntimeCode)
                    : nil,
                cacheableLighthouseResponse: apiError.isLighthouseError || rawAnalysisTimestamp != nil
            )
        }
        guard (200...299).contains(httpStatus) else {
            return rejection(
                kind: .failed,
                analysisTimestamp: errorEvidenceTimestamp,
                detail: GoogleWire.detail(httpStatus: httpStatus, message: "request failed"),
                httpStatus: httpStatus,
                retryAfter: retryAfter,
                cacheableLighthouseResponse: rawAnalysisTimestamp != nil
            )
        }
        guard let lighthouse = response.lighthouseResult else {
            return rejection(
                kind: .failed,
                analysisTimestamp: errorEvidenceTimestamp,
                detail: "no lighthouseResult in response",
                httpStatus: httpStatus,
                retryAfter: retryAfter,
                forcePermanent: true,
                cacheableLighthouseResponse: rawAnalysisTimestamp != nil
            )
        }

        let apiTimestamp = rawAnalysisTimestamp
        let lighthouseTimestamp = lighthouse.fetchTime?.nilIfEmpty
        if let apiTimestamp, !VitalsISO8601.isValidTimestamp(apiTimestamp) {
            return rejection(
                kind: .invalid,
                detail: "malformed analysisUTCTimestamp",
                httpStatus: httpStatus,
                retryAfter: retryAfter,
                forcePermanent: true,
                cacheableLighthouseResponse: true
            )
        }
        if let lighthouseTimestamp, !VitalsISO8601.isValidTimestamp(lighthouseTimestamp) {
            return rejection(
                kind: .invalid,
                detail: "malformed lighthouseResult.fetchTime",
                httpStatus: httpStatus,
                retryAfter: retryAfter,
                forcePermanent: true,
                cacheableLighthouseResponse: true
            )
        }
        if let apiTimestamp, let lighthouseTimestamp,
           VitalsISO8601.distinctnessKey(apiTimestamp) != VitalsISO8601.distinctnessKey(lighthouseTimestamp) {
            return rejection(
                kind: .invalid,
                analysisTimestamp: apiTimestamp,
                detail: "conflicting analysisUTCTimestamp and lighthouseResult.fetchTime",
                httpStatus: httpStatus,
                retryAfter: retryAfter,
                forcePermanent: true,
                cacheableLighthouseResponse: true
            )
        }
        let analysisTimestamp = apiTimestamp ?? lighthouseTimestamp
        if let runtimeError = lighthouse.runtimeError, !runtimeError.isNoError {
            return rejection(
                kind: .invalid,
                analysisTimestamp: analysisTimestamp,
                detail: runtimeError.detail ?? "unrecognized Lighthouse runtime error",
                httpStatus: httpStatus,
                retryAfter: retryAfter,
                transientOverride: runtimeError.detail == nil
                    ? false
                    : isTransientRuntimeError(runtimeError.code),
                cacheableLighthouseResponse: true
            )
        }
        guard let analysisTimestamp else {
            return rejection(
                kind: .invalid,
                detail: "no analysis timestamp in response",
                httpStatus: httpStatus,
                retryAfter: retryAfter,
                forcePermanent: true,
                cacheableLighthouseResponse: true
            )
        }

        let audits = lighthouse.audits ?? [:]
        var metricErrors: [String: String] = [:]
        func numericValue(_ auditID: String, metricKey: String) -> Double? {
            guard let audit = audits[auditID] else {
                if lighthouse.malformedAuditIDs.contains(auditID) {
                    metricErrors[metricKey] = "malformed audit entry"
                }
                return nil
            }
            if audit.hasError {
                metricErrors[metricKey] = audit.errorMessage.flatMap { GoogleWire.conciseDetail($0) }
                    ?? "audit errored"
                return nil
            }
            if let message = audit.errorMessage.flatMap({ GoogleWire.conciseDetail($0) }) {
                metricErrors[metricKey] = message
            }
            guard audit.acceptsNumericValue else {
                // A present number rejected because of its display mode is
                // recorded — silent absence is how a real measurement
                // disappears from every analysis with no explanation.
                if audit.numericValue != nil {
                    let reason = audit.scoreDisplayModeIsMalformed
                        ? "malformed audit display mode"
                        : "not a measurement audit (display mode: \(audit.scoreDisplayMode ?? "unknown"))"
                    metricErrors[metricKey] = metricErrors[metricKey] ?? reason
                }
                return nil
            }
            return VitalsMetricValidation.nonnegative(audit.numericValue)
        }

        let metrics = LabMetrics(
            lcpMs: numericValue("largest-contentful-paint", metricKey: "lcpMs"),
            cls: numericValue("cumulative-layout-shift", metricKey: "cls"),
            tbtMs: numericValue("total-blocking-time", metricKey: "tbtMs"),
            fcpMs: numericValue("first-contentful-paint", metricKey: "fcpMs"),
            speedIndexMs: numericValue("speed-index", metricKey: "speedIndexMs"),
            ttfbMs: numericValue("server-response-time", metricKey: "ttfbMs"),
            performanceScore: scaledPerformanceScore(lighthouse.categories?["performance"]?.score)
        )

        return .sample(PageSpeedRunEvidence(
            analysisTimestamp: analysisTimestamp,
            lighthouseVersion: lighthouse.lighthouseVersion?.nilIfEmpty,
            finalDisplayedUrl: lighthouse.finalDisplayedUrl?.nilIfEmpty
                ?? lighthouse.finalUrl?.nilIfEmpty,
            userAgent: lighthouse.userAgent?.nilIfEmpty,
            benchmarkIndex: lighthouse.environment?.benchmarkIndex?.isFinite == true
                ? lighthouse.environment?.benchmarkIndex : nil,
            warnings: lighthouse.runWarnings ?? [],
            metrics: metrics,
            metricErrors: metricErrors
        ))
    }

    /// Run one PSI analysis and map every non-cancellation failure into a
    /// classified attempt outcome. This method deliberately performs exactly
    /// one HTTP attempt; repeated-measurement retries belong to
    /// ``PageSpeedMeasurementCoordinator``.
    ///
    /// - Throws: `CancellationError` when the task is cancelled.
    ///   `GoogleVitalsError.invalidURL` can propagate while constructing the
    ///   endpoint or encoding the measured page URL; transport and API failures
    ///   are recorded in the outcome instead.
    public static func runPagespeed(
        pageURL: String, strategy: Strategy, apiKey: String,
        session: URLSession = PageSpeedService.defaultSession
    ) async throws -> PageSpeedAttemptOutcome {
        let request = try buildRunPagespeedRequest(pageURL: pageURL, strategy: strategy, apiKey: apiKey)
        do {
            try Task.checkCancellation()
            let (data, response) = try await session.data(for: request)
            let httpResponse = response as? HTTPURLResponse
            return parseRunPagespeed(
                data: data,
                httpStatus: httpResponse?.statusCode ?? 0,
                retryAfter: GoogleWire.retryAfter(from: httpResponse)
            )
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled && Task.isCancelled {
            throw CancellationError()
        } catch {
            return .rejected(
                PageSpeedRejectedAttempt(
                    kind: .failed,
                    detail: GoogleWire.conciseDetail(error.localizedDescription) ?? "transport failure"
                ),
                classification: GoogleWire.isTransientTransport(error) ? .transient : .permanent,
                retryAfter: nil
            )
        }
    }

    /// Convert PSI's documented 0–1 score to the artifact's integer 0–100
    /// scale. Out-of-range input is absent rather than reinterpreted, because
    /// silently inferring a 0–100 input would encode scale ambiguity.
    private static func scaledPerformanceScore(_ raw: Double?) -> Int? {
        guard let raw, raw.isFinite, (0...1).contains(raw) else { return nil }
        return Int((raw * 100).rounded())
    }

    private static func rejection(
        kind: PageSpeedRejectedAttempt.Kind,
        analysisTimestamp: String? = nil,
        detail: String,
        httpStatus: Int,
        googleStatus: String? = nil,
        retryAfter: TimeInterval?,
        forcePermanent: Bool = false,
        transientOverride: Bool? = nil,
        cacheableLighthouseResponse: Bool = false
    ) -> PageSpeedAttemptOutcome {
        let classification: RejectionClass
        if let transientOverride {
            // Lighthouse runtime-code transience is an instrumentation
            // taxonomy, never a rate-limit signal.
            classification = transientOverride ? .transient : .permanent
        } else {
            classification = GoogleWire.rejectionClass(
                httpStatus: httpStatus, googleStatus: googleStatus, forcePermanent: forcePermanent
            )
        }
        // The detail is artifact-bound: vendor error prose is bounded and
        // collapsed here for the same reason metricErrors are concised —
        // the committed baseline is evidence, not a raw-report archive.
        return .rejected(
            PageSpeedRejectedAttempt(
                kind: kind,
                analysisTimestamp: analysisTimestamp,
                detail: GoogleWire.conciseDetail(detail) ?? "measurement failed"
            ),
            classification: classification,
            retryAfter: retryAfter,
            cacheableLighthouseResponse: cacheableLighthouseResponse
        )
    }

    private static func isTransientRuntimeError(_ code: String?) -> Bool {
        LighthouseRuntimeErrorTaxonomy.isTransient(code)
    }

    /// Top-level cache-participation metadata that remains readable even when
    /// a nested Lighthouse or error object has the wrong shape. Full decoding
    /// is still required before any measurement evidence is accepted.
    private struct RunPagespeedResponseMetadata: Decodable {
        var analysisUTCTimestamp: String?
        var hasLighthouseResult: Bool

        private enum CodingKeys: String, CodingKey {
            case analysisUTCTimestamp, lighthouseResult
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            analysisUTCTimestamp = try? container.decodeIfPresent(String.self, forKey: .analysisUTCTimestamp)
            if container.contains(.lighthouseResult) {
                let isNull = (try? container.decodeNil(forKey: .lighthouseResult)) ?? false
                hasLighthouseResult = !isNull
            } else {
                hasLighthouseResult = false
            }
        }
    }

    private struct RunPagespeedResponse: Decodable {
        var analysisUTCTimestamp: String?
        var lighthouseResult: LighthouseResult?
        var error: GoogleAPIError?
    }

    private struct LighthouseResult: Decodable {
        var lighthouseVersion: String?
        var fetchTime: String?
        var finalUrl: String?
        var finalDisplayedUrl: String?
        var userAgent: String?
        var environment: Environment?
        var runWarnings: [String]?
        var categories: [String: Category]?
        var audits: [String: Audit]?
        var malformedAuditIDs: Set<String> = []
        var runtimeError: RuntimeError?

        private enum CodingKeys: String, CodingKey {
            case lighthouseVersion, fetchTime, finalUrl, finalDisplayedUrl, userAgent
            case environment, runWarnings, categories, audits, runtimeError
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            lighthouseVersion = try? container.decodeIfPresent(String.self, forKey: .lighthouseVersion)
            fetchTime = try? container.decodeIfPresent(String.self, forKey: .fetchTime)
            finalUrl = try? container.decodeIfPresent(String.self, forKey: .finalUrl)
            finalDisplayedUrl = try? container.decodeIfPresent(String.self, forKey: .finalDisplayedUrl)
            userAgent = try? container.decodeIfPresent(String.self, forKey: .userAgent)
            environment = try? container.decodeIfPresent(Environment.self, forKey: .environment)
            categories = (try? container.decodeIfPresent(
                [String: LossyCategory].self,
                forKey: .categories
            ))?.compactMapValues(\.auditCategory)
            if let lossyAudits = try? container.decodeIfPresent(
                [String: LossyAudit].self,
                forKey: .audits
            ) {
                audits = lossyAudits.compactMapValues(\.audit)
                malformedAuditIDs = Set(lossyAudits.filter { $0.value.audit == nil }.map(\.key))
            } else {
                audits = nil
                malformedAuditIDs = []
            }
            // Runtime error shape is safety-critical: if it cannot be read,
            // decoding the report must fail rather than risk treating a
            // fatal analysis as valid partial evidence.
            runtimeError = try container.decodeIfPresent(RuntimeError.self, forKey: .runtimeError)
            if let warningValues = try? container.decodeIfPresent([LossyString].self, forKey: .runWarnings) {
                runWarnings = warningValues.compactMap(\.value)
            } else {
                runWarnings = nil
            }
        }
    }

    /// A category entry that never invalidates unrelated audits merely
    /// because one vendor entry has the wrong shape.
    private struct LossyCategory: Decodable {
        var auditCategory: Category?

        init(from decoder: Decoder) throws {
            auditCategory = try? Category(from: decoder)
        }
    }

    /// An audit entry that never invalidates unrelated metrics merely
    /// because one audit is malformed at the wire boundary.
    private struct LossyAudit: Decodable {
        var audit: Audit?

        init(from decoder: Decoder) throws {
            audit = try? Audit(from: decoder)
        }
    }

    /// A warning element that is absent when the vendor emits a non-string.
    private struct LossyString: Decodable {
        var value: String?

        init(from decoder: Decoder) throws {
            let container = try? decoder.singleValueContainer()
            value = try? container?.decode(String.self)
        }
    }

    private struct Environment: Decodable {
        var benchmarkIndex: Double?
    }

    private struct Category: Decodable {
        var score: Double?

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            if let value = try? container.decodeIfPresent(Double.self, forKey: .score), value.isFinite == true {
                score = value
            } else {
                score = nil
            }
        }

        private enum CodingKeys: String, CodingKey { case score }
    }

    private struct Audit: Decodable {
        var numericValue: Double?
        var scoreDisplayMode: String?
        var scoreDisplayModeIsMalformed: Bool
        var errorMessage: String?

        var hasError: Bool {
            scoreDisplayMode == "error"
        }

        /// Display modes — exact case — that mean no measurement happened:
        /// the audit errored, does not apply to this page, or requires human
        /// review. Every other label (`numeric`, `binary`, `metricSavings`,
        /// `informative`, an absent mode, or an unknown future label) only
        /// describes how the audit's *score* is presented; `numericValue` is
        /// the unscored measurement independent of it. Upstream has renamed
        /// this taxonomy repeatedly — server-response-time alone has been
        /// binary, metricSavings, and informative across versions — so
        /// accepting only allowlisted labels silently drops real measurements
        /// the next time the vendor renames one.
        static let nonMeasurementModes: Set<String> = ["error", "notApplicable", "manual"]

        /// Whether the audit's numeric value counts as a measurement. Only
        /// the no-measurement modes and an unreadable mode field reject it;
        /// an absent number rejects itself, so placeholder values cannot
        /// enter through the not-applicable or manual modes this accepts
        /// nothing from anyway.
        var acceptsNumericValue: Bool {
            guard !scoreDisplayModeIsMalformed else { return false }
            guard let mode = scoreDisplayMode?.nilIfEmpty else { return true }
            return !Self.nonMeasurementModes.contains(mode)
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            if let value = try? container.decodeIfPresent(Double.self, forKey: .numericValue), value.isFinite == true {
                numericValue = value
            } else {
                numericValue = nil
            }
            do {
                scoreDisplayMode = try container.decodeIfPresent(String.self, forKey: .scoreDisplayMode)
                scoreDisplayModeIsMalformed = false
            } catch {
                scoreDisplayMode = nil
                scoreDisplayModeIsMalformed = true
            }
            errorMessage = try? container.decodeIfPresent(String.self, forKey: .errorMessage)
        }

        private enum CodingKeys: String, CodingKey {
            case numericValue, scoreDisplayMode, errorMessage
        }
    }

    private struct RuntimeError: Decodable {
        var code: String?
        var message: String?

        var isNoError: Bool {
            code == "NO_ERROR"
        }

        var detail: String? {
            let code = code?.nilIfEmpty
            if isNoError { return nil }
            let message = message?.nilIfEmpty
            switch (code, message) {
            case let (code?, message?): return "\(code): \(message)"
            case let (code?, nil): return code
            case let (nil, message?): return message
            case (nil, nil): return nil
            }
        }
    }
}

// MARK: - CruxService

/// Client for the Chrome UX Report `records:queryRecord` API. The baseline
/// queries the all-device aggregate plus explicit phone and desktop records;
/// the aggregate additionally requests `form_factors` so tablet traffic stays
/// visible without pretending it is phone or desktop traffic.
public enum CruxService {
    /// The CrUX History-independent `queryRecord` endpoint used for current
    /// collection-period p75 values.
    public static let endpoint = "https://chromeuxreport.googleapis.com/v1/records:queryRecord"

    /// CrUX is a low-latency lookup rather than a synchronous Lighthouse run,
    /// so its session uses a much shorter bound than PSI's.
    public static let defaultSession: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 30
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }()

    /// Metric names requested for every origin, in stable emitted order. INP
    /// intentionally uses the current `interaction_to_next_paint` name; the
    /// deprecated experimental spelling is not emitted.
    private static let requestedMetrics = [
        "largest_contentful_paint",
        "interaction_to_next_paint",
        "cumulative_layout_shift",
        "first_contentful_paint",
        "experimental_time_to_first_byte",
    ]

    /// Build the authenticated `records:queryRecord` POST request. The Google
    /// API key travels only in the `X-Goog-Api-Key` header, never in the URL.
    /// `.all` omits CrUX's optional `formFactor` key; phone and desktop emit
    /// the API's uppercase wire values.
    ///
    /// - Parameters:
    ///   - origin: Origin to query, including scheme (for example
    ///     `https://21.dev`).
    ///   - formFactor: Device population to query.
    ///   - apiKey: Google API key with the Chrome UX Report API enabled.
    /// - Throws: `GoogleVitalsError.invalidURL` if the endpoint cannot be represented
    ///   or the origin is not an absolute HTTP(S) origin URL without userinfo, page path, query, or fragment;
    ///   `EncodingError` if the request body cannot be encoded.
    public static func buildQueryRecordRequest(
        origin: String,
        formFactor: CruxOriginResult.FormFactor = .all,
        apiKey: String
    ) throws -> URLRequest {
        guard let url = URL(string: endpoint) else {
            throw GoogleVitalsError.invalidURL(endpoint)
        }
        guard GoogleWire.isValidHTTPOrigin(origin) else {
            throw GoogleVitalsError.invalidURL(GoogleWire.redactingUserinfo(in: origin))
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue(apiKey, forHTTPHeaderField: "X-Goog-Api-Key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        var metrics = requestedMetrics
        if formFactor == .all {
            metrics.append("form_factors")
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        request.httpBody = try encoder.encode(
            QueryRecordBody(origin: origin, metrics: metrics, formFactor: formFactor.cruxWireValue))
        return request
    }

    /// Parse one `queryRecord` response. Only CrUX's canonical JSON
    /// `NOT_FOUND` error means insufficient data; an HTML or otherwise
    /// malformed 404 remains a measurement error because generic routing
    /// failures also produce bare HTTP 404s.
    public static func parseQueryRecord(
        data: Data,
        origin: String,
        formFactor: CruxOriginResult.FormFactor = .all,
        httpStatus: Int = 200,
        retryAfter: TimeInterval? = nil
    ) -> CruxQueryOutcome {
        let decoded = try? JSONDecoder().decode(QueryRecordResponse.self, from: data)

        if httpStatus == 404 {
            if let error = decoded?.error, error.code == 404, error.status == "NOT_FOUND" {
                return CruxQueryOutcome(result: CruxOriginResult(
                    origin: origin,
                    formFactor: formFactor,
                    status: .insufficient,
                    detail: error.messageText.flatMap { GoogleWire.conciseDetail($0) }
                        ?? "chrome ux report data not found"
                ))
            }
            let message = decoded == nil ? "malformed JSON" : "unrecognized 404 response"
            return errorOutcome(
                origin: origin,
                formFactor: formFactor,
                detail: GoogleWire.detail(httpStatus: httpStatus, message: message),
                httpStatus: httpStatus,
                retryAfter: retryAfter
            )
        }
        guard let decoded else {
            return errorOutcome(
                origin: origin,
                formFactor: formFactor,
                detail: GoogleWire.detail(httpStatus: httpStatus, message: "malformed JSON"),
                httpStatus: httpStatus,
                retryAfter: retryAfter
            )
        }
        if let apiError = decoded.error {
            return errorOutcome(
                origin: origin,
                formFactor: formFactor,
                detail: GoogleWire.detail(
                    httpStatus: httpStatus,
                    message: apiError.detail ?? "request failed"
                ),
                httpStatus: httpStatus,
                googleStatus: apiError.status,
                retryAfter: retryAfter
            )
        }
        guard (200...299).contains(httpStatus) else {
            return errorOutcome(
                origin: origin,
                formFactor: formFactor,
                detail: GoogleWire.detail(httpStatus: httpStatus, message: "request failed"),
                httpStatus: httpStatus,
                retryAfter: retryAfter
            )
        }
        guard let record = decoded.record else {
            return errorOutcome(
                origin: origin,
                formFactor: formFactor,
                detail: "no record in response",
                httpStatus: httpStatus,
                retryAfter: retryAfter,
                forcePermanent: true
            )
        }

        let metrics = record.metrics ?? [:]
        let p75 = CruxOriginResult.P75(
            lcpMs: metrics["largest_contentful_paint"]?.percentiles?.p75?.value,
            inpMs: metrics["interaction_to_next_paint"]?.percentiles?.p75?.value,
            cls: metrics["cumulative_layout_shift"]?.percentiles?.p75?.value,
            fcpMs: metrics["first_contentful_paint"]?.percentiles?.p75?.value,
            ttfbMs: metrics["experimental_time_to_first_byte"]?.percentiles?.p75?.value
        )
        guard [p75.lcpMs, p75.inpMs, p75.cls, p75.fcpMs, p75.ttfbMs].contains(where: { $0 != nil }) else {
            return errorOutcome(
                origin: origin,
                formFactor: formFactor,
                detail: "no usable p75 metrics in response",
                httpStatus: httpStatus,
                retryAfter: retryAfter,
                forcePermanent: true
            )
        }

        let fractions = formFactor == .all ? metrics["form_factors"]?.fractions : nil
        return CruxQueryOutcome(result: CruxOriginResult(
            origin: origin,
            formFactor: formFactor,
            status: .available,
            p75: p75,
            collectionPeriod: record.collectionPeriod?.artifactValue,
            deviceMix: fractions?.artifactValue
        ))
    }

    /// Query one origin/form-factor record and map every non-cancellation
    /// failure into a classified outcome. This is deliberately one HTTP
    /// attempt; quota and retry scheduling belong to the measurement layer.
    ///
    /// - Throws: `CancellationError` when the task is cancelled.
    ///   `GoogleVitalsError.invalidURL` can propagate while constructing the
    ///   fixed endpoint, and `EncodingError` can propagate while encoding the
    ///   request body. Transport and API failures are recorded in the outcome
    ///   instead.
    public static func queryRecord(
        origin: String,
        formFactor: CruxOriginResult.FormFactor = .all,
        apiKey: String,
        session: URLSession = CruxService.defaultSession
    ) async throws -> CruxQueryOutcome {
        let request = try buildQueryRecordRequest(origin: origin, formFactor: formFactor, apiKey: apiKey)
        do {
            try Task.checkCancellation()
            let (data, response) = try await session.data(for: request)
            let httpResponse = response as? HTTPURLResponse
            return parseQueryRecord(
                data: data,
                origin: origin,
                formFactor: formFactor,
                httpStatus: httpResponse?.statusCode ?? 0,
                retryAfter: GoogleWire.retryAfter(from: httpResponse)
            )
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled && Task.isCancelled {
            throw CancellationError()
        } catch {
            return CruxQueryOutcome(
                result: CruxOriginResult(
                    origin: origin,
                    formFactor: formFactor,
                    status: .error,
                    detail: GoogleWire.conciseDetail(error.localizedDescription) ?? "transport failure"
                ),
                rejectionClass: GoogleWire.isTransientTransport(error) ? .transient : .permanent
            )
        }
    }

    private static func errorOutcome(
        origin: String,
        formFactor: CruxOriginResult.FormFactor,
        detail: String,
        httpStatus: Int,
        googleStatus: String? = nil,
        retryAfter: TimeInterval?,
        forcePermanent: Bool = false
    ) -> CruxQueryOutcome {
        CruxQueryOutcome(
            result: CruxOriginResult(
                origin: origin,
                formFactor: formFactor,
                status: .error,
                detail: GoogleWire.conciseDetail(detail) ?? "measurement failed"
            ),
            rejectionClass: GoogleWire.rejectionClass(
                httpStatus: httpStatus, googleStatus: googleStatus, forcePermanent: forcePermanent
            ),
            retryAfter: retryAfter
        )
    }

    private struct QueryRecordBody: Encodable {
        var origin: String
        var metrics: [String]
        var formFactor: String?
    }

    private struct QueryRecordResponse: Decodable {
        var record: Record?
        var error: GoogleAPIError?
    }

    private struct Record: Decodable {
        var metrics: [String: Metric]?
        var collectionPeriod: CollectionPeriod?

        private enum CodingKeys: String, CodingKey {
            case metrics, collectionPeriod
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            metrics = (try? container.decodeIfPresent(
                [String: LossyCruxMetric].self,
                forKey: .metrics
            ))?.compactMapValues(\.metric)
            // Collection dates and device fractions are supplementary
            // provenance: a malformed optional block is absent evidence, not
            // a reason to discard otherwise valid p75 measurements.
            collectionPeriod = try? container.decodeIfPresent(CollectionPeriod.self, forKey: .collectionPeriod)
        }
    }

    private struct Metric: Decodable {
        var percentiles: Percentiles?
        var fractions: FormFactorFractions?

        private enum CodingKeys: String, CodingKey {
            case percentiles, fractions
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            percentiles = try? container.decodeIfPresent(Percentiles.self, forKey: .percentiles)
            fractions = try? container.decodeIfPresent(FormFactorFractions.self, forKey: .fractions)
        }
    }

    private struct LossyCruxMetric: Decodable {
        var metric: Metric?

        init(from decoder: Decoder) throws {
            metric = try? Metric(from: decoder)
        }
    }


    private struct Percentiles: Decodable {
        var p75: LenientDouble?

        private enum CodingKeys: String, CodingKey {
            case p75
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            p75 = try? container.decodeIfPresent(LenientDouble.self, forKey: .p75)
        }
    }

    private struct FormFactorFractions: Decodable {
        var desktop: Double?
        var phone: Double?
        var tablet: Double?

        private enum CodingKeys: String, CodingKey {
            case desktop, phone, tablet
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            func fraction(_ key: CodingKeys) -> Double? {
                guard let value = try? container.decodeIfPresent(Double.self, forKey: key),
                      value.isFinite == true else { return nil }
                return value
            }
            desktop = fraction(.desktop)
            phone = fraction(.phone)
            tablet = fraction(.tablet)
        }

        var artifactValue: CruxOriginResult.DeviceMix? {
            guard desktop != nil || phone != nil || tablet != nil,
                  CruxOriginResult.DeviceMix.isValid(desktop: desktop, phone: phone, tablet: tablet) else { return nil }
            return CruxOriginResult.DeviceMix(desktop: desktop, phone: phone, tablet: tablet)
        }
    }

    private struct CollectionPeriod: Decodable {
        var firstDate: DateParts?
        var lastDate: DateParts?

        private enum CodingKeys: String, CodingKey {
            case firstDate, lastDate
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            firstDate = try? container.decodeIfPresent(DateParts.self, forKey: .firstDate)
            lastDate = try? container.decodeIfPresent(DateParts.self, forKey: .lastDate)
        }

        var artifactValue: CruxOriginResult.CollectionPeriod? {
            guard let first = firstDate?.isoString, let last = lastDate?.isoString,
                  CruxOriginResult.CollectionPeriod.isValid(firstDate: first, lastDate: last) else { return nil }
            return CruxOriginResult.CollectionPeriod(firstDate: first, lastDate: last)
        }
    }

    private struct DateParts: Decodable {
        var year: Int?
        var month: Int?
        var day: Int?

        private enum CodingKeys: String, CodingKey {
            case year, month, day
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            year = try? container.decodeIfPresent(Int.self, forKey: .year)
            month = try? container.decodeIfPresent(Int.self, forKey: .month)
            day = try? container.decodeIfPresent(Int.self, forKey: .day)
        }

        var isoString: String? {
            guard let year, let month, let day,
                  (1...12).contains(month), (1...31).contains(day) else { return nil }
            return String(format: "%04d-%02d-%02d", year, month, day)
        }
    }
}

private extension CruxOriginResult.FormFactor {
    /// CrUX's wire value; `nil` means the key is omitted, which the API
    /// defines as the all-form-factor aggregate.
    var cruxWireValue: String? {
        switch self {
        case .all: return nil
        case .phone: return "PHONE"
        case .desktop: return "DESKTOP"
        }
    }
}

// MARK: - Shared wire support

/// Formatting and transient-failure classification shared by the two Google
/// API clients. Non-2xx statuses prefix details while successful statuses
/// leave parser or API messages unchanged.
enum GoogleWire {
    /// RFC 3986 unreserved characters. `URLComponents` leaves `+` unescaped
    /// in query values, while form-style parsers commonly decode it as a
    /// space; pre-encoding with this stricter set preserves literal plus signs
    /// in page URLs.
    static let unreserved = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    /// Redact URL userinfo before a configuration error is displayed.
    static func redactingUserinfo(in value: String) -> String {
        VitalsURLValidation.redactingUserinfo(in: value)
    }

    /// Whether input is an absolute HTTP(S) URL rather than a plausible-
    /// looking query fragment. This is configuration validation only; the
    /// measurement services do not normalize semantically different inputs.
    static func isValidHTTPURL(_ value: String) -> Bool {
        VitalsURLValidation.isValidHTTPURL(value)
    }

    /// Whether input names an HTTP(S) origin rather than a page on that origin.
    static func isValidHTTPOrigin(_ value: String) -> Bool {
        VitalsURLValidation.isValidHTTPOrigin(value)
    }

    static func detail(httpStatus: Int, message: String) -> String {
        guard httpStatus > 0 else { return "no HTTP response: \(message)" }
        guard !(200...299).contains(httpStatus) else { return message }
        return "HTTP \(httpStatus): \(message)"
    }

    /// HTTP statuses Google and HTTP practice treat as potentially retryable.
    /// Other 4xx responses are request/project configuration defects and are
    /// permanent until the maintainer changes inputs or credentials.
    static func isTransientHTTPStatus(_ status: Int) -> Bool {
        status == 408 || status == 425 || status == 429 || status >= 500
    }

    /// Google RPC statuses that describe overload or internal-service failure
    /// rather than a permanent input/permission defect.
    static func isTransientGoogleStatus(_ status: String?) -> Bool {
        switch status {
        case "RESOURCE_EXHAUSTED", "UNAVAILABLE", "INTERNAL", "ABORTED", "DEADLINE_EXCEEDED":
            return true
        default:
            return false
        }
    }

    /// The one HTTP status that means rate limiting rather than overload —
    /// the signal that paces long-window quota retries and, exhausted, stops
    /// a run.
    static func isRateLimitHTTPStatus(_ status: Int) -> Bool {
        status == 429
    }

    /// The one Google RPC status that means quota or rate exhaustion.
    static func isRateLimitGoogleStatus(_ status: String?) -> Bool {
        status == "RESOURCE_EXHAUSTED"
    }

    /// Classify a rejected HTTP attempt: rate limiting when the wire says so,
    /// otherwise transient when the status shapes say retrying may help.
    /// `forcePermanent` covers failure kinds that must never be retried even
    /// behind a transient-looking status.
    static func rejectionClass(
        httpStatus: Int, googleStatus: String?, forcePermanent: Bool
    ) -> RejectionClass {
        if forcePermanent { return .permanent }
        if isRateLimitHTTPStatus(httpStatus) || isRateLimitGoogleStatus(googleStatus) {
            return .rateLimited
        }
        if isTransientHTTPStatus(httpStatus) || isTransientGoogleStatus(googleStatus) {
            return .transient
        }
        return .permanent
    }

    /// Conservative transport classification. Certificate, malformed-URL, and
    /// cancellation-like failures are not retried; connectivity, timeout, and
    /// connection-loss failures may be.
    static func isTransientTransport(_ error: Error) -> Bool {
        guard let error = error as? URLError else { return false }
        switch error.code {
        case .timedOut, .cannotConnectToHost, .networkConnectionLost,
             .notConnectedToInternet, .cannotFindHost, .resourceUnavailable,
             .internationalRoamingOff, .callIsActive, .dataNotAllowed:
            return true
        default:
            return false
        }
    }

    /// Collapse a vendor diagnostic into the schema's concise single-line
    /// evidence form. Unlike `runWarnings`, audit errors are not promised to
    /// be verbatim prose; bounding them prevents a pathological diagnostic
    /// from turning the committed baseline into a raw-report archive.
    static func conciseDetail(_ text: String, maximumCharacters: Int = 240) -> String? {
        let concise = VitalsTextValidation.conciseDetail(text, maximumCharacters: maximumCharacters)
        return concise.isEmpty ? nil : concise
    }

    /// Parse a `Retry-After` header in either seconds or HTTP-date form.
    static func retryAfter(from response: HTTPURLResponse?, now: Date = Date()) -> TimeInterval? {
        guard let raw = response?.value(forHTTPHeaderField: "Retry-After")?.nilIfEmpty else { return nil }
        if let seconds = TimeInterval(raw), seconds.isFinite, seconds >= 0 {
            return seconds
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        guard let date = formatter.date(from: raw) else { return nil }
        return max(0, date.timeIntervalSince(now))
    }
}

/// Canonical Lighthouse runtime-error retry taxonomy shared by the two
/// shapes PSI uses to surface the same failure: a pseudo-LHR runtimeError
/// and a HTTP 500 Google error envelope whose message embeds the code.
private enum LighthouseRuntimeErrorTaxonomy {
    /// Browser, trace, screenshot, and protocol collection failures. These
    /// are the canonical proto codes that do not describe a page response.
    static let instrumentationCodes = [
        "UNKNOWN_ERROR",
        "NO_SPEEDLINE_FRAMES", "SPEEDINDEX_OF_ZERO", "NO_SCREENSHOTS", "INVALID_SPEEDLINE",
        "NO_TRACING_STARTED", "NO_RESOURCE_REQUEST", "NO_NAVSTART", "NO_FCP", "NO_DCL",
        "TRACING_ALREADY_STARTED", "PARSING_PROBLEM", "READ_FAILED", "PROTOCOL_TIMEOUT",
        "CRI_TIMEOUT", "TARGET_CRASHED",
    ]

    /// Document, security, content-type, DNS, and hung-page failures — the
    /// canonical codes that describe the page/input rather than collection.
    static let pageAndInputCodes = [
        "NO_DOCUMENT_REQUEST", "FAILED_DOCUMENT_REQUEST", "ERRORED_DOCUMENT_REQUEST",
        "INSECURE_DOCUMENT_REQUEST", "PAGE_HUNG", "DNS_FAILURE", "NOT_HTML",
        "CHROME_INTERSTITIAL_ERROR",
    ]

    static func isTransient(_ code: String?) -> Bool {
        guard let code else { return false }
        return instrumentationCodes.contains(code)
    }

    /// Extract a canonical runtime code from PSI's error-envelope prose.
    /// The common shape is `Lighthouse returned error: NO_FCP. …`; older
    /// messages may repeat the code parenthetically, so whole-token matching
    /// is the fallback rather than the primary parse. Matching only complete
    /// tokens prevents an unknown longer code such as `NO_FCP_EXTENDED` from
    /// being read as the canonical `NO_FCP` it merely contains. A complete
    /// unknown token immediately after the marker is authoritative, so later
    /// explanatory prose cannot resurrect a canonical code it mentions.
    static func code(in text: String?) -> String? {
        guard let text else { return nil }
        if let markerRange = text.range(of: "Lighthouse returned error:") {
            let tail = text[markerRange.upperBound...]
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let token = String(tail.prefix { character in
                character.isUppercase || character.isNumber || character == "_"
            })
            if instrumentationCodes.contains(token) || pageAndInputCodes.contains(token) {
                return token
            }
            if !token.isEmpty { return nil }
        }
        let tokens = Set(text.split { character in
            !(character.isUppercase || character.isNumber || character == "_")
        }.map(String.init))
        for code in instrumentationCodes + pageAndInputCodes where tokens.contains(code) {
            return code
        }
        return nil
    }
}

private struct GoogleNestedError: Decodable {
    var domain: String?
    var reason: String?
    var message: String?
}

/// Google's common error object. `status` is useful alongside the numeric
/// HTTP code because quota, permission, and invalid-request failures can
/// otherwise look alike in a stored baseline artifact.
private struct GoogleAPIError: Decodable {
    var code: Int?
    var message: String?
    var status: String?
    var errors: [GoogleNestedError]?

    var messageText: String? { message?.nilIfEmpty }

    /// PSI reports Lighthouse failures as HTTP 500 with a nested
    /// `lighthouseError` reason. The embedded canonical code determines
    /// whether the failure is page/input evidence or retryable collection
    /// infrastructure; the reason alone only proves it is not generic 5xx
    /// service overload.
    var isLighthouseError: Bool {
        errors?.contains { $0.reason == "lighthouseError" } == true
    }

    /// The canonical Lighthouse code embedded in PSI's error-envelope
    /// prose, when one is present in the top-level or nested messages.
    var lighthouseRuntimeCode: String? {
        for text in [message] + (errors ?? []).map(\.message) {
            if let code = LighthouseRuntimeErrorTaxonomy.code(in: text) { return code }
        }
        return nil
    }

    var detail: String? {
        let status = status?.nilIfEmpty
        let message = messageText
        switch (status, message) {
        case let (status?, message?): return "\(status): \(message)"
        case let (status?, nil): return status
        case let (nil, message?): return message
        case (nil, nil):
            if let code { return "error \(code)" }
            return nil
        }
    }
}

/// CrUX's schema types percentiles loosely: most metrics are numbers, while
/// CLS is a decimal encoded as a string. Invalid, negative, or non-finite
/// values become absent rather than zero because zero is a valid measurement.
private struct LenientDouble: Decodable {
    var value: Double?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let number = try? container.decode(Double.self) {
            value = VitalsMetricValidation.nonnegative(number)
        } else if let string = try? container.decode(String.self) {
            let parsed = Double(string.trimmingCharacters(in: .whitespacesAndNewlines))
            value = VitalsMetricValidation.nonnegative(parsed)
        } else {
            value = nil
        }
    }
}

private extension String {
    var nilIfEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
