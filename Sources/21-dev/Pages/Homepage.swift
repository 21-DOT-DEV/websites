//
//  Homepage.swift
//  21-DOT-DEV/Homepage.swift
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Slipstream
import DesignSystem
import SchemaLib
import SiteIdentity

struct Homepage {
    // Page metadata
    private static let pageTitle = "Build Bitcoin Apps in Swift with Open-Source Tools | 21.dev"
    private static let pageDescription = "Build Bitcoin apps in Swift with 21.dev—open-source libsecp256k1 wrapper, SPM tools, and docs."
    
    static var page: some View {
        BasePage(
            title: pageTitle,
            description: pageDescription,
            canonicalURL: URL(string: SiteIdentity.url),
            schemas: [
                SiteIdentity.websiteSchema,
                SiteIdentity.organizationSchema,
                SiteIdentity.webPageSchema(
                    url: SiteIdentity.url,
                    name: pageTitle,
                    description: pageDescription
                )
            ],
            favicon: SiteDefaults.faviconConfig,
            openGraph: SiteDefaults.openGraphConfig(
                title: pageTitle,
                url: SiteIdentity.url
            ),
            llmsTxtURL: SiteIdentity.llmsTxtURL
        ) {
            SiteChrome(currentPath: "/") {
                HeroSection(
                    headline: "Equipping developers with the tools they need today to build the Bitcoin apps of tomorrow. 📱",
                    primaryButton: CTAButton(
                        text: "Get Started",
                        href: SiteIdentity.p256kDocsURL,
                        style: .primary
                    ),
                    secondaryButton: CTAButton(
                        text: "View on GitHub",
                        href: SiteIdentity.githubURL,
                        style: .secondary
                    )
                )
                AboutSection(
                    title: "What is 21.dev?",
                    paragraphs: [
                        "21.dev is an organization that builds open-source tools for Bitcoin developers. We publish Swift packages and libraries that make Bitcoin development more accessible across multiple platforms.",
                        "Our mission is to accelerate Bitcoin adoption by giving developers the tools they need to build and maintain Bitcoin applications, from cryptographic primitives to high-level APIs.",
                        "All of our work is open source and designed with developer experience as the top priority. We believe better tools lead to better applications, which benefits the entire Bitcoin ecosystem."
                    ]
                )
                FeaturedPackageCard(
                    title: "Featured Package: P256K",
                    description: "Add secp256k1 to your Swift Bitcoin apps. P256K is a Swift package that wraps libsecp256k1.",
                    ctaButton: CTAButton(
                        text: "Build with P256K →",
                        href: "/packages/p256k/",
                        style: .primary
                    )
                )
            }
        }
    }
}
