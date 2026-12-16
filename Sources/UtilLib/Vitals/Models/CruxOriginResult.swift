//
//  CruxOriginResult.swift
//  UtilLib
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// CrUX probe result for one origin and one requested device population.
///
/// The baseline records the all-device aggregate plus explicit phone and
/// desktop records. Tablet traffic remains visible through the aggregate
/// record and its device-mix fractions.
public struct CruxOriginResult: Codable, Equatable, Sendable {
    /// The probed origin, e.g. `https://21.dev`.
    public let origin: String
    /// The device population this record describes.
    public let formFactor: FormFactor
    /// The probe outcome.
    public let status: Status
    /// p75 field metrics when `status == .available`; `null` otherwise.
    public let p75: P75?
    /// CrUX's rolling collection window when returned; `null` otherwise.
    public let collectionPeriod: CollectionPeriod?
    /// Aggregate device-share fractions; populated for the all-device record
    /// when CrUX returns the `form_factors` metric.
    public let deviceMix: DeviceMix?
    /// The recorded finding or failure detail.
    public let detail: String?

    /// Device population represented by one CrUX record. `all` is emitted
    /// by omitting CrUX's optional `formFactor` request key.
    public enum FormFactor: String, Codable, Sendable {
        /// Aggregate across phone, desktop, tablet, and any other population.
        case all
        /// Phones only.
        case phone
        /// Desktop devices only.
        case desktop
    }

    /// Outcome of a CrUX origin probe.
    public enum Status: String, Codable, Sendable {
        /// Origin not in the dataset — expected below the eligibility threshold.
        case insufficient
        /// Origin data was returned.
        case available
        /// The query itself failed.
        case error
    }

    /// Creates a probe result; `p75` is populated only on `.available`.
    public init(
        origin: String,
        formFactor: FormFactor = .all,
        status: Status,
        p75: P75? = nil,
        collectionPeriod: CollectionPeriod? = nil,
        deviceMix: DeviceMix? = nil,
        detail: String? = nil
    ) {
        self.origin = origin
        self.formFactor = formFactor
        self.status = status
        self.p75 = p75
        self.collectionPeriod = collectionPeriod
        self.deviceMix = deviceMix
        self.detail = detail
    }

    private enum CodingKeys: String, CodingKey {
        case origin, formFactor, status, p75, collectionPeriod, deviceMix, detail
    }

    /// Decode one population record and reject internally inconsistent
    /// measurement states. `detail` remains optional evidence because a
    /// reader may not know why an older artifact omitted it, but measurement
    /// blocks cannot migrate across states: available data must have a p75
    /// object, while an insufficient/error record cannot claim field values
    /// or collection provenance. Device mix is aggregate-only evidence.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        origin = try container.decode(String.self, forKey: .origin)
        formFactor = try container.decode(FormFactor.self, forKey: .formFactor)
        status = try container.decode(Status.self, forKey: .status)
        p75 = try container.decodeIfPresent(P75.self, forKey: .p75)
        collectionPeriod = try container.decodeIfPresent(CollectionPeriod.self, forKey: .collectionPeriod)
        deviceMix = try container.decodeIfPresent(DeviceMix.self, forKey: .deviceMix)
        detail = try container.decodeIfPresent(String.self, forKey: .detail)

        func corrupt(_ message: String) -> DecodingError {
            DecodingError.dataCorrupted(DecodingError.Context(
                codingPath: container.codingPath,
                debugDescription: message
            ))
        }

        guard VitalsURLValidation.isValidHTTPOrigin(origin) else {
            throw corrupt("CrUX origin must be an absolute HTTP(S) origin URL without userinfo, page path, query, or fragment")
        }
        switch status {
        case .available:
            guard let p75,
                  [p75.lcpMs, p75.inpMs, p75.cls, p75.fcpMs, p75.ttfbMs].contains(where: { $0 != nil }) else {
                throw corrupt("an available CrUX record requires at least one usable p75 value")
            }
        case .insufficient, .error:
            guard p75 == nil, collectionPeriod == nil, deviceMix == nil else {
                throw corrupt("an insufficient/error CrUX record cannot carry measurement data")
            }
        }
        if formFactor != .all, deviceMix != nil {
            throw corrupt("CrUX deviceMix is valid only on the all-device aggregate")
        }
        if let detail {
            guard VitalsTextValidation.isValidConciseDetail(detail) else {
                throw corrupt("CrUX detail must be nonempty concise single-line text of at most 240 characters")
            }
        }
    }

    public func encode(to encoder: Encoder) throws {
        func invalid(_ message: String) -> EncodingError {
            EncodingError.invalidValue(self, EncodingError.Context(
                codingPath: encoder.codingPath,
                debugDescription: message
            ))
        }
        guard VitalsURLValidation.isValidHTTPOrigin(origin) else {
            throw invalid("CrUX origin must be an absolute HTTP(S) origin URL without userinfo, page path, query, or fragment")
        }
        switch status {
        case .available:
            guard let p75,
                  [p75.lcpMs, p75.inpMs, p75.cls, p75.fcpMs, p75.ttfbMs].contains(where: { $0 != nil }) else {
                throw invalid("an available CrUX record requires at least one usable p75 value")
            }
        case .insufficient, .error:
            guard p75 == nil, collectionPeriod == nil, deviceMix == nil else {
                throw invalid("an insufficient/error CrUX record cannot carry measurement data")
            }
        }
        if formFactor != .all, deviceMix != nil {
            throw invalid("CrUX deviceMix is valid only on the all-device aggregate")
        }
        if let detail {
            guard VitalsTextValidation.isValidConciseDetail(detail) else {
                throw invalid("CrUX detail must be nonempty concise single-line text of at most 240 characters")
            }
        }

        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(origin, forKey: .origin)
        try container.encode(formFactor, forKey: .formFactor)
        try container.encode(status, forKey: .status)
        try container.encode(p75, forKey: .p75)
        try container.encode(collectionPeriod, forKey: .collectionPeriod)
        try container.encode(deviceMix, forKey: .deviceMix)
        try container.encode(detail, forKey: .detail)
    }
}

