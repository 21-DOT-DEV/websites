//
//  VitalsCommandTests.swift
//  UtilIntegrationTests
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Testing
import System

/// Offline command-surface coverage for `util vitals baseline`: validation
/// exits, the guarded pending write, stdout byte identity, page previews,
/// and overwrite refusal. No test in this suite performs a credentialed
/// measurement run.
@Suite("Vitals CLI Command Tests")
struct VitalsCommandTests {

    @Test("bare vitals shows the command group instead of implicitly measuring")
    func bareVitalsDoesNotImplicitlyMeasure() async throws {
        let result = try await TestHarness().run(arguments: ["vitals"])
        #expect(result.exitCode == 0)
        #expect(result.stdout.contains("USAGE: util vitals <subcommand>"))
        #expect(result.stdout.contains("baseline"))
        #expect(result.stdout.contains("credentials"))
    }

    @Test("util vitals baseline --help shows the registered interface")
    func helpOutput() async throws {
        let result = try await runBaseline(arguments: ["--help"])
        #expect(result.exitCode == 0)
        #expect(result.stdout.contains("--site"))
        #expect(result.stdout.contains("--url"))
        #expect(result.stdout.contains("--max-pages"))
        #expect(result.stdout.contains("--region"))
        #expect(result.stdout.contains("--out-dir"))
        #expect(result.stdout.contains("--cloudflare-api-token-file"))
        #expect(result.stdout.contains("--cloudflare-zone-id-file"))
        #expect(result.stdout.contains("--google-api-key-file"))
        #expect(result.stdout.contains("--write-pending"))
        #expect(result.stdout.contains("Write pending placeholder files instead of measuring"))
        #expect(result.stdout.contains("--json"))
    }

    @Test("write-pending writes schema-valid artifacts offline and prints a human result summary without --json")
    func writePendingCreatesArtifacts() async throws {
        try await withCommandFixture { _, cwd, out in
            let result = try await runBaseline(
                arguments: ["--write-pending", "--out-dir", out.path],
                workingDirectory: cwd
            )
            #expect(result.exitCode == 0, "stderr: \(result.stderr)")
            #expect(result.stdout.contains("pending"))
            #expect(result.stdout.contains("artifacts"))
            #expect(result.stdout.filter { $0 == "\n" }.count == 1)
            #expect(!result.stdout.contains("schemaVersion"))
            #expect(result.stderr.contains("baseline.md was missing; seeded the maintainer template"))
            #expect(result.stderr.contains("page list unavailable: generate the site first"))
            #expect(result.stderr.contains("wrote \(out.appendingPathComponent("baseline.json").path)"))

            let jsonURL = out.appendingPathComponent("baseline.json")
            let markdownURL = out.appendingPathComponent("baseline.md")
            let jsonData = try Data(contentsOf: jsonURL)
            #expect(jsonData.last == UInt8(ascii: "\n"))
            let decoded = try baselineDecoder().decode(BaselineArtifactProbe.self, from: jsonData)
            #expect(decoded.status == "pending")
            #expect(decoded.generatedAt == nil)
            #expect(decoded.origins == ["https://21.dev", "https://docs.21.dev"])
            #expect(decoded.pageSet.isEmpty)
            #expect(decoded.fieldData.crux.isEmpty)
            #expect(decoded.fieldData.edgeTtfb.isEmpty)
            #expect(decoded.lab.observatory.isEmpty)
            #expect(decoded.lab.pagespeed.isEmpty)
            #expect(decoded.gaps == ["gsc-cwv"])
            let markdown = try String(contentsOf: markdownURL, encoding: .utf8)
            #expect(markdown.contains("Status: PENDING"))
            #expect(markdown.contains("<!-- GENERATED — everything below is rewritten by `util vitals baseline` -->"))
        }
    }

    @Test("--json emits exactly the written baseline.json bytes and nothing else on stdout")
    func jsonOutputMatchesArtifactBytes() async throws {
        try await withCommandFixture { _, cwd, out in
            let result = try await runBaseline(
                arguments: ["--write-pending", "--json", "--out-dir", out.path],
                workingDirectory: cwd
            )
            #expect(result.exitCode == 0, "stderr: \(result.stderr)")
            let artifact = try String(contentsOf: out.appendingPathComponent("baseline.json"), encoding: .utf8)
            #expect(result.stdout == artifact)
            #expect(result.stdout.hasSuffix("\n"))
        }
    }

    @Test("write-pending may replace a pending artifact and the bytes remain deterministic")
    func writePendingReplacesPendingDeterministically() async throws {
        try await withCommandFixture { _, cwd, out in
            let arguments = ["--write-pending", "--json", "--out-dir", out.path]
            let first = try await runBaseline(arguments: arguments, workingDirectory: cwd)
            let second = try await runBaseline(arguments: arguments, workingDirectory: cwd)
            #expect(first.exitCode == 0, "first stderr: \(first.stderr)")
            #expect(second.exitCode == 0, "second stderr: \(second.stderr)")
            #expect(first.stdout == second.stdout)
            let jsonData = try Data(contentsOf: out.appendingPathComponent("baseline.json"))
            #expect(String(decoding: jsonData, as: UTF8.self) == second.stdout)
        }
    }

