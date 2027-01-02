//
//  main.swift
//  util
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import ArgumentParser
import UtilLib

/// CLI utilities for 21.dev websites.
///
/// Provides commands for sitemap generation, headers validation,
/// canonical URL management, deployment comments, Search Console
/// submission, vitals measurement, agent directives, internal link
/// checking, and redirects verification.
@main
struct Util: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "util",
        abstract: "CLI utilities for 21.dev websites",
        version: Utilities.version,
        subcommands: [
            SitemapCommand.self,
            HeadersCommand.self,
            CanonicalCommand.self,
            CommentCommand.self,
            SearchConsoleCommand.self,
            AgentDirectiveCommand.self,
            LinksCommand.self,
            RedirectsCommand.self,
            AssetsCommand.self,
            VitalsCommand.self,
        ]
    )
}