extension CruxOriginResult {
    /// The field-metric percentile block for one origin and form factor — the
    /// five metrics CrUX reports at p75, including INP, which has no lab
    /// equivalent in `LabMetrics`.
    public struct P75: Codable, Equatable, Sendable {
        /// Largest Contentful Paint at p75, milliseconds.
        public let lcpMs: Double?
        /// Interaction to Next Paint — field data only.
        public let inpMs: Double?
        /// Cumulative Layout Shift at p75 — unitless.
        public let cls: Double?
        /// First Contentful Paint at p75, milliseconds.
        public let fcpMs: Double?
        /// Time to First Byte at p75, milliseconds.
        public let ttfbMs: Double?

        /// Creates a p75 block; unreported metrics encode as `null`.
        public init(
            lcpMs: Double? = nil,
            inpMs: Double? = nil,
            cls: Double? = nil,
            fcpMs: Double? = nil,
            ttfbMs: Double? = nil
        ) {
            self.lcpMs = lcpMs
            self.inpMs = inpMs
            self.cls = cls
            self.fcpMs = fcpMs
            self.ttfbMs = ttfbMs
        }

        private enum CodingKeys: String, CodingKey {
            case lcpMs, inpMs, cls, fcpMs, ttfbMs
        }

        /// Decodes p75 measurements only inside their finite nonnegative
        /// physical domain. Missing keys remain absent evidence.
        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            lcpMs = try container.decodeIfPresent(Double.self, forKey: .lcpMs)
            inpMs = try container.decodeIfPresent(Double.self, forKey: .inpMs)
            cls = try container.decodeIfPresent(Double.self, forKey: .cls)
            fcpMs = try container.decodeIfPresent(Double.self, forKey: .fcpMs)
            ttfbMs = try container.decodeIfPresent(Double.self, forKey: .ttfbMs)
            guard [lcpMs, inpMs, cls, fcpMs, ttfbMs]
                .allSatisfy(VitalsMetricValidation.isValidOptionalNonnegative) else {
                throw DecodingError.dataCorrupted(DecodingError.Context(
                    codingPath: container.codingPath,
                    debugDescription: "CrUX p75 measurements must be finite nonnegative values when present"
                ))
            }
        }

