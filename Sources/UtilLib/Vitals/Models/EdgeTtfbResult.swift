//
//  EdgeTtfbResult.swift
//  UtilLib
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// Edge-observed timing percentiles for one host (server-side field data).
public struct EdgeTtfbResult: Codable, Equatable, Sendable {
    /// The maximum window the artifact can store — exactly four weekly
    /// traffic cycles. The probe and the request builder read this same
    /// constant when rejecting larger caller-supplied windows before any
    /// quota is spent, so the two cannot drift apart.
    public static let maximumWindowDays = 28

    /// The measured host.
    public let host: String
    /// The window actually queried — less than 28 when plan limits
    /// clamp it; `0` when the query was skipped.
    public let windowDays: Int
    /// Requests contributing to the quantiles; `null` when unreported.
    public let sampleCount: Int?
    /// Whether a usable measurement was recorded.
    public let status: Status
    /// Edge-observed TTFB, 50th percentile, milliseconds.
    public let p50Ms: Double?
    /// Edge-observed TTFB, 95th percentile, milliseconds.
    public let p95Ms: Double?
    /// Edge-observed TTFB, 99th percentile, milliseconds.
    public let p99Ms: Double?
    /// Origin-server TTFB, 50th percentile, milliseconds.
    public let originP50Ms: Double?
    /// Origin-server TTFB, 95th percentile, milliseconds.
    public let originP95Ms: Double?
    /// Origin-server TTFB, 99th percentile, milliseconds.
    public let originP99Ms: Double?
    /// The recorded finding (plan gate, token scope) or failure detail.
    public let detail: String?

    /// Whether a usable measurement was recorded.
    public enum Status: String, Codable, Sendable {
        /// A usable measurement was recorded.
        case available
        /// No usable measurement — plan gate, token scope, or a
        /// refused, empty, or malformed response.
        case unavailable
    }

    private enum CodingKeys: String, CodingKey {
        case host, windowDays, sampleCount, status
        case p50Ms, p95Ms, p99Ms
        case originP50Ms, originP95Ms, originP99Ms
        case detail
    }

    /// Creates an edge result; quantiles the plan or token didn't expose
    /// encode as `null`.
    public init(
        host: String,
        windowDays: Int = 28,
        sampleCount: Int? = nil,
        status: Status,
        p50Ms: Double? = nil,
        p95Ms: Double? = nil,
        p99Ms: Double? = nil,
        originP50Ms: Double? = nil,
        originP95Ms: Double? = nil,
        originP99Ms: Double? = nil,
        detail: String? = nil
    ) {
        self.host = host
        self.windowDays = windowDays
        self.sampleCount = sampleCount
        self.status = status
        self.p50Ms = p50Ms
        self.p95Ms = p95Ms
        self.p99Ms = p99Ms
        self.originP50Ms = originP50Ms
        self.originP95Ms = originP95Ms
        self.originP99Ms = originP99Ms
        self.detail = detail
    }

    /// Decode the edge-TTFB shape and reject internally inconsistent
    /// evidence. An `available` row must be a real edge measurement in a
    /// queried window; an `unavailable` row must record its reason and must
    /// not smuggle measurement values readers could mistake for evidence.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        host = try container.decode(String.self, forKey: .host)
        windowDays = try container.decode(Int.self, forKey: .windowDays)
        sampleCount = try container.decodeIfPresent(Int.self, forKey: .sampleCount)
        status = try container.decode(Status.self, forKey: .status)
        p50Ms = try container.decodeIfPresent(Double.self, forKey: .p50Ms)
        p95Ms = try container.decodeIfPresent(Double.self, forKey: .p95Ms)
        p99Ms = try container.decodeIfPresent(Double.self, forKey: .p99Ms)
        originP50Ms = try container.decodeIfPresent(Double.self, forKey: .originP50Ms)
        originP95Ms = try container.decodeIfPresent(Double.self, forKey: .originP95Ms)
        originP99Ms = try container.decodeIfPresent(Double.self, forKey: .originP99Ms)
        detail = try container.decodeIfPresent(String.self, forKey: .detail)
        if let message = validationFailure {
            throw DecodingError.dataCorrupted(DecodingError.Context(
                codingPath: container.codingPath,
                debugDescription: message
            ))
        }
    }

    public func encode(to encoder: Encoder) throws {
        if let message = validationFailure {
            throw EncodingError.invalidValue(self, EncodingError.Context(
                codingPath: encoder.codingPath,
                debugDescription: message
            ))
        }
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(host, forKey: .host)
        try container.encode(windowDays, forKey: .windowDays)
        try container.encode(sampleCount, forKey: .sampleCount)
        try container.encode(status, forKey: .status)
        try container.encode(p50Ms, forKey: .p50Ms)
        try container.encode(p95Ms, forKey: .p95Ms)
        try container.encode(p99Ms, forKey: .p99Ms)
        try container.encode(originP50Ms, forKey: .originP50Ms)
        try container.encode(originP95Ms, forKey: .originP95Ms)
        try container.encode(originP99Ms, forKey: .originP99Ms)
        try container.encode(detail, forKey: .detail)
    }

    /// The first artifact-invariant violation, if any. `windowDays` is
    /// bounded by the contract's requested 28-day window; zero is reserved
    /// for a skipped query, so it can never carry an available measurement.
    private var validationFailure: String? {
        guard VitalsURLValidation.isValidMeasurementHost(host) else {
            return "edgeTtfb host must be a nonempty DNS-style host without URL delimiters or whitespace"
        }
        guard (0...Self.maximumWindowDays).contains(windowDays) else {
            return "edgeTtfb windowDays must be within the contract's 0...\(Self.maximumWindowDays) day range"
        }
        guard sampleCount == nil || sampleCount! >= 0 else {
            return "edgeTtfb sampleCount cannot be negative"
        }
        let edgeQuantiles = [p50Ms, p95Ms, p99Ms]
        let allQuantiles = edgeQuantiles + [originP50Ms, originP95Ms, originP99Ms]
        guard allQuantiles.allSatisfy(VitalsMetricValidation.isValidOptionalNonnegative) else {
            return "edgeTtfb quantiles must be finite nonnegative values when present"
        }
        if let detail {
            guard VitalsTextValidation.isValidConciseDetail(detail) else {
                return "edgeTtfb detail must be nonempty concise single-line text of at most 240 characters"
            }
        }
        switch status {
        case .available:
            guard windowDays >= 1 else {
                return "an available edgeTtfb result requires a queried window"
            }
            guard let sampleCount, sampleCount > 0 else {
                return "an available edgeTtfb result requires a positive sample count"
            }
            guard edgeQuantiles.contains(where: { $0 != nil }) else {
                return "an available edgeTtfb result requires at least one edge quantile"
            }
        case .unavailable:
            guard detail?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else {
                return "an unavailable edgeTtfb result requires a nonempty detail reason"
            }
            guard allQuantiles.allSatisfy({ $0 == nil }) else {
                return "an unavailable edgeTtfb result cannot carry measurement quantiles"
            }
        }
        return nil
    }
}
