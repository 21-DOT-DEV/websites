//
//  VitalsCredentialsCommand.swift
//  util
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import ArgumentParser
import Foundation
import UtilLib
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

extension VitalsCommand {
    /// Manages the persistent credential stores. Secret values are read from
    /// files, piped stdin, or a no-echo prompt — never command-line arguments.
    struct Credentials: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "credentials",
            abstract: "Manage Core Web Vitals credentials",
            subcommands: [Store.self, Show.self, Delete.self]
        )
    }
}

extension VitalsCommand.Credentials {
    /// Stores one credential in the selected persistent store.
    struct Store: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "store",
            abstract: "Store a vitals credential",
            discussion: "The secret is read from --from-file, piped stdin, or a hidden prompt. Never pass it as a command-line argument."
        )

        @Argument(help: "Credential key: cloudflare-api-token, cloudflare-zone-id, google-api-key")
        var key: String

        // Capture a mistakenly pasted positional secret — including one that
        // begins with a dash — so validation can reject it without letting
        // ArgumentParser echo the value in its standard “Unexpected argument”
        // or “Unknown option” diagnostic.
        @Argument(parsing: .allUnrecognized, help: .hidden)
        var extraArguments: [String] = []

        @Option(name: .long, help: "Persistent store: keychain or file (default: keychain)")
        var target: String?

        @Option(name: .customLong("from-file"), help: "Read the secret from this file instead of stdin or the prompt")
        var fromFile: String?

        mutating func validate() throws {
            guard extraArguments.isEmpty else {
                throw ArgumentParser.ValidationError("Unrecognized option or extra argument (value not shown); see --help")
            }
            _ = try CredentialCLI.parseKey(key)
            _ = try CredentialCLI.parseStoreTarget(target)
        }

        mutating func run() async throws {
            let credentialKey = try CredentialCLI.parseKey(key)
            let storeTarget = try CredentialCLI.parseStoreTarget(target)
            let inputFile = fromFile
            try await performCredentialOperation {
                let value = try CredentialCLI.readSecretInput(key: credentialKey, fromFile: inputFile)
                try await CredentialStore.store(value, for: credentialKey, target: storeTarget)
                print("stored \(credentialKey.rawValue) in \(storeTarget.rawValue) store")

                if storeTarget == .file {
                    // Past the point of no cancellation: the store already
                    // succeeded, so a cancelled shadow check reports as the
                    // warning it is and the command still exits zero —
                    // answering cancellation with a failure exit here would
                    // misreport a completed mutation.
                    do {
                        if try await CredentialStore.exists(credentialKey, target: .keychain) {
                            CredentialCLI.writeStderr("warning: a keychain copy of \(credentialKey.rawValue) already exists; it will continue to shadow the file store copy")
                        }
                    } catch {
                        CredentialCLI.writeStderr("warning: could not check whether a keychain copy of \(credentialKey.rawValue) shadows the file store copy: \(conciseCredentialDiagnostic(error))")
                    }
                }
            }
        }
    }

    /// Reports persistent-store presence without revealing values.
    struct Show: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "show",
            abstract: "Show which vitals credentials are stored",
            discussion: "Only presence is reported; secret values are never printed."
        )

        @Argument(help: "Optional credential key; omit to show all vitals credentials")
        var key: String?

        // Same pasted-secret capture as `store`: a secret typed after the key
        // must be rejected by validation rather than echoed in ArgumentParser's
        // standard unexpected-argument diagnostic.
        @Argument(parsing: .allUnrecognized, help: .hidden)
        var extraArguments: [String] = []

        mutating func validate() throws {
            guard extraArguments.isEmpty else {
                throw ArgumentParser.ValidationError("Unrecognized option or extra argument (value not shown); see --help")
            }
            if let key {
                _ = try CredentialCLI.parseKey(key)
            }
        }

        mutating func run() async throws {
            let requestedKey = key
            try await performCredentialOperation {
                let keys: [CredentialKey]
                if let requestedKey {
                    keys = [try CredentialCLI.parseKey(requestedKey)]
                } else {
                    keys = CredentialKey.allCases
                }
                for credentialKey in keys {
                    let keychainPresence = try await Self.presence(of: credentialKey, target: .keychain)
                    let filePresence = try await Self.presence(of: credentialKey, target: .file)
                    // A store that cannot answer means the resolving copy
                    // may exist unseen — `none` would be a false negative.
                    let source: String
                    if keychainPresence == "set" {
                        source = "keychain"
                    } else if filePresence == "set" {
                        source = "file"
                    } else if keychainPresence == "unavailable" || filePresence == "unavailable" {
                        source = "unknown"
                    } else {
                        source = "none"
                    }
                    print("\(credentialKey.rawValue): keychain=\(keychainPresence) file=\(filePresence) persistent-source=\(source)")
                }
            }
        }

        /// Presence as a tri-state: a store that cannot answer — a locked or
        /// absent Keychain, an unreadable store file — is `unavailable`, never
        /// a hard failure that hides the other store's answer. Cancellation is
        /// the one error that must not degrade: every resolution layer rethrows
        /// it, and a cancelled report is no report at all.
        private static func presence(of key: CredentialKey, target: CredentialStore.StoreTarget) async throws -> String {
            do {
                return try await CredentialStore.exists(key, target: target) ? "set" : "not-set"
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                return "unavailable"
            }
        }
    }

    /// Deletes one credential. The default removes it from both persistent
    /// stores; choosing one store produces a warning when the other copy
    /// will continue to resolve.
    struct Delete: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "delete",
            abstract: "Delete a vitals credential",
            discussion: "By default the credential is deleted from both persistent stores. Selecting one store warns when the remaining copy will still resolve."
        )

        @Argument(help: "Credential key: cloudflare-api-token, cloudflare-zone-id, google-api-key")
        var key: String

        // Same pasted-secret capture as `store`.
        @Argument(parsing: .allUnrecognized, help: .hidden)
        var extraArguments: [String] = []

        @Option(name: .long, help: "Persistent store: keychain, file, or all (default: all)")
        var target: String?

        mutating func validate() throws {
            guard extraArguments.isEmpty else {
                throw ArgumentParser.ValidationError("Unrecognized option or extra argument (value not shown); see --help")
            }
            _ = try CredentialCLI.parseKey(key)
            _ = try CredentialCLI.parseDeleteTarget(target)
        }

        mutating func run() async throws {
            let credentialKey = try CredentialCLI.parseKey(key)
            let deleteTarget = try CredentialCLI.parseDeleteTarget(target)
            try await performCredentialOperation {
                switch deleteTarget {
                case .keychain:
                    try await CredentialStore.delete(credentialKey, target: .keychain)
                    print("deleted \(credentialKey.rawValue) from keychain store")
                    await warnIfResolvingCopyRemains(credentialKey, remainingTarget: .file)
                case .file:
                    try await CredentialStore.delete(credentialKey, target: .file)
                    print("deleted \(credentialKey.rawValue) from file store")
                    await warnIfResolvingCopyRemains(credentialKey, remainingTarget: .keychain)
                case .all:
                    var failures: [String] = []
                    var keychainUnavailable = false
                    do {
                        try await CredentialStore.delete(credentialKey, target: .keychain)
                    } catch CredentialError.keychainUnavailable {
                        // No Keychain layer exists to hold a copy — nothing
                        // to delete, but the report must not claim otherwise.
                        keychainUnavailable = true
                    } catch is CancellationError {
                        // Cancellation is control flow, not a store failure:
                        // folding it into `failures` would both misreport the
                        // cause and let the remaining deletion continue.
                        throw CancellationError()
                    } catch {
                        failures.append("keychain: \(conciseCredentialDiagnostic(error))")
                    }
                    do {
                        try await CredentialStore.delete(credentialKey, target: .file)
                    } catch is CancellationError {
                        throw CancellationError()
                    } catch {
                        failures.append("file: \(conciseCredentialDiagnostic(error))")
                    }
                    guard failures.isEmpty else {
                        throw CredentialError.storeFailed(failures.joined(separator: "; "))
                    }
                    if keychainUnavailable {
                        print("deleted \(credentialKey.rawValue) from file store; no keychain layer exists on this platform")
                    } else {
                        print("deleted \(credentialKey.rawValue) from keychain and file stores")
                    }
                }
            }
        }
    }
}

