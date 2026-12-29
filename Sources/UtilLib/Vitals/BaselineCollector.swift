//
//  BaselineCollector.swift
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

/// A whole-run collection failure known before expensive measurement begins.
public enum BaselineCollectionError: Error, Equatable, CustomStringConvertible, Sendable {
    /// Observatory availability proved insufficient for the requested scope.
    case observatoryInsufficient(String)
    /// Observatory availability could not prove sufficient quota and region access.
    case observatorySufficiencyUnknown(String)
    /// A validated scope nevertheless could not produce measurement hosts.
    case invalidScope(String)

    public var description: String {
        switch self {
        case .observatoryInsufficient(let detail): detail
        case .observatorySufficiencyUnknown(let detail): detail
        case .invalidScope(let detail): detail
        }
    }
}

/// Operational policy owned by the baseline collector rather than by any
/// single vendor coordinator.
public struct BaselineCollectionConfiguration: Sendable {
    /// Requested edge-TTFB window; the service clamps it to the plan.
    public let edgeWindowDays: Int
    /// Availability attempts including the initial request. Only transient
    /// transport, throttling, and server failure shapes retry.
    public let availabilityAttempts: Int
    /// Delay between transient availability attempts.
    public let availabilityRetryDelay: Duration

    /// Creates a collection configuration, clamping counts to useful minima.
    public init(
        edgeWindowDays: Int = 28,
        availabilityAttempts: Int = 2,
        availabilityRetryDelay: Duration = .seconds(2)
    ) {
        self.edgeWindowDays = max(1, edgeWindowDays)
        self.availabilityAttempts = max(1, availabilityAttempts)
        self.availabilityRetryDelay = max(.zero, availabilityRetryDelay)
    }
}

/// The artifact plus non-secret operator notices produced by one collection.
public struct BaselineCollectionReport: Equatable, Sendable {
    /// The measured artifact; its status is derived from row coverage.
    public let baseline: VitalsBaseline
    /// Warnings the command should print to stderr. Artifact evidence is
    /// already present in `baseline.notes`; these notices explain run-level
    /// choices such as continuing after certain Observatory insufficiency.
    public let operatorNotices: [String]

    /// Creates a collection report.
    public init(baseline: VitalsBaseline, operatorNotices: [String]) {
        self.baseline = baseline
        self.operatorNotices = operatorNotices
    }
}

/// Orchestrates the cross-vendor measurement order for `util vitals baseline`.
///
/// Ordering is part of the measurement method: CrUX and edge probes finish
/// before synthetic page loads; Observatory server-side tests start before
/// PSI's long repeated phase; PSI runs while Cloudflare measures; deferred
/// Observatory starts retry once after PSI; collection happens last. This
/// type also owns availability preflight, row-order assembly, status
/// derivation, evidence-derived gaps, and machine-authored notes. It never
/// writes artifacts and never prints.
public struct BaselineCollector: Sendable {
    /// One availability request.
    public typealias AvailabilityOperation = @Sendable () async throws -> ObservatoryAvailability
    /// CrUX measurement for the selected origins.
    public typealias CruxOperation = @Sendable ([String]) async throws -> CruxMeasurementReport
    /// Edge-TTFB measurement for the selected hosts.
    public typealias EdgeOperation = @Sendable ([String]) async throws -> [EdgeTtfbResult]
    /// PSI measurement for the selected pages.
    public typealias PageSpeedOperation = @Sendable ([String]) async throws -> PageSpeedMeasurementReport
    /// Observatory test starts; the boolean is the coordinator's deferral mode.
    public typealias ObservatoryStartOperation =
        @Sendable ([String], Bool) async throws -> ObservatoryStartReport
    /// Observatory collection for accepted tests.
    public typealias ObservatoryCollectOperation =
        @Sendable ([ObservatoryStartedTest]) async throws -> [ObservatoryPageResult]
    /// Suspends for a duration; injectable so tests use a virtual clock.
    public typealias SleepOperation = @Sendable (Duration) async throws -> Void
    /// Returns the current date; injectable so artifacts and tests are deterministic.
    public typealias ClockOperation = @Sendable () -> Date
    /// Receives one concise progress line when an individual measurement or
    /// measurement phase finishes.
    public typealias ProgressHandler = @Sendable (String) -> Void
    /// Receives a non-secret operator warning as soon as it is known.
    public typealias OperatorNoticeHandler = @Sendable (String) -> Void

