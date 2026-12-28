//
//  VitalsBaseline.swift
//  UtilLib
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// The committed baseline artifact — `baseline.json` schema v2
/// (`Development/Specs/009-cwv-baseline/contracts/baseline-schema.md`).
/// Holds measured values, not budget thresholds.
public struct VitalsBaseline: Codable, Equatable, Sendable {
    /// Schema version — bumps only on a breaking change.
    public let schemaVersion: Int
    /// When the credentialed run produced the data; `null` while pending.
    public let generatedAt: Date?
    /// The artifact's overall state.
    public let status: Status
    /// The origins this baseline covers.
    public let origins: [String]
    /// Real-user (CrUX) and edge-observed results.
    public let fieldData: FieldData
    /// Observatory and PageSpeed lab results.
    public let lab: Lab
    /// The resolved URL list actually measured.
    public let pageSet: [String]
    /// Recorded gaps by stable id — findings, not failures.
    public let gaps: [String]
    /// Free-text findings.
    public let notes: [String]

    /// Whether every requested section has data or a recorded reason.
    public enum Status: String, Codable, Sendable {
        /// No credentialed run yet.
        case pending
        /// Some pages or sections errored.
        case partial
        /// Every section has data or a recorded unavailability reason.
        case complete
    }

    /// Field-data section — real-user and edge-observed results.
    public struct FieldData: Codable, Equatable, Sendable {
        /// Three CrUX probes per origin: all-device, phone, and desktop.
        public let crux: [CruxOriginResult]
        /// One edge-TTFB result per host.
        public let edgeTtfb: [EdgeTtfbResult]

        /// Creates field data; empty until the run reports.
        public init(crux: [CruxOriginResult] = [], edgeTtfb: [EdgeTtfbResult] = []) {
            self.crux = crux
            self.edgeTtfb = edgeTtfb
        }
    }

    /// Lab section — both instruments, side by side per page.
    public struct Lab: Codable, Equatable, Sendable {
        /// One Observatory result per page.
        public let observatory: [ObservatoryPageResult]
        /// One PageSpeed Insights result per page.
        public let pagespeed: [PageLabResult]

        /// Creates a lab section; empty until the run reports.
        public init(observatory: [ObservatoryPageResult] = [], pagespeed: [PageLabResult] = []) {
            self.observatory = observatory
            self.pagespeed = pagespeed
        }
    }

    /// Creates a baseline; `schemaVersion` is fixed at 2. `status` is
    /// required so a populated artifact can't silently claim to be
    /// pending; `gaps` defaults to none — recorded gaps are supplied by
    /// the run that observed them, or by ``pending(origins:)``.
    /// `generatedAt` is normalized to whole seconds — the wire format
    /// carries no sub-second component, so the in-memory value equals
    /// what a round-trip through `baseline.json` produces.
    public init(
        generatedAt: Date? = nil,
        status: Status,
        origins: [String] = [],
        fieldData: FieldData = FieldData(),
        lab: Lab = Lab(),
        pageSet: [String] = [],
        gaps: [String] = [],
        notes: [String] = []
    ) {
        self.schemaVersion = 2
        self.generatedAt = generatedAt.map {
            Date(timeIntervalSince1970: $0.timeIntervalSince1970.rounded(.down))
        }
        self.status = status
        self.origins = origins
        self.fieldData = fieldData
        self.lab = lab
        self.pageSet = pageSet
        self.gaps = gaps
        self.notes = notes
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, generatedAt, status, origins, fieldData, lab, pageSet, gaps, notes
    }