private enum CredentialCLI {
    static func parseKey(_ rawValue: String) throws -> CredentialKey {
        guard let key = CredentialKey(rawValue: rawValue) else {
            let valid = CredentialKey.allCases.map(\.rawValue).joined(separator: ", ")
            throw ArgumentParser.ValidationError("Invalid credential key. Valid values: \(valid)")
        }
        return key
    }

    static func parseStoreTarget(_ rawValue: String?) throws -> CredentialStore.StoreTarget {
        guard let rawValue else { return .keychain }
        guard let target = CredentialStore.StoreTarget(rawValue: rawValue) else {
            throw ArgumentParser.ValidationError("Invalid credential store target. Valid values: keychain, file")
        }
        return target
    }

    static func parseDeleteTarget(_ rawValue: String?) throws -> CredentialDeleteTarget {
        guard let rawValue else { return .all }
        guard let target = CredentialDeleteTarget(rawValue: rawValue) else {
            throw ArgumentParser.ValidationError("Invalid credential delete target. Valid values: keychain, file, all")
        }
        return target
    }

    /// Read one secret without placing it in argv. `--from-file` wins; a
    /// piped standard input is used next; a terminal receives a no-echo
    /// prompt through `getpass(3)`. Surrounding whitespace is removed because
    /// every resolution layer applies the same rule.
    static func readSecretInput(key: CredentialKey, fromFile: String?) throws -> String {
        let raw: String
        if let fromFile {
            // The operand can be a mistakenly pasted secret rather than a
            // path, so the read failure must not echo it: the store's errors
            // embed the path verbatim. Report the failure path-free.
            do {
                raw = try CredentialStore.readSecretFile(at: fileURL(for: fromFile))
            } catch {
                throw CredentialError.storeFailed("the --from-file credential file for \(key.rawValue) could not be read or was empty; check that it exists and is a readable text file")
            }
        } else if isatty(STDIN_FILENO) != 0 {
            guard let password = getpass("\(key.rawValue): ") else {
                throw CredentialError.storeFailed("could not read the credential prompt")
            }
            raw = String(cString: password)
        } else {
            let data = FileHandle.standardInput.readDataToEndOfFile()
            guard let text = String(data: data, encoding: .utf8) else {
                throw CredentialError.storeFailed("credential input on stdin is not valid UTF-8")
            }
            raw = text
        }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else {
            throw CredentialError.storeFailed("credential input was empty; provide --from-file, piped stdin, or type it at the prompt")
        }
        return value
    }

