# Handoff — renderer text and class serialization fidelity

Target repository: `21-DOT-DEV/slipstream`. Pinned evidence revision:
`752bf91d83ad8113beb52c5a387d3da17329e7ee`.

## Minimal reproduction

1. Render adjacent inline pieces such as text, link, and punctuation as
   separate child views of a `Div` or generic container. Current output
   serializes each child on its own line, and browsers treat those line
   breaks as whitespace, producing visible stray spaces before punctuation.
   (Inside `Paragraph`, `Text`, `H1`, `ListItem`, and `Span` the same
   children render on one line, so the defect reproduces only where inline
   elements are direct children of a `Div`.)
2. Render indented or double-spaced text two levels below `<pre>`. Current
   output collapses whitespace, so visible text differs from the intended
   sample.
3. Render a class such as `[&::-webkit-details-marker]:hidden`. Current
   SwiftSoup serialization writes `&` as `&amp;` in the class attribute;
   Tailwind scans the raw HTML text and emits no rule for the intended class.

Evidence locations: `Rendering/Render.swift`, `Rendering/RenderSitemap.swift`,
and SwiftSoup serialization used by both.

## Desired HTML contract

- Author-authored inline boundaries do not create unintended rendered spaces.
- Text below `<pre>` preserves indentation, repeated spaces, tabs, and line
  breaks exactly as authored.
- Class attribute serialization round-trips class tokens in a form Tailwind
  can scan while remaining valid HTML. The exact implementation may be a
  renderer change, serialization configuration, or documented escape policy.

## Upstream test oracle

Golden rendering fixtures cover inline punctuation, nested `<pre>` text with
leading spaces/double spaces/tabs, and class tokens containing `&`. Tests
compare browser-relevant text content and exact serialized attributes, not only
Swift types.

## Downstream effects

- Websites spec 010 no longer needs sentence assembly solely to avoid stray
  spaces, though its underline behavior remains.
- Websites spec 011 can remove the ADR 0002 `RawHTML` exception for code
  samples if structured rendering becomes sufficient.
- One downstream class of dead-CSS findings may disappear; selectors such
  as the details-marker class become testable as ordinary classes.

## Explicitly not changing

- No visual redesign, whitespace normalization in ordinary block text beyond
  the specified fixtures, or HTML minification.
- No bundled semantic-attribute, style-collection, numeric-locale, or `sm:`
  change. This is byte-sensitive and should land alone.

## Ordering

Release independently before downstream byte-equivalence baselines are
refreshed. Every websites output comparison made before this change needs a
new baseline afterward.