    /// Vendor/coordinator operations used by a collection. Production uses
    /// the credential-backed default; tests replace the whole surface without
    /// needing credentials or network.
    public struct Operations: Sendable {
        /// Observatory quota/region availability lookup.
        public let availability: AvailabilityOperation
        /// Chrome-user population measurement.
        public let crux: CruxOperation
        /// Cloudflare edge/origin timing measurement.
        public let edge: EdgeOperation
        /// Repeated PageSpeed lab measurement.
        public let pageSpeed: PageSpeedOperation
        /// Observatory server-side test starts.
        public let startObservatory: ObservatoryStartOperation
        /// Observatory terminal-result collection.
        public let collectObservatory: ObservatoryCollectOperation

        /// Creates the operation surface.
        public init(
            availability: @escaping AvailabilityOperation,
            crux: @escaping CruxOperation,
            edge: @escaping EdgeOperation,
            pageSpeed: @escaping PageSpeedOperation,
            startObservatory: @escaping ObservatoryStartOperation,
            collectObservatory: @escaping ObservatoryCollectOperation
        ) {
            self.availability = availability
            self.crux = crux
            self.edge = edge
            self.pageSpeed = pageSpeed
            self.startObservatory = startObservatory
            self.collectObservatory = collectObservatory
        }
    }

    private let region: String
    private let configuration: BaselineCollectionConfiguration
    private let operations: Operations
    private let sleep: SleepOperation
    private let now: ClockOperation

    /// Creates a collector. Production callers normally provide credentials,
    /// region, and optional session/configuration; operation and time seams
    /// keep unit tests deterministic and offline. `measurementProgress` is
    /// forwarded into the production PSI coordinator so individual cell
    /// completions remain visible during the multi-hour phase.
    public init(
        zoneID: String,
        cloudflareToken: String,
        googleAPIKey: String,
        region: String = ObservatoryService.defaultRegion,
        session: URLSession = .shared,
        configuration: BaselineCollectionConfiguration = BaselineCollectionConfiguration(),
        measurementProgress: ProgressHandler? = nil,
        operations: Operations? = nil,
        sleep: SleepOperation? = nil,
        now: ClockOperation? = nil
    ) {
        self.region = region
        self.configuration = configuration
        let cruxCoordinator = CruxMeasurementCoordinator(apiKey: googleAPIKey, session: session)
        let pageSpeedCoordinator = PageSpeedMeasurementCoordinator(
            apiKey: googleAPIKey,
            session: session,
            progress: measurementProgress
        )
        let observatoryCoordinator = ObservatoryMeasurementCoordinator(
            zoneID: zoneID,
            token: cloudflareToken,
            region: region,
            session: session
        )
        self.operations = operations ?? Operations(
            availability: {
                try await ObservatoryService.fetchAvailability(
                    zoneID: zoneID,
                    token: cloudflareToken,
                    session: session
                )
            },
            crux: { origins in
                try await cruxCoordinator.measure(origins: origins)
            },
            edge: { hosts in
                try await Self.measureEdgeHosts(
                    hosts: hosts,
                    zoneID: zoneID,
                    token: cloudflareToken,
                    windowDays: configuration.edgeWindowDays,
                    session: session
                )
            },
            pageSpeed: { pages in
                try await pageSpeedCoordinator.measure(pages: pages)
            },
            startObservatory: { pages, deferRefusals in
                try await observatoryCoordinator.start(
                    pages: pages,
                    deferSimultaneousRefusals: deferRefusals
                )
            },
            collectObservatory: { tests in
                try await observatoryCoordinator.collect(tests)
            }
        )
        self.sleep = sleep ?? { duration in
            try await Task.sleep(for: duration)
        }
        self.now = now ?? { Date() }
    }

