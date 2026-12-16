//
//  ISO8601Validation.swift
//  UtilLib
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// Shared ISO8601 timestamp validation for vitals wire parsing and artifact
/// decoding. Validation is deliberately stricter than `ISO8601DateFormatter`:
/// impossible calendar dates are rejected instead of normalized, and exact
/// fractional-second distinctness is preserved even where `Date` cannot.
enum VitalsISO8601 {
    /// Parse one ISO8601 timestamp in integral-second or fractional-second
    /// form. The returned `Date` is approximate at sub-millisecond precision;
    /// use ``distinctnessKey(_:)`` when exact instant equality matters.
    static func date(from value: String) -> Date? {
        ParsedTimestamp(value).map {
            Date(timeIntervalSince1970: TimeInterval($0.utcSecond) + $0.approximateFraction)
        }
    }

    /// Returns whether `value` is a parseable ISO8601 timestamp with a real
    /// calendar date and valid clock/time-zone fields.
    static func isValidTimestamp(_ value: String) -> Bool {
        ParsedTimestamp(value) != nil
    }

    /// Parse a canonical whole-second UTC timestamp (`yyyy-mm-ddThh:mm:ssZ`).
    /// Artifact fields that promise whole-second UTC precision reject both
    /// numeric-offset spellings and fractional seconds rather than merely
    /// accepting any string denoting an integral instant.
    static func wholeSecondUTCDate(from value: String) -> Date? {
        guard value.hasSuffix("Z"), !value.contains(".") else { return nil }
        return date(from: value)
    }

    /// The semantic distinctness key for one timestamp. ISO8601 has multiple
    /// valid serializations of the same instant — `.000Z` versus `Z`, trailing
    /// fractional zeros, and equivalent numeric time-zone spellings — while
    /// PSI's cache identity is the analysis instant, not the exact JSON
    /// spelling. The key compares exact decimal fractions rather than the
    /// millisecond precision exposed by Foundation's ISO8601 parser. Invalid
    /// test-seam values fall back to their raw spelling; service-boundary
    /// validation rejects them before production measurement evidence reaches
    /// the coordinator or artifact.
    static func distinctnessKey(_ value: String) -> String {
        guard let parsed = ParsedTimestamp(value) else { return "raw:\(value)" }
        if let fraction = parsed.canonicalFraction {
            return "instant:\(parsed.utcSecond)+\(fraction)"
        }
        return "instant:\(parsed.utcSecond)"
    }

    /// One strictly parsed `yyyy-mm-ddThh:mm:ss[.fraction](Z|±hh:mm)`
    /// timestamp. Manual validation is required because Foundation's ISO8601
    /// formatter normalizes impossible dates such as February 30 and truncates
    /// fractional seconds to milliseconds.
    private struct ParsedTimestamp {
        /// The whole UTC second named by the civil timestamp. A decimal
        /// fraction, when present, is always positive within this second.
        let utcSecond: Int
        /// Exact fractional decimal digits with trailing zeros removed.
        let canonicalFraction: String?
        /// The fraction approximated as a floating-point number for `Date`.
        let approximateFraction: TimeInterval

