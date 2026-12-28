//
//  PageSpeedSampling.swift
//  UtilLib
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// Aggregation helpers for repeated, independently accepted lab metrics.
///
/// PSI analyses are partial more often than a single-number dashboard
/// suggests: one metric audit can error while the others produce useful
/// values. Aggregation therefore happens metric by metric, and coverage
/// is recorded beside every median rather than implied by the target
/// sample count.
public enum LabMetricsAggregation {
    /// The stable aggregation-method identifier written into the artifact.
    public static let method = "upper-median-per-metric"

    /// The aggregate median block and its per-metric coverage for a set of
    /// accepted analyses. The upper median selects an observed value for an
    /// even-sized sample rather than inventing an unmeasured midpoint; with
    /// the target's odd five samples it is the ordinary middle value.
    public static func aggregate(_ samples: [LabMetrics]) -> (
        metrics: LabMetrics, coverage: LabMetricCoverage
    ) {
        let coverage = LabMetricCoverage(
            lcpMs: series(samples.compactMap(\.lcpMs)),
            cls: series(samples.compactMap(\.cls)),
            tbtMs: series(samples.compactMap(\.tbtMs)),
            fcpMs: series(samples.compactMap(\.fcpMs)),
            speedIndexMs: series(samples.compactMap(\.speedIndexMs)),
            ttfbMs: series(samples.compactMap(\.ttfbMs)),
            performanceScore: series(samples.compactMap(\.performanceScore).map(Double.init))
        )
        let scoreMedian = upperMedian(samples.compactMap(\.performanceScore).map(Double.init))
        let metrics = LabMetrics(
            lcpMs: upperMedian(samples.compactMap(\.lcpMs)),
            cls: upperMedian(samples.compactMap(\.cls)),
            tbtMs: upperMedian(samples.compactMap(\.tbtMs)),
            fcpMs: upperMedian(samples.compactMap(\.fcpMs)),
            speedIndexMs: upperMedian(samples.compactMap(\.speedIndexMs)),
            ttfbMs: upperMedian(samples.compactMap(\.ttfbMs)),
            performanceScore: scoreMedian.map(Int.init)
        )
        return (metrics, coverage)
    }

    /// The upper median of finite values, or `nil` when no finite value exists.
    public static func upperMedian(_ values: [Double]) -> Double? {
        let finite = values.filter(\.isFinite).sorted()
        guard !finite.isEmpty else { return nil }
        return finite[finite.count / 2]
    }

    private static func series(_ values: [Double]) -> LabMetricCoverage.Series {
        let finite = values.filter(\.isFinite)
        return LabMetricCoverage.Series(
            sampleCount: finite.count,
            min: finite.min(),
            max: finite.max()
        )
    }
}

/// Coverage for every lab metric in a repeated PSI measurement cell.
/// `sampleCount` is the number of accepted analyses that yielded a finite
/// value for that metric; `min`/`max` expose spread without copying vendor
/// report blobs into the baseline.
public struct LabMetricCoverage: Codable, Equatable, Sendable {
    /// Largest Contentful Paint coverage.
    public let lcpMs: Series
    /// Cumulative Layout Shift coverage.
    public let cls: Series
    /// Total Blocking Time coverage.
    public let tbtMs: Series
    /// First Contentful Paint coverage.
    public let fcpMs: Series
    /// Speed Index coverage.
    public let speedIndexMs: Series
    /// Time to First Byte coverage.
    public let ttfbMs: Series
    /// Lighthouse performance-score coverage.
    public let performanceScore: Series

    /// Creates a coverage block. Each series is required so a reader never
    /// has to distinguish an absent key from zero valid samples.
    public init(
        lcpMs: Series,
        cls: Series,
        tbtMs: Series,
        fcpMs: Series,
        speedIndexMs: Series,
        ttfbMs: Series,
        performanceScore: Series
    ) {
        self.lcpMs = lcpMs
        self.cls = cls
        self.tbtMs = tbtMs
        self.fcpMs = fcpMs
        self.speedIndexMs = speedIndexMs
        self.ttfbMs = ttfbMs
        self.performanceScore = performanceScore
    }