    /// Measure the validated scope and assemble the artifact. `stopOnCertain
    /// ObservatoryInsufficiency` is true only for the authoritative output:
    /// non-authoritative explicit-output runs warn and continue so their
    /// Google and edge evidence is not discarded.
    ///
    /// Non-secret warnings are reported through `operatorNotice` as soon as
    /// they are known — availability and scope warnings are not useful only
    /// after a multi-hour lab phase — and are also returned in the report for
    /// noninteractive consumers.
    ///
    /// - Throws: `CancellationError` when cancelled, certain Observatory
    ///   insufficiency when stopped, or configuration/programmer defects
    ///   propagated by the coordinators. Vendor measurement failure is
    ///   represented in rows rather than thrown.
    public func collect(
        scope: BaselineScope,
        stopOnCertainObservatoryInsufficiency: Bool,
        progress: ProgressHandler? = nil,
        operatorNotice: OperatorNoticeHandler? = nil
    ) async throws -> BaselineCollectionReport {
        var operatorNotices: [String] = []
        for notice in scope.notices {
            operatorNotices.append(notice)
            operatorNotice?(notice)
        }
        var notes: [String] = scope.notices.map { conciseNote("Scope: \($0)") }
        if let narrowingNotice = narrowingNotice(for: scope) {
            operatorNotices.append(narrowingNotice)
            operatorNotice?(narrowingNotice)
            notes.append(conciseNote("Scope: \(narrowingNotice)"))
        }
        var observatorySkipDetail: String?

        func handleUnknownSufficiency(_ reason: String) throws {
            let proofDetail = VitalsTextValidation.conciseDetail(
                "Observatory sufficiency could not be proved: \(reason)"
            )
            if stopOnCertainObservatoryInsufficiency {
                throw BaselineCollectionError.observatorySufficiencyUnknown(
                    "\(proofDetail); authoritative output requires proof before measurement"
                )
            }
            let continuingNotice = "\(proofDetail); continuing because --out-dir was explicit"
            operatorNotices.append(continuingNotice)
            operatorNotice?(continuingNotice)
            notes.append(conciseNote("Observatory: sufficiency unknown — \(reason)"))
        }

        let availabilityOutcome = try await fetchAvailabilityWithBriefRetry()
        switch availabilityOutcome {
        case .answered(let availability):
            if let insufficiency = certainInsufficiency(
                availability,
                pageCount: scope.pages.count
            ) {
                if stopOnCertainObservatoryInsufficiency {
                    throw BaselineCollectionError.observatoryInsufficient(insufficiency)
                }
                let continuingNotice = "\(insufficiency); continuing because --out-dir was explicit"
                operatorNotices.append(continuingNotice)
                operatorNotice?(continuingNotice)
                notes.append(conciseNote("Observatory: \(insufficiency); measurement continued without Observatory tests"))
                observatorySkipDetail = insufficiency
            } else if let unknownReason = unprovedSufficiency(availability) {
                let unknownNotice = VitalsTextValidation.conciseDetail(
                    "Observatory sufficiency could not be proved: \(unknownReason); measurement continues without that proof"
                )
                operatorNotices.append(unknownNotice)
                operatorNotice?(unknownNotice)
                notes.append(conciseNote("Observatory: sufficiency unknown — \(unknownReason)"))
            }
        case .unavailable(let detail):
            let reason = "the availability request did not answer — \(detail)"
            try handleUnknownSufficiency(reason)
            observatorySkipDetail = reason
        }

        let hosts = try measurementHosts(for: scope)
        enum FieldProbeOutcome: Sendable {
            case crux(CruxMeasurementReport)
            case edge([EdgeTtfbResult])
        }
        var cruxReport: CruxMeasurementReport?
        var edgeResults: [EdgeTtfbResult]?
        try await withThrowingTaskGroup(of: FieldProbeOutcome.self) { group in
            group.addTask {
                .crux(try await operations.crux(scope.origins))
            }
            group.addTask {
                .edge(try await operations.edge(hosts))
            }
            for try await outcome in group {
                switch outcome {
                case .crux(let report):
                    if let detail = report.quotaExhaustionDetail {
                        let note = conciseNote("CrUX: \(detail)")
                        notes.append(note)
                        operatorNotices.append(note)
                        operatorNotice?(note)
                    }
                    emitCruxProgress(report.results, progress: progress)
                    progress?("CrUX measurement phase finished")
                    cruxReport = report
                case .edge(let results):
                    emitEdgeProgress(results, progress: progress)
                    progress?("edge TTFB measurement phase finished")
                    edgeResults = results
                }
            }
        }
        guard let cruxReport, let edgeResults else {
            throw MeasurementCoordinatorError.incompleteResults
        }

        var initialStart = ObservatoryStartReport(startedTests: [], failedResults: [], deferredPages: [])
        let observatorySkipError = observatorySkipDetail.map {
            conciseNote("Observatory test was not triggered — \($0)")
        }
        if let observatorySkipError {
            emitObservatorySkipProgress(scope: scope, error: observatorySkipError, progress: progress)
        } else {
            initialStart = try await operations.startObservatory(scope.pages, true)
            emitObservatoryStartProgress(initialStart, progress: progress)
            progress?("Observatory start phase finished")
        }
        let pageSpeedReport = try await operations.pageSpeed(scope.pages)
        if let detail = pageSpeedReport.quotaExhaustionDetail {
            let note = conciseNote("PageSpeed: \(detail)")
            notes.append(note)
            operatorNotices.append(note)
            operatorNotice?(note)
        }
        progress?("PageSpeed measurement phase finished")

        let observatoryResults: [ObservatoryPageResult]
        if let observatorySkipError {
            observatoryResults = skippedObservatoryResults(scope: scope, error: observatorySkipError)
        } else {
            var retryStart = ObservatoryStartReport(startedTests: [], failedResults: [], deferredPages: [])
            if !initialStart.deferredPages.isEmpty {
                retryStart = try await operations.startObservatory(initialStart.deferredPages, false)
                emitObservatoryStartProgress(retryStart, progress: progress)
                progress?("Observatory deferred start phase finished")
            }
            let startedTests = initialStart.startedTests + retryStart.startedTests
            let collectedObservatory = try await operations.collectObservatory(startedTests)
            emitObservatoryCollectionProgress(collectedObservatory, progress: progress)
            progress?("Observatory collection phase finished")

            observatoryResults = orderedObservatoryResults(
                scope: scope,
                rows: initialStart.failedResults + retryStart.failedResults + collectedObservatory
            )
        }

        let gapDerivation = deriveCruxGapsAndNotes(results: cruxReport.results, scope: scope)
        notes.append(contentsOf: gapDerivation.notes)
        var gaps = gapDerivation.gaps
        // Whole-source field outages group ahead of the standing gsc-cwv
        // id, symmetric with `crux`: when no host produced a usable edge
        // measurement the artifact records the gap rather than letting
        // row-level statuses carry it alone.
        if !edgeResults.isEmpty, edgeResults.allSatisfy({ $0.status == .unavailable }) {
            gaps.insert("edge-ttfb", at: gaps.firstIndex(of: "gsc-cwv") ?? gaps.count)
        }
        let status = deriveStatus(
            scope: scope,
            hosts: hosts,
            cruxResults: cruxReport.results,
            edgeResults: edgeResults,
            observatoryResults: observatoryResults,
            pageSpeedResults: pageSpeedReport.results
        )
        let baseline = VitalsBaseline(
            generatedAt: now(),
            status: status,
            origins: scope.origins,
            fieldData: VitalsBaseline.FieldData(crux: cruxReport.results, edgeTtfb: edgeResults),
            lab: VitalsBaseline.Lab(observatory: observatoryResults, pagespeed: pageSpeedReport.results),
            pageSet: scope.pages,
            gaps: gaps,
            notes: uniqueNotes(notes)
        )
        return BaselineCollectionReport(
            baseline: baseline,
            operatorNotices: uniqueNotes(operatorNotices)
        )
    }