    @Test("write-pending refuses a measured artifact, leaves bytes unchanged, and emits no stdout")
    func writePendingRefusesMeasuredArtifact() async throws {
        try await withCommandFixture { _, cwd, out in
            try writeMeasuredArtifactPair(to: out)
            let jsonURL = out.appendingPathComponent("baseline.json")
            let markdownURL = out.appendingPathComponent("baseline.md")
            let jsonBefore = try Data(contentsOf: jsonURL)
            let markdownBefore = try Data(contentsOf: markdownURL)

            let result = try await runBaseline(
                arguments: ["--write-pending", "--json", "--out-dir", out.path],
                workingDirectory: cwd
            )
            #expect(result.exitCode == 1)
            #expect(result.stdout.isEmpty)
            #expect(result.stderr.contains("--write-pending refuses to overwrite"))
            #expect(try Data(contentsOf: jsonURL) == jsonBefore)
            #expect(try Data(contentsOf: markdownURL) == markdownBefore)
        }
    }

    @Test("write-pending refuses an undecodable existing baseline without touching it")
    func writePendingRefusesUndecodableArtifact() async throws {
        try await withCommandFixture { _, cwd, out in
            let jsonURL = out.appendingPathComponent("baseline.json")
            try Data("not json".utf8).write(to: jsonURL)
            let result = try await runBaseline(
                arguments: ["--write-pending", "--json", "--out-dir", out.path],
                workingDirectory: cwd
            )
            #expect(result.exitCode == 1)
            #expect(result.stdout.isEmpty)
            #expect(result.stderr.contains("cannot be decoded"))
            #expect(try Data(contentsOf: jsonURL) == Data("not json".utf8))
            #expect(!FileManager.default.fileExists(atPath: out.appendingPathComponent("baseline.md").path))
        }
    }

    @Test("legacy --dry-run exits 64 and writes nothing")
    func dryRunIsRejectedWithoutWrites() async throws {
        try await withCommandFixture { _, cwd, out in
            let result = try await runBaseline(
                arguments: ["--write-pending", "--dry-run", "--out-dir", out.path],
                workingDirectory: cwd
            )
            #expect(result.exitCode == 64)
            #expect(result.stdout.isEmpty)
            // The unrecognized-argument capture (pasted-secret hygiene) claims
            // unknown dashed options before ArgumentParser's own diagnostic,
            // and deliberately does not name the option in its message.
            #expect(result.stderr.contains("Unrecognized option or extra argument"))
            #expect(!result.stderr.contains("dry-run"))
            #expect(directoryFileNames(out).isEmpty)
        }
    }

    @Test("an invalid --site operand is rejected without echoing the supplied value")
    func invalidSiteNotEchoed() async throws {
        try await withCommandFixture { _, cwd, out in
            let canary = "site-operand-canary-009"
            let result = try await runBaseline(
                arguments: ["--write-pending", "--out-dir", out.path, "--site", canary],
                workingDirectory: cwd
            )
            #expect(result.exitCode == 64)
            #expect(result.stderr.contains("Invalid site name. Valid values:"))
            #expect(!result.stderr.contains(canary))
            #expect(!result.stdout.contains(canary))
        }
    }

    @Test("malformed, credential-bearing, fragment, duplicate, and out-of-zone URLs exit 64 before any write")
    func explicitURLValidationMatrix() async throws {
        let cases: [(name: String, urls: [String], expected: String, forbidden: String?)] = [
            ("malformed", ["not-a-url"], "invalid --url", nil),
            ("credential-bearing", ["https://user:secret@21.dev/"], "invalid --url", "secret"),
            ("fragment", ["https://21.dev/#fragment"], "fragments are client-local", nil),
            ("root duplicate", ["https://21.dev", "https://21.dev/"], "duplicate --url", nil),
            ("out of zone", ["https://example.com/"], "must belong to https://21.dev or https://docs.21.dev", nil),
        ]
        for testCase in cases {
            try await withCommandFixture { _, cwd, out in
                var arguments = ["--write-pending", "--out-dir", out.path]
                for url in testCase.urls {
                    arguments.append(contentsOf: ["--url", url])
                }
                let result = try await runBaseline(arguments: arguments, workingDirectory: cwd)
                #expect(result.exitCode == 64, "\(testCase.name): stderr \(result.stderr)")
                #expect(result.stdout.isEmpty)
                #expect(result.stderr.contains(testCase.expected), "\(testCase.name): \(result.stderr)")
                if let forbidden = testCase.forbidden {
                    #expect(!result.stderr.contains(forbidden), "userinfo must never be echoed")
                }
                #expect(directoryFileNames(out).isEmpty)
            }
        }
    }