    /// Coverage statistics for one metric. Extrema are `null` when
    /// `sampleCount` is zero; they are never fabricated as zero.
    public struct Series: Codable, Equatable, Sendable {
        /// Accepted analyses contributing a finite value for this metric.
        public let sampleCount: Int
        /// Lowest contributing value, `null` when uncovered.
        public let min: Double?
        /// Highest contributing value, `null` when uncovered.
        public let max: Double?

        /// Creates one metric-coverage series.
        public init(sampleCount: Int, min: Double? = nil, max: Double? = nil) {
            self.sampleCount = sampleCount
            self.min = min
            self.max = max
        }

        public func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(sampleCount, forKey: .sampleCount)
            try container.encode(min, forKey: .min)
            try container.encode(max, forKey: .max)
        }
    }
}

/// Shared exact-evidence comparison for PSI samples. A timestamp-changing
/// cache replay cannot be distinguished from an extraordinarily stable page,
/// so exact repetition is conservatively counted once. Comparison requires
/// at least one high-precision timing metric; two empty or coarse-only
/// results do not prove a replay.
package enum PageSpeedEvidenceDistinctness {
    /// Whether the evidence carries any timing precise enough to make an
    /// exact repeat suspicious: LCP, TBT, FCP, Speed Index, or TTFB. CLS
    /// and the integer performance score are deliberately insufficient on
    /// their own because genuine independent runs can share them commonly.
    static func hasComparableTimings(_ evidence: PageSpeedRunEvidence) -> Bool {
        evidence.metrics.lcpMs != nil
            || evidence.metrics.tbtMs != nil
            || evidence.metrics.fcpMs != nil
            || evidence.metrics.speedIndexMs != nil
            || evidence.metrics.ttfbMs != nil
    }

    /// Whether two evidence rows are identical in every retained field
    /// except `analysisTimestamp`.
    package static func sameEvidenceApartFromTimestamp(
        _ lhs: PageSpeedRunEvidence,
        _ rhs: PageSpeedRunEvidence
    ) -> Bool {
        lhs.lighthouseVersion == rhs.lighthouseVersion
            && lhs.finalDisplayedUrl == rhs.finalDisplayedUrl
            && lhs.userAgent == rhs.userAgent
            && lhs.benchmarkIndex == rhs.benchmarkIndex
            && lhs.warnings == rhs.warnings
            && lhs.metrics == rhs.metrics
            && lhs.metricErrors == rhs.metricErrors
    }

    /// The timestamp of the first accepted sample whose evidence exactly
    /// matches `evidence` apart from the timestamp, or `nil` when the check
    /// is inapplicable or no match exists.
    static func matchingSampleTimestamp(
        for evidence: PageSpeedRunEvidence,
        among samples: [PageSpeedRunEvidence]
    ) -> String? {
        guard hasComparableTimings(evidence) else { return nil }
        return samples.first { sample in
            hasComparableTimings(sample) && sameEvidenceApartFromTimestamp(sample, evidence)
        }?.analysisTimestamp
    }

    /// Whether a retained sample list already violates exact-evidence
    /// distinctness. Models enforce this in addition to timestamp uniqueness
    /// so a hand-written artifact cannot strengthen replayed evidence.
    static func containsExactEvidenceDuplicate(_ samples: [PageSpeedRunEvidence]) -> Bool {
        for (index, sample) in samples.enumerated() {
            guard hasComparableTimings(sample) else { continue }
            for earlier in samples[..<index] where hasComparableTimings(earlier) {
                if sameEvidenceApartFromTimestamp(earlier, sample) { return true }
            }
        }
        return false
    }
}

