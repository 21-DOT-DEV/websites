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
/// requests. HTTP and API failures are represented in the measurement result
/// types rather than thrown, so a partial baseline remains representable.
public enum GoogleVitalsError: Error, Equatable, Sendable, LocalizedError {
    /// A fixed API endpoint or measured page URL could not be represented as a URL.
    case invalidURL(String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL(let url): return "Cannot build Google vitals request for URL: \(url)"
        }
    }
}

// MARK: - PageSpeedService

/// Client for Google's PageSpeed Insights `runPagespeed` instrument. The
/// service intentionally reads only Lighthouse lab data: PSI's field-data
/// sections are ignored because CrUX is queried directly.
public enum PageSpeedService {
    /// The canonical v5 endpoint documented by Google's API discovery schema.
    public static let endpoint = "https://pagespeedonline.googleapis.com/pagespeedonline/v5/runPagespeed"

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
    /// - Throws: `GoogleVitalsError.invalidURL` if the endpoint or measured page URL
    ///   cannot be represented.
    public static func buildRunPagespeedRequest(
        pageURL: String, strategy: Strategy, apiKey: String
    ) throws -> URLRequest {
        guard var components = URLComponents(string: endpoint) else {
            throw GoogleVitalsError.invalidURL(endpoint)
        }
        guard let encodedPageURL = pageURL.addingPercentEncoding(
            withAllowedCharacters: GoogleWire.unreserved) else {
            throw GoogleVitalsError.invalidURL(pageURL)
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
        request.setValue(apiKey, forHTTPHeaderField: "X-Goog-Api-Key")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    /// Parse one `runPagespeed` response into the per-form-factor outcome.
    /// API failures, malformed envelopes, Lighthouse runtime errors other than
    /// the legacy `NO_ERROR` sentinel, and responses without a usable measurement
    /// become `.failure`; successful responses preserve individually missing
    /// audit values as `nil`.
    ///
    /// PSI's documented score scale is 0–1. It is scaled to the artifact's
    /// 0–100 integer scale; values outside the documented input range are
    /// dropped rather than amplified into impossible artifact values.
    public static func parseRunPagespeed(data: Data, httpStatus: Int = 200) -> FormFactorResult {
        let response: RunPagespeedResponse
        do {
            response = try JSONDecoder().decode(RunPagespeedResponse.self, from: data)
        } catch {
            return .failure(GoogleWire.detail(httpStatus: httpStatus, message: "malformed JSON"))
        }

        if let errorDetail = response.error?.detail {
            return .failure(GoogleWire.detail(httpStatus: httpStatus, message: errorDetail))
        }
        guard (200...299).contains(httpStatus) else {
            return .failure(GoogleWire.detail(httpStatus: httpStatus, message: "request failed"))
        }
        guard let lighthouse = response.lighthouseResult else {
            return .failure("no lighthouseResult in response")
        }
        if let runtimeError = lighthouse.runtimeError?.detail {
            return .failure(runtimeError)
        }

        let audits = lighthouse.audits ?? [:]
        let metrics = LabMetrics(
            lcpMs: audits["largest-contentful-paint"]?.numericValue,
            cls: audits["cumulative-layout-shift"]?.numericValue,
            tbtMs: audits["total-blocking-time"]?.numericValue,
            fcpMs: audits["first-contentful-paint"]?.numericValue,
            speedIndexMs: audits["speed-index"]?.numericValue,
            ttfbMs: audits["server-response-time"]?.numericValue,
            performanceScore: scaledPerformanceScore(lighthouse.categories?["performance"]?.score)
        )
        let hasMetric = [
            metrics.lcpMs, metrics.cls, metrics.tbtMs,
            metrics.fcpMs, metrics.speedIndexMs, metrics.ttfbMs,
        ].contains(where: { $0 != nil }) || metrics.performanceScore != nil
        guard hasMetric else {
            return .failure("no usable lab metrics in response")
        }
        return .metrics(metrics)
    }

    /// Run one PSI analysis and map every non-cancellation failure into the
    /// returned form-factor result.
    ///
    /// - Throws: `CancellationError` when the task is cancelled.
    ///   `GoogleVitalsError.invalidURL` can propagate while constructing the
    ///   endpoint or encoding the measured page URL; transport and API failures
    ///   are recorded in the result instead.
    public static func runPagespeed(
        pageURL: String, strategy: Strategy, apiKey: String,
        session: URLSession = .shared
    ) async throws -> FormFactorResult {
        let request = try buildRunPagespeedRequest(pageURL: pageURL, strategy: strategy, apiKey: apiKey)
        do {
            try Task.checkCancellation()
            let (data, response) = try await session.data(for: request)
            return parseRunPagespeed(
                data: data, httpStatus: (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled && Task.isCancelled {
            throw CancellationError()
        } catch {
            return .failure(error.localizedDescription)
        }
    }

    /// Convert PSI's documented 0–1 score to the artifact's integer 0–100
    /// scale. Out-of-range input is absent rather than reinterpreted, because
    /// silently inferring a 0–100 input would encode scale ambiguity.
    private static func scaledPerformanceScore(_ raw: Double?) -> Int? {
        guard let raw, raw.isFinite, (0...1).contains(raw) else { return nil }
        return Int((raw * 100).rounded())
    }

    private struct RunPagespeedResponse: Decodable {
        var lighthouseResult: LighthouseResult?
        var error: GoogleAPIError?
    }

    private struct LighthouseResult: Decodable {
        var categories: [String: Category]?
        var audits: [String: Audit]?
        var runtimeError: RuntimeError?
    }

    private struct Category: Decodable {
        var score: Double?
    }

    private struct Audit: Decodable {
        var numericValue: Double?
    }

    private struct RuntimeError: Decodable {
        var code: String?
        var message: String?

        var detail: String? {
            let code = code?.nilIfEmpty
            if let code, code.caseInsensitiveCompare("NO_ERROR") == .orderedSame {
                return nil
            }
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

/// Client for the Chrome UX Report `records:queryRecord` API. Requests ask
/// for the five baseline metrics at origin level without a form-factor key,
/// so the returned record aggregates across phone and desktop traffic.
public enum CruxService {
    /// The CrUX History-independent `queryRecord` endpoint used for current
    /// collection-period p75 values.
    public static let endpoint = "https://chromeuxreport.googleapis.com/v1/records:queryRecord"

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
    ///
    /// - Parameters:
    ///   - origin: Origin to query, including scheme (for example
    ///     `https://21.dev`).
    ///   - apiKey: Google API key with the Chrome UX Report API enabled.
    /// - Throws: `GoogleVitalsError.invalidURL` if the endpoint cannot be represented,
    ///   or `EncodingError` if the request body cannot be encoded.
    public static func buildQueryRecordRequest(origin: String, apiKey: String) throws -> URLRequest {
        guard let url = URL(string: endpoint) else {
            throw GoogleVitalsError.invalidURL(endpoint)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "X-Goog-Api-Key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        request.httpBody = try encoder.encode(
            QueryRecordBody(origin: origin, metrics: requestedMetrics))
        return request
    }

    /// Parse one `queryRecord` response. HTTP 404 is the documented
    /// insufficient-data finding; other HTTP, API, malformed, and empty
    /// responses are `.error`. Successful records preserve missing metric
    /// values as `nil`, including string-encoded CLS values.
    public static func parseQueryRecord(
        data: Data, origin: String, httpStatus: Int = 200
    ) -> CruxOriginResult {
        let decoded = try? JSONDecoder().decode(QueryRecordResponse.self, from: data)

        if httpStatus == 404 {
            return CruxOriginResult(
                origin: origin,
                status: .insufficient,
                detail: decoded?.error?.messageText ?? decoded?.error?.detail ?? "record not found"
            )
        }
        guard let decoded else {
            return CruxOriginResult(
                origin: origin, status: .error,
                detail: GoogleWire.detail(httpStatus: httpStatus, message: "malformed JSON")
            )
        }
        if let errorDetail = decoded.error?.detail {
            return CruxOriginResult(
                origin: origin, status: .error,
                detail: GoogleWire.detail(httpStatus: httpStatus, message: errorDetail)
            )
        }
        guard (200...299).contains(httpStatus) else {
            return CruxOriginResult(
                origin: origin, status: .error,
                detail: GoogleWire.detail(httpStatus: httpStatus, message: "request failed")
            )
        }
        guard let record = decoded.record else {
            return CruxOriginResult(origin: origin, status: .error, detail: "no record in response")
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
            return CruxOriginResult(
                origin: origin, status: .error, detail: "no usable p75 metrics in response")
        }
        return CruxOriginResult(origin: origin, status: .available, p75: p75)
    }

    /// Query one origin and map every non-cancellation failure into the
    /// returned origin result.
    ///
    /// - Throws: `CancellationError` when the task is cancelled.
    ///   `GoogleVitalsError.invalidURL` can propagate while constructing the
    ///   fixed endpoint, and `EncodingError` can propagate while encoding the
    ///   request body. Transport and API failures are recorded in the result
    ///   instead.
    public static func queryRecord(
        origin: String, apiKey: String, session: URLSession = .shared
    ) async throws -> CruxOriginResult {
        let request = try buildQueryRecordRequest(origin: origin, apiKey: apiKey)
        do {
            try Task.checkCancellation()
            let (data, response) = try await session.data(for: request)
            return parseQueryRecord(
                data: data, origin: origin,
                httpStatus: (response as? HTTPURLResponse)?.statusCode ?? 0
            )
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled && Task.isCancelled {
            throw CancellationError()
        } catch {
            return CruxOriginResult(origin: origin, status: .error, detail: error.localizedDescription)
        }
    }

    private struct QueryRecordBody: Encodable {
        var origin: String
        var metrics: [String]
    }

    private struct QueryRecordResponse: Decodable {
        var record: Record?
        var error: GoogleAPIError?
    }

    private struct Record: Decodable {
        var metrics: [String: Metric]?
    }

    private struct Metric: Decodable {
        var percentiles: Percentiles?
    }

    private struct Percentiles: Decodable {
        var p75: LenientDouble?
    }
}

// MARK: - Shared wire support

/// Formatting shared by the two Google API clients. Non-2xx statuses prefix
/// details while successful statuses leave parser or API messages unchanged.
private enum GoogleWire {
    /// RFC 3986 unreserved characters. `URLComponents` leaves `+` unescaped
    /// in query values, while form-style parsers commonly decode it as a
    /// space; pre-encoding with this stricter set preserves literal plus signs
    /// in page URLs.
    static let unreserved = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    static func detail(httpStatus: Int, message: String) -> String {
        guard httpStatus > 0 else { return "no HTTP response: \(message)" }
        guard !(200...299).contains(httpStatus) else { return message }
        return "HTTP \(httpStatus): \(message)"
    }
}

/// Google's common error object. `status` is useful alongside the numeric
/// HTTP code because quota, permission, and invalid-request failures can
/// otherwise look alike in a stored baseline artifact.
private struct GoogleAPIError: Decodable {
    var code: Int?
    var message: String?
    var status: String?

    var messageText: String? { message?.nilIfEmpty }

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
/// CLS is a decimal encoded as a string. Invalid or non-finite values become
/// absent rather than zero because zero is a valid measurement.
private struct LenientDouble: Decodable {
    var value: Double?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let number = try? container.decode(Double.self), number.isFinite {
            value = number
        } else if let string = try? container.decode(String.self) {
            let parsed = Double(string.trimmingCharacters(in: .whitespacesAndNewlines))
            value = parsed?.isFinite == true ? parsed : nil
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
