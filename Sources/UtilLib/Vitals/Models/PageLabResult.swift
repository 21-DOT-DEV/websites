//
//  PageLabResult.swift
//  UtilLib
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// Lab results for one URL from PageSpeed Insights — repeated sampling
/// evidence and independently aggregated medians per form factor.
public struct PageLabResult: Codable, Equatable, Sendable {
    /// The measured URL.
    public let url: String
    /// The mobile-form-factor outcome.
    public let mobile: PageSpeedFormFactorResult
    /// The desktop-form-factor outcome.
    public let desktop: PageSpeedFormFactorResult

    /// Creates a page result with one repeated-measurement outcome per form factor.
    public init(url: String, mobile: PageSpeedFormFactorResult, desktop: PageSpeedFormFactorResult) {
        self.url = url
        self.mobile = mobile
        self.desktop = desktop
    }

    private enum CodingKeys: String, CodingKey {
        case url, mobile, desktop
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        url = try container.decode(String.self, forKey: .url)
        mobile = try container.decode(PageSpeedFormFactorResult.self, forKey: .mobile)
        desktop = try container.decode(PageSpeedFormFactorResult.self, forKey: .desktop)
        guard VitalsURLValidation.isValidHTTPURL(url) else {
            throw DecodingError.dataCorrupted(DecodingError.Context(
                codingPath: container.codingPath,
                debugDescription: "PageSpeed page url must be an absolute HTTP(S) URL without userinfo or fragment"
            ))
        }
    }

    public func encode(to encoder: Encoder) throws {
        guard VitalsURLValidation.isValidHTTPURL(url) else {
            throw EncodingError.invalidValue(url, EncodingError.Context(
                codingPath: encoder.codingPath,
                debugDescription: "PageSpeed page url must be an absolute HTTP(S) URL without userinfo or fragment"
            ))
        }
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(url, forKey: .url)
        try container.encode(mobile, forKey: .mobile)
        try container.encode(desktop, forKey: .desktop)
    }
}
