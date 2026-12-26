//
//  FormFactorResult.swift
//  UtilLib
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// The outcome of one Observatory lab measurement attempt on one form
/// factor (mobile or desktop).
///
/// Encodes as `{"metrics": …, "error": …, "jsonReportUrl": …}` — the
/// schema's per-form-factor shape, so a failed call or report is
/// attributable rather than indistinguishable from absent data. Exactly
/// one measurement state holds: measured values, or the recorded reason
/// none exist. `jsonReportUrl` is lightweight vendor provenance, not an
/// archive dependency. Decoding rejects a payload carrying both or
/// neither measurement state — the contract permits exactly one.
public enum FormFactorResult: Codable, Equatable, Sendable {
    /// The instrument produced metrics.
    case metrics(LabMetrics, jsonReportUrl: String? = nil)
    /// The call or report failed; the payload records why.
    case failure(String, jsonReportUrl: String? = nil)

    /// The measured metrics, when this attempt succeeded.
    public var metrics: LabMetrics? {
        if case .metrics(let metrics, _) = self { metrics } else { nil }
    }

    /// The failure reason, when the attempt produced no metrics.
    public var error: String? {
        if case .failure(let error, _) = self { error } else { nil }
    }

    /// Cloudflare's vendor report URL when the API supplied one.
    public var jsonReportUrl: String? {
        switch self {
        case .metrics(_, let jsonReportUrl), .failure(_, let jsonReportUrl):
            return jsonReportUrl
        }
    }

    private enum CodingKeys: String, CodingKey {
        case metrics, error, jsonReportUrl
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let jsonReportUrl = try container.decodeIfPresent(String.self, forKey: .jsonReportUrl)
        guard VitalsTextValidation.isValidOptionalCanonicalText(jsonReportUrl) else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(
                    codingPath: container.codingPath,
                    debugDescription: "FormFactorResult jsonReportUrl must be nonempty canonical text when present"
                )
            )
        }
        switch (
            try container.decodeIfPresent(LabMetrics.self, forKey: .metrics),
            try container.decodeIfPresent(String.self, forKey: .error)
        ) {
        case (.some(let metrics), .none):
            self = .metrics(metrics, jsonReportUrl: jsonReportUrl)
        case (.none, .some(let error)):
            guard VitalsTextValidation.isValidConciseDetail(error) else {
                throw DecodingError.dataCorrupted(
                    DecodingError.Context(
                        codingPath: container.codingPath,
                        debugDescription: "FormFactorResult failure reason must be nonempty concise single-line text of at most 240 characters"
                    )
                )
            }
            self = .failure(error, jsonReportUrl: jsonReportUrl)
        default:
            throw DecodingError.dataCorrupted(
                DecodingError.Context(
                    codingPath: container.codingPath,
                    debugDescription: "FormFactorResult requires exactly one of 'metrics' or 'error'"
                )
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        if case .failure(let error, _) = self,
           !VitalsTextValidation.isValidConciseDetail(error) {
            throw EncodingError.invalidValue(self, EncodingError.Context(
                codingPath: encoder.codingPath,
                debugDescription: "FormFactorResult failure reason must be nonempty concise single-line text of at most 240 characters"
            ))
        }
        if !VitalsTextValidation.isValidOptionalCanonicalText(jsonReportUrl) {
            throw EncodingError.invalidValue(self, EncodingError.Context(
                codingPath: encoder.codingPath,
                debugDescription: "FormFactorResult jsonReportUrl must be nonempty canonical text when present"
            ))
        }
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .metrics(let metrics, let jsonReportUrl):
            try container.encode(metrics, forKey: .metrics)
            try container.encodeNil(forKey: .error)
            try container.encode(jsonReportUrl, forKey: .jsonReportUrl)
        case .failure(let error, let jsonReportUrl):
            try container.encodeNil(forKey: .metrics)
            try container.encode(error, forKey: .error)
            try container.encode(jsonReportUrl, forKey: .jsonReportUrl)
        }
    }
}
