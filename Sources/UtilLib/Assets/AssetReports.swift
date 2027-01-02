//
//  AssetReports.swift
//  Utilities
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// A single spec-017 validation failure: a plain asset path that survived
/// rewriting, an unreadable file, or an internal consistency check that did
/// not hold. Always names the file and the offending value (FR-003).
public struct AssetViolation: Sendable, Equatable {
    /// Path of the offending file, relative to the scanned output root.
    public let file: String

    /// Where in the file the violation was found — an attribute, an inline
    /// element body, raw file content, or the filename itself.
    public let context: String

    /// The offending value or diagnostic detail.
    public let value: String

    public init(file: String, context: String, value: String) {
        self.file = file
        self.context = context
        self.value = value
    }
}

/// One asset rename: site-relative plain path to site-relative hashed path.
public struct AssetRename: Sendable, Equatable {
    /// The asset's root-relative path before fingerprinting (`/assets/copy.js`).
    public let from: String

    /// The asset's root-relative path after fingerprinting
    /// (`/assets/copy-d5698bd7.js`).
    public let to: String

    public init(from: String, to: String) {
        self.from = from
        self.to = to
    }
}

/// One HTML file that had `src`/`href` references rewritten.
public struct PageRewrite: Sendable, Equatable {
    /// Path of the rewritten file, relative to the output root.
    public let file: String

    /// Number of attribute values rewritten.
    public let replacements: Int

    public init(file: String, replacements: Int) {
        self.file = file
        self.replacements = replacements
    }
}

/// Aggregate result of an `assets fingerprint` pass.
public struct FingerprintReport: Sendable {
    /// Whether `<output>/assets/` existed — `false` is a successful no-op (FR-007).
    public let assetsDirectoryPresent: Bool

    /// Assets renamed into fingerprinted form this run.
    public let assetsRenamed: [AssetRename]

    /// Assets already in fingerprinted form and left in place.
    public let alreadyFingerprinted: Int

    /// Dotfiles exempt from hashing.
    public let exemptDotfiles: Int

    /// Files removed: stale hashed copies plus plain files whose hashed
    /// twin already existed with identical contents.
    public let removedFiles: [String]

    /// Pages whose `src`/`href` references were rewritten.
    public let rewrittenPages: [PageRewrite]

    /// Every validation failure found — any entry means nothing was written.
    public let violations: [AssetViolation]

    /// Whether the run was a `--dry-run` preview.
    public let dryRun: Bool

    /// Whether the pass may proceed to writes — `false` when violations exist.
    public var isSuccess: Bool { violations.isEmpty }

    public init(
        assetsDirectoryPresent: Bool,
        assetsRenamed: [AssetRename] = [],
        alreadyFingerprinted: Int = 0,
        exemptDotfiles: Int = 0,
        removedFiles: [String] = [],
        rewrittenPages: [PageRewrite] = [],
        violations: [AssetViolation] = [],
        dryRun: Bool = false
    ) {
        self.assetsDirectoryPresent = assetsDirectoryPresent
        self.assetsRenamed = assetsRenamed
        self.alreadyFingerprinted = alreadyFingerprinted
        self.exemptDotfiles = exemptDotfiles
        self.removedFiles = removedFiles
        self.rewrittenPages = rewrittenPages
        self.violations = violations
        self.dryRun = dryRun
    }
}

/// Aggregate result of an `assets check` pass.
public struct AssetCheckReport: Sendable {
    /// The headers file the check was armed by.
    public let headersPath: String

    /// Whether a headers rule matching an `/assets/` path sets `immutable`.
    public let armed: Bool

    /// The pattern of the first arming rule, when armed.
    public let armedBy: String?

    /// Number of header rules examined.
    public let rulesExamined: Int

    /// Number of non-dotfiles under `assets/` checked.
    public let filesChecked: Int

    /// In-scope files lacking a content-matching fingerprinted name.
    public let violations: [AssetViolation]

    /// Whether the check passed.
    public var isSuccess: Bool { violations.isEmpty }

    public init(
        headersPath: String,
        armed: Bool,
        armedBy: String?,
        rulesExamined: Int,
        filesChecked: Int,
        violations: [AssetViolation] = []
    ) {
        self.headersPath = headersPath
        self.armed = armed
        self.armedBy = armedBy
        self.rulesExamined = rulesExamined
        self.filesChecked = filesChecked
        self.violations = violations
    }
}
