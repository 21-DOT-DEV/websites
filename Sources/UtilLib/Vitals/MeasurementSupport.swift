//
//  MeasurementSupport.swift
//  UtilLib
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// Shared timing arithmetic for measurement coordinators. Keeping the
/// duration conversion and backoff formula in one internal place prevents
/// the PSI and CrUX coordinators from drifting into subtly different retry
/// policies.
enum MeasurementTiming {
    /// Whole/fractional seconds in a Swift `Duration` as a floating-point
    /// interval. Used only for comparisons and multiplier arithmetic, not
    /// for evidence timestamps.
    static func seconds(_ duration: Duration) -> TimeInterval {
        let components = duration.components
        return TimeInterval(components.seconds)
            + TimeInterval(components.attoseconds) / 1_000_000_000_000_000_000
    }

    /// Convert positive finite seconds to a `Duration`, clamping invalid or
    /// non-positive input to zero rather than trapping through `Int64`.
    static func duration(seconds: TimeInterval) -> Duration {
        guard seconds.isFinite, seconds > 0 else { return .zero }
        let nanoseconds = (seconds * 1_000_000_000).rounded()
        guard let wholeNanoseconds = Int64(exactly: nanoseconds) else {
            return .nanoseconds(Int64.max)
        }
        return .nanoseconds(wholeNanoseconds)
    }

    /// Truncated exponential backoff with multiplicative jitter. Negative
    /// jitter never reduces the delay below the configured initial interval;
    /// policies that declare a minimum poll interval therefore remain honest.
    /// A bounded server-supplied `Retry-After` acts as a floor after the
    /// exponential delay has been jittered.
    static func retryDelay(
        retryIndex: Int,
        retryAfter: TimeInterval?,
        initialBackoff: Duration,
        maximumBackoff: Duration,
        jitterRatio: Double,
        jitter: () -> Double
    ) -> Duration {
        let initial = seconds(initialBackoff)
        let maximum = seconds(maximumBackoff)
        let floor = min(initial, maximum)
        let exponential = min(maximum, initial * pow(2.0, Double(retryIndex)))
        let jitterOffset = (min(1, max(0, jitter())) * 2 - 1) * jitterRatio
        // `maximumBackoff` bounds the backoff itself even after jitter;
        // `initialBackoff` is the floor. A bounded server `Retry-After`
        // may then raise that clamped delay.
        let jittered = min(maximum, max(floor, exponential * (1 + jitterOffset)))
        return duration(seconds: max(jittered, retryAfter ?? 0))
    }
}

/// Shared validation for measured durations and scores whose physical domain
/// is nonnegative. A negative wire value is malformed input, not evidence
/// that time ran backwards; absent remains the honest representation.
enum VitalsMetricValidation {
    /// Whether an optional measurement is absent or finite and nonnegative.
    static func isValidOptionalNonnegative(_ value: Double?) -> Bool {
        guard let value else { return true }
        return value.isFinite && value >= 0
    }

    /// The measurement when finite and nonnegative, otherwise absent.
    static func nonnegative(_ value: Double?) -> Double? {
        guard let value, value.isFinite, value >= 0 else { return nil }
        return value
    }
}

/// Shared validation for canonical artifact text. Optional provenance should
/// either be absent or carry the exact trimmed value the wire parser retained;
/// whitespace-only or padding-carrying strings are not meaningful evidence.
enum VitalsTextValidation {
    /// Whether an optional string is absent or nonempty with no leading or
    /// trailing whitespace.
    static func isValidOptionalCanonicalText(_ value: String?) -> Bool {
        guard let value else { return true }
        return isValidRequiredCanonicalText(value)
    }

    /// Whether a required string is nonempty with no leading or trailing whitespace.
    static func isValidRequiredCanonicalText(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && trimmed == value
    }

    /// Whether one value still has the schema's concise evidence form:
    /// whitespace collapsed to a single line, free of control characters,
    /// no empty reason, and no more than `maximumCharacters`. Truncation
    /// itself is lossless evidence policy, but an artifact may not smuggle
    /// an uncollapsed diagnostic blob into a committed detail string —
    /// or terminal control bytes the digest's Markdown escaping does not
    /// neutralize.
    static func isValidConciseDetail(_ value: String, maximumCharacters: Int = 240) -> Bool {
        let normalized = collapsedSingleLine(value)
        return !normalized.isEmpty && value == normalized && value.count <= maximumCharacters
    }