/// Structured evidence for one distinct, non-fatal PSI analysis.
///
/// This intentionally stores the measurements and concise provenance needed
/// to audit the baseline, not Lighthouse's large raw report payload.
public struct PageSpeedRunEvidence: Codable, Equatable, Sendable {
    /// PSI's analysis timestamp (`analysisUTCTimestamp`, with Lighthouse's
    /// `fetchTime` as the compatibility fallback). Timestamp uniqueness is
    /// necessary but not sufficient: exact repetition of every other retained
    /// field is cache-replay evidence when timing values exist to compare.
    public let analysisTimestamp: String
    /// Lighthouse version reported inside the result, when present.
    public let lighthouseVersion: String?
    /// The final displayed URL after PSI/Lighthouse navigation, when present.
    public let finalDisplayedUrl: String?
    /// Browser user agent reported by Lighthouse, when present.
    public let userAgent: String?
    /// Lighthouse's machine benchmark index, when present.
    public let benchmarkIndex: Double?
    /// Lighthouse `runWarnings`, preserved verbatim as warning flags.
    public let warnings: [String]
    /// The seven lab metric values independently extracted from this analysis.
    public let metrics: LabMetrics
    /// Concise per-metric audit error text keyed by artifact metric name.
    public let metricErrors: [String: String]

    /// Creates evidence for one accepted analysis.
    public init(
        analysisTimestamp: String,
        lighthouseVersion: String? = nil,
        finalDisplayedUrl: String? = nil,
        userAgent: String? = nil,
        benchmarkIndex: Double? = nil,
        warnings: [String] = [],
        metrics: LabMetrics,
        metricErrors: [String: String] = [:]
    ) {
        self.analysisTimestamp = analysisTimestamp
        self.lighthouseVersion = lighthouseVersion
        self.finalDisplayedUrl = finalDisplayedUrl
        self.userAgent = userAgent
        self.benchmarkIndex = benchmarkIndex
        self.warnings = warnings
        self.metrics = metrics
        self.metricErrors = metricErrors
    }

    /// Artifact metric names allowed in `metricErrors`.
    static let validMetricErrorKeys: Set<String> = [
        "lcpMs", "cls", "tbtMs", "fcpMs", "speedIndexMs", "ttfbMs", "performanceScore",
    ]

    /// Whether one value still has the schema's concise form: whitespace
    /// collapsed to a single line, no empty reason, and no more than 240
    /// characters. Truncation itself is lossless evidence policy, but an
    /// artifact may not smuggle an uncollapsed diagnostic blob under this key.
    static func isValidMetricErrorValue(_ value: String) -> Bool {
        VitalsTextValidation.isValidConciseDetail(value)
    }

    /// Optional provenance is either a nonempty canonical string or explicit
    /// null. The wire parser trims incidental whitespace before retaining a
    /// value, so padding-carrying text cannot be producer-shaped evidence.
    static func isValidOptionalProvenance(_ value: String?) -> Bool {
        VitalsTextValidation.isValidOptionalCanonicalText(value)
    }

    private enum CodingKeys: String, CodingKey {
        case analysisTimestamp, lighthouseVersion, finalDisplayedUrl, userAgent
        case benchmarkIndex, warnings, metrics, metricErrors
    }

