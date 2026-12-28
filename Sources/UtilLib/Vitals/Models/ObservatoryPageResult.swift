//
//  ObservatoryPageResult.swift
//  UtilLib
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// Observatory result for one URL — mobile + desktop reports from a
/// single test, plus the test-level attribution the per-report shape
/// can't carry.
///
/// A refused trigger — or a test the availability preflight forbade
/// triggering — sets `testId` to `null`; a test that starts but never
/// completes keeps its `testId`
/// and records the poll failure in `error`. Either way `error` records
/// the reason and both form factors are `.failure`.
public struct ObservatoryPageResult: Codable, Equatable, Sendable {
    /// The URL the test targeted.
    public let url: String
    /// `null` when no trigger was accepted.
    public let testId: String?
    /// The region the test ran (or was requested) in.
    public let region: String
    /// Test-level failure (trigger refused, poll never completed); `null`
    /// when the test itself reached a terminal state.
    public let error: String?
    /// The mobile-report outcome.
    public let mobile: FormFactorResult
    /// The desktop-report outcome.
    public let desktop: FormFactorResult

    private enum CodingKeys: String, CodingKey {
        case url, testId, region, error, mobile, desktop
    }

    /// Creates a result; an untriggered or refused test passes `testId: nil`, the page-
    /// level `error`, and `.failure` for both form factors.
    public init(
        url: String,
        testId: String?,
        region: String,
        error: String?,
        mobile: FormFactorResult,
        desktop: FormFactorResult
    ) {
        self.url = url
        self.testId = testId
        self.region = region
        self.error = error
        self.mobile = mobile
        self.desktop = desktop
    }

    /// Decode the page shape and reject attribution states the collection
    /// flow cannot truthfully produce. A page-level failure must be carried
    /// by both form factors; a successful page must retain the test id that
    /// proves the test existed.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        url = try container.decode(String.self, forKey: .url)
        testId = try container.decodeIfPresent(String.self, forKey: .testId)
        region = try container.decode(String.self, forKey: .region)
        error = try container.decodeIfPresent(String.self, forKey: .error)
        mobile = try container.decode(FormFactorResult.self, forKey: .mobile)
        desktop = try container.decode(FormFactorResult.self, forKey: .desktop)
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
        try container.encode(url, forKey: .url)
        try container.encode(testId, forKey: .testId)
        try container.encode(region, forKey: .region)
        try container.encode(error, forKey: .error)
        try container.encode(mobile, forKey: .mobile)
        try container.encode(desktop, forKey: .desktop)
    }

    /// The first attribution-invariant violation, if any.
    private var validationFailure: String? {
        guard VitalsURLValidation.isValidHTTPURL(url) else {
            return "observatory page url must be an absolute HTTP(S) URL without userinfo or fragment"
        }
        guard VitalsTextValidation.isValidRequiredCanonicalText(region) else {
            return "observatory page region must be nonempty canonical text"
        }
        if !VitalsTextValidation.isValidOptionalCanonicalText(testId) {
            return "observatory testId must be nonempty canonical text when present"
        }
        if let error {
            guard VitalsTextValidation.isValidConciseDetail(error) else {
                return "observatory page error must be nonempty concise single-line text of at most 240 characters"
            }
            guard mobile.error != nil, desktop.error != nil else {
                return "a page-level observatory error requires both form factors to fail"
            }
        } else {
            guard testId != nil else {
                return "a successful observatory page requires its testId"
            }
        }
        return nil
    }
}
