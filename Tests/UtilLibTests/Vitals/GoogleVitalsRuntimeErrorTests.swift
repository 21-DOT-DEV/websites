//
//  GoogleVitalsRuntimeErrorTests.swift
//  UtilLibTests
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Testing
import UtilLib

/// The canonical Lighthouse runtime-error taxonomy. Browser, tracing,
/// screenshot, and protocol failures invalidate the analysis but may be
/// retried as measurement-instrumentation failures; document, security,
/// content-type, DNS, and hung-page failures are page/input evidence and
/// consume the logical slot without a replacement retry.
@Suite("Vitals — Lighthouse runtime-error taxonomy")
struct VitalsGoogleRuntimeErrorTaxonomyTests {

    @Test("measurement-instrumentation runtime errors are invalid but transient")
    func instrumentationRuntimeErrorsAreTransient() {
        for code in [
            "UNKNOWN_ERROR",
            "NO_SPEEDLINE_FRAMES", "SPEEDINDEX_OF_ZERO", "NO_SCREENSHOTS", "INVALID_SPEEDLINE",
            "NO_TRACING_STARTED", "NO_RESOURCE_REQUEST", "NO_NAVSTART", "NO_FCP", "NO_DCL",
            "TRACING_ALREADY_STARTED", "PARSING_PROBLEM", "READ_FAILED", "PROTOCOL_TIMEOUT",
            "CRI_TIMEOUT", "TARGET_CRASHED",
        ] {
            let outcome = parseRuntimeError(code)

            #expect(outcome.sample == nil, "\(code) must invalidate the analysis")
            #expect(outcome.rejectedAttempt?.kind == .invalid, "\(code) kind")
            #expect(outcome.isTransient == true, "\(code) must receive a bounded replacement attempt")
        }
    }

    @Test("page, document, input, and unknown-future runtime errors are permanent for the slot")
    func pageAndInputRuntimeErrorsArePermanent() {
        for code in [
            "NO_DOCUMENT_REQUEST", "FAILED_DOCUMENT_REQUEST", "ERRORED_DOCUMENT_REQUEST",
            "INSECURE_DOCUMENT_REQUEST", "PAGE_HUNG", "DNS_FAILURE", "NOT_HTML",
            "CHROME_INTERSTITIAL_ERROR", "SOME_FUTURE_RUNTIME_ERROR",
        ] {
            let outcome = parseRuntimeError(code)

            #expect(outcome.sample == nil, "\(code) must invalidate the analysis")
            #expect(outcome.rejectedAttempt?.kind == .invalid, "\(code) kind")
            #expect(outcome.isTransient == false, "\(code) must consume the logical slot")
        }
    }

    @Test("runtime codes are canonical uppercase tokens, not case-insensitive guesses")
    func runtimeCodesRequireCanonicalCase() {
        let lowercaseTransient = parseRuntimeError("no_fcp")
        let lowercaseSentinel = parseRuntimeError("no_error")

        #expect(lowercaseTransient.isTransient == false)
        #expect(lowercaseTransient.rejectedAttempt?.kind == .invalid)
        #expect(lowercaseSentinel.sample == nil, "lowercase no_error is not the canonical NO_ERROR sentinel")
        #expect(lowercaseSentinel.isTransient == false)
    }

    @Test("instrumentation codes embedded in PSI lighthouseError envelopes remain retryable")
    func instrumentationCodesInErrorEnvelopesAreTransient() {
        for code in ["NO_SCREENSHOTS", "NO_FCP", "NO_NAVSTART"] {
            let outcome = parseErrorEnvelope(
                message: "Lighthouse returned error: \(code). Collection failed"
            )

            #expect(outcome.rejectedAttempt?.kind == .failed)
            #expect(outcome.isTransient == true, "\(code) embedded in an envelope must be retryable")
        }
    }

    @Test("an instrumentation code present only in PSI's nested lighthouseError message remains retryable")
    func nestedInstrumentationCodeInErrorEnvelopeIsTransient() {
        let outcome = parseErrorEnvelope(
            message: "Lighthouse returned error: collection failed",
            nestedMessage: "Lighthouse returned error: PROTOCOL_TIMEOUT. The protocol command timed out"
        )

        #expect(outcome.rejectedAttempt?.kind == .failed)
        #expect(outcome.isTransient == true)
    }

    @Test("an unknown future envelope code containing a canonical prefix stays permanent")
    func unknownPrefixedEnvelopeCodeIsPermanent() {
        let outcome = parseErrorEnvelope(
            message: "Lighthouse returned error: NO_FCP_EXTENDED. Future collection failure mentioning NO_FCP"
        )

        #expect(outcome.rejectedAttempt?.kind == .failed)
        #expect(outcome.isTransient == false)
    }

    @Test("a parenthesized canonical envelope code remains extractable without substring matching")
    func parenthesizedCanonicalEnvelopeCodeIsExtractable() {
        let outcome = parseErrorEnvelope(
            message: "Lighthouse collection failed. (PROTOCOL_TIMEOUT)"
        )

        #expect(outcome.rejectedAttempt?.kind == .failed)
        #expect(outcome.isTransient == true)
    }

    @Test("page codes, uncoded Lighthouse failures, and nested-only extraction keep envelope failures permanent")
    func pageCodesAndUncodedErrorEnvelopesArePermanent() {
        let erroredDocument = parseErrorEnvelope(
            message: "Lighthouse returned error: ERRORED_DOCUMENT_REQUEST. The document could not be loaded"
        )
        let nestedPageCode = parseErrorEnvelope(
            message: "Lighthouse returned error: page load failed",
            nestedMessage: "Lighthouse returned error: FAILED_DOCUMENT_REQUEST. Chrome canceled the request"
        )
        let uncoded = parseErrorEnvelope(message: "Lighthouse returned error: Something went wrong.")

        #expect(erroredDocument.isTransient == false)
        #expect(nestedPageCode.isTransient == false)
        #expect(uncoded.isTransient == false)
    }

    private func parseErrorEnvelope(
        message: String,
        nestedMessage: String? = nil
    ) -> PageSpeedAttemptOutcome {
        let nested = nestedMessage ?? message
        let data = Data(#"""
        {"error": {
          "errors": [{"domain": "lighthouse", "reason": "lighthouseError",
                      "message": "\#(nested)"}],
          "code": 500,
          "message": "\#(message)"
        }}
        """#.utf8)
        return PageSpeedService.parseRunPagespeed(data: data, httpStatus: 500)
    }

    private func parseRuntimeError(_ code: String) -> PageSpeedAttemptOutcome {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00.000Z",
         "lighthouseResult": {
           "fetchTime": "2026-12-10T12:00:00.000Z",
           "runtimeError": {"code": "\#(code)", "message": "runtime failure"},
           "categories": {"performance": {"score": 0.9}},
           "audits": {}
         }}
        """#.utf8)
        return PageSpeedService.parseRunPagespeed(data: data)
    }
}