    static func writeStderr(_ line: String) {
        FileHandle.standardError.write(Data((line + "\n").utf8))
    }

    private static func fileURL(for path: String) -> URL {
        URL(fileURLWithPath: (path as NSString).expandingTildeInPath).standardizedFileURL
    }
}

private enum CredentialDeleteTarget: String {
    case keychain
    case file
    case all
}

/// Warn after a single-store deletion when the lower- or higher-priority
/// copy will still resolve. The check itself is best-effort: deletion already
/// succeeded, so an unanswerable store is a warning rather than a failure.
/// That includes a cancelled check — the mutation is complete at this point,
/// so there is no remaining work cancellation could honestly interrupt, and
/// the accurate report is the warning plus a success exit.
private func warnIfResolvingCopyRemains(
    _ key: CredentialKey,
    remainingTarget: CredentialStore.StoreTarget
) async {
    do {
        if try await CredentialStore.exists(key, target: remainingTarget) {
            CredentialCLI.writeStderr("warning: \(key.rawValue) still exists in the \(remainingTarget.rawValue) store and will continue to resolve")
        }
    } catch {
        CredentialCLI.writeStderr("warning: could not check the remaining \(remainingTarget.rawValue) copy of \(key.rawValue): \(conciseCredentialDiagnostic(error))")
    }
}

private func performCredentialOperation(_ operation: () async throws -> Void) async throws {
    do {
        try await operation()
    } catch let error as ArgumentParser.ValidationError {
        throw error
    } catch let error as ExitCode {
        throw error
    } catch is CancellationError {
        CredentialCLI.writeStderr("error: credential operation cancelled")
        throw ExitCode(1)
    } catch {
        CredentialCLI.writeStderr("error: \(conciseCredentialDiagnostic(error))")
        throw ExitCode(1)
    }
}

private func conciseCredentialDiagnostic(_ error: Error) -> String {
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
