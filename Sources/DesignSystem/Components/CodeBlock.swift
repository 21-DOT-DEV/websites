//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation
import Slipstream

/// A self-contained code panel with a progressive-enhancement copy control.
///
/// The panel always renders the complete, readable sample in static HTML. The
/// copy control (status text + button) is emitted inside a `hidden` wrapper:
/// it stays invisible and unfocusable until `assets/copy.js` confirms that
/// JavaScript, the Clipboard API, and a non-empty source are all present, then
/// removes the attribute. With JavaScript disabled no dead control and no
/// blank strip appears (spec 011, FR-001, FR-002).
///
/// Two appearances cover every code panel on the site:
///
/// - `.sample` — the dark syntax-highlighted panel used by hero/tabbed code.
///   Long lines scroll horizontally inside the panel; the `<pre>` is a named,
///   keyboard-focusable scroll region (FR-004).
/// - `.command` — the light install-command panel. Commands wrap via CSS
///   (`white-space: pre-wrap` + `overflow-wrap: anywhere`) instead of
///   scrolling, so no scroll-region semantics are emitted (FR-006).
///
/// Copying reads the `<code>` element's `textContent` at click time, so the
/// clipboard payload is byte-identical to the visible sample by construction
/// (the "copy payload" defined in spec 011).
public struct CodeBlock: View {

    /// The visual/behavioral role of the panel. Closed set — each case owns
    /// every panel-dependent color and the scroll-vs-wrap behavior.
    public enum Appearance: Sendable {
        /// Dark panel for syntax-highlighted code samples; horizontal scroll.
        case sample
        /// Light panel for single-line install commands; CSS wrapping.
        case command
    }

    /// `data-*` attribute marking the panel root. The copy script uses it to
    /// find each panel's `<code>` structurally (no id references).
    public static let panelAttribute = "data-code-block"

    /// `data-*` attribute marking the copy button. The route-sweep test uses
    /// it to detect pages that render copy controls (FR-008).
    public static let copyButtonAttribute = "data-copy-button"

    private let appearance: Appearance
    private let label: String
    private let content: PanelContent

    private enum PanelContent: Sendable {
        /// Syntax-highlighted lines rendered through `RawHTML` (see
        /// `CodeSampleHTML` for why structured spans cannot be used).
        case highlighted([CodeLine])
        /// A single plain-text command rendered through structured `Code`.
        case plain(String)
    }

    /// Creates a syntax-highlighted code sample panel.
    /// - Parameters:
    ///   - lines: The code lines to display, with optional per-line and
    ///     whole-word inline highlights.
    ///   - label: Accessible name of the sample, e.g. `"ECDSA code sample"`.
    ///     Used for the scroll region's `aria-label` and the copy button's
    ///     accessible name (`"Copy \(label)"`).
    public init(lines: [CodeLine], label: String) {
        self.appearance = .sample
        self.label = label
        self.content = .highlighted(lines)
    }

    /// Creates an install-command panel.
    /// - Parameters:
    ///   - command: The single-line command text. Copied verbatim.
    ///   - label: Accessible name of the command, e.g.
    ///     `"Swift Package Manager install command"`.
    public init(command: String, label: String) {
        self.appearance = .command
        self.label = label
        self.content = .plain(command)
    }

    public var body: some View {
        Div {
            copyStrip
            codeBody
        }
        .modifier(ClassModifier(add: panelClasses))
        .modifier(AttributeModifier(Self.panelAttribute, value: ""))
    }

    // MARK: - Panel chrome

    /// Class string owned by the appearance: panel colors, typography, shape.
    private var panelClasses: String {
        switch appearance {
        case .sample:
            // Matches the previous hero/tabbed dark panel (bg-[#1c1e28],
            // text-xs mono, rounded-2xl, shadow-3xl, p-4).
            return "bg-[#1c1e28] font-mono text-xs rounded-2xl shadow-3xl p-4"
        case .command:
            // Matches the previous install light box (bg-gray-50, border,
            // rounded-lg, p-4, text-sm mono, gray-900 text).
            return "bg-gray-50 border border-gray-200 rounded-lg font-mono text-sm text-gray-900 p-4"
        }
    }