    // MARK: Availability preflight

    private enum AvailabilityOutcome: Equatable {
        case answered(ObservatoryAvailability)
        case unavailable(String)
    }

    private func fetchAvailabilityWithBriefRetry() async throws -> AvailabilityOutcome {
        var attempt = 0
        while true {
            attempt += 1
            do {
                return .answered(try await operations.availability())
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                guard attempt < configuration.availabilityAttempts,
                      isTransientAvailabilityFailure(error) else {
                    return .unavailable(VitalsTextValidation.conciseDetail(error.localizedDescription))
                }
                try await sleep(configuration.availabilityRetryDelay)
            }
        }
    }

    private func isTransientAvailabilityFailure(_ error: Error) -> Bool {
        switch error {
        case ObservatoryError.rateLimited:
            return true
        case ObservatoryError.apiError(let status, _):
            return status == 408 || status == 425 || status == 429 || (500...599).contains(status)
        case is URLError:
            return true
        default:
            return false
        }
    }

    private func narrowingNotice(for scope: BaselineScope) -> String? {
        guard scope.isNarrowed else { return nil }
        let reason: String
        switch scope.source {
        case .explicit:
            reason = "scope selection is narrowed to an explicit --url replacement list"
        case .discovery(let sites, let maxPages):
            var reasons: [String] = []
            if sites != Array(SiteName.allCases) {
                reasons.append(
                    "site selection is \(sites.map(\.rawValue).joined(separator: ", ")) rather than both sites"
                )
            }
            if maxPages != BaselineScope.defaultMaxPagesPerSite {
                reasons.append(
                    "the page cap is \(maxPages) rather than \(BaselineScope.defaultMaxPagesPerSite) per site"
                )
            }
            reason = reasons.isEmpty
                ? "scope selection is narrowed"
                : "scope selection is narrowed (\(reasons.joined(separator: "; ")))"
        }
        return VitalsTextValidation.conciseDetail(
            "\(reason); this run does not update the authoritative baseline"
        )
    }