    /// The schema's concise evidence form as a constructor: whitespace
    /// collapsed to a single line, control characters stripped, and the
    /// text capped at `maximumCharacters` with an ellipsis. Composition
    /// sites that embed bounded vendor prose inside a longer sentence — a
    /// stop-cause prefix, a cell-error lead-in, an HTTP status note — must
    /// re-cap the composite rather than trusting the parts: two
    /// individually conformant strings concatenate into an over-cap one,
    /// and an over-cap detail fails artifact encoding, taking the run's
    /// whole evidence with it.
    static func conciseDetail(_ text: String, maximumCharacters: Int = 240) -> String {
        let normalized = collapsedSingleLine(text)
        guard normalized.count > maximumCharacters else { return normalized }
        return String(normalized.prefix(maximumCharacters - 1)) + "…"
    }

    /// Whether a stable identifier — a recorded gap id — is a lowercase
    /// ASCII slug: alphanumeric segments joined by single hyphens. The
    /// digest renders these ids verbatim in code spans, so they must carry
    /// no whitespace, markup, or case noise.
    static func isValidStableIdentifier(_ value: String) -> Bool {
        guard !value.isEmpty, !value.hasPrefix("-"), !value.hasSuffix("-"), !value.contains("--") else {
            return false
        }
        return value.allSatisfy { character in
            character.isASCII && (character.isLowercase || character.isNumber || character == "-")
        }
    }

    /// The concise normalization shared by construction and validation:
    /// whitespace runs collapse to single spaces, and control characters —
    /// terminal escapes, NULs, other non-printing bytes — drop out
    /// entirely. Whitespace goes first because the collapsing already
    /// consumes the control bytes that double as line or page breaks.
    private static func collapsedSingleLine(_ value: String) -> String {
        value
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .components(separatedBy: .controlCharacters)
            .joined()
    }
}

/// Shared validation for measurement input URLs. Artifact models and wire
/// services use the same boundary: an absolute HTTP(S) URL without userinfo
/// or a fragment. Validation deliberately does not normalize semantically
/// different input.
enum VitalsURLValidation {
    /// Whether input is an absolute HTTP(S) page URL rather than a plausible-
    /// looking query fragment. Fragments are rejected because they are
    /// client-local input, not measurement evidence the baseline accepts.
    static func isValidHTTPURL(_ value: String) -> Bool {
        // `URLComponents` is deliberately permissive: it percent-encodes raw
        // spaces and control characters instead of rejecting them, and it
        // repairs malformed `%` sequences by encoding the percent sign. Those
        // bytes are not valid URL spellings, and accepting them would silently
        // measure a different canonical input rather than reporting bad
        // configuration.
        guard hasValidPercentEscapes(value),
              value.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
              value.rangeOfCharacter(from: .controlCharacters) == nil,
              let components = URLComponents(string: value),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = components.host, isValidURLHost(host),
              components.port.map({ (0...65_535).contains($0) }) != false,
              !portDigitsOverflowed(value, components: components),
              components.fragment == nil,
              components.user == nil, components.password == nil else { return false }
        return true
    }

    /// Whether the spelling carries port digits `URLComponents` dropped.
    /// A port whose digits overflow `Int` parses as `nil` — indistinguishable
    /// from no port at all — so the range guard alone would accept
    /// `https://example.com:99999999999999999999` and then measure the
    /// portless URL instead of rejecting the pathological input.
    private static func portDigitsOverflowed(_ value: String, components: URLComponents) -> Bool {
        guard components.port == nil, let schemeEnd = value.range(of: "://") else { return false }
        var authority = value[schemeEnd.upperBound...]
        if let end = authority.firstIndex(where: { "/?#".contains($0) }) {
            authority = authority[..<end]
        }
        let hostPart: Substring
        if let at = authority.lastIndex(of: "@") {
            hostPart = authority[authority.index(after: at)...]
        } else {
            hostPart = authority
        }
        guard let colon = hostPart.lastIndex(of: ":") else { return false }
        // Inside a bracketed IP literal colons are address bytes, not a
        // port delimiter; only a colon after the closing bracket counts.
        if hostPart.hasPrefix("["), let close = hostPart.firstIndex(of: "]"), colon < close { return false }
        let digits = hostPart[hostPart.index(after: colon)...]
        return !digits.isEmpty && digits.allSatisfy(\.isNumber)
    }