    @Test("conflicting, narrowed, and otherwise invalid flags exit 64 before any write")
    func flagValidationMatrix() async throws {
        let cases: [(name: String, arguments: [String], expected: String)] = [
            ("invalid site", ["--site", "bad-site"], "Invalid site name"),
            ("url plus site", ["--url", "https://21.dev/", "--site", "21-dev"], "--url cannot be combined with --site"),
            ("url plus max", ["--url", "https://21.dev/", "--max-pages", "2"], "--url cannot be combined with --max-pages"),
            ("zero max", ["--max-pages", "0"], "--max-pages must be at least 1"),
            ("site without out-dir", ["--site", "21-dev"], "requires an explicit --out-dir"),
            ("max nine without out-dir", ["--max-pages", "9"], "requires an explicit --out-dir"),
            ("url without out-dir", ["--url", "https://21.dev/"], "requires an explicit --out-dir"),
            ("blank region", ["--region", "us central"], "--region must be a non-empty region identifier"),
            ("empty out-dir", ["--out-dir", ""], "--out-dir must name an existing directory"),
        ]
        for testCase in cases {
            try await withCommandFixture { _, cwd, out in
                let expectsOutDirRefusal = testCase.name.contains("without out-dir")
                var arguments = testCase.arguments + ["--write-pending"]
                if !expectsOutDirRefusal && !testCase.arguments.contains("--out-dir") {
                    arguments.append(contentsOf: ["--out-dir", out.path])
                }
                let result = try await runBaseline(arguments: arguments, workingDirectory: cwd)
                #expect(result.exitCode == 64, "\(testCase.name): stderr \(result.stderr)")
                #expect(result.stdout.isEmpty)
                #expect(result.stderr.contains(testCase.expected), "\(testCase.name): \(result.stderr)")
                #expect(directoryFileNames(out).isEmpty)
                if expectsOutDirRefusal {
                    #expect(!result.stderr.contains("baseline.md was missing"))
                }
            }
        }
    }