    private func unprovedSufficiency(_ availability: ObservatoryAvailability) -> String? {
        var unknowns: [String] = []
        if availability.remainingTests == nil {
            unknowns.append("remaining test capacity was not reported")
        }
        if availability.regions.isEmpty {
            unknowns.append("allowed regions were not reported")
        }
        guard !unknowns.isEmpty else { return nil }
        return VitalsTextValidation.conciseDetail(unknowns.joined(separator: "; "))
    }

    private func certainInsufficiency(
        _ availability: ObservatoryAvailability,
        pageCount: Int
    ) -> String? {
        var reasons: [String] = []
        if let remaining = availability.remainingTests, remaining < pageCount {
            let pageNoun = pageCount == 1 ? "page" : "pages"
            reasons.append("remaining Observatory capacity covers only \(remaining) of \(pageCount) requested \(pageNoun)")
        }
        if !availability.regions.isEmpty, !availability.regions.contains(region) {
            reasons.append(
                "region \(region) is not in the zone's allowed Observatory regions [\(availability.regions.joined(separator: ", "))]"
            )
        }
        guard !reasons.isEmpty else { return nil }
        return VitalsTextValidation.conciseDetail(reasons.joined(separator: "; "))
    }

    // MARK: Field/lab assembly

    private func measurementHosts(for scope: BaselineScope) throws -> [String] {
        var hosts: [String] = []
        for origin in scope.origins {
            guard let host = URLComponents(string: origin)?.host?.lowercased(),
                  VitalsURLValidation.isValidMeasurementHost(host) else {
                throw BaselineCollectionError.invalidScope(
                    "could not derive a measurement host from origin '\(origin)'"
                )
            }
            if !hosts.contains(host) { hosts.append(host) }
        }
        return hosts
    }

    // MARK: Operator progress

    private func emitCruxProgress(
        _ results: [CruxOriginResult],
        progress: ProgressHandler?
    ) {
        for result in results {
            progress?("CrUX measurement finished — \(result.origin) \(result.formFactor.rawValue): \(progressStatus(result.status.rawValue, detail: result.detail))")
        }
    }