    /// Whether input names an HTTP(S) origin rather than a page on that
    /// origin. The empty-path and root-path spellings are equivalent URL
    /// serializations of the same origin; any deeper path, query, or fragment
    /// is page/input evidence and is not valid for CrUX's `origin` operand.
    static func isValidHTTPOrigin(_ value: String) -> Bool {
        guard isValidHTTPURL(value), let components = URLComponents(string: value) else { return false }
        return (components.path.isEmpty || components.path == "/")
            && components.query == nil
            && components.fragment == nil
    }

    /// The semantic identity of an HTTP(S) origin for duplicate detection —
    /// lowercased scheme and host, the port normalized away when it restates
    /// the scheme's default, and no path component. URL equality is not
    /// string equality: the contract itself notes the empty-path and
    /// root-path spellings are equivalent serializations, schemes and hosts
    /// are case-insensitive, and an explicit default port names no distinct
    /// origin. `URLComponents` normalizes IDN spellings into one host value,
    /// so punycode and Unicode input fold together as well. Returns `nil`
    /// when the input is not a valid origin at all.
    static func canonicalHTTPOriginKey(_ value: String) -> String? {
        guard isValidHTTPOrigin(value), let components = URLComponents(string: value),
              let scheme = components.scheme?.lowercased(),
              let host = components.host?.lowercased() else { return nil }
        let defaultPort = scheme == "https" ? 443 : 80
        let port = components.port
        return port == nil || port == defaultPort
            ? "\(scheme)://\(host)"
            : "\(scheme)://\(host):\(port!)"
    }

    /// The canonical HTTP(S) origin for a page URL, preserving the same
    /// authority normalization as ``canonicalHTTPOriginKey(_:)``.
    static func canonicalHTTPPageOriginKey(_ value: String) -> String? {
        guard var components = URLComponents(string: value) else { return nil }
        components.path = ""
        components.query = nil
        components.fragment = nil
        guard let origin = components.string else { return nil }
        return canonicalHTTPOriginKey(origin)
    }

    /// Semantic page identity for duplicate detection. Scheme/host case and
    /// default-port spelling normalize away; path, percent escapes, query,
    /// and non-default-port distinctions remain meaningful. The empty-path
    /// and `/` spellings of one origin root are the single equivalent pair —
    /// collapsed independently of any query string, since both spellings
    /// address the same request target — and an empty query is treated as no
    /// query at all.
    static func canonicalHTTPPageKey(_ value: String) -> String? {
        guard isValidHTTPURL(value),
              let originKey = canonicalHTTPPageOriginKey(value),
              let schemeEnd = value.range(of: "://") else { return nil }
        let remainder = value[schemeEnd.upperBound...]
        let authorityEnd = remainder.firstIndex(where: { "/?#".contains($0) }) ?? remainder.endIndex
        let suffix = remainder[authorityEnd...]
        let queryStart = suffix.firstIndex(of: "?")
        let pathPart = queryStart.map { suffix[..<$0] } ?? suffix[...]
        let queryPart = queryStart.map { suffix[suffix.index(after: $0)...] } ?? ""
        let path = (pathPart.isEmpty || pathPart == "/") ? "/" : String(pathPart)
        return queryPart.isEmpty
            ? "\(originKey)|\(path)"
            : "\(originKey)|\(path)?\(queryPart)"
    }