    @Test("a narrowed run may not target the authoritative baseline directory in any spelling")
    func narrowedRunRejectsAuthoritativeDirectory() async throws {
        try await withCommandFixture { _, cwd, _ in
            let specDirectory = try writeRepoAnchor(in: cwd)
            // Resolving symbolic links is the only mechanism closing this
            // evasion, so the spelling is pinned here rather than assumed:
            // a symlink into the authoritative directory must be rejected
            // exactly like the canonical path it stands for.
            let link = cwd.appendingPathComponent("spec-link")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: specDirectory)
            let spellings = [
                "Development/Specs/009-cwv-baseline",
                "./Development/Specs/009-cwv-baseline",
                "Development/../Development/Specs/009-cwv-baseline",
                "development/specs/009-CWV-baseline",
                specDirectory.path,
                link.path,
            ]
            for spelling in spellings {
                let result = try await runBaseline(
                    arguments: ["--site", "21-dev", "--write-pending", "--out-dir", spelling],
                    workingDirectory: cwd
                )
                #expect(result.exitCode == 64, "\(spelling): stderr \(result.stderr)")
                #expect(result.stdout.isEmpty)
                #expect(result.stderr.contains("may not target the authoritative baseline directory"), "\(spelling): \(result.stderr)")
                #expect(directoryFileNames(specDirectory).isEmpty)
            }
        }
    }

    @Test("a narrowed run from a repository subdirectory may not target the authoritative directory by relative spelling")
    func narrowedRunFromSubdirectoryRejectsAuthoritative() async throws {
        try await withCommandFixture { _, cwd, _ in
            let specDirectory = try writeRepoAnchor(in: cwd)
            let development = cwd.appendingPathComponent("Development", isDirectory: true)
            let result = try await runBaseline(
                arguments: ["--site", "21-dev", "--write-pending", "--out-dir", "Specs/009-cwv-baseline"],
                workingDirectory: development
            )
            #expect(result.exitCode == 64, "stderr \(result.stderr)")
            #expect(result.stdout.isEmpty)
            #expect(result.stderr.contains("may not target the authoritative baseline directory"), "\(result.stderr)")
            #expect(directoryFileNames(specDirectory).isEmpty)
        }
    }

    @Test("a narrowed run from outside the checkout may not target the authoritative directory by absolute path")
    func narrowedRunFromForeignDirectoryRejectsAuthoritative() async throws {
        try await withCommandFixture { root, cwd, _ in
            let checkout = root.appendingPathComponent("checkout", isDirectory: true)
            try FileManager.default.createDirectory(at: checkout, withIntermediateDirectories: true)
            let specDirectory = try writeRepoAnchor(in: checkout)
            let result = try await runBaseline(
                arguments: ["--site", "21-dev", "--write-pending", "--out-dir", specDirectory.path],
                workingDirectory: cwd
            )
            #expect(result.exitCode == 64, "stderr \(result.stderr)")
            #expect(result.stdout.isEmpty)
            #expect(result.stderr.contains("may not target the authoritative baseline directory"), "\(result.stderr)")
            #expect(directoryFileNames(specDirectory).isEmpty)
        }
    }

    @Test("a positive --site run previews only that site's pages and writes pending artifacts offline")
    func positiveSiteRun() async throws {
        try await withCommandFixture { _, cwd, out in
            try writeSitemap(
                in: cwd,
                siteOutputDirectory: "Websites/21-dev",
                urls: ["https://21.dev/", "https://21.dev/one/"]
            )
            try writeSitemap(
                in: cwd,
                siteOutputDirectory: "Websites/docs-21-dev",
                urls: ["https://docs.21.dev/documentation/"]
            )
            let result = try await runBaseline(
                arguments: ["--site", "21-dev", "--write-pending", "--out-dir", out.path],
                workingDirectory: cwd
            )
            #expect(result.exitCode == 0, "stderr: \(result.stderr)")
            #expect(result.stderr.contains("21-dev:\n  https://21.dev"))
            #expect(!result.stderr.contains("docs-21-dev:"))
            let jsonData = try Data(contentsOf: out.appendingPathComponent("baseline.json"))
            let decoded = try baselineDecoder().decode(BaselineArtifactProbe.self, from: jsonData)
            #expect(decoded.origins == ["https://21.dev"])
        }
    }

    @Test("a non-numeric --max-pages operand is rejected without echoing the supplied value")
    func nonNumericMaxPagesNotEchoed() async throws {
        try await withCommandFixture { _, cwd, out in
            // A numeric-shaped operand is exactly what a pasted token can look
            // like, so the rejection names the rule and never the value —
            // including the all-digits shape that overflows or misses the range.
            for operand in ["non-numeric-operand", "99999999999999999999999", "0000000"] {
                let result = try await runBaseline(
                    arguments: ["--write-pending", "--max-pages", operand, "--out-dir", out.path],
                    workingDirectory: cwd
                )
                #expect(result.exitCode == 64, "\(operand): \(result.stderr)")
                #expect(!result.stderr.contains(operand), "\(operand): \(result.stderr)")
            }
        }
    }

    @Test("explicit URLs preview in input order, preserve queries, and infer canonical origins")
    func explicitURLPreviewAndOrigins() async throws {
        try await withCommandFixture { _, cwd, out in
            let result = try await runBaseline(
                arguments: [
                    "--write-pending",
                    "--out-dir", out.path,
                    "--url", "https://docs.21.dev/documentation/page/?q=1",
                    "--url", "https://21.dev/",
                ],
                workingDirectory: cwd
            )
            #expect(result.exitCode == 0, "stderr: \(result.stderr)")
            #expect(result.stderr.contains("Page preview: 2 pages, 2 Observatory tests"))
            let docsIndex = result.stderr.range(of: "  https://docs.21.dev/documentation/page/?q=1")?.lowerBound
            let mainIndex = result.stderr.range(of: "  https://21.dev/")?.lowerBound
            #expect(docsIndex != nil && mainIndex != nil)
            if let docsIndex, let mainIndex {
                #expect(docsIndex < mainIndex)
            }
            let jsonData = try Data(contentsOf: out.appendingPathComponent("baseline.json"))
            let decoded = try baselineDecoder().decode(BaselineArtifactProbe.self, from: jsonData)
            #expect(decoded.origins == ["https://docs.21.dev", "https://21.dev"])
            #expect(decoded.pageSet.isEmpty)
        }
    }

    @Test("sitemap preview reports found pages and the capped Observatory test count")
    func discoveryPreviewUsesLocalSitemaps() async throws {
        try await withCommandFixture { _, cwd, out in
            try writeSitemap(
                in: cwd,
                siteOutputDirectory: "Websites/21-dev",
                urls: ["https://21.dev/", "https://21.dev/one/", "https://21.dev/two/"]
            )
            try writeSitemap(
                in: cwd,
                siteOutputDirectory: "Websites/docs-21-dev",
                urls: ["https://docs.21.dev/documentation/"]
            )
            let result = try await runBaseline(
                arguments: [
                    "--write-pending",
                    "--max-pages", "1",
                    "--out-dir", out.path,
                ],
                workingDirectory: cwd
            )
            #expect(result.exitCode == 0, "stderr: \(result.stderr)")
            #expect(result.stderr.contains("Page preview: 2 pages, 2 Observatory tests"))
            #expect(result.stderr.contains("21-dev:\n  https://21.dev"))
            #expect(result.stderr.contains("docs-21-dev:\n  https://docs.21.dev"))
            #expect(!result.stderr.contains("page list unavailable"))
        }
    }

    @Test("a missing explicit output directory exits 1, is not created, and emits no stdout")
    func missingOutputDirectoryRefuses() async throws {
        try await withCommandFixture { root, cwd, _ in
            let missing = root.appendingPathComponent("missing-output", isDirectory: true)
            let result = try await runBaseline(
                arguments: ["--write-pending", "--json", "--out-dir", missing.path],
                workingDirectory: cwd
            )
            #expect(result.exitCode == 1)
            #expect(result.stdout.isEmpty)
            #expect(result.stderr.contains("output directory does not exist"))
            #expect(!FileManager.default.fileExists(atPath: missing.path))
        }
    }

    @Test("a live default-output run rejects missing sitemaps before credential or network use")
    func liveDefaultRequiresUsableSitemaps() async throws {
        try await withCommandFixture { root, cwd, _ in
            try writeRepoAnchor(in: cwd)
            let nonexistentCredential = root.appendingPathComponent("no-credential").path
            let result = try await runBaseline(
                arguments: [
                    "--cloudflare-zone-id-file", nonexistentCredential,
                    "--cloudflare-api-token-file", nonexistentCredential,
                    "--google-api-key-file", nonexistentCredential,
                ],
                workingDirectory: cwd
            )
            #expect(result.exitCode == 1)
            #expect(result.stdout.isEmpty)
            #expect(result.stderr.contains("unusable sitemap"))
            #expect(!result.stderr.contains("could not be read"))
        }
    }

    @Test("a default-output run anywhere inside the checkout writes the anchored authoritative directory")
    func defaultOutputAnchorsAtRepositoryRoot() async throws {
        try await withCommandFixture { _, cwd, _ in
            let specDirectory = try writeRepoAnchor(in: cwd)
            let development = cwd.appendingPathComponent("Development", isDirectory: true)
            let result = try await runBaseline(
                arguments: ["--write-pending"],
                workingDirectory: development
            )
            #expect(result.exitCode == 0, "stderr: \(result.stderr)")
            #expect(FileManager.default.fileExists(atPath: specDirectory.appendingPathComponent("baseline.json").path))
            #expect(!FileManager.default.fileExists(atPath: development.appendingPathComponent("Development").path))
        }
    }

    @Test("a run from a repository subdirectory discovers the checkout's root-level sitemaps")
    func subdirectoryRunUsesRootSitemaps() async throws {
        try await withCommandFixture { _, cwd, _ in
            try writeRepoAnchor(in: cwd)
            try writeSitemap(
                in: cwd,
                siteOutputDirectory: "Websites/21-dev",
                urls: ["https://21.dev/", "https://21.dev/one/"]
            )
            try writeSitemap(
                in: cwd,
                siteOutputDirectory: "Websites/docs-21-dev",
                urls: ["https://docs.21.dev/documentation/"]
            )
            let development = cwd.appendingPathComponent("Development", isDirectory: true)
            let result = try await runBaseline(
                arguments: ["--write-pending"],
                workingDirectory: development
            )
            #expect(result.exitCode == 0, "stderr: \(result.stderr)")
            #expect(result.stderr.contains("https://21.dev/one/"), "\(result.stderr)")
            #expect(!result.stderr.contains("page list unavailable"), "\(result.stderr)")
        }
    }

    @Test("an authoritative run measures the output checkout's sitemaps, not the invocation checkout's")
    func crossCheckoutRunUsesTargetSitemaps() async throws {
        try await withCommandFixture { root, _, _ in
            // `swift run --package-path` legitimately runs one checkout's
            // tool from anywhere, so input and output must anchor together:
            // checkout A is where the command runs, checkout B is what it
            // measures, and their sitemaps name different pages.
            let checkoutA = root.appendingPathComponent("checkoutA", isDirectory: true)
            let checkoutB = root.appendingPathComponent("checkoutB", isDirectory: true)
            try FileManager.default.createDirectory(at: checkoutA, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: checkoutB, withIntermediateDirectories: true)
            _ = try writeRepoAnchor(in: checkoutA)
            let specB = try writeRepoAnchor(in: checkoutB)
            for checkout in [checkoutA, checkoutB] {
                try writeSitemap(
                    in: checkout,
                    siteOutputDirectory: "Websites/docs-21-dev",
                    urls: ["https://docs.21.dev/documentation/"]
                )
            }
            try writeSitemap(
                in: checkoutA,
                siteOutputDirectory: "Websites/21-dev",
                urls: ["https://21.dev/", "https://21.dev/only-in-a/"]
            )
            try writeSitemap(
                in: checkoutB,
                siteOutputDirectory: "Websites/21-dev",
                urls: ["https://21.dev/", "https://21.dev/only-in-b/"]
            )
            let result = try await runBaseline(
                arguments: ["--write-pending", "--out-dir", specB.path],
                workingDirectory: checkoutA
            )
            #expect(result.exitCode == 0, "stderr: \(result.stderr)")
            #expect(result.stderr.contains("only-in-b"), "\(result.stderr)")
            #expect(!result.stderr.contains("only-in-a"), "\(result.stderr)")
        }
    }

    @Test("a foreign-directory live run for an authoritative destination passes the sitemap gate when the target checkout's sitemaps are usable")
    func foreignRunPassesSitemapGateWithTargetSitemaps() async throws {
        try await withCommandFixture { root, _, _ in
            let checkoutB = root.appendingPathComponent("checkoutB", isDirectory: true)
            try FileManager.default.createDirectory(at: checkoutB, withIntermediateDirectories: true)
            let specB = try writeRepoAnchor(in: checkoutB)
            try writeSitemap(
                in: checkoutB,
                siteOutputDirectory: "Websites/21-dev",
                urls: ["https://21.dev/"]
            )
            try writeSitemap(
                in: checkoutB,
                siteOutputDirectory: "Websites/docs-21-dev",
                urls: ["https://docs.21.dev/"]
            )
            let foreign = root.appendingPathComponent("foreign", isDirectory: true)
            try FileManager.default.createDirectory(at: foreign, withIntermediateDirectories: true)
            let nonexistentCredential = root.appendingPathComponent("no-credential").path
            // The working directory carries no sitemaps at all, so the gate
            // can only pass by reading the target checkout's — and the run
            // then fails at credential resolution, proving the gate opened.
            let result = try await runBaseline(
                arguments: [
                    "--out-dir", specB.path,
                    "--cloudflare-zone-id-file", nonexistentCredential,
                    "--cloudflare-api-token-file", nonexistentCredential,
                    "--google-api-key-file", nonexistentCredential,
                ],
                workingDirectory: foreign
            )
            #expect(result.exitCode == 1, "\(result.stderr)")
            #expect(!result.stderr.contains("unusable sitemap"), "\(result.stderr)")
            #expect(result.stderr.contains("could not be read"), "\(result.stderr)")
        }
    }

    @Test("the strict gate prints the full sought sitemap path even when the checkout path exceeds the diagnostic cap")
    func strictGateNamesFullSoughtPathForDeepCheckouts() async throws {
        try await withCommandFixture { root, _, _ in
            // The diagnostic channel hard-caps error text, so the sought path
            // travels on its own uncapped stderr line. Nest a checkout deeply
            // enough that its root alone crosses the cap — repeated readable
            // components, rather than one maximal-length name brushing the
            // 255-byte per-component filesystem limit.
            var deep = root
            for index in 0..<5 {
                deep = deep.appendingPathComponent(String(repeating: "d", count: 48) + "-\(index)", isDirectory: true)
            }
            try FileManager.default.createDirectory(at: deep, withIntermediateDirectories: true)
            let specDirectory = try writeRepoAnchor(in: deep)
            let foreign = root.appendingPathComponent("foreign", isDirectory: true)
            try FileManager.default.createDirectory(at: foreign, withIntermediateDirectories: true)
            let nonexistentCredential = root.appendingPathComponent("no-credential").path
            let result = try await runBaseline(
                arguments: [
                    "--out-dir", specDirectory.path,
                    "--cloudflare-zone-id-file", nonexistentCredential,
                    "--cloudflare-api-token-file", nonexistentCredential,
                    "--google-api-key-file", nonexistentCredential,
                ],
                workingDirectory: foreign
            )
            #expect(result.exitCode == 1, "\(result.stderr)")
            #expect(result.stderr.contains("unusable sitemap"), "\(result.stderr)")
            // The whole canonical path must survive, not a truncation of it:
            // the cap applies to the error text, never to this line.
            let canonicalDeep = deep.resolvingSymlinksInPath()
            let sought = canonicalDeep.appendingPathComponent("Websites/21-dev/sitemap.xml").path
            #expect(sought.count > 240, "fixture must exceed the cap: \(sought.count)")
            #expect(result.stderr.contains("sitemap sought at \(sought)\n"), "\(result.stderr)")
        }
    }

    @Test("the strict gate prints the full sought sitemap path even when the failure reason is itself long")
    func strictGateNamesFullSoughtPathWithLongReason() async throws {
        try await withCommandFixture { root, _, _ in
            // A long out-of-site URL in the sitemap makes the failure reason
            // long enough that anything appended after it inside the error
            // text would truncate away. The path line must survive intact.
            let checkout = root.appendingPathComponent("checkout", isDirectory: true)
            try FileManager.default.createDirectory(at: checkout, withIntermediateDirectories: true)
            let specDirectory = try writeRepoAnchor(in: checkout)
            let longURL = "https://out-of-site.example.com/" + String(repeating: "a", count: 220)
            try writeSitemap(
                in: checkout,
                siteOutputDirectory: "Websites/21-dev",
                urls: [longURL]
            )
            try writeSitemap(
                in: checkout,
                siteOutputDirectory: "Websites/docs-21-dev",
                urls: ["https://docs.21.dev/"]
            )
            let foreign = root.appendingPathComponent("foreign", isDirectory: true)
            try FileManager.default.createDirectory(at: foreign, withIntermediateDirectories: true)
            let nonexistentCredential = root.appendingPathComponent("no-credential").path
            let result = try await runBaseline(
                arguments: [
                    "--out-dir", specDirectory.path,
                    "--cloudflare-zone-id-file", nonexistentCredential,
                    "--cloudflare-api-token-file", nonexistentCredential,
                    "--google-api-key-file", nonexistentCredential,
                ],
                workingDirectory: foreign
            )
            #expect(result.exitCode == 1, "\(result.stderr)")
            #expect(result.stderr.contains("unusable sitemap"), "\(result.stderr)")
            // The premise itself: the failure reason must be long enough
            // that the capped error text truncates, or this test would pass
            // without proving anything about the separate path line.
            #expect(result.stderr.contains("…"), "\(result.stderr)")
            let canonicalCheckout = checkout.resolvingSymlinksInPath()
            let sought = canonicalCheckout.appendingPathComponent("Websites/21-dev/sitemap.xml").path
            #expect(result.stderr.contains("sitemap sought at \(sought)\n"), "\(result.stderr)")
        }
    }

    @Test("the strict gate sanitizes line-forging characters in the sought path instead of printing them raw")
    func strictGateSanitizesControlCharactersInPath() async throws {
        try await withCommandFixture { root, _, _ in
            // A newline inside a directory name is legal on the filesystem
            // and would otherwise print as a forged extra stderr line.
            let forged = root.appendingPathComponent("checkout\nFORGED-LINE-MARKER", isDirectory: true)
            try FileManager.default.createDirectory(at: forged, withIntermediateDirectories: true)
            let specDirectory = try writeRepoAnchor(in: forged)
            let foreign = root.appendingPathComponent("foreign", isDirectory: true)
            try FileManager.default.createDirectory(at: foreign, withIntermediateDirectories: true)
            let nonexistentCredential = root.appendingPathComponent("no-credential").path
            let result = try await runBaseline(
                arguments: [
                    "--out-dir", specDirectory.path,
                    "--cloudflare-zone-id-file", nonexistentCredential,
                    "--cloudflare-api-token-file", nonexistentCredential,
                    "--google-api-key-file", nonexistentCredential,
                ],
                workingDirectory: foreign
            )
            #expect(result.exitCode == 1, "\(result.stderr)")
            // The marker never reaches a line start — the newline that would
            // have put it there is replaced, visibly, in the printed path.
            #expect(!result.stderr.contains("\nFORGED-LINE-MARKER"), "\(result.stderr)")
            #expect(result.stderr.contains("checkout\u{FFFD}FORGED-LINE-MARKER"), "\(result.stderr)")
        }
    }

    @Test("a default-output run outside any checkout requires an explicit --out-dir")
    func defaultOutputOutsideRepositoryRequiresOutDir() async throws {
        try await withCommandFixture { _, cwd, _ in
            let result = try await runBaseline(
                arguments: ["--write-pending"],
                workingDirectory: cwd
            )
            #expect(result.exitCode == 64, "stderr: \(result.stderr)")
            #expect(result.stdout.isEmpty)
            #expect(result.stderr.contains("--out-dir is required outside the repository"), "\(result.stderr)")
        }
    }

    @Test("a stray positional argument to baseline is rejected without echo")
    func baselinePositionalRejectedWithoutEcho() async throws {
        try await withCommandFixture { _, cwd, out in
            let canary = "baseline-positional-canary-009"
            let result = try await runBaseline(
                arguments: ["--write-pending", "--out-dir", out.path, canary],
                workingDirectory: cwd
            )
            #expect(result.exitCode == 64)
            #expect(result.stderr.contains("Unrecognized option or extra argument"))
            #expect(!result.stderr.contains(canary))
            #expect(!result.stdout.contains(canary))
        }
    }

    @Test("a secret mistakenly passed as a credential-file operand is never echoed")
    func credentialFileSecretOperandNotEchoed() async throws {
        try await withCommandFixture { _, cwd, out in
            let canary = "baseline-file-secret-canary-009"
            let result = try await runBaseline(
                arguments: [
                    "--out-dir", out.path,
                    "--cloudflare-zone-id-file", canary,
                    "--cloudflare-api-token-file", canary,
                    "--google-api-key-file", canary,
                ],
                workingDirectory: cwd
            )
            #expect(result.exitCode == 1)
            #expect(result.stdout.isEmpty)
            #expect(result.stderr.contains("could not be read or was empty"))
            #expect(!result.stderr.contains(canary))
        }
    }

    @Test("an explicit spelling of the default output directory keeps the strict sitemap gate")
    func liveExplicitDefaultPathKeepsStrictGates() async throws {
        try await withCommandFixture { root, cwd, _ in
            let specDirectory = try writeRepoAnchor(in: cwd)
            let development = cwd.appendingPathComponent("Development", isDirectory: true)
            let foreign = root.appendingPathComponent("foreign", isDirectory: true)
            try FileManager.default.createDirectory(at: foreign, withIntermediateDirectories: true)
            let link = cwd.appendingPathComponent("spec-link")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: specDirectory)
            let nonexistentCredential = root.appendingPathComponent("no-credential").path
            // Every spelling of the authoritative directory — relative to the
            // root, relative to a subdirectory, absolute from outside the
            // checkout, or through a symbolic link — resolves to the same
            // strict destination. The sitemap gate and the
            // Observatory-sufficiency stop share the one
            // `isAuthoritativeOutput` boolean, so pinning the gate pins both.
            let cases: [(spelling: String, workingDirectory: URL)] = [
                ("Development/Specs/009-cwv-baseline", cwd),
                ("Specs/009-cwv-baseline", development),
                (specDirectory.path, cwd),
                (specDirectory.path, foreign),
                (link.path, cwd),
            ]
            for (spelling, workingDirectory) in cases {
                let result = try await runBaseline(
                    arguments: [
                        "--out-dir", spelling,
                        "--cloudflare-zone-id-file", nonexistentCredential,
                        "--cloudflare-api-token-file", nonexistentCredential,
                        "--google-api-key-file", nonexistentCredential,
                    ],
                    workingDirectory: workingDirectory
                )
                #expect(result.exitCode == 1, "\(spelling): \(result.stderr)")
                #expect(result.stdout.isEmpty)
                #expect(result.stderr.contains("unusable sitemap"), "\(spelling): \(result.stderr)")
                // The strict gate names where the sitemap was sought: a
                // cross-checkout or foreign-cwd run debugging this failure
                // must not be sent looking in the wrong tree.
                #expect(result.stderr.contains("sitemap sought at"), "\(spelling): \(result.stderr)")
                #expect(!result.stderr.contains("could not be read"))
            }
        }
    }
}