    private func emitEdgeProgress(
        _ results: [EdgeTtfbResult],
        progress: ProgressHandler?
    ) {
        for result in results {
            progress?("edge TTFB measurement finished — \(result.host): \(progressStatus(result.status.rawValue, detail: result.detail))")
        }
    }

    private func emitObservatorySkipProgress(
        scope: BaselineScope,
        error: String,
        progress: ProgressHandler?
    ) {
        for page in scope.pages {
            progress?("Observatory measurement skipped — \(page): \(error)")
        }
    }

    private func emitObservatoryStartProgress(
        _ report: ObservatoryStartReport,
        progress: ProgressHandler?
    ) {
        for test in report.startedTests {
            progress?("Observatory test start finished — \(test.pageURL): test \(test.testID) accepted")
        }
        for result in report.failedResults {
            let detail = result.error ?? "start failed without detail"
            progress?("Observatory test start finished — \(result.url): start failed — \(detail)")
        }
        for page in report.deferredPages {
            progress?("Observatory test start finished — \(page): start deferred for simultaneous-test capacity")
        }
    }

    private func emitObservatoryCollectionProgress(
        _ results: [ObservatoryPageResult],
        progress: ProgressHandler?
    ) {
        for result in results {
            let subject = result.testId.map { "test \($0)" } ?? "test"
            let status: String
            if let error = result.error {
                status = "\(subject) failed — \(error)"
            } else if result.mobile.error != nil || result.desktop.error != nil {
                status = "\(subject) terminal with report errors"
            } else {
                status = "\(subject) measured"
            }
            progress?("Observatory measurement finished — \(result.url): \(status)")
        }
    }

    private func progressStatus(_ status: String, detail: String?) -> String {
        guard let detail, !detail.isEmpty else { return status }
        return "\(status) — \(detail)"
    }

    private func skippedObservatoryResults(
        scope: BaselineScope,
        error: String
    ) -> [ObservatoryPageResult] {
        scope.pages.map { page in
            ObservatoryPageResult(
                url: page,
                testId: nil,
                region: region,
                error: error,
                mobile: .failure(error),
                desktop: .failure(error)
            )
        }
    }

    private func orderedObservatoryResults(
        scope: BaselineScope,
        rows: [ObservatoryPageResult]
    ) -> [ObservatoryPageResult] {
        var byPage: [String: ObservatoryPageResult] = [:]
        for row in rows where byPage[row.url] == nil {
            byPage[row.url] = row
        }
        return scope.pages.compactMap { byPage[$0] }
    }

    private func deriveStatus(
        scope: BaselineScope,
        hosts: [String],
        cruxResults: [CruxOriginResult],
        edgeResults: [EdgeTtfbResult],
        observatoryResults: [ObservatoryPageResult],
        pageSpeedResults: [PageLabResult]
    ) -> VitalsBaseline.Status {
        var complete = true
        let populations: [CruxOriginResult.FormFactor] = [.all, .phone, .desktop]
        for origin in scope.origins {
            for formFactor in populations {
                guard let row = cruxResults.first(where: {
                    $0.origin == origin && $0.formFactor == formFactor
                }) else {
                    complete = false
                    continue
                }
                if row.status == .error { complete = false }
            }
        }
        for host in hosts where !edgeResults.contains(where: { $0.host.lowercased() == host }) {
            complete = false
        }
        for page in scope.pages {
            guard let row = observatoryResults.first(where: { $0.url == page }) else {
                complete = false
                continue
            }
            if row.error != nil || row.mobile.error != nil || row.desktop.error != nil {
                complete = false
            }
        }
        for page in scope.pages {
            guard let row = pageSpeedResults.first(where: { $0.url == page }) else {
                complete = false
                continue
            }
            if row.mobile.error != nil || row.desktop.error != nil {
                complete = false
            }
        }
        return complete ? .complete : .partial
    }

    // MARK: Evidence-derived gaps and notes

