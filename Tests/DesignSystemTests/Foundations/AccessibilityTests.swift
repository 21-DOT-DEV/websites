//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Testing
import Foundation
import DesignSystem
import Slipstream
import TestUtils

@Suite("Accessibility attribute helpers")
struct AccessibilityTests {

    @Test("ariaLabel emits aria-label attribute")
    func ariaLabelAttribute() throws {
        let html = try TestUtils.renderHTML(Span("icon").ariaLabel("GitHub"))
        #expect(html.contains("aria-label=\"GitHub\""))
    }

    @Test("ariaLabelledby emits aria-labelledby attribute")
    func ariaLabelledbyAttribute() throws {
        let html = try TestUtils.renderHTML(Span("x").ariaLabelledby("section-title"))
        #expect(html.contains("aria-labelledby=\"section-title\""))
    }

    @Test("ariaHidden emits aria-hidden")
    func ariaHiddenAttribute() throws {
        let html = try TestUtils.renderHTML(Span("decorative").ariaHidden())
        #expect(html.contains("aria-hidden=\"true\""))
    }

    @Test("decorative emits aria-hidden and focusable=false")
    func decorativeAttributes() throws {
        let html = try TestUtils.renderHTML(Span("icon").decorative())
        #expect(html.contains("aria-hidden=\"true\""))
        #expect(html.contains("focusable=\"false\""))
    }

    @Test("ariaCurrent emits aria-current with default page value")
    func ariaCurrentDefault() throws {
        let html = try TestUtils.renderHTML(Span("x").ariaCurrent())
        #expect(html.contains("aria-current=\"page\""))
    }

    @Test("ariaCurrent with nil omits the attribute")
    func ariaCurrentNil() throws {
        let html = try TestUtils.renderHTML(Span("x").ariaCurrent(nil))
        #expect(!html.contains("aria-current"))
    }

    @Test("role emits role attribute")
    func roleAttribute() throws {
        let html = try TestUtils.renderHTML(Span("x").role("group"))
        #expect(html.contains("role=\"group\""))
    }

    @Test("currentPage marks element when true")
    func currentPageTrue() throws {
        let html = try TestUtils.renderHTML(Span("Home").currentPage(true))
        #expect(html.contains("aria-current=\"page\""))
        #expect(html.contains("underline"))
    }

    @Test("currentPage leaves element unchanged when false")
    func currentPageFalse() throws {
        let html = try TestUtils.renderHTML(Span("Home").currentPage(false))
        #expect(!html.contains("aria-current"))
        #expect(!html.contains("underline"))
    }

    @Test("visuallyHidden applies sr-only class")
    func visuallyHiddenClass() throws {
        let html = try TestUtils.renderHTML(Span("skip target").visuallyHidden())
        #expect(html.contains("sr-only"))
    }

    @Test("focusRing applies focus-visible ring classes")
    func focusRingClasses() throws {
        let html = try TestUtils.renderHTML(Span("x").focusRing())
        #expect(html.contains("focus-visible:ring-2"))
        #expect(html.contains("focus-visible:ring-blue-600"))
    }
}