    /// Decode one evidence row only when it satisfies the same timestamp
    /// and metric-vocabulary invariants the encoder emits.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        analysisTimestamp = try container.decode(String.self, forKey: .analysisTimestamp)
        lighthouseVersion = try container.decodeIfPresent(String.self, forKey: .lighthouseVersion)
        finalDisplayedUrl = try container.decodeIfPresent(String.self, forKey: .finalDisplayedUrl)
        userAgent = try container.decodeIfPresent(String.self, forKey: .userAgent)
        benchmarkIndex = try container.decodeIfPresent(Double.self, forKey: .benchmarkIndex)
        warnings = try container.decode([String].self, forKey: .warnings)
        metrics = try container.decode(LabMetrics.self, forKey: .metrics)
        metricErrors = try container.decode([String: String].self, forKey: .metricErrors)
        guard !analysisTimestamp.isEmpty, VitalsISO8601.isValidTimestamp(analysisTimestamp) else {
            throw DecodingError.dataCorrupted(DecodingError.Context(
                codingPath: container.codingPath,
                debugDescription: "retained samples must carry nonempty valid ISO8601 analysis timestamps"
            ))
        }
        guard Set(metricErrors.keys).isSubset(of: Self.validMetricErrorKeys) else {
            throw DecodingError.dataCorrupted(DecodingError.Context(
                codingPath: container.codingPath,
                debugDescription: "metricErrors keys must use the artifact's lab-metric vocabulary"
            ))
        }
        guard metricErrors.values.allSatisfy(Self.isValidMetricErrorValue) else {
            throw DecodingError.dataCorrupted(DecodingError.Context(
                codingPath: container.codingPath,
                debugDescription: "metricErrors values must be nonempty concise single-line text of at most 240 characters"
            ))
        }
        guard Self.isValidOptionalProvenance(lighthouseVersion),
              Self.isValidOptionalProvenance(finalDisplayedUrl),
              Self.isValidOptionalProvenance(userAgent) else {
            throw DecodingError.dataCorrupted(DecodingError.Context(
                codingPath: container.codingPath,
                debugDescription: "optional run provenance must be nonempty canonical text or explicit null"
            ))
        }
    }

    public func encode(to encoder: Encoder) throws {
        guard !analysisTimestamp.isEmpty, VitalsISO8601.isValidTimestamp(analysisTimestamp) else {
            throw EncodingError.invalidValue(analysisTimestamp, EncodingError.Context(
                codingPath: encoder.codingPath,
                debugDescription: "retained samples must carry nonempty valid ISO8601 analysis timestamps"
            ))
        }
        guard Set(metricErrors.keys).isSubset(of: Self.validMetricErrorKeys) else {
            throw EncodingError.invalidValue(metricErrors, EncodingError.Context(
                codingPath: encoder.codingPath,
                debugDescription: "metricErrors keys must use the artifact's lab-metric vocabulary"
            ))
        }
        guard metricErrors.values.allSatisfy(Self.isValidMetricErrorValue) else {
            throw EncodingError.invalidValue(metricErrors, EncodingError.Context(
                codingPath: encoder.codingPath,
                debugDescription: "metricErrors values must be nonempty concise single-line text of at most 240 characters"
            ))
        }
        guard Self.isValidOptionalProvenance(lighthouseVersion),
              Self.isValidOptionalProvenance(finalDisplayedUrl),
              Self.isValidOptionalProvenance(userAgent) else {
            throw EncodingError.invalidValue(self, EncodingError.Context(
                codingPath: encoder.codingPath,
                debugDescription: "optional run provenance must be nonempty canonical text or explicit null"
            ))
        }
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(analysisTimestamp, forKey: .analysisTimestamp)
        try container.encode(lighthouseVersion, forKey: .lighthouseVersion)
        try container.encode(finalDisplayedUrl, forKey: .finalDisplayedUrl)
        try container.encode(userAgent, forKey: .userAgent)
        try container.encode(benchmarkIndex, forKey: .benchmarkIndex)
        try container.encode(warnings, forKey: .warnings)
        try container.encode(metrics, forKey: .metrics)
        try container.encode(metricErrors, forKey: .metricErrors)
    }
}

/// A PSI attempt rejected before it could contribute a sample.
public struct PageSpeedRejectedAttempt: Codable, Equatable, Sendable {
    /// Why the attempt did not become a sample.
    public let kind: Kind
    /// The valid analysis timestamp when the response carried one; `null` for
    /// transport/API failures before a timestamped Lighthouse analysis and
    /// for malformed timestamp evidence that cannot be trusted.
    public let analysisTimestamp: String?
    /// Concise recorded reason.
    public let detail: String

    /// Rejection categories needed to audit sampling integrity.
    public enum Kind: String, Codable, Sendable {
        /// PSI returned the same analysis timestamp again, or returned a new
        /// timestamp over byte-identical retained evidence when timings exist
        /// to compare. Either shape is cache-replay evidence rather than a
        /// distinct measurement.
        case duplicate
        /// A Lighthouse analysis was fatal or lacked the metadata required
        /// to trust it as a measurement sample.
        case invalid
        /// Transport or API failure prevented a usable analysis.
        case failed
    }

