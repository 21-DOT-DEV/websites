//
//  VitalsCredentialsCommandTests.swift
//  UtilIntegrationTests
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Testing

/// Offline credential-command coverage. Mutating tests select `--target
/// file` and point `XDG_CONFIG_HOME` at a test-owned directory, so the real
/// file store and real Keychain are never written. Keychain reads that the
/// shadow/residue warnings perform are read-only.
@Suite("Vitals Credentials CLI Tests")
struct VitalsCredentialsCommandTests {

    @Test("credentials help exposes store, show, and delete")
    func helpOutput() async throws {
        let result = try await runCredentials(arguments: ["--help"])
        #expect(result.exitCode == 0)
        #expect(result.stdout.contains("store"))
        #expect(result.stdout.contains("show"))
        #expect(result.stdout.contains("delete"))
    }

    @Test("invalid credential keys and targets exit 64")
    func validationMatrix() async throws {
        let cases: [(arguments: [String], expected: String)] = [
            (["store", "bad-key"], "Invalid credential key"),
            (["show", "bad-key"], "Invalid credential key"),
            (["delete", "bad-key"], "Invalid credential key"),
            (["store", "google-api-key", "--target", "nowhere"], "Invalid credential store target"),
            (["delete", "google-api-key", "--target", "nowhere"], "Invalid credential delete target"),
        ]
        for testCase in cases {
            let result = try await runCredentials(arguments: testCase.arguments)
            #expect(result.exitCode == 64)
            #expect(result.stdout.isEmpty)
            #expect(result.stderr.contains(testCase.expected))
        }
    }

    @Test("a secret supplied as an extra argument is rejected and never stored")
    func secretAsArgumentRejected() async throws {
        try await withCredentialFixture { _, config in
            let canary = "argv-secret-canary-009"
            let result = try await runCredentials(
                arguments: ["store", "google-api-key", canary, "--target", "file"],
                environmentUpdates: credentialEnvironment(config: config)
            )
            #expect(result.exitCode == 64)
            #expect(result.stderr.contains("Unrecognized option or extra argument"))
            #expect(!result.stdout.contains(canary))
            #expect(!result.stderr.contains(canary))
            #expect(!FileManager.default.fileExists(atPath: storeURL(config: config).path))

            let keyPosition = try await runCredentials(
                arguments: ["store", canary, "--target", "file"],
                environmentUpdates: credentialEnvironment(config: config)
            )
            #expect(keyPosition.exitCode == 64)
            #expect(keyPosition.stderr.contains("Invalid credential key"))
            #expect(!keyPosition.stdout.contains(canary))
            #expect(!keyPosition.stderr.contains(canary))
            #expect(!FileManager.default.fileExists(atPath: storeURL(config: config).path))

            let dashedCanary = "--argv-secret-canary-009"
            let dashed = try await runCredentials(
                arguments: ["store", "google-api-key", dashedCanary, "--target", "file"],
                environmentUpdates: credentialEnvironment(config: config)
            )
            #expect(dashed.exitCode == 64)
            #expect(dashed.stderr.contains("Unrecognized option or extra argument"))
            #expect(!dashed.stdout.contains(dashedCanary))
            #expect(!dashed.stderr.contains(dashedCanary))
            #expect(!FileManager.default.fileExists(atPath: storeURL(config: config).path))
        }
    }

    @Test("piped stdin stores to the isolated file store without printing the secret")
    func pipedStdinStoresSecret() async throws {
        try await withCredentialFixture { _, config in
            let canary = "stdin-secret-canary-009"
            let store = try await runCredentials(
                arguments: ["store", "google-api-key", "--target", "file"],
                environmentUpdates: credentialEnvironment(config: config),
                input: "  \(canary)\n"
            )
            #expect(store.exitCode == 0, "stderr: \(store.stderr)")
            #expect(store.stdout.contains("stored google-api-key in file store"))
            #expect(!store.stdout.contains(canary))
            #expect(!store.stderr.contains(canary))

            let storedText = try String(contentsOf: storeURL(config: config), encoding: .utf8)
            #expect(storedText.contains(canary))

            let show = try await runCredentials(
                arguments: ["show", "google-api-key"],
                environmentUpdates: credentialEnvironment(config: config)
            )
            #expect(show.exitCode == 0, "stderr: \(show.stderr)")
            #expect(show.stdout.contains("google-api-key:"))
            #expect(show.stdout.contains("file=set"))
            #expect(!show.stdout.contains(canary))
            #expect(!show.stderr.contains(canary))
        }
    }

    @Test("--from-file stores trimmed file contents without printing them")
    func fromFileStoresSecret() async throws {
        try await withCredentialFixture { root, config in
            let canary = "file-secret-canary-009"
            let secretFile = root.appendingPathComponent("secret.txt")
            try Data("\n\(canary)\n".utf8).write(to: secretFile)
            let result = try await runCredentials(
                arguments: [
                    "store", "cloudflare-api-token", "--target", "file",
                    "--from-file", secretFile.path,
                ],
                environmentUpdates: credentialEnvironment(config: config)
            )
            #expect(result.exitCode == 0, "stderr: \(result.stderr)")
            #expect(result.stdout.contains("stored cloudflare-api-token in file store"))
            #expect(!result.stdout.contains(canary))
            #expect(!result.stderr.contains(canary))
            let storedText = try String(contentsOf: storeURL(config: config), encoding: .utf8)
            #expect(storedText.contains(canary))
        }
    }