private func runBaseline(
    arguments: [String],
    workingDirectory: URL? = nil
) async throws -> TestHarness.CommandResult {
    try await TestHarness().run(
        arguments: ["vitals", "baseline"] + arguments,
        workingDirectory: workingDirectory.map { FilePath($0.path) }
    )
}

private func withCommandFixture(
    _ body: (URL, URL, URL) async throws -> Void
) async throws {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("vitals-cli-\(UUID().uuidString)", isDirectory: true)
    let cwd = root.appendingPathComponent("cwd", isDirectory: true)
    let out = root.appendingPathComponent("out", isDirectory: true)
    try FileManager.default.createDirectory(at: cwd, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: out, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: root) }
    try await body(root, cwd, out)
}

/// Seed the shape that anchors authoritative-output detection in a fixture:
/// a `Package.swift` plus the committed spec directory, mirroring the real
/// checkout. Returns the spec directory.
private func writeRepoAnchor(in directory: URL) throws -> URL {
    try Data("// test fixture\n".utf8).write(to: directory.appendingPathComponent("Package.swift"))
    let specDirectory = directory.appendingPathComponent("Development/Specs/009-cwv-baseline", isDirectory: true)
    try FileManager.default.createDirectory(at: specDirectory, withIntermediateDirectories: true)
    return specDirectory
}