    /// Whether input is a DNS-style measurement host rather than a URL,
    /// host-plus-path, or whitespace-carrying text. This deliberately is not
    /// a full RFC 1034 validator: internationalized names remain valid, while
    /// URL delimiters and ports are rejected because the baseline's `host`
    /// evidence means the host name passed to Cloudflare's host filter.
    static func isValidMeasurementHost(_ value: String) -> Bool {
        guard !value.isEmpty,
              value.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
              value.rangeOfCharacter(from: .controlCharacters) == nil,
              value.rangeOfCharacter(from: CharacterSet(charactersIn: "/?#@:%\\[]")) == nil else {
            return false
        }
        return true
    }

    /// Whether every percent sign introduces a two-digit hexadecimal escape.
    /// `URLComponents` repairs malformed escapes, so they must be rejected on
    /// the raw spelling before parsing.
    private static func hasValidPercentEscapes(_ value: String) -> Bool {
        let bytes = [UInt8](value.utf8)
        var index = 0
        while index < bytes.count {
            guard bytes[index] == UInt8(ascii: "%") else {
                index += 1
                continue
            }
            guard index + 2 < bytes.count,
                  isHexDigit(bytes[index + 1]), isHexDigit(bytes[index + 2]) else { return false }
            index += 3
        }
        return true
    }

    private static func isHexDigit(_ byte: UInt8) -> Bool {
        (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte)
            || (UInt8(ascii: "A")...UInt8(ascii: "F")).contains(byte)
            || (UInt8(ascii: "a")...UInt8(ascii: "f")).contains(byte)
    }

    /// Whether `URLComponents.host` names a measurement host rather than
    /// smuggling a delimiter through percent-decoding. Internationalized
    /// names remain valid; this is not a full DNS grammar. Bracketed IP
    /// literals may contain colons, while reg-names may not.
    private static func isValidURLHost(_ host: String) -> Bool {
        guard !host.isEmpty,
              host.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
              host.rangeOfCharacter(from: .controlCharacters) == nil else { return false }
        if host.hasPrefix("[") || host.hasSuffix("]") {
            guard host.hasPrefix("["), host.hasSuffix("]") else { return false }
            let inner = host.dropFirst().dropLast()
            return !inner.isEmpty && inner.contains(":")
                && inner.rangeOfCharacter(from: CharacterSet(charactersIn: "/?#@%")) == nil
        }
        return host.rangeOfCharacter(from: CharacterSet(charactersIn: "/?#@%:[]\\")) == nil
    }

    /// Redact URL userinfo before a configuration error is displayed. The
    /// services reject credential-bearing URLs, but the rejection itself must
    /// not echo the credentials into logs.
    static func redactingUserinfo(in value: String) -> String {
        guard var components = URLComponents(string: value) else { return "<unparseable URL>" }
        components.user = nil
        components.password = nil
        return components.string ?? "<unparseable URL>"
    }
}

/// Internal consistency failures in measurement orchestration. Transport and
/// API failures belong in measurement outcomes; this error means the
/// coordinator itself failed to account for work it scheduled.
public enum MeasurementCoordinatorError: Error, Equatable, Sendable, LocalizedError {
    /// A task-group result was missing after the group completed successfully.
    case incompleteResults

    public var errorDescription: String? {
        switch self {
        case .incompleteResults:
            return "measurement coordinator completed without one of its scheduled results"
        }
    }
}