    @Test("empty stdin is refused and does not create a store file")
    func emptyStdinRefused() async throws {
        try await withCredentialFixture { _, config in
            let result = try await runCredentials(
                arguments: ["store", "cloudflare-zone-id", "--target", "file"],
                environmentUpdates: credentialEnvironment(config: config),
                input: " \n"
            )
            #expect(result.exitCode == 1)
            #expect(result.stdout.isEmpty)
            #expect(result.stderr.contains("credential input was empty"))
            #expect(!FileManager.default.fileExists(atPath: storeURL(config: config).path))
        }
    }

    @Test("deleting only the file target removes that copy and prints no secret")
    func deleteFileTarget() async throws {
        try await withCredentialFixture { _, config in
            let canary = "delete-secret-canary-009"
            let store = try await runCredentials(
                arguments: ["store", "cloudflare-zone-id", "--target", "file"],
                environmentUpdates: credentialEnvironment(config: config),
                input: canary
            )
            #expect(store.exitCode == 0, "stderr: \(store.stderr)")
            let delete = try await runCredentials(
                arguments: ["delete", "cloudflare-zone-id", "--target", "file"],
                environmentUpdates: credentialEnvironment(config: config)
            )
            #expect(delete.exitCode == 0, "stderr: \(delete.stderr)")
            #expect(delete.stdout.contains("deleted cloudflare-zone-id from file store"))
            #expect(!delete.stdout.contains(canary))
            #expect(!delete.stderr.contains(canary))

            let show = try await runCredentials(
                arguments: ["show", "cloudflare-zone-id"],
                environmentUpdates: credentialEnvironment(config: config)
            )
            #expect(show.exitCode == 0, "stderr: \(show.stderr)")
            #expect(show.stdout.contains("file=not-set"))
            #expect(!show.stdout.contains(canary))
        }
    }

    @Test("a secret supplied as an extra argument to show or delete is rejected without echo")
    func secretAsArgumentRejectedOnShowAndDelete() async throws {
        try await withCredentialFixture { _, config in
            let canary = "argv-secret-canary-009"
            for arguments in [
                ["show", "google-api-key", canary],
                ["delete", "google-api-key", canary],
                ["show", "google-api-key", "--argv-secret-canary-009"],
            ] {
                let result = try await runCredentials(
                    arguments: arguments,
                    environmentUpdates: credentialEnvironment(config: config)
                )
                #expect(result.exitCode == 64, "\(arguments): \(result.stderr)")
                #expect(result.stderr.contains("Unrecognized option or extra argument"))
                #expect(!result.stderr.contains(canary))
                #expect(!result.stdout.contains(canary))
            }
        }
    }

    @Test("a secret mistakenly passed as the --from-file value is never echoed")
    func fromFileSecretOperandNotEchoed() async throws {
        try await withCredentialFixture { _, config in
            let canary = "path-secret-canary-009"
            let result = try await runCredentials(
                arguments: ["store", "google-api-key", "--target", "file", "--from-file", canary],
                environmentUpdates: credentialEnvironment(config: config)
            )
            #expect(result.exitCode == 1)
            #expect(result.stdout.isEmpty)
            #expect(result.stderr.contains("could not be read or was empty"))
            #expect(!result.stderr.contains(canary))
            #expect(!result.stdout.contains(canary))
        }
    }

    @Test("an unreadable file store reports file=unavailable instead of aborting the show")
    func showDegradesWhenFileStoreCannotAnswer() async throws {
        try await withCredentialFixture { _, config in
            let utilDirectory = config.appendingPathComponent("util", isDirectory: true)
            try FileManager.default.createDirectory(at: utilDirectory, withIntermediateDirectories: true)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: utilDirectory.path)
            let store = storeURL(config: config)
            try Data("{}".utf8).write(to: store)
            try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: store.path)
            let result = try await runCredentials(
                arguments: ["show", "google-api-key"],
                environmentUpdates: credentialEnvironment(config: config)
            )
            #expect(result.exitCode == 0, "stderr: \(result.stderr)")
            #expect(result.stdout.contains("file=unavailable"))
            // A store that cannot answer may hide a resolving copy, so the
            // report must never claim `none` here. (The positive `unknown`
            // shape is not pinned: the keychain half answers through the real
            // macOS Keychain, which this harness cannot control.)
            #expect(!result.stdout.contains("persistent-source=none"))
        }
    }

    @Test("showing every key lists all three credential names and no values")
    func showAllKeys() async throws {
        try await withCredentialFixture { _, config in
            let result = try await runCredentials(
                arguments: ["show"],
                environmentUpdates: credentialEnvironment(config: config)
            )
            #expect(result.exitCode == 0, "stderr: \(result.stderr)")
            #expect(result.stdout.contains("cloudflare-api-token:"))
            #expect(result.stdout.contains("google-api-key:"))
            #expect(result.stdout.contains("cloudflare-zone-id:"))
            #expect(!result.stdout.contains("password"))
        }
    }
}

private func runCredentials(
    arguments: [String],
    environmentUpdates: [String: String?] = [:],
    input: String = ""
) async throws -> TestHarness.CommandResult {
    try await TestHarness().run(
        arguments: ["vitals", "credentials"] + arguments,
        environmentUpdates: environmentUpdates,
        input: input
    )
}

private func withCredentialFixture(
    _ body: (URL, URL) async throws -> Void
) async throws {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("vitals-credentials-\(UUID().uuidString)", isDirectory: true)
    let config = root.appendingPathComponent("config", isDirectory: true)
    try FileManager.default.createDirectory(at: config, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    try await body(root, config)
}

private func credentialEnvironment(config: URL) -> [String: String?] {
    [
        "XDG_CONFIG_HOME": config.path,
        "CLOUDFLARE_API_TOKEN": nil,
        "CLOUDFLARE_ZONE_ID": nil,
        "GOOGLE_API_KEY": nil,
    ]
}

private func storeURL(config: URL) -> URL {
    config.appendingPathComponent("util/credentials.json")
}
