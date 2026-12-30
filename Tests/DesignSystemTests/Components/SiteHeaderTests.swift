//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Testing
import Foundation
@testable import DesignSystem
import Slipstream
import TestUtils

struct SiteHeaderTests {
    
    @Test("SiteHeader renders with correct HTML structure and full width")
    func testHeaderBasicStructure() throws {
        let navigationLinks = [
            NavigationLink(title: "Home", href: "/"),
            NavigationLink(title: "About", href: "/about")
        ]
        let header = SiteHeader(logoText: "TestSite", navigationLinks: navigationLinks)
        let html = try TestUtils.renderHTML(header)
        
        // Verify basic HTML structure
        #expect(html.contains("<div"))
        #expect(html.contains("</div>"))
        
        // Verify full width class is applied
        TestUtils.assertContainsTailwindClasses(html, classes: ["w-full"])
        
        // Verify max-width container structure (uses max-w-4xl instead of container)
        TestUtils.assertContainsTailwindClasses(html, classes: ["max-w-4xl"])
        
        // Verify header layout classes
        TestUtils.assertContainsTailwindClasses(html, classes: ["flex", "items-center"])
    }
    
    @Test("SiteHeader logo renders correctly with proper styling")
    func testHeaderLogo() throws {
        let header = SiteHeader(logoText: "MyAwesomeSite", navigationLinks: [])
        let html = try TestUtils.renderHTML(header)
        
        // Verify logo text appears
        TestUtils.assertContainsText(html, texts: ["MyAwesomeSite"])
        
        // Verify logo is a link to homepage
        #expect(html.contains("href=\"/\""))
        
        // Verify logo typography classes
        TestUtils.assertContainsTailwindClasses(html, classes: [
            "text-3xl", // fontSize(.extraExtraExtraLarge)
            "font-bold",
            "text-gray-900"
        ])
    }
    
    @Test("SiteHeader navigation links render with correct attributes")
    func testHeaderNavigationLinks() throws {
        let navigationLinks = [
            NavigationLink(title: "Home", href: "/"),
            NavigationLink(title: "Blog", href: "/blog"),
            NavigationLink(title: "Docs", href: "https://docs.example.com")
        ]
        let header = SiteHeader(logoText: "Site", navigationLinks: navigationLinks)
        let html = try TestUtils.renderHTML(header)
        
        // Verify all navigation link texts appear
        TestUtils.assertContainsText(html, texts: ["Home", "Blog", "Docs"])
        
        // Verify all navigation link hrefs appear
        #expect(html.contains("href=\"/\""))
        #expect(html.contains("href=\"/blog\""))
        #expect(html.contains("href=\"https://docs.example.com\""))
        
        // Spec 010 FR-010: no link opens in a new tab
        #expect(!html.contains("target=\"_blank\""))
        
        // Verify navigation link styling
        TestUtils.assertContainsTailwindClasses(html, classes: [
            "text-gray-700",
            "font-medium"
        ])
    }
    
    @Test("SiteHeader handles empty navigation links")
    func testHeaderEmptyNavigation() throws {
        let header = SiteHeader(logoText: "Site", navigationLinks: [])
        let html = try TestUtils.renderHTML(header)
        
        // Should still render basic structure
        TestUtils.assertContainsText(html, texts: ["Site"])
        TestUtils.assertContainsTailwindClasses(html, classes: ["w-full", "max-w-4xl"])
        
        // Should not contain any navigation links or aria-current attributes
        #expect(!html.contains("aria-current"))
    }
    
    @Test("SiteHeader handles special characters in logo text")
    func testHeaderSpecialCharacters() throws {
        let logoWithSpecialChars = "My Site™ & Co. <script>alert('test')</script>"
        let header = SiteHeader(logoText: logoWithSpecialChars, navigationLinks: [])
        let html = try TestUtils.renderHTML(header)
        
        // Should contain escaped HTML
        #expect(html.contains("My Site™ &amp; Co."))
        #expect(html.contains("&lt;script&gt;"))
        #expect(!html.contains("<script>alert"))
    }
    
    @Test("SiteHeader applies proper background and border styling")
    func testHeaderStyling() throws {
        let header = SiteHeader(logoText: "Site", navigationLinks: [])
        let html = try TestUtils.renderHTML(header)
        
        // Verify background and border classes (uses opacity shorthand)
        TestUtils.assertContainsTailwindClasses(html, classes: [
            "bg-white/90", // Color.white.opacity(0.9)
            "border-b",
            "border-b-gray-200"
        ])
        
        // Verify sticky positioning and backdrop blur (via ClassModifier)
        #expect(html.contains("sticky"))
        #expect(html.contains("top-0"))
        #expect(html.contains("z-50"))
        #expect(html.contains("backdrop-blur-sm"))
        // Background opacity is now included in bg-white/90
        #expect(html.contains("bg-white/90"))
    }
    
