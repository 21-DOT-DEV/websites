# Handoff — component style collection through host views

Target repository: `21-DOT-DEV/slipstream`. Pinned evidence revision:
`752bf91d83ad8113beb52c5a387d3da17329e7ee`.

## Minimal reproduction

Place a `StyleModifier`-conforming component under each host:

1. inside `Link`,
2. inside `Button`,
3. below `.environment(...)`.

The websites proof measured that contributed component CSS is lost in these
positions while surviving in `DocumentMain`, `Section`, `Details`, `Header`,
`Footer`, `Navigation`, and generic wrappers. Pinned reads show the recursive
style entry point in `Fundamentals/View+styleCollection.swift`, while the
host elements do not forward `style(environment:)` equivalently.

## Desired behavioral contract

A component's contributed CSS is collected exactly once regardless of whether
it is wrapped in a link, button, or environment injection. Ordering remains
deterministic and duplicate rules are not emitted.

## Upstream test oracle

Three host-matrix fixtures render a unique component rule through each host
and assert exact stylesheet output. Include nested hosts and duplicate
components to pin cardinality/order.

One additional coverage gap at the pinned revision: `RenderSitemap.swift`
iterates the sitemap dictionary unsorted (`for (_, view) in sitemap`), and
`StyleContext` collects in traversal order, so full-site stylesheet ordering
can vary between processes even when per-page output is stable. The oracle
therefore also needs a repeated full-sitemap fixture — the same multi-page
sitemap rendered repeatedly, asserting byte-identical stylesheets — and the
fix should traverse pages in a stable (sorted) order. Verify this against
the pinned revision before upstreaming, since byte-identity claims in
websites specs 013 and 015 rely on it.

## Downstream effects

- Websites spec 010 can pass current path through the environment rather
  than editing every page call site.
- If websites components ever carry surface context through the
  environment — one possible mechanism for spec 014's token migration, not a
  commitment of that spec — this fix keeps their component CSS intact.
- Existing sites gain missing CSS in cases that are currently broken; this is
  a bug fix, but visual diffs must be reviewed.

## Explicitly not changing

- No change to CSS content, cascade precedence, component APIs, rendering of
  class attributes, or Tailwind compilation.
- No use of environment as a substitute for explicit accessibility or
  structured-data modeling.

## Ordering

Independent, but most valuable before large navigation/color migrations. It
should be reviewed as one tightly coupled propagation contract, not split
into three divergent host behaviors.
