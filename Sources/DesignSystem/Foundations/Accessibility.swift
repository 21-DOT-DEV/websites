//
//  Accessibility.swift
//  21-DOT-DEV/Accessibility.swift
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Slipstream

/// Interim accessibility helpers built on `AttributeModifier`.
///
/// Slipstream at the pinned revision has no typed ARIA APIs; these
/// extensions are the single place call sites should reach for until the
/// upstream semantic-html contract lands. `accessibilityLabel(_:)` is not a
/// substitute: it emits `alt`, which is only valid on image-like elements.
extension View {
    /// Sets the element's accessible name via `aria-label`.
    /// - Parameter label: The accessible name announced by assistive technology.
    public func ariaLabel(_ label: String) -> some View {
        modifier(AttributeModifier("aria-label", value: label))
    }

    /// Associates the element with the element carrying the given id via
    /// `aria-labelledby`.
    /// - Parameter id: The id of the element providing the accessible name.
    public func ariaLabelledby(_ id: String) -> some View {
        modifier(AttributeModifier("aria-labelledby", value: id))
    }

    /// Removes the element and its descendants from the accessibility tree
    /// via `aria-hidden="true"`.
    public func ariaHidden() -> some View {
        modifier(AttributeModifier("aria-hidden", value: "true"))
    }

    /// Marks decorative content — typically an icon SVG — as hidden from
    /// assistive technology and unfocusable (spec 010 FR-005). Use only when
    /// the surrounding element already carries the accessible name.
    public func decorative() -> some View {
        ariaHidden()
            .modifier(AttributeModifier("focusable", value: "false"))
    }

    /// Marks the element as the current item via `aria-current`.
    /// - Parameter value: The `aria-current` token; defaults to `"page"`.
    ///   Pass `nil` to omit the attribute — useful for conditional marking.
    public func ariaCurrent(_ value: String? = "page") -> some View {
        modifier(A11yAttributeModifier(name: "aria-current", value: value))
    }

    /// Sets a WAI-ARIA `role` on the element.
    /// - Parameter role: The role token, such as `"group"` or `"radiogroup"`.
    public func role(_ role: String) -> some View {
        modifier(AttributeModifier("role", value: role))
    }

    /// Marks the element as the current page when `isCurrent` is true:
    /// `aria-current="page"` plus a non-colour underline cue. When false the
    /// view is unchanged (spec 010 FR-003).
    /// - Parameter isCurrent: Whether this element points at the current page.
    public func currentPage(_ isCurrent: Bool) -> some View {
        modifier(CurrentPageModifier(isCurrent: isCurrent))
    }

    /// Visually hides content while keeping it in the accessibility tree and
    /// tab order (Tailwind `sr-only`).
    public func visuallyHidden() -> some View {
        modifier(ClassModifier(add: "sr-only"))
    }

    /// Adds a keyboard-only focus ring that remains visible in light and dark
    /// color schemes (`focus-visible` only, so pointer interaction does not
    /// show it).
    public func focusRing() -> some View {
        modifier(ClassModifier(add: "focus-visible:ring-2 focus-visible:ring-blue-600 focus-visible:ring-offset-2 dark:focus-visible:ring-blue-400"))
    }
}

/// Applies `aria-current="page"` and an underline cue only when the element
/// represents the current page.
private struct CurrentPageModifier<T: View>: ViewModifier {
    let isCurrent: Bool

    @ViewBuilder
    func body(content: T) -> some View {
        if isCurrent {
            content
                .ariaCurrent("page")
                .textDecoration(.underline)
        } else {
            content
        }
    }
}

/// Applies an attribute only when a value is present; `nil` leaves the view
/// unchanged. `ConditionalAttributeModifier` cannot express this because it
/// only emits empty-valued boolean attributes.
private struct A11yAttributeModifier<T: View>: ViewModifier {
    let name: String
    let value: String?

    @ViewBuilder
    func body(content: T) -> some View {
        if let value {
            content.modifier(AttributeModifier(name, value: value))
        } else {
            content
        }
    }
}