    @Test("SiteHeader responsive padding classes are applied")
    func testHeaderResponsivePadding() throws {
        let header = SiteHeader(logoText: "Site", navigationLinks: [])
        let html = try TestUtils.renderHTML(header)
        
        // Verify base and responsive padding classes (matches actual Slipstream output)
        TestUtils.assertContainsTailwindClasses(html, classes: [
            "py-5", // padding(.vertical, 20) 
            "px-8", // base horizontal padding
            "md:px-12", // medium breakpoint padding
            "p-4"  // Section padding
        ])
    }
    
    @Test("SiteHeader marks the current page with aria-current")
    func testHeaderCurrentPageMarking() throws {
        let navigationLinks = [
            NavigationLink(title: "Home", href: "/"),
            NavigationLink(title: "About", href: "/about")
        ]
        let header = SiteHeader(
            logoText: "Site",
            navigationLinks: navigationLinks,
            currentPath: "/"
        )
        let html = try TestUtils.renderHTML(header)
        
        // Logo + Home link are current; About is not. The Home link renders
        // twice (mobile menu + desktop list), plus the logo: 3 markings.
        let occurrences = html.components(separatedBy: "aria-current=\"page\"").count - 1
        #expect(occurrences == 3)
    }
    
    @Test("SiteHeader emits no aria-current without a currentPath")
    func testHeaderNoCurrentPath() throws {
        let navigationLinks = [
            NavigationLink(title: "Home", href: "/"),
            NavigationLink(title: "About", href: "/about")
        ]
        let header = SiteHeader(logoText: "Site", navigationLinks: navigationLinks)
        let html = try TestUtils.renderHTML(header)
        
        #expect(!html.contains("aria-current"))
    }
    
    @Test("SiteHeader renders a script-free details menu and nav landmarks")
    func testHeaderMenuDisclosure() throws {
        let navigationLinks = [
            NavigationLink(title: "Home", href: "/"),
            NavigationLink(title: "Blog", href: "/blog")
        ]
        let header = SiteHeader(logoText: "Site", navigationLinks: navigationLinks)
        let html = try TestUtils.renderHTML(header)
        
        // Script-free disclosure menu
        #expect(html.contains("<details"))
        #expect(html.contains("<summary"))
        #expect(html.contains("Menu"))
        
        // Navigation landmarks for mobile menu and desktop list
        let navCount = html.components(separatedBy: "<nav").count - 1
        #expect(navCount >= 2)
        
        // No checkbox-hack or JS-dependent menu remnants
        #expect(!html.contains("checkbox"))
        #expect(!html.contains("onclick"))
        #expect(!html.contains("<script"))
    }
    
    @Test("SiteHeader handles long navigation lists")
    func testHeaderLongNavigation() throws {
        let manyLinks = (1...10).map { index in
            NavigationLink(title: "Link \(index)", href: "/link\(index)")
        }
        let header = SiteHeader(logoText: "Site", navigationLinks: manyLinks)
        let html = try TestUtils.renderHTML(header)
        
        // Should render all links
        for i in 1...10 {
            TestUtils.assertContainsText(html, texts: ["Link \(i)"])
            #expect(html.contains("href=\"/link\(i)\""))
        }
        
        // Should maintain proper structure
        TestUtils.assertContainsTailwindClasses(html, classes: ["w-full", "max-w-4xl"])
    }
    
    @Test("SiteHeader component integrates with BasePage properly")
    func testHeaderBasePageIntegration() throws {
        let navigationLinks = [
            NavigationLink(title: "Home", href: "/"),
            NavigationLink(title: "About", href: "/about")
        ]
        let header = SiteHeader(logoText: "Integration Test", navigationLinks: navigationLinks)
        
        let page = BasePage(title: "Test Page") {
            header
            PlaceholderView(text: "Page Content")
        }
        
        let html = try TestUtils.renderHTML(page)
        
        // Verify complete HTML document structure
        TestUtils.assertValidHTMLDocument(html)
        TestUtils.assertValidTitle(html, expectedTitle: "Test Page")
        TestUtils.assertContainsStylesheet(html)
        
        // Verify header is properly integrated
        TestUtils.assertContainsText(html, texts: ["Integration Test", "Home", "About", "Page Content"])
        TestUtils.assertContainsTailwindClasses(html, classes: ["w-full", "max-w-4xl"])
    }
}