        public func encode(to encoder: Encoder) throws {
            guard [lcpMs, inpMs, cls, fcpMs, ttfbMs]
                .allSatisfy(VitalsMetricValidation.isValidOptionalNonnegative) else {
                throw EncodingError.invalidValue(self, EncodingError.Context(
                    codingPath: encoder.codingPath,
                    debugDescription: "CrUX p75 measurements must be finite nonnegative values when present"
                ))
            }
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(lcpMs, forKey: .lcpMs)
            try container.encode(inpMs, forKey: .inpMs)
            try container.encode(cls, forKey: .cls)
            try container.encode(fcpMs, forKey: .fcpMs)
            try container.encode(ttfbMs, forKey: .ttfbMs)
        }
    }

    /// Inclusive calendar dates for CrUX's rolling collection window.
    /// Dates encode as `yyyy-mm-dd` strings; they are provenance, not times.
    public struct CollectionPeriod: Codable, Equatable, Sendable {
        /// First date in the collection window.
        public let firstDate: String
        /// Last date in the collection window.
        public let lastDate: String

        /// Creates a collection-period provenance record.
        public init(firstDate: String, lastDate: String) {
            self.firstDate = firstDate
            self.lastDate = lastDate
        }

        private enum CodingKeys: String, CodingKey {
            case firstDate, lastDate
        }

        /// Decodes provenance only when both fields are valid `yyyy-mm-dd`
        /// calendar dates in chronological order.
        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            let firstDate = try container.decode(String.self, forKey: .firstDate)
            let lastDate = try container.decode(String.self, forKey: .lastDate)
            guard Self.isValid(firstDate: firstDate, lastDate: lastDate) else {
                throw DecodingError.dataCorrupted(DecodingError.Context(
                    codingPath: container.codingPath,
                    debugDescription: "CrUX collectionPeriod must contain ordered yyyy-mm-dd calendar dates"
                ))
            }
            self.firstDate = firstDate
            self.lastDate = lastDate
        }

        public func encode(to encoder: Encoder) throws {
            guard Self.isValid(firstDate: firstDate, lastDate: lastDate) else {
                throw EncodingError.invalidValue(self, EncodingError.Context(
                    codingPath: encoder.codingPath,
                    debugDescription: "CrUX collectionPeriod must contain ordered yyyy-mm-dd calendar dates"
                ))
            }
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(firstDate, forKey: .firstDate)
            try container.encode(lastDate, forKey: .lastDate)
        }

        /// Returns whether both strings are valid calendar dates in
        /// chronological order. Internal so the CrUX wire parser can apply
        /// the same artifact invariant before constructing a record.
        static func isValid(firstDate: String, lastDate: String) -> Bool {
            guard let first = parseCalendarDate(firstDate),
                  let last = parseCalendarDate(lastDate) else { return false }
            return first <= last
        }

        /// Strictly parses one calendar date. The round-trip comparison
        /// rejects nonexistent dates that a lenient formatter would roll
        /// into a neighboring month.
        private static func parseCalendarDate(_ value: String) -> Date? {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.dateFormat = "yyyy-MM-dd"
            formatter.isLenient = false
            guard let date = formatter.date(from: value),
                  formatter.string(from: date) == value else { return nil }
            return date
        }
    }

    /// Fraction of aggregate traffic attributed to each CrUX device class.
    /// Fractions are CrUX's reported values, not normalized corrections.
    public struct DeviceMix: Codable, Equatable, Sendable {
        /// Desktop fraction, when reported.
        public let desktop: Double?
        /// Phone fraction, when reported.
        public let phone: Double?
        /// Tablet fraction, when reported.
        public let tablet: Double?

        /// Creates a device-mix block; unreported classes encode as `null`.
        public init(desktop: Double? = nil, phone: Double? = nil, tablet: Double? = nil) {
            self.desktop = desktop
            self.phone = phone
            self.tablet = tablet
        }

        private enum CodingKeys: String, CodingKey {
            case desktop, phone, tablet
        }

        /// Decodes CrUX fractions only inside their defined unit interval.
        /// The three named classes are disjoint, so their sum cannot exceed
        /// one apart from CrUX's documented four-decimal rounding.
        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            let desktop = try container.decodeIfPresent(Double.self, forKey: .desktop)
            let phone = try container.decodeIfPresent(Double.self, forKey: .phone)
            let tablet = try container.decodeIfPresent(Double.self, forKey: .tablet)
            guard desktop != nil || phone != nil || tablet != nil,
                  Self.isValid(desktop: desktop, phone: phone, tablet: tablet) else {
                throw DecodingError.dataCorrupted(DecodingError.Context(
                    codingPath: container.codingPath,
                    debugDescription: "CrUX deviceMix requires at least one finite unit-interval fraction"
                ))
            }
            self.desktop = desktop
            self.phone = phone
            self.tablet = tablet
        }

        /// Returns whether the optional fractions are finite unit-interval
        /// values whose disjoint total cannot exceed one beyond CrUX's
        /// documented four-decimal rounding noise. Three independently
        /// rounded fractions can legitimately sum slightly above one;
        /// a materially larger total is corruption. Internal so the CrUX
        /// wire parser can apply the same artifact invariant.
        static func isValid(desktop: Double?, phone: Double?, tablet: Double?) -> Bool {
            let fractions = [desktop, phone, tablet].compactMap { $0 }
            return fractions.allSatisfy { $0.isFinite && $0 >= 0 && $0 <= 1 }
                && fractions.reduce(0, +) <= 1.0002
        }

        public func encode(to encoder: Encoder) throws {
            guard desktop != nil || phone != nil || tablet != nil,
                  Self.isValid(desktop: desktop, phone: phone, tablet: tablet) else {
                throw EncodingError.invalidValue(self, EncodingError.Context(
                    codingPath: encoder.codingPath,
                    debugDescription: "CrUX deviceMix requires at least one finite unit-interval fraction"
                ))
            }
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(desktop, forKey: .desktop)
            try container.encode(phone, forKey: .phone)
            try container.encode(tablet, forKey: .tablet)
        }
    }
}