    /// Creates a rejected-attempt record.
    public init(kind: Kind, analysisTimestamp: String? = nil, detail: String) {
        self.kind = kind
        self.analysisTimestamp = analysisTimestamp
        self.detail = detail
    }

    private enum CodingKeys: String, CodingKey {
        case kind, analysisTimestamp, detail
    }

    /// Decode one rejected-attempt row only when any timestamp it carries
    /// is trustworthy enough to compare for duplicate-analysis identity.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        kind = try container.decode(Kind.self, forKey: .kind)
        analysisTimestamp = try container.decodeIfPresent(String.self, forKey: .analysisTimestamp)
        detail = try container.decode(String.self, forKey: .detail)
        guard analysisTimestamp.map(VitalsISO8601.isValidTimestamp) != false else {
            throw DecodingError.dataCorrupted(DecodingError.Context(
                codingPath: container.codingPath,
                debugDescription: "rejected-attempt analysis timestamps must be ISO8601 when present"
            ))
        }
        guard VitalsTextValidation.isValidConciseDetail(detail) else {
            throw DecodingError.dataCorrupted(DecodingError.Context(
                codingPath: container.codingPath,
                debugDescription: "rejected-attempt detail must be nonempty concise single-line text of at most 240 characters"
            ))
        }
        guard kind != .duplicate || analysisTimestamp != nil else {
            throw DecodingError.dataCorrupted(DecodingError.Context(
                codingPath: container.codingPath,
                debugDescription: "a duplicate rejection must carry the repeated analysis timestamp it duplicates"
            ))
        }
    }

    public func encode(to encoder: Encoder) throws {
        guard analysisTimestamp.map(VitalsISO8601.isValidTimestamp) != false else {
            throw EncodingError.invalidValue(analysisTimestamp as Any, EncodingError.Context(
                codingPath: encoder.codingPath,
                debugDescription: "rejected-attempt analysis timestamps must be ISO8601 when present"
            ))
        }
        guard VitalsTextValidation.isValidConciseDetail(detail) else {
            throw EncodingError.invalidValue(detail, EncodingError.Context(
                codingPath: encoder.codingPath,
                debugDescription: "rejected-attempt detail must be nonempty concise single-line text of at most 240 characters"
            ))
        }
        guard kind != .duplicate || analysisTimestamp != nil else {
            throw EncodingError.invalidValue(analysisTimestamp as Any, EncodingError.Context(
                codingPath: encoder.codingPath,
                debugDescription: "a duplicate rejection must carry the repeated analysis timestamp it duplicates"
            ))
        }
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(kind, forKey: .kind)
        try container.encode(analysisTimestamp, forKey: .analysisTimestamp)
        try container.encode(detail, forKey: .detail)
    }
}

/// Provenance and coverage summary for one repeated PSI measurement cell.
public struct PageSpeedSamplingSummary: Codable, Equatable, Sendable {
    /// Stable aggregation method identifier.
    public let method: String
    /// Requested number of distinct analysis slots.
    public let targetSampleCount: Int
    /// Distinct non-fatal analyses retained in `samples`.
    public let sampleCount: Int
    /// Attempts rejected as duplicates, invalid analyses, or failures.
    public let rejectedAttemptCount: Int
    /// Per-metric valid-sample coverage and spread.
    public let coverage: LabMetricCoverage

    /// Creates a sampling summary.
    public init(
        method: String = LabMetricsAggregation.method,
        targetSampleCount: Int,
        sampleCount: Int,
        rejectedAttemptCount: Int,
        coverage: LabMetricCoverage
    ) {
        self.method = method
        self.targetSampleCount = targetSampleCount
        self.sampleCount = sampleCount
        self.rejectedAttemptCount = rejectedAttemptCount
        self.coverage = coverage
    }
}

