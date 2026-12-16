//
//  GoogleVitalsTestSupport.swift
//  UtilLibTests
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

/// Response fixtures shared by the Google-service tests. The PSI field-data
/// sections deliberately carry the wrong shapes: a future implementation that
/// starts decoding sections it is supposed to ignore should fail these tests.
enum GoogleVitalsFixtures {
    static let completePageSpeedFixture = #"""
    {"kind": "pagespeedonline#result",
     "id": "https://21.dev/packages/",
     "analysisUTCTimestamp": "2026-12-10T12:00:00Z",
     "loadingExperience": {"metrics": "not an object"},
     "originLoadingExperience": "not an object",
     "lighthouseResult": {
       "lighthouseVersion": "13.0.0",
       "fetchTime": "2026-12-10T12:00:00Z",
       "finalUrl": "https://21.dev/packages/",
       "finalDisplayedUrl": "https://21.dev/packages/",
       "userAgent": "Mozilla/5.0 Lighthouse/13.0.0",
       "environment": {"benchmarkIndex": 2100.0},
       "runWarnings": [],
       "categories": {"performance": {"score": 0.92}},
       "audits": {
         "largest-contentful-paint": {"numericValue": 1840.0, "numericUnit": "millisecond"},
         "cumulative-layout-shift": {"numericValue": 0.02},
         "total-blocking-time": {"numericValue": 120.0, "numericUnit": "millisecond"},
         "first-contentful-paint": {"numericValue": 910.0, "numericUnit": "millisecond"},
         "speed-index": {"numericValue": 1450.0, "numericUnit": "millisecond"},
         "server-response-time": {"numericValue": 380.0, "numericUnit": "millisecond"}
       }
     }}
    """#

    static let completeCruxFixture = #"""
    {"record": {
      "key": {"origin": "https://21.dev"},
      "collectionPeriod": {
        "firstDate": {"year": 2026, "month": 11, "day": 10},
        "lastDate": {"year": 2026, "month": 12, "day": 7}
      },
      "metrics": {
        "largest_contentful_paint": {"percentiles": {"p75": 2100}},
        "interaction_to_next_paint": {"percentiles": {"p75": 180}},
        "cumulative_layout_shift": {"percentiles": {"p75": "0.05"}},
        "first_contentful_paint": {"percentiles": {"p75": 900}},
        "experimental_time_to_first_byte": {"percentiles": {"p75": 600}},
        "form_factors": {"fractions": {"desktop": 0.4, "phone": 0.55, "tablet": 0.05}}
      }
    }}
    """#
}

/// A FIFO `URLProtocol` for the Google services — replies with queued
/// responses or transport failures while counting requests. The owning suite
/// is `.serialized`, which is what makes this shared mutable state sound.
final class GoogleStubURLProtocol: URLProtocol {
    private enum Stub {
        case http(status: Int, body: Data, headers: [String: String])
        case failure(Error)
    }

    nonisolated(unsafe) private static var responses: [Stub] = []
    nonisolated(unsafe) private(set) static var requestCount = 0

    static func reset() {
        responses = []
        requestCount = 0
    }

    static func enqueue(_ status: Int, _ json: String, headers: [String: String] = [:]) {
        responses.append(.http(status: status, body: Data(json.utf8), headers: headers))
    }

    static func enqueueFailure(_ error: Error) {
        responses.append(.failure(error))
    }

    static func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [GoogleStubURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let next = Self.responses.isEmpty
            ? Stub.http(status: 500, body: Data(#"{"error":{"message":"unstubbed"}}"#.utf8), headers: [:])
            : Self.responses.removeFirst()
        Self.requestCount += 1
        switch next {
        case .failure(let error):
            client?.urlProtocol(self, didFailWithError: error)
        case .http(let status, let body, let headers):
            if let url = request.url,
               let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: headers) {
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            }
            client?.urlProtocol(self, didLoad: body)
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    override func stopLoading() {}
}


/// A Crux-specific FIFO `URLProtocol`. Duplicating the tiny PSI stub is
/// deliberate: URLProtocol registration is type-based, and the parallel PSI
/// and Crux suites must not consume one another's queued responses.
final class CruxStubURLProtocol: URLProtocol {
    private enum Stub {
        case http(status: Int, body: Data, headers: [String: String])
        case failure(Error)
    }

    nonisolated(unsafe) private static var responses: [Stub] = []
    nonisolated(unsafe) private(set) static var requestCount = 0

    static func reset() {
        responses = []
        requestCount = 0
    }

    static func enqueue(_ status: Int, _ json: String, headers: [String: String] = [:]) {
        responses.append(.http(status: status, body: Data(json.utf8), headers: headers))
    }

    static func enqueueFailure(_ error: Error) {
        responses.append(.failure(error))
    }

    static func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [CruxStubURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let next = Self.responses.isEmpty
            ? Stub.http(status: 500, body: Data(#"{"error":{"message":"unstubbed"}}"#.utf8), headers: [:])
            : Self.responses.removeFirst()
        Self.requestCount += 1
        switch next {
        case .failure(let error):
            client?.urlProtocol(self, didFailWithError: error)
        case .http(let status, let body, let headers):
            if let url = request.url,
               let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: headers) {
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            }
            client?.urlProtocol(self, didLoad: body)
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    override func stopLoading() {}
}