        init?(_ value: String) {
            let bytes = [UInt8](value.utf8)
            guard bytes.count >= 20,
                  bytes[4] == asciiHyphen,
                  bytes[7] == asciiHyphen,
                  bytes[10] == asciiUppercaseT,
                  bytes[13] == asciiColon,
                  bytes[16] == asciiColon,
                  let year = number(in: bytes, range: 0..<4),
                  let month = number(in: bytes, range: 5..<7),
                  let day = number(in: bytes, range: 8..<10),
                  let hour = number(in: bytes, range: 11..<13),
                  let minute = number(in: bytes, range: 14..<16),
                  let second = number(in: bytes, range: 17..<19),
                  (1...12).contains(month),
                  (1...daysInMonth(year: year, month: month)).contains(day),
                  hour <= 23, minute <= 59, second <= 59
            else { return nil }

            var index = 19
            var fractionalDigits: [UInt8] = []
            if index < bytes.count, bytes[index] == asciiPeriod {
                index += 1
                let start = index
                while index < bytes.count, isDigit(bytes[index]) {
                    index += 1
                }
                guard index > start else { return nil }
                fractionalDigits = Array(bytes[start..<index])
            }

            guard index < bytes.count else { return nil }
            let zoneOffsetSeconds: Int
            if bytes[index] == asciiUppercaseZ, index + 1 == bytes.count {
                zoneOffsetSeconds = 0
            } else if bytes[index] == asciiPlus || bytes[index] == asciiHyphen,
                      index + 6 == bytes.count,
                      bytes[index + 3] == asciiColon,
                      let offsetHour = number(in: bytes, range: (index + 1)..<(index + 3)),
                      let offsetMinute = number(in: bytes, range: (index + 4)..<(index + 6)),
                      offsetHour <= 23, offsetMinute <= 59 {
                let magnitude = offsetHour * 3_600 + offsetMinute * 60
                zoneOffsetSeconds = bytes[index] == asciiPlus ? magnitude : -magnitude
            } else {
                return nil
            }

            let localSecond = daysFromCivil(year: year, month: month, day: day) * 86_400
                + hour * 3_600 + minute * 60 + second
            utcSecond = localSecond - zoneOffsetSeconds

            var canonical = String(decoding: fractionalDigits, as: UTF8.self)
            while canonical.last == "0" { canonical.removeLast() }
            canonicalFraction = canonical.isEmpty ? nil : canonical

            var numerator = 0.0
            var denominator = 1.0
            for digit in fractionalDigits.prefix(18) {
                numerator = numerator * 10 + Double(digit - asciiZero)
                denominator *= 10
            }
            approximateFraction = denominator == 1 ? 0 : numerator / denominator
        }
    }

    private static let asciiZero = UInt8(ascii: "0")
    private static let asciiHyphen = UInt8(ascii: "-")
    private static let asciiColon = UInt8(ascii: ":")
    private static let asciiPeriod = UInt8(ascii: ".")
    private static let asciiUppercaseT = UInt8(ascii: "T")
    private static let asciiUppercaseZ = UInt8(ascii: "Z")
    private static let asciiPlus = UInt8(ascii: "+")

    private static func isDigit(_ byte: UInt8) -> Bool {
        (asciiZero...UInt8(ascii: "9")).contains(byte)
    }

    private static func number(in bytes: [UInt8], range: Range<Int>) -> Int? {
        var value = 0
        for index in range {
            guard isDigit(bytes[index]) else { return nil }
            value = value * 10 + Int(bytes[index] - asciiZero)
        }
        return value
    }

    private static func daysInMonth(year: Int, month: Int) -> Int {
        switch month {
        case 1, 3, 5, 7, 8, 10, 12: return 31
        case 4, 6, 9, 11: return 30
        default: return isLeapYear(year) ? 29 : 28
        }
    }

    private static func isLeapYear(_ year: Int) -> Bool {
        year.isMultiple(of: 4) && (!year.isMultiple(of: 100) || year.isMultiple(of: 400))
    }

    /// Days since 1970-01-01 in the proleptic Gregorian calendar. This is
    /// Howard Hinnant's civil-calendar arithmetic, avoiding `Calendar`'s
    /// lenient normalization of invalid dates.
    private static func daysFromCivil(year: Int, month: Int, day: Int) -> Int {
        let adjustedYear = month <= 2 ? year - 1 : year
        let era = floorDivision(adjustedYear, by: 400)
        let yearOfEra = adjustedYear - era * 400
        let shiftedMonth = (month + 9) % 12
        let dayOfYear = (153 * shiftedMonth + 2) / 5 + day - 1
        let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
        return era * 146_097 + dayOfEra - 719_468
    }

    private static func floorDivision(_ numerator: Int, by denominator: Int) -> Int {
        let quotient = numerator / denominator
        let remainder = numerator % denominator
        guard remainder != 0, (remainder < 0) != (denominator < 0) else { return quotient }
        return quotient - 1
    }
}