/// A small external-schema probe. Integration tests deliberately do not
/// import UtilLib, so this type checks only the public artifact fields the
/// command contract exposes rather than reusing the implementation model.
private struct BaselineArtifactProbe: Decodable {
    struct EmptyRow: Decodable {}
    struct FieldData: Decodable {
        let crux: [EmptyRow]
        let edgeTtfb: [EmptyRow]
    }
    struct Lab: Decodable {
        let observatory: [EmptyRow]
        let pagespeed: [EmptyRow]
    }

    let status: String
    let generatedAt: Date?
    let origins: [String]
    let fieldData: FieldData
    let lab: Lab
    let pageSet: [String]
    let gaps: [String]
}

private func baselineDecoder() -> JSONDecoder {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return decoder
}

private func writeMeasuredArtifactPair(to directory: URL) throws {
    // Minimal schema-valid partial artifact. Keeping this fixture external
    // to UtilLib makes the command prove it can decode the public artifact
    // shape rather than merely round-tripping its own implementation type.
    let json = """
    {
      "schemaVersion": 2,
      "generatedAt": "2026-01-01T00:00:00Z",
      "status": "partial",
      "origins": ["https://21.dev"],
      "fieldData": { "crux": [], "edgeTtfb": [] },
      "lab": { "observatory": [], "pagespeed": [] },
      "pageSet": ["https://21.dev/"],
      "gaps": ["gsc-cwv"],
      "notes": []
    }
    """
    let markdown = """
    # Test baseline

    <!-- GENERATED — everything below is rewritten by `util vitals baseline` -->

    """
    try Data(json.utf8).write(to: directory.appendingPathComponent("baseline.json"))
    try Data(markdown.utf8).write(to: directory.appendingPathComponent("baseline.md"))
}

private func writeSitemap(in cwd: URL, siteOutputDirectory: String, urls: [String]) throws {
    let directory = cwd.appendingPathComponent(siteOutputDirectory, isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let entries = urls.map { "  <url><loc>\($0)</loc></url>" }.joined(separator: "\n")
    let xml = """
    <?xml version="1.0" encoding="UTF-8"?>
    <urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
    \(entries)
    </urlset>
    """
    try Data(xml.utf8).write(to: directory.appendingPathComponent("sitemap.xml"))
}

private func directoryFileNames(_ directory: URL) -> [String] {
    (try? FileManager.default.contentsOfDirectory(atPath: directory.path))?.sorted() ?? []
}
