//
//  VitalsCommand.swift
//  util
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import ArgumentParser
import Foundation
import Synchronization
import UtilLib

/// CLI command for Core Web Vitals baseline operations.
struct VitalsCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "vitals",
        abstract: "Core Web Vitals baseline and credential operations",
        subcommands: [Baseline.self, Credentials.self]
    )
}

extension VitalsCommand {
    /// Collects or prewrites the committed CWV baseline artifacts.
    struct Baseline: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "baseline",
            abstract: "Collect the Core Web Vitals baseline"
        )

        @Option(name: .long, help: "Target site identifier (21-dev, docs-21-dev)")
        var site: String?

        @Option(
            name: .long,
            help: "Exact page URL to measure; repeat for each page. Conflicts with --site and --max-pages"
        )
        var url: [String] = []

        // Deliberately a string rather than an integer: with a typed numeric
        // option, ArgumentParser's conversion failure fires before
        // `validate` and repeats the operand verbatim — and a pasted secret
        // can be all digits. Parsing here keeps every rejection value-free.
        @Option(name: .long, help: "Maximum sitemap pages per site (default: \(BaselineScope.defaultMaxPagesPerSite))")
        var maxPages: String?

        @Option(name: .long, help: "Cloudflare Observatory region (default: us-central1)")
        var region: String?

        @Option(name: .customLong("out-dir"), help: "Existing output directory (default: Development/Specs/009-cwv-baseline)")
        var outDir: String?

        @Option(
            name: .customLong("cloudflare-api-token-file"),
            help: "File containing the Cloudflare API token"
        )
        var cloudflareAPITokenFile: String?

        @Option(
            name: .customLong("cloudflare-zone-id-file"),
            help: "File containing the Cloudflare zone ID"
        )
        var cloudflareZoneIDFile: String?

        @Option(
            name: .customLong("google-api-key-file"),
            help: "File containing the Google API key"
        )
        var googleAPIKeyFile: String?

        @Flag(
            name: .customLong("write-pending"),
            help: "Write pending placeholder files instead of measuring. Uses no network or credentials"
        )
        var writePending: Bool = false

        @Flag(name: .long, help: "Write exact baseline.json bytes to stdout on success")
        var json: Bool = false

        // A mistakenly pasted secret or stray positional must be rejected by
        // validation rather than echoed in ArgumentParser's standard
        // unexpected-argument diagnostic — the same capture the credential
        // commands use.
        @Argument(parsing: .allUnrecognized, help: .hidden)
        var extraArguments: [String] = []

        private static let defaultOutputDirectory = "Development/Specs/009-cwv-baseline"
        private static let stderrLock = Mutex<Void>(())

        mutating func validate() throws {
            guard extraArguments.isEmpty else {
                throw ArgumentParser.ValidationError("Unrecognized option or extra argument (value not shown); see --help")
            }
            if let site, SiteName(rawValue: site) == nil {
                // The supplied value is never echoed: an operand slot that
                // rejects nearly everything is exactly where a mistakenly
                // pasted secret surfaces.
                let valid = SiteName.allCases.map(\.rawValue).joined(separator: ", ")
                throw ArgumentParser.ValidationError("Invalid site name. Valid values: \(valid)")
            }
            if !url.isEmpty && site != nil {
                throw ArgumentParser.ValidationError("--url cannot be combined with --site")
            }
            if !url.isEmpty && maxPages != nil {
                throw ArgumentParser.ValidationError("--url cannot be combined with --max-pages")
            }
            if let maxPages {
                // Neither the unparsable nor the out-of-range operand is
                // echoed: a numeric-looking string is exactly the shape a
                // pasted token can take, so the rejections stay value-free.
                guard let parsed = Int(maxPages) else {
                    throw ArgumentParser.ValidationError("--max-pages must be a positive integer")
                }
                guard parsed >= 1 else {
                    throw ArgumentParser.ValidationError("--max-pages must be at least 1")
                }
            }
            if let region, !Self.isValidRegion(region) {
                throw ArgumentParser.ValidationError("--region must be a non-empty region identifier without whitespace")
            }
            if let outDir, outDir.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw ArgumentParser.ValidationError("--out-dir must name an existing directory")
            }
            if isNarrowedSelection && outDir == nil {
                throw ArgumentParser.ValidationError("--site, --url, or a --max-pages value other than \(BaselineScope.defaultMaxPagesPerSite) requires an explicit --out-dir")
            }
            if isNarrowedSelection, let outDir,
               Self.authoritativeCheckoutRoot(for: Self.fileURL(for: outDir)) != nil {
                throw ArgumentParser.ValidationError("a narrowed run may not target the authoritative baseline directory (\(Self.defaultOutputDirectory)); choose another --out-dir")
            }
            if outDir == nil && Self.repositoryRoot() == nil {
                throw ArgumentParser.ValidationError("--out-dir is required outside the repository: no ancestor of the working directory carries Package.swift and \(Self.defaultOutputDirectory)")
            }
            if !url.isEmpty {
                do {
                    _ = try BaselineScope.explicit(urls: url)
                } catch {
                    throw ArgumentParser.ValidationError(Self.conciseDiagnostic(error))
                }
            }
        }

        mutating func run() async throws {
            do {
                try await execute()
            } catch let error as ArgumentParser.ValidationError {
                throw error
            } catch let error as ExitCode {
                throw error
            } catch is CancellationError {
                Self.writeStderr("error: baseline measurement cancelled")
                throw ExitCode(1)
            } catch let error as BaselineScopeError {
                if error.isExplicitInputError {
                    throw ArgumentParser.ValidationError(Self.conciseDiagnostic(error))
                }
                Self.writeStderr("error: \(Self.conciseDiagnostic(error))")
                throw ExitCode(1)
            } catch {
                Self.writeStderr("error: \(Self.conciseDiagnostic(error))")
                throw ExitCode(1)
            }
        }

        private var isNarrowedSelection: Bool {
            site != nil
                || !url.isEmpty
                || (parsedMaxPages != nil && parsedMaxPages != BaselineScope.defaultMaxPagesPerSite)
        }

        // Non-throwing because it is only consulted after `validate` has
        // already rejected anything unparsable; nil means absent or invalid,
        // and invalid never reaches the execution path.
        private var parsedMaxPages: Int? {
            maxPages.flatMap { Int($0) }
        }

        private func execute() async throws {
            // The default destination is the committed spec directory of the
            // enclosing repository checkout, anchored by walking up from the
            // working directory — never a fresh `Development/…` tree created
            // under whatever directory the command happened to run from.
            // `validate` already refused a default-output run with no anchor.
            let outputURL: URL
            if let outDir {
                outputURL = Self.fileURL(for: outDir)
            } else if let root = Self.repositoryRoot() {
                outputURL = Self.fileURL(for: root.appendingPathComponent(Self.defaultOutputDirectory).path)
            } else {
                throw ArgumentParser.ValidationError("--out-dir is required outside the repository")
            }
            // Authoritative strictness follows the resolved destination, not
            // whether the flag was spelled: naming the committed directory
            // explicitly — absolutely, relatively, or from any working
            // directory — must not relax the gates that protect it.
            let authoritativeRoot = Self.authoritativeCheckoutRoot(for: outputURL)
            let isAuthoritativeOutput = authoritativeRoot != nil
            // Measurement input follows the same anchor as output: an
            // authoritative run reads sitemaps from the checkout that owns
            // the destination, because `swift run --package-path` legitimately
            // runs one checkout's tool from anywhere — the working directory
            // says nothing about which checkout is being measured. Only a
            // non-authoritative run falls back to the working directory's
            // own anchor, then to the working directory itself.
            let sitemapBase = authoritativeRoot
                ?? Self.repositoryRoot()
                ?? URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            let requiresUsableSitemaps = isAuthoritativeOutput && !writePending
            let scope = try resolveScope(requireUsableSitemaps: requiresUsableSitemaps, sitemapBase: sitemapBase)
            let artifactFiles = BaselineArtifactFiles(outputDirectory: outputURL)
            let preflight = try artifactFiles.preflight(mode: writePending ? .writePending : .measured)
            for notice in preflight.notices {
                Self.writeStderr(notice)
            }

            if writePending {
                VitalsBaselinePreviewPrinter.print(
                    scope: scope,
                    readSitemap: { readSitemap(for: $0, in: sitemapBase) },
                    writeStderr: Self.writeStderr
                )
                let publication = try artifactFiles.publish(
                    baseline: VitalsBaseline.pending(origins: scope.origins),
                    preflight: preflight
                )
                try finishPublication(publication, status: .pending)
                return
            }

            let zoneID = try await Self.resolveCredential(
                .cloudflareZoneID,
                explicitFile: cloudflareZoneIDFile
            )
            let cloudflareToken = try await Self.resolveCredential(
                .cloudflareAPIToken,
                explicitFile: cloudflareAPITokenFile
            )
            let googleAPIKey = try await Self.resolveCredential(
                .googleAPIKey,
                explicitFile: googleAPIKeyFile
            )

            let progress: BaselineCollector.ProgressHandler = { line in Self.writeStderr(line) }
            let collector = BaselineCollector(
                zoneID: zoneID,
                cloudflareToken: cloudflareToken,
                googleAPIKey: googleAPIKey,
                region: region ?? ObservatoryService.defaultRegion,
                measurementProgress: progress
            )
            let report = try await collector.collect(
                scope: scope,
                stopOnCertainObservatoryInsufficiency: isAuthoritativeOutput,
                progress: progress,
                operatorNotice: { line in Self.writeStderr(line) }
            )
            let publication = try artifactFiles.publish(baseline: report.baseline, preflight: preflight)
            try finishPublication(publication, status: report.baseline.status)
        }

        private func resolveScope(requireUsableSitemaps: Bool, sitemapBase: URL) throws -> BaselineScope {
            if !url.isEmpty {
                return try BaselineScope.explicit(urls: url)
            }
            let sites: [SiteName]
            if let site {
                guard let selected = SiteName(rawValue: site) else {
                    let valid = SiteName.allCases.map(\.rawValue).joined(separator: ", ")
                    throw ArgumentParser.ValidationError("Invalid site name. Valid values: \(valid)")
                }
                sites = [selected]
            } else {
                sites = SiteName.allCases
            }
            var sitemapXML: [SiteName: String] = [:]
            for selected in sites {
                sitemapXML[selected] = readSitemap(for: selected, in: sitemapBase)
            }
            do {
                return try BaselineScope.discovery(
                    sites: sites,
                    maxPages: parsedMaxPages ?? BaselineScope.defaultMaxPagesPerSite,
                    sitemapXML: sitemapXML,
                    requireUsableSitemaps: requireUsableSitemaps
                )
            } catch {
                // The path goes on its own uncapped stderr line rather than
                // inside the error: the diagnostic channel hard-caps error
                // text, and appending the path after an unbounded reason
                // would lose exactly the byte a cross-checkout run needs —
                // which tree it looked in. The sitemap library is pure
                // input/output and cannot know where the file was sought;
                // the operator can, so the original error rethrows unchanged.
                if case BaselineScopeError.unusableSitemap(let failedSite, _) = error {
                    let sought = sitemapBase.appendingPathComponent("\(failedSite.outputDirectory)/sitemap.xml")
                    Self.writeStderr("note: sitemap sought at \(Self.sanitizedForSingleLine(sought.path))")
                }
                throw error
            }
        }

        private func readSitemap(for site: SiteName, in base: URL) -> String? {
            // Generated sitemaps live in the checkout, not the invocation
            // directory; the caller chooses the base — the output's checkout
            // for an authoritative run, the working directory's own anchor
            // otherwise — so input and output can never silently disagree
            // about which tree is being measured.
            let path = "\(site.outputDirectory)/sitemap.xml"
            return try? String(contentsOf: base.appendingPathComponent(path), encoding: .utf8)
        }

        private func finishPublication(
            _ publication: BaselineArtifactFiles.Publication,
            status: VitalsBaseline.Status
        ) throws {
            switch publication.disposition {
            case .published:
                Self.writeStderr("wrote \(publication.jsonPath.path) and \(publication.markdownPath.path)")
                if json {
                    FileHandle.standardOutput.write(publication.jsonData)
                } else {
                    print("baseline \(status.rawValue) — artifacts written")
                }
            case .quarantinedPartial:
                Self.writeStderr("partial baseline quarantined at \(publication.jsonPath.deletingLastPathComponent().path); the complete baseline was not replaced")
                throw ExitCode(1)
            }
        }

        private static func fileURL(for path: String) -> URL {
            URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
                .standardizedFileURL.resolvingSymlinksInPath()
        }

        /// The checkout root when a resolved directory URL *is* a checkout's
        /// committed spec directory, `nil` otherwise: the URL's last three
        /// components are `Development/Specs/009-cwv-baseline` and the tree
        /// two levels up is anchored by a `Package.swift`. Detection is a
        /// property of the path itself rather than of the process working
        /// directory, so a correct spelling is caught however it is reached
        /// — absolutely, through `..`, or from a working directory outside
        /// the checkout. The returned root doubles as the authoritative
        /// run's measurement-input anchor: sitemaps are read from the
        /// checkout that owns the output, never from wherever the command
        /// happened to be invoked.
        private static func authoritativeCheckoutRoot(for url: URL) -> URL? {
            let suffix = Array(url.pathComponents.suffix(3))
            // Case-insensitive on purpose: on case-insensitive APFS a
            // differently-cased spelling *is* the committed directory, so
            // the guard must treat it as one. On a case-sensitive filesystem
            // the over-match errs toward strictness — the safe direction
            // for a guard that exists to protect the committed baseline.
            guard suffix.map({ $0.lowercased() }) == ["development", "specs", "009-cwv-baseline"] else { return nil }
            let root = url
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()
            guard FileManager.default.fileExists(
                atPath: root.appendingPathComponent("Package.swift").path
            ) else { return nil }
            return root
        }

        /// The repository checkout enclosing the working directory: the
        /// first ancestor carrying both `Package.swift` and the committed
        /// spec directory. Requiring the spec directory pins the websites
        /// checkout rather than an arbitrary Swift package, so a default
        /// output run can never create a fresh `Development/…` tree inside
        /// an unrelated project.
        private static func repositoryRoot() -> URL? {
            var directory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .standardizedFileURL.resolvingSymlinksInPath()
            while true {
                var isDirectory: ObjCBool = false
                let specDirectory = directory.appendingPathComponent(Self.defaultOutputDirectory, isDirectory: true)
                if FileManager.default.fileExists(atPath: directory.appendingPathComponent("Package.swift").path),
                   FileManager.default.fileExists(atPath: specDirectory.path, isDirectory: &isDirectory),
                   isDirectory.boolValue {
                    return directory
                }
                let parent = directory.deletingLastPathComponent()
                if parent.path == directory.path { return nil }
                directory = parent
            }
        }

        /// Resolve one credential, replacing explicit-file read failures with
        /// a path-free diagnostic: the file operand can be a mistakenly pasted
        /// secret, and the no-echo design covers that operand too. With an
        /// explicit file the chain never consults another layer, so any throw
        /// here is the file read itself.
        private static func resolveCredential(_ key: CredentialKey, explicitFile: String?) async throws -> String {
            guard explicitFile != nil else {
                return try await CredentialStore.resolve(key)
            }
            do {
                return try await CredentialStore.resolve(key, explicitFile: explicitFile)
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                throw CredentialError.storeFailed("the credential file for \(key.rawValue) could not be read or was empty; check that it exists and is a readable text file")
            }
        }

        private static func isValidRegion(_ value: String) -> Bool {
            !value.isEmpty
                && value.trimmingCharacters(in: .whitespacesAndNewlines) == value
                && value.rangeOfCharacter(from: .whitespacesAndNewlines) == nil
                && value.rangeOfCharacter(from: .controlCharacters) == nil
        }

        private static func writeStderr(_ line: String) {
            stderrLock.withLock { _ in
                FileHandle.standardError.write(Data((line + "\n").utf8))
            }
        }

        /// Line-forging characters replaced — visibly, never silently — for
        /// a diagnostic that must stay on one line without any length cap.
        /// Unlike `conciseDiagnostic`, ordinary spaces survive: collapsing
        /// whitespace would corrupt legitimate directory names in a path,
        /// while control characters and Unicode line separators are what a
        /// forged line actually needs.
        private static func sanitizedForSingleLine(_ text: String) -> String {
            text.unicodeScalars.map { scalar in
                CharacterSet.controlCharacters.contains(scalar) || CharacterSet.newlines.contains(scalar)
                    ? "\u{FFFD}"
                    : String(scalar)
            }.joined()
        }

        private static func conciseDiagnostic(_ error: Error) -> String {
            let raw: String
            if let localized = error as? LocalizedError, let description = localized.errorDescription {
                raw = description
            } else {
                raw = String(describing: error)
            }
            let collapsed = raw
                .components(separatedBy: .whitespacesAndNewlines)
                .filter { !$0.isEmpty }
                .joined(separator: " ")
                .components(separatedBy: .controlCharacters)
                .joined()
            guard collapsed.count > 240 else { return collapsed }
            return String(collapsed.prefix(239)) + "…"
        }
    }
}

private extension BaselineScopeError {
    var isExplicitInputError: Bool {
        switch self {
        case .invalidMaxPages, .emptyExplicitURLList, .invalidExplicitURL, .duplicateExplicitURL:
            true
        case .unusableSitemap:
            false
        }
    }
}