/// The repeated-measurement outcome for PSI on one page and form factor.
///
/// `metrics` is the independently aggregated upper-median block. Unlike the
/// single-attempt ``FormFactorResult`` used by Observatory, partial success
/// is representable: retained samples, rejected attempts, and per-metric
/// coverage stay visible even when one logical sample slot ultimately failed.
public struct PageSpeedFormFactorResult: Codable, Equatable, Sendable {
    /// Aggregated medians when at least one distinct non-fatal analysis was
    /// retained; `null` when the cell produced none.
    public let metrics: LabMetrics?
    /// Cell-level failure detail when no analysis was retained; `null` when
    /// at least one sample exists. Reduced per-metric coverage is represented
    /// in `sampling.coverage`, not hidden in this error field.
    public let error: String?
    /// Target, aggregation method, counts, and per-metric coverage.
    public let sampling: PageSpeedSamplingSummary
    /// Distinct non-fatal analyses retained for aggregation.
    public let samples: [PageSpeedRunEvidence]
    /// Duplicate, invalid, and failed attempts in execution order.
    public let rejectedAttempts: [PageSpeedRejectedAttempt]

    /// Creates a form-factor result from retained and rejected attempts.
    /// Medians and coverage are computed independently per metric.
    public init(
        targetSampleCount: Int,
        samples: [PageSpeedRunEvidence],
        rejectedAttempts: [PageSpeedRejectedAttempt] = [],
        error: String? = nil
    ) {
        let aggregate = LabMetricsAggregation.aggregate(samples.map(\.metrics))
        self.metrics = samples.isEmpty ? nil : aggregate.metrics
        let errorHasText = error?.contains { !$0.isWhitespace } == true
        self.error = samples.isEmpty
            ? (errorHasText ? error : "no valid PSI analyses")
            : nil
        self.sampling = PageSpeedSamplingSummary(
            targetSampleCount: targetSampleCount,
            sampleCount: samples.count,
            rejectedAttemptCount: rejectedAttempts.count,
            coverage: aggregate.coverage
        )
        self.samples = samples
        self.rejectedAttempts = rejectedAttempts
    }

    /// A complete cell failure before any timestamped analysis was retained.
    public static func failure(
        _ detail: String,
        targetSampleCount: Int = 5,
        rejectedAttempts: [PageSpeedRejectedAttempt] = []
    ) -> PageSpeedFormFactorResult {
        PageSpeedFormFactorResult(
            targetSampleCount: targetSampleCount,
            samples: [],
            rejectedAttempts: rejectedAttempts,
            error: detail
        )
    }

    private enum CodingKeys: String, CodingKey {
        case metrics, error, sampling, samples, rejectedAttempts
    }

    /// Decode the repeated-measurement shape and reject internally
    /// inconsistent evidence. The duplicated counts and aggregate fields are
    /// conveniences for readers, not independent facts — a payload whose
    /// summary disagrees with its samples is corruption, not a plausible
    /// measurement.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let metrics = try container.decodeIfPresent(LabMetrics.self, forKey: .metrics)
        let error = try container.decodeIfPresent(String.self, forKey: .error)
        let sampling = try container.decode(PageSpeedSamplingSummary.self, forKey: .sampling)
        let samples = try container.decode([PageSpeedRunEvidence].self, forKey: .samples)
        let rejectedAttempts = try container.decode(
            [PageSpeedRejectedAttempt].self,
            forKey: .rejectedAttempts
        )
        let aggregate = LabMetricsAggregation.aggregate(samples.map(\.metrics))

        func corrupt(_ message: String) -> DecodingError {
            DecodingError.dataCorrupted(DecodingError.Context(
                codingPath: container.codingPath,
                debugDescription: message
            ))
        }