    /// The hidden-until-enhanced strip: status text on the left, Copy button
    /// on the right so the button does not move when the status text appears.
    ///
    /// The `hidden` attribute sits only on elements with no display utility —
    /// the outer wrapper has no classes at all, and the button carries only
    /// non-display classes. Tailwind's `[hidden]` rule is not `!important`,
    /// so a display utility on the same element would win and leak the
    /// control with JavaScript disabled (FR-001); layout classes therefore
    /// live on the inner flex row.
    private var copyStrip: some View {
        Div {
            Div {
                statusRegion
                copyButton
            }
            .display(.flex)
            .alignItems(.center)
            .justifyContent(.between)
            .modifier(ClassModifier(add: "gap-3 pb-3"))
        }
        .hidden(.hidden)
    }

    /// Empty live region announcing copy success/failure. It lives outside the
    /// button because a button's children are presentational to assistive
    /// technology (WCAG 4.1.3, spec 011 FR-002).
    private var statusRegion: some View {
        Span("")
            .role("status")
            .modifier(ClassModifier(add: statusClasses))
    }

    private var statusClasses: String {
        switch appearance {
        case .sample:
            return "flex-1 min-w-0 text-xs text-gray-400"
        case .command:
            return "flex-1 min-w-0 text-xs text-gray-500"
        }
    }

    /// `<button type="button">` — Slipstream's `Button` cannot emit
    /// `type="button"` (only submit/reset, and its action initializer writes
    /// inline `onclick`, which the production CSP blocks), so this uses a
    /// minimal `W3CElement` with the attribute applied by modifier.
    ///
    /// The accessible name is "Copy \(label)": the visible "Copy" text comes
    /// first (voice-control and label-in-name), followed by a non-breaking
    /// space and the visually hidden sample name.
    private var copyButton: some View {
        NativeButton {
            DOMString("Copy\u{00A0}")
            CopyIcon()
                .decorative()
                // Preflight makes every SVG display:block, which would drop
                // the icon onto its own line; inline-block keeps it beside
                // "Copy" (safe here — this element carries no `hidden`).
                .display(.inlineBlock)
            Span(label)
                .visuallyHidden()
        }
        .modifier(AttributeModifier("type", value: "button"))
        .hidden(.hidden)
        .modifier(AttributeModifier(Self.copyButtonAttribute, value: ""))
        .modifier(ClassModifier(add: buttonClasses))
    }

    private var buttonClasses: String {
        switch appearance {
        case .sample:
            return "px-2 py-1 text-xs text-gray-400 hover:text-gray-100 transition-colors"
        case .command:
            return "px-2 py-1 text-xs text-gray-600 hover:text-gray-900 transition-colors"
        }
    }

    // MARK: - Code body

    @ViewBuilder
    private var codeBody: some View {
        switch content {
        case .highlighted(let lines):
            Preformatted {
                Code {
                    // RawHTML justified (ADR 0002): syntax highlighting needs a
                    // data-driven number of <span> segments per line, and the
                    // pinned Slipstream serializer collapses whitespace inside
                    // inline elements — verified empirically — so structured
                    // spans cannot preserve indentation, repeated spaces, tabs,
                    // or blank lines. The payload is generated by
                    // `CodeSampleHTML`, which escapes every text segment; see
                    // Development/Handoffs/slipstream/renderer-text-fidelity.md.
                    RawHTML(CodeSampleHTML.render(lines: lines))
                }
            }
            .modifier(ClassModifier(add: "m-0 overflow-x-auto"))
            .tabIndex(0)
            .role("region")
            .ariaLabel(label)
            .modifier(ClassModifier(add: "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-white rounded-sm"))
        case .plain(let command):
            Preformatted {
                Code(command)
            }
            .modifier(ClassModifier(add: "m-0 whitespace-pre-wrap [overflow-wrap:anywhere]"))
        }
    }
}

/// A minimal `<button>` element. Slipstream's `Button` has no `type="button"`
/// case and its action initializer emits inline `onclick`; this typed element
/// lets standard modifiers (`hidden`, `data`, `class`, ARIA helpers) apply
/// normally.
private struct NativeButton<Content: View>: W3CElement {
    let tagName = "button"

    @ViewBuilder let content: @Sendable () -> Content

    init(@ViewBuilder content: @escaping @Sendable () -> Content) {
        self.content = content
    }
}