    private func deriveCruxGapsAndNotes(
        results: [CruxOriginResult],
        scope: BaselineScope
    ) -> (gaps: [String], notes: [String]) {
        let populations: [CruxOriginResult.FormFactor] = [.all, .phone, .desktop]
        let expectedCount = scope.origins.count * populations.count
        var availableCount = 0
        var insufficientCount = 0
        var errorCount = 0
        var missingCount = 0
        var hasINP = false
        var originsWithData = Set<String>()
        var originsAllInsufficient: [String] = []
        var originsWithoutUsableUnknownData: [String] = []

        for origin in scope.origins {
            var originAvailable = false
            var originInsufficient = 0
            var originUnknown = false
            for formFactor in populations {
                guard let row = results.first(where: {
                    $0.origin == origin && $0.formFactor == formFactor
                }) else {
                    missingCount += 1
                    originUnknown = true
                    continue
                }
                switch row.status {
                case .available:
                    availableCount += 1
                    originAvailable = true
                    if row.p75?.inpMs != nil { hasINP = true }
                case .insufficient:
                    insufficientCount += 1
                    originInsufficient += 1
                case .error:
                    errorCount += 1
                    originUnknown = true
                }
            }
            if originAvailable { originsWithData.insert(origin) }
            if originInsufficient == populations.count { originsAllInsufficient.append(origin) }
            if !originAvailable && originUnknown { originsWithoutUsableUnknownData.append(origin) }
        }

        let unknownCount = errorCount + missingCount
        let allInsufficient = expectedCount > 0 && insufficientCount == expectedCount
        let includeCruxGap = allInsufficient
        let includeINPGap = allInsufficient || (unknownCount == 0 && !hasINP)

        var gaps: [String] = []
        if includeCruxGap { gaps.append("crux") }
        gaps.append("gsc-cwv")
        if includeINPGap { gaps.append("inp-field") }

        var notes: [String] = []
        if !originsWithData.isEmpty {
            for origin in originsAllInsufficient where !originsWithData.contains(origin) {
                notes.append(conciseNote("CrUX: no usable data for \(origin)"))
            }
            for origin in originsWithoutUsableUnknownData {
                notes.append(conciseNote(
                    "CrUX: no usable data for \(origin); availability unknown because populations errored or were missing"
                ))
            }
        }
        if unknownCount > 0 {
            let noun = unknownCount == 1 ? "population" : "populations"
            notes.append(conciseNote(
                "CrUX: eligibility unknown because \(unknownCount) queried \(noun) errored or were not returned"
            ))
            if !hasINP {
                notes.append(conciseNote(
                    "CrUX: INP availability unknown because some populations errored or were not returned"
                ))
            }
        }
        return (gaps, notes)
    }

    private func conciseNote(_ text: String) -> String {
        VitalsTextValidation.conciseDetail(text)
    }

    private func uniqueNotes(_ notes: [String]) -> [String] {
        var seen = Set<String>()
        return notes.filter { seen.insert($0).inserted }
    }

    // MARK: Production edge fan-out

    private static func measureEdgeHosts(
        hosts: [String],
        zoneID: String,
        token: String,
        windowDays: Int,
        session: URLSession
    ) async throws -> [EdgeTtfbResult] {
        guard !hosts.isEmpty else { return [] }
        let referenceDate = Date()
        let outcomes = try await withThrowingTaskGroup(
            of: (Int, EdgeTtfbResult).self,
            returning: [(Int, EdgeTtfbResult)].self
        ) { group in
            for (index, host) in hosts.enumerated() {
                group.addTask {
                    (
                        index,
                        try await ObservatoryService.fetchEdgeTtfb(
                            zoneID: zoneID,
                            host: host,
                            windowDays: windowDays,
                            token: token,
                            session: session,
                            referenceDate: referenceDate
                        )
                    )
                }
            }
            var outcomes: [(Int, EdgeTtfbResult)] = []
            for try await outcome in group {
                outcomes.append(outcome)
            }
            return outcomes
        }
        return outcomes.sorted(by: { $0.0 < $1.0 }).map(\.1)
    }
}