        guard sampling.method == LabMetricsAggregation.method else {
            throw corrupt("Unsupported PSI aggregation method '\(sampling.method)'")
        }
        guard sampling.targetSampleCount >= max(1, samples.count) else {
            throw corrupt("sampling.targetSampleCount is inconsistent with the retained samples")
        }
        let timestamps = samples.map(\.analysisTimestamp)
        let distinctnessKeys = timestamps.map(VitalsISO8601.distinctnessKey)
        guard timestamps.allSatisfy({ !$0.isEmpty && VitalsISO8601.isValidTimestamp($0) }),
              Set(distinctnessKeys).count == distinctnessKeys.count else {
            throw corrupt("retained samples must carry nonempty distinct ISO8601 analysis timestamps")
        }
        guard !PageSpeedEvidenceDistinctness.containsExactEvidenceDuplicate(samples) else {
            throw corrupt("retained samples must not exactly repeat non-timestamp evidence")
        }
        guard rejectedAttempts.allSatisfy({
            $0.analysisTimestamp.map(VitalsISO8601.isValidTimestamp) != false
        }) else {
            throw corrupt("rejected-attempt analysis timestamps must be ISO8601 when present")
        }
        guard sampling.sampleCount == samples.count else {
            throw corrupt("sampling.sampleCount does not equal samples.count")
        }
        guard sampling.rejectedAttemptCount == rejectedAttempts.count else {
            throw corrupt("sampling.rejectedAttemptCount does not equal rejectedAttempts.count")
        }
        let metricErrorKeys = Set(samples.flatMap { $0.metricErrors.keys })
        guard metricErrorKeys.isSubset(of: PageSpeedRunEvidence.validMetricErrorKeys) else {
            throw corrupt("metricErrors keys must use the artifact's lab-metric vocabulary")
        }
        guard sampling.coverage == aggregate.coverage else {
            throw corrupt("sampling.coverage does not match the retained samples")
        }
        if let error, !VitalsTextValidation.isValidConciseDetail(error) {
            throw corrupt("cell error must be nonempty concise single-line text of at most 240 characters")
        }
        if samples.isEmpty {
            guard metrics == nil, error?.contains(where: { !$0.isWhitespace }) == true else {
                throw corrupt("an empty PSI cell requires metrics null and a non-empty error")
            }
        } else {
            guard metrics == aggregate.metrics, error == nil else {
                throw corrupt("a sampled PSI cell requires aggregate metrics and error null")
            }
        }

        self.metrics = metrics
        self.error = error
        self.sampling = sampling
        self.samples = samples
        self.rejectedAttempts = rejectedAttempts
    }

    public func encode(to encoder: Encoder) throws {
        func invalid(_ message: String) -> EncodingError {
            EncodingError.invalidValue(self, EncodingError.Context(
                codingPath: encoder.codingPath,
                debugDescription: message
            ))
        }

        guard sampling.targetSampleCount >= max(1, samples.count) else {
            throw invalid("sampling.targetSampleCount is inconsistent with the retained samples")
        }
        let timestamps = samples.map(\.analysisTimestamp)
        let distinctnessKeys = timestamps.map(VitalsISO8601.distinctnessKey)
        guard timestamps.allSatisfy({ !$0.isEmpty && VitalsISO8601.isValidTimestamp($0) }),
              Set(distinctnessKeys).count == distinctnessKeys.count else {
            throw invalid("retained samples must carry nonempty distinct ISO8601 analysis timestamps")
        }
        guard !PageSpeedEvidenceDistinctness.containsExactEvidenceDuplicate(samples) else {
            throw invalid("retained samples must not exactly repeat non-timestamp evidence")
        }
        guard rejectedAttempts.allSatisfy({
            $0.analysisTimestamp.map(VitalsISO8601.isValidTimestamp) != false
        }) else {
            throw invalid("rejected-attempt analysis timestamps must be ISO8601 when present")
        }
        let metricErrorKeys = Set(samples.flatMap { $0.metricErrors.keys })
        guard metricErrorKeys.isSubset(of: PageSpeedRunEvidence.validMetricErrorKeys) else {
            throw invalid("metricErrors keys must use the artifact's lab-metric vocabulary")
        }
        if let error, !VitalsTextValidation.isValidConciseDetail(error) {
            throw invalid("cell error must be nonempty concise single-line text of at most 240 characters")
        }

        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(metrics, forKey: .metrics)
        try container.encode(error, forKey: .error)
        try container.encode(sampling, forKey: .sampling)
        try container.encode(samples, forKey: .samples)
        try container.encode(rejectedAttempts, forKey: .rejectedAttempts)
    }
}