    /// Decodes only schema v2 — any other `schemaVersion` is a different
    /// artifact shape and fails loudly rather than reading plausible-looking
    /// fields from a format this type can't represent. When a v3 schema is
    /// designed, it gets its own type and version dispatch happens at the
    /// reader boundary.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let version = try container.decode(Int.self, forKey: .schemaVersion)
        guard version == 2 else {
            throw DecodingError.dataCorruptedError(
                forKey: .schemaVersion,
                in: container,
                debugDescription: "Unsupported baseline schema version \(version); this model reads v2."
            )
        }
        schemaVersion = version
        if let string = try container.decodeIfPresent(String.self, forKey: .generatedAt) {
            guard let date = VitalsISO8601.wholeSecondUTCDate(from: string) else {
                throw DecodingError.dataCorruptedError(
                    forKey: .generatedAt,
                    in: container,
                    debugDescription: "generatedAt must be a whole-second UTC ISO8601 string, got '\(string)'"
                )
            }
            generatedAt = date
        } else {
            generatedAt = nil
        }
        status = try container.decode(Status.self, forKey: .status)
        switch status {
        case .pending:
            guard generatedAt == nil else {
                throw DecodingError.dataCorruptedError(
                    forKey: .generatedAt,
                    in: container,
                    debugDescription: "a pending baseline must encode generatedAt as null"
                )
            }
        case .partial, .complete:
            guard generatedAt != nil else {
                throw DecodingError.dataCorruptedError(
                    forKey: .generatedAt,
                    in: container,
                    debugDescription: "a measured baseline requires generatedAt"
                )
            }
        }
        origins = try container.decode([String].self, forKey: .origins)
        fieldData = try container.decode(FieldData.self, forKey: .fieldData)
        lab = try container.decode(Lab.self, forKey: .lab)
        pageSet = try container.decode([String].self, forKey: .pageSet)
        gaps = try container.decode([String].self, forKey: .gaps)
        notes = try container.decode([String].self, forKey: .notes)
        if let message = validationFailure {
            throw DecodingError.dataCorrupted(DecodingError.Context(
                codingPath: container.codingPath,
                debugDescription: message
            ))
        }
    }

    /// A pending baseline for `--write-pending` and the committed placeholder —
    /// `.pending`, no measurements, and only the structural Search Console
    /// integration gap. CrUX/INP gaps are evidence-derived and must not be
    /// asserted before the first measurement run.
    public static func pending(origins: [String]) -> VitalsBaseline {
        VitalsBaseline(
            status: .pending,
            origins: origins,
            gaps: ["gsc-cwv"],
            notes: ["Pending first credentialed run — see Development/Specs/009-cwv-baseline/plan.md"]
        )
    }

    public func encode(to encoder: Encoder) throws {
        if let message = validationFailure {
            throw EncodingError.invalidValue(self, EncodingError.Context(
                codingPath: encoder.codingPath,
                debugDescription: message
            ))
        }

        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schemaVersion, forKey: .schemaVersion)
        if let generatedAt {
            try container.encode(ISO8601DateFormatter().string(from: generatedAt), forKey: .generatedAt)
        } else {
            try container.encodeNil(forKey: .generatedAt)
        }
        try container.encode(status, forKey: .status)
        try container.encode(origins, forKey: .origins)
        try container.encode(fieldData, forKey: .fieldData)
        try container.encode(lab, forKey: .lab)
        try container.encode(pageSet, forKey: .pageSet)
        try container.encode(gaps, forKey: .gaps)
        try container.encode(notes, forKey: .notes)
    }

    /// The first root artifact-invariant violation, if any. `pending` means
    /// no credentialed measurement run happened, so measurement rows and a
    /// measured `pageSet` cannot truthfully appear even though `origins`,
    /// gaps, and notes may already be known offline.
    private var validationFailure: String? {
        guard origins.allSatisfy(VitalsURLValidation.isValidHTTPOrigin) else {
            return "baseline origins must be absolute HTTP(S) origin URLs without userinfo, page path, query, or fragment"
        }
        guard pageSet.allSatisfy(VitalsURLValidation.isValidHTTPURL) else {
            return "baseline pageSet entries must be absolute HTTP(S) URLs without userinfo or fragment"
        }
        guard origins.compactMap(VitalsURLValidation.canonicalHTTPOriginKey).count == origins.count,
              Set(origins.compactMap(VitalsURLValidation.canonicalHTTPOriginKey)).count == origins.count else {
            return "baseline origins must not contain duplicate or equivalent-spelling origins"
        }
        let pageKeys = pageSet.compactMap(VitalsURLValidation.canonicalHTTPPageKey)
        guard pageKeys.count == pageSet.count, Set(pageKeys).count == pageKeys.count else {
            return "baseline pageSet entries must not contain duplicate or equivalent-spelling pages"
        }
        guard gaps.allSatisfy(VitalsTextValidation.isValidStableIdentifier),
              Set(gaps).count == gaps.count else {
            return "baseline gaps must be unique stable identifiers — lowercase ASCII alphanumeric segments joined by single hyphens"
        }
        guard notes.allSatisfy(VitalsTextValidation.isValidRequiredCanonicalText),
              Set(notes).count == notes.count else {
            return "baseline notes must be unique nonempty findings without leading or trailing whitespace"
        }

        // Rows are scoped evidence, not independent assertions: a row that
        // names an undeclared origin/page contradicts the root scope, and a
        // repeated row violates the schema's one-record-per-target shape.
        // Missing rows remain representable because a subsystem can fail
        // before producing its error rows; contradictory rows cannot.
        let declaredOrigins = Set(origins)
        let declaredOriginKeys = Set(origins.compactMap(VitalsURLValidation.canonicalHTTPOriginKey))
        guard pageSet.allSatisfy({ page in
            guard var components = URLComponents(string: page) else { return false }
            components.path = ""
            components.query = nil
            components.fragment = nil
            guard let originString = components.string,
                  let key = VitalsURLValidation.canonicalHTTPOriginKey(originString) else { return false }
            return declaredOriginKeys.contains(key)
        }) else {
            return "baseline pageSet entries must belong to the baseline's declared origins"
        }
        guard fieldData.crux.allSatisfy({ declaredOrigins.contains($0.origin) }) else {
            return "CrUX rows must belong to the baseline's declared origins"
        }
        let cruxKeys = fieldData.crux.map { "\($0.origin)|\($0.formFactor.rawValue)" }
        guard Set(cruxKeys).count == cruxKeys.count else {
            return "CrUX rows must not duplicate an origin/form-factor population"
        }

        let declaredHosts = Set(origins.compactMap {
            URLComponents(string: $0)?.host?.lowercased()
        })
        guard fieldData.edgeTtfb.allSatisfy({ declaredHosts.contains($0.host.lowercased()) }) else {
            return "edgeTtfb rows must belong to hosts covered by the declared origins"
        }
        let edgeHosts = fieldData.edgeTtfb.map { $0.host.lowercased() }
        guard Set(edgeHosts).count == edgeHosts.count else {
            return "edgeTtfb rows must not duplicate a host"
        }

        let declaredPages = Set(pageSet)
        guard lab.observatory.allSatisfy({ declaredPages.contains($0.url) }),
              lab.pagespeed.allSatisfy({ declaredPages.contains($0.url) }) else {
            return "lab rows must belong to the baseline's declared pageSet"
        }
        guard Set(lab.observatory.map(\.url)).count == lab.observatory.count,
              Set(lab.pagespeed.map(\.url)).count == lab.pagespeed.count else {
            return "lab rows must not duplicate a measured page"
        }
        switch status {
        case .pending:
            guard generatedAt == nil else {
                return "baseline status and generatedAt are inconsistent"
            }
            guard fieldData.crux.isEmpty, fieldData.edgeTtfb.isEmpty,
                  lab.observatory.isEmpty, lab.pagespeed.isEmpty else {
                return "a pending baseline cannot carry measurement rows"
            }
            guard pageSet.isEmpty else {
                return "a pending baseline cannot carry a measured pageSet"
            }
            guard Set(gaps).isSubset(of: ["gsc-cwv"]) else {
                return "a pending baseline must not carry subsystem-specific measurement gaps"
            }
        case .partial, .complete:
            guard generatedAt != nil else {
                return "baseline status and generatedAt are inconsistent"
            }
            guard !origins.isEmpty, !pageSet.isEmpty else {
                return "a measured baseline requires nonempty origins and pageSet"
            }
        }
        if status == .complete {
            // Completeness is a claim about coverage, not merely a run date:
            // each requested origin/page must have its recorded row even when
            // that row says the source was legitimately unavailable. Missing
            // rows remain representable in partial artifacts.
            let expectedCruxKeys = Set(origins.flatMap { origin in
                [CruxOriginResult.FormFactor.all, .phone, .desktop].map {
                    "\(origin)|\($0.rawValue)"
                }
            })
            guard Set(cruxKeys) == expectedCruxKeys else {
                return "a complete baseline requires one CrUX row for every origin/form-factor population"
            }
            guard Set(edgeHosts) == declaredHosts else {
                return "a complete baseline requires one edgeTtfb row for every declared host"
            }
            guard Set(lab.observatory.map(\.url)) == declaredPages,
                  Set(lab.pagespeed.map(\.url)) == declaredPages else {
                return "a complete baseline requires one Observatory and one PageSpeed row for every declared page"
            }

            // Recorded unavailability can still be complete coverage; hard
            // measurement errors cannot. Edge TTFB has only an unavailable
            // state in the schema, so its detail is the reason either way.
            guard !fieldData.crux.contains(where: { $0.status == .error }) else {
                return "a complete baseline cannot carry CrUX error rows"
            }
            guard !lab.observatory.contains(where: {
                $0.error != nil || $0.mobile.error != nil || $0.desktop.error != nil
            }) else {
                return "a complete baseline cannot carry Observatory failure rows"
            }
            guard !lab.pagespeed.contains(where: {
                $0.mobile.error != nil || $0.desktop.error != nil
            }) else {
                return "a complete baseline cannot carry PageSpeed failure rows"
            }
        }
        return nil
    }
}