/// Generates the inner HTML of a `.sample` `<code>` element: escaped text
/// segments wrapped in style spans, lines joined by real `\n` characters.
///
/// Highlight matching is whole-word: boundary checks apply only where a
/// `CodeHighlight`'s own edge is an identifier character (Unicode letters,
/// numbers, and `_`), so a keyword spelling inside a longer identifier is
/// never split while a punctuation-edged needle (`.utf8`, `"str"`) may sit
/// against word characters (FR-007).
/// Placement is greedy left to right: each step claims the pending highlight
/// whose next whole-word occurrence is earliest, so a word first seen inside
/// an already-claimed span (e.g. a string literal) cannot fix a highlight's
/// position ahead of its real match. Emitted text always comes from the
/// matched slice of the line, so concatenating all segments reconstructs the
/// authored lines byte-for-byte; unmatched or overlapping highlights degrade
/// to the base style.
enum CodeSampleHTML {

    /// Renders `lines` to the HTML placed inside `<code>`.
    static func render(lines: [CodeLine]) -> String {
        lines.map { renderLine($0) }.joined(separator: "\n")
    }

    private static func renderLine(_ line: CodeLine) -> String {
        guard !line.text.isEmpty else { return "" }

        var html = ""
        var cursor = line.text.startIndex
        var pending = line.highlights

        while let (index, range) = earliestMatch(in: pending, text: line.text, from: cursor) {
            if cursor < range.lowerBound {
                html += "<span class=\"\(line.style.cssClass)\">\(escape(String(line.text[cursor..<range.lowerBound])))</span>"
            }
            // Emit the matched slice, not `highlight.text`: `range(of:)`
            // matches canonically equivalent text, so the needle's encoding
            // can differ from the source's (e.g. composed vs. decomposed
            // accents) and the page must show what the author wrote.
            html += "<span class=\"\(pending[index].style.cssClass)\">\(escape(String(line.text[range])))</span>"
            cursor = range.upperBound
            pending.remove(at: index)
        }

        if cursor < line.text.endIndex {
            html += "<span class=\"\(line.style.cssClass)\">\(escape(String(line.text[cursor...])))</span>"
        }
        return html
    }

    /// The pending highlight whose next whole-word match is earliest; ties
    /// keep authored order. Recomputed after every claim so matches inside
    /// already-emitted spans are never considered.
    private static func earliestMatch(
        in highlights: [CodeHighlight],
        text: String,
        from cursor: String.Index
    ) -> (index: Int, range: Range<String.Index>)? {
        var best: (index: Int, range: Range<String.Index>)?
        for (index, highlight) in highlights.enumerated() {
            guard let range = wholeWordRange(of: highlight.text, in: text, from: cursor) else { continue }
            if best == nil || range.lowerBound < best!.range.lowerBound {
                best = (index, range)
            }
        }
        return best
    }

    /// The first whole-word occurrence of `needle` in `text` at or after
    /// `from`, or `nil`. A boundary is checked only on sides where the
    /// needle's own edge is an identifier character: `let` never matches
    /// inside `wallet`, while a punctuation-edged needle is already
    /// delimited and may sit against word characters (`array.utf8` still
    /// highlights `.utf8`).
    private static func wholeWordRange(of needle: String, in text: String, from start: String.Index) -> Range<String.Index>? {
        guard let first = needle.first, let last = needle.last else { return nil }
        let leftEdgeIsWord = isIdentifierCharacter(first)
        let rightEdgeIsWord = isIdentifierCharacter(last)
        var searchStart = start
        while searchStart < text.endIndex {
            guard let candidate = text.range(of: needle, range: searchStart..<text.endIndex) else { return nil }
            let leftOK = !leftEdgeIsWord || isBoundary(in: text, before: candidate.lowerBound)
            let rightOK = !rightEdgeIsWord || isBoundary(in: text, after: candidate.upperBound)
            if leftOK && rightOK {
                return candidate
            }
            searchStart = text.index(after: candidate.lowerBound)
        }
        return nil
    }

    private static func isBoundary(in text: String, before index: String.Index) -> Bool {
        guard index > text.startIndex else { return true }
        return !isIdentifierCharacter(text[text.index(before: index)])
    }

    private static func isBoundary(in text: String, after index: String.Index) -> Bool {
        guard index < text.endIndex else { return true }
        return !isIdentifierCharacter(text[index])
    }

    private static func isIdentifierCharacter(_ char: Character) -> Bool {
        char.isLetter || char.isNumber || char == "_"
    }

    /// Escapes text for safe emission inside the generated markup — the same
    /// set the previous highlighter used.
    private static func escape(_ string: String) -> String {
        string
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