/// The shared quota-exhaustion signal one measurement run checks before
/// every new attempt. Closing is idempotent and the first cause wins, so a
/// fan-out of correlated failures collapses to one honest line. In-flight
/// requests are never cancelled — they finish and their evidence counts.
actor MeasurementQuotaStop {
    /// The concise detail of the failure that closed the run, if any.
    private(set) var detail: String?

    /// Whether the run has been closed to new attempts.
    var isClosed: Bool { detail != nil }

    private var waiters: [(id: Int, continuation: CheckedContinuation<Void, Never>)] = []
    private var nextWaiterID = 0

    /// Close the run to further attempts, keeping the first cause and
    /// waking everything waiting out a backoff it no longer needs.
    func close(detail: String) {
        guard self.detail == nil else { return }
        self.detail = detail
        let pending = waiters
        waiters.removeAll()
        for waiter in pending { waiter.continuation.resume() }
    }

    /// Suspend until the run closes. Cancellation-aware in the same shape
    /// as ``MeasurementPermitPool``: a caller that stops caring — typically
    /// because its sibling sleep finished first — never leaves a stranded
    /// continuation behind.
    func waitForClose() async {
        if isClosed { return }
        let id = nextWaiterID
        nextWaiterID += 1
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                // Same atomic check-and-enqueue as the permit pool: a task
                // already cancelled when its body runs never enters the
                // queue — without this, a cancellation delivered before the
                // body executes strands a waiter nobody will remove, and a
                // racing task group never exits.
                if isClosed || Task.isCancelled {
                    continuation.resume()
                } else {
                    waiters.append((id: id, continuation: continuation))
                }
            }
        } onCancel: {
            Task { await self.cancelWaiter(id: id) }
        }
    }

    private func cancelWaiter(id: Int) {
        if let index = waiters.firstIndex(where: { $0.id == id }) {
            waiters.remove(at: index).continuation.resume()
        }
    }

    /// Race a backoff against the stop's closure: `true` when the full
    /// delay elapsed, `false` when the stop ended the wait early. The
    /// caller's loop-top check still owns the decision to stop — this
    /// only removes the latency of sleeping through an already-lost run.
    func sleeping(_ duration: Duration, with sleep: @escaping @Sendable (Duration) async throws -> Void) async throws -> Bool {
        try await withThrowingTaskGroup(of: Bool.self) { group in
            group.addTask {
                try await sleep(duration)
                return true
            }
            group.addTask {
                await self.waitForClose()
                return false
            }
            let first: Bool
            do {
                first = try await group.next() ?? false
            } catch {
                group.cancelAll()
                throw error
            }
            group.cancelAll()
            return first
        }
    }
}

/// A small FIFO permit pool for simultaneous HTTP operations. Cancellation
/// while queued removes the waiter immediately rather than stranding it
/// behind in-flight work; an acquired permit is released again if the
/// waiting task observes cancellation before use.
actor MeasurementPermitPool {
    private var available: Int
    private var waiters: [(id: Int, continuation: CheckedContinuation<Bool, Never>)] = []
    private var nextWaiterID = 0
    private let waiterCountChanged: (@Sendable (Int) -> Void)?

    init(count: Int, waiterCountChanged: (@Sendable (Int) -> Void)? = nil) {
        available = max(1, count)
        self.waiterCountChanged = waiterCountChanged
    }

    func wait() async throws {
        try Task.checkCancellation()
        let id = nextWaiterID
        nextWaiterID += 1
        let acquired = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                // Check-and-enqueue is atomic inside the actor: a task
                // already cancelled when its body runs never enters the
                // queue, and one cancelled after enqueueing is removed by
                // the cancellation handler. Queue removal is the single
                // handoff, so exactly-once resumption holds however the
                // handler and `signal()` interleave.
                if Task.isCancelled {
                    continuation.resume(returning: false)
                } else if waiters.isEmpty, available > 0 {
                    available -= 1
                    continuation.resume(returning: true)
                } else {
                    waiters.append((id: id, continuation: continuation))
                    waiterCountChanged?(waiters.count)
                }
            }
        } onCancel: {
            Task { await self.cancelWaiter(id: id) }
        }
        if Task.isCancelled {
            // Only an acquired permit is returned — a waiter cancelled out
            // of the queue holds nothing, and signalling here would invent
            // one.
            if acquired { signal() }
            throw CancellationError()
        }
    }

    /// Remove a cancelled waiter and resume it empty-handed. No-op when the
    /// waiter already left the queue — the post-wait cancellation check in
    /// `wait()` then owns the permit accounting.
    private func cancelWaiter(id: Int) {
        if let index = waiters.firstIndex(where: { $0.id == id }) {
            let waiter = waiters.remove(at: index)
            waiterCountChanged?(waiters.count)
            waiter.continuation.resume(returning: false)
        }
    }

    func signal() {
        if !waiters.isEmpty {
            waiters.removeFirst().continuation.resume(returning: true)
            waiterCountChanged?(waiters.count)
        } else {
            available += 1
        }
    }
}
