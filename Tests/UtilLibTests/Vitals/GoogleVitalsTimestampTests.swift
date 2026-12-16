//
//  GoogleVitalsTimestampTests.swift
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

/// PSI analysis-timestamp validation at the service boundary. These cases
/// are separate from the broader parser suite because timestamp shape is the
/// distinctness contract on which repeated measurement depends.
@Suite("Vitals — PageSpeed analysis timestamps")
struct VitalsGooglePageSpeedTimestampTests {

    @Test("an integral-second ISO8601 analysis timestamp is valid")
    func integralSecondAnalysisTimestampIsValid() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {
           "fetchTime": "2026-12-10T12:00:00Z",
           "categories": {"performance": {"score": 0.9}},
           "audits": {"largest-contentful-paint": {"numericValue": 900.0}}
         }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample?.analysisTimestamp == "2026-12-10T12:00:00Z")
        #expect(result.sample?.metrics.lcpMs == 900)
    }

    @Test("equivalent integral and fractional ISO8601 spellings are the same analysis instant")
    func equivalentTimestampSpellingsAreNotConflicts() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {
           "fetchTime": "2026-12-10T12:00:00.000Z",
           "categories": {"performance": {"score": 0.9}},
           "audits": {"largest-contentful-paint": {"numericValue": 900.0}}
         }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample?.analysisTimestamp == "2026-12-10T12:00:00Z")
        #expect(result.rejectedAttempt == nil)
    }

    @Test("sub-millisecond distinct instants remain distinct rather than collapsing to parser precision")
    func subMillisecondDistinctInstantsConflict() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00.0001Z",
         "lighthouseResult": {
           "fetchTime": "2026-12-10T12:00:00.0002Z",
           "audits": {}
         }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample == nil)
        #expect(result.rejectedAttempt?.kind == .invalid)
        #expect(result.rejectedAttempt?.detail == "conflicting analysisUTCTimestamp and lighthouseResult.fetchTime")
    }

    @Test("different analysis instants are a timestamp conflict even when both strings are valid")
    func differentTimestampInstantsConflict() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T12:00:00Z",
         "lighthouseResult": {
           "fetchTime": "2026-12-10T12:00:00.001Z",
           "audits": {}
         }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample == nil)
        #expect(result.rejectedAttempt?.kind == .invalid)
        #expect(result.rejectedAttempt?.detail == "conflicting analysisUTCTimestamp and lighthouseResult.fetchTime")
    }

    @Test("a nonexistent calendar date is malformed even when the ISO parser normalizes it")
    func nonexistentCalendarDateIsMalformed() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-02-30T12:00:00Z",
         "lighthouseResult": {"audits": {}}
        }
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample == nil)
        #expect(result.rejectedAttempt?.kind == .invalid)
        #expect(result.rejectedAttempt?.detail == "malformed analysisUTCTimestamp")
    }

    @Test("timezone-equivalent fractional spellings are the same exact analysis instant")
    func timezoneEquivalentTimestampSpellingsAreNotConflicts() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "2026-12-10T13:00:00.1000+01:00",
         "lighthouseResult": {
           "fetchTime": "2026-12-10T12:00:00.1Z",
           "audits": {"largest-contentful-paint": {"numericValue": 900.0}}
         }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample?.analysisTimestamp == "2026-12-10T13:00:00.1000+01:00")
        #expect(result.rejectedAttempt == nil)
    }

    @Test("pre-epoch timezone-equivalent fractional spellings are the same exact analysis instant")
    func preEpochTimezoneEquivalentTimestampsAreNotConflicts() {
        let data = Data(#"""
        {"analysisUTCTimestamp": "1969-12-31T19:00:00.500-05:00",
         "lighthouseResult": {
           "fetchTime": "1970-01-01T00:00:00.5Z",
           "audits": {"largest-contentful-paint": {"numericValue": 900.0}}
         }}
        """#.utf8)

        let result = PageSpeedService.parseRunPagespeed(data: data)

        #expect(result.sample?.analysisTimestamp == "1969-12-31T19:00:00.500-05:00")
        #expect(result.rejectedAttempt == nil)
    }

    @Test("impossible calendar, clock, and zone fields are malformed rather than normalized")
    func impossibleTimestampFieldsAreMalformed() {
        for timestamp in [
            "2023-02-29T12:00:00Z",
            "2026-04-31T12:00:00Z",
            "2026-12-10T25:00:00Z",
            "2026-12-10T12:60:00Z",
            "2026-12-10T12:00:61Z",
            "2026-12-10T12:00:00+24:00",
            "2026-12-10T12:00:00+00:60",
        ] {
            let data = Data(#"""
            {"analysisUTCTimestamp": "\#(timestamp)",
             "lighthouseResult": {"audits": {}}
            }
            """#.utf8)

            let result = PageSpeedService.parseRunPagespeed(data: data)

            #expect(result.sample == nil, "\(timestamp) must not become a sample")
            #expect(result.rejectedAttempt?.kind == .invalid, "\(timestamp) must be invalid")
        }
    }

    @Test("malformed analysis timestamps invalidate the response rather than entering evidence")
    func malformedAnalysisTimestampsAreInvalid() {
        let payloads = [
            (#"{"analysisUTCTimestamp":"not-a-date","lighthouseResult":{"fetchTime":"2026-12-10T12:00:00Z"}}"#,
             "malformed analysisUTCTimestamp"),
            (#"{"analysisUTCTimestamp":"2026-12-10T12:00:00Z","lighthouseResult":{"fetchTime":"not-a-date"}}"#,
             "malformed lighthouseResult.fetchTime"),
        ]

        for (payload, detail) in payloads {
            let result = PageSpeedService.parseRunPagespeed(data: Data(payload.utf8))

            #expect(result.sample == nil)
            #expect(result.rejectedAttempt?.kind == .invalid)
            #expect(result.rejectedAttempt?.detail == detail)
            #expect(result.rejectedAttempt?.analysisTimestamp == nil)
            #expect(result.isTransient == false)
        }
    }
}
