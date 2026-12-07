# Handoff — locale-stable numeric output

Target repository: `21-DOT-DEV/slipstream`. Pinned evidence revision:
`752bf91d83ad8113beb52c5a387d3da17329e7ee`.

## Minimal reproduction

Build/render on a machine using a locale with non-ASCII digits, for example
Arabic. In the websites proof, every page changed and the viewport emitted a
non-ASCII digit in `initial-scale`.

Pinned reads:

- `W3C/Elements/DocumentMetadata/Viewport.swift` constructs a
  `NumberFormatter` without an explicit locale.
- `TailwindCSS/Size.swift` uses the same pattern.

## Desired HTML/CSS contract

Numeric values serialized into HTML attributes or Tailwind values use a
stable, documented formatting locale/precision and ASCII digits on every
machine. User-visible localized numbers, if ever needed, are a separate API.

## Upstream test oracle

Set or simulate Arabic and German locales plus at least two time zones in
unit/integration tests. Assert byte-identical viewport and size serialization,
with `initial-scale=1` using ASCII digits. Include fractional values to pin
decimal separators.

## Downstream effects

Completes the deterministic-output guarantee in websites spec 013. Until this
lands, the websites spec must document an Arabic-locale exclusion.

## Explicitly not changing

- No date formatting; websites owns day-precision calendar dates.
- No localization framework or visitor-locale negotiation.
- No precision change beyond making the existing intended format stable.

## Ordering

Independent. It is small and should not wait for other upstream work, but it
is byte-sensitive enough to mention in release notes.
