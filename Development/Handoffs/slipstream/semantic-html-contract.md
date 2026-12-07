# Handoff — semantic HTML contract for interactive content

Target repository: `21-DOT-DEV/slipstream` (or its upstream if maintainers
choose). Pinned evidence revision:
`752bf91d83ad8113beb52c5a387d3da17329e7ee`.

## Minimal reproduction

Render these conceptual inputs:

```swift
Link("GitHub", destination: url, openInNewTab: true)
Button("Copy", type: nil)
Text("x").accessibilityLabel("label")
```

(These are conceptual inputs for readability; `Button` also has an action
initializer — referenced below — that writes an inline `onclick`.)

Current pinned behavior:

- `W3C/Attributes/View+accessibilityLabel.swift` writes `alt` through
  `AttributeModifier("alt", value: string)` regardless of element.
- `W3C/Elements/TextLevelSemantics/Link.swift` writes `target="_blank"`
  for `openInNewTab` but no `rel`.
- `W3C/Elements/Forms/Button.swift` has no plain non-submit `button` case in
  `ButtonType`; the action initializer writes inline `onclick`.
- There is no typed `aria-label`, `aria-current`, `aria-hidden`, or `role`.

## Desired HTML contract

- Links opening a new tab emit `target="_blank"` and `rel="noopener"`.
- Button callers can emit `<button type="button">` without an inline action.
- Typed or otherwise structured APIs exist for `aria-label`,
  `aria-labelledby`, `aria-hidden`, `aria-current`, and `role`, with values
  escaped correctly.
- `accessibilityLabel` either remains image-only with documentation that it
  emits `alt`, or is superseded by clearly named ARIA APIs. It must not be
  the recommended way to name links/buttons.

## Upstream test oracle

Golden HTML tests assert exact attributes and escaping: no `alt` appears on
an `<a>` or `<button>` when using the new naming API; `rel="noopener"` is
present exactly once for new-tab links; `type="button"` is emitted without
`onclick`; hostile label text remains inside the attribute.

## Downstream effects

- Websites specs 010/011 can delete much of their interim accessibility
  utility layer and one hand-written button attribute.
- Generated-output audits should show fewer incorrect `alt` attributes and
  missing `rel` values without any visual difference.

## Explicitly not changing

- No visual styling, component CSS collection, whitespace serialization, or
  JavaScript behavior.
- No automatic new-tab announcement; that is a product/design decision in
  the consuming site.
- No change to legitimate `alt` behavior on images.

## Ordering

Independent and safe to review as one semantic-output contract. If only part
lands, `rel` and `type="button"` are independently useful; do not partially
rename `accessibilityLabel` semantics without a migration note.
