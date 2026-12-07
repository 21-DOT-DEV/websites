# Slipstream upstream handoffs

These briefs belong in the Slipstream repository, not in the websites feature
spec index. They are split into independently reviewable behavioral changes.
Each cites the pinned revision `752bf91d83ad8113beb52c5a387d3da17329e7ee`;
verify line numbers again before implementation because branches move.

| Brief | Boundary | Ordering |
|---|---|---|
| [semantic-html-contract.md](semantic-html-contract.md) | Correct semantic attributes for links, buttons, and ARIA | Independent; shrinks websites specs 010/011 |
| [renderer-text-fidelity.md](renderer-text-fidelity.md) | Preserve authored inline/pre whitespace and serialise class names usefully | Independent, byte-sensitive; land alone |
| [locale-stable-numeric-output.md](locale-stable-numeric-output.md) | Numeric HTML/CSS values independent of build locale | Independent; completes websites spec 013 |
| [style-collection-propagation.md](style-collection-propagation.md) | Component CSS survives Link, Button, and environment hosts | Independent architectural fix; valuable before nav/color migrations |
| [responsive-small-breakpoint.md](responsive-small-breakpoint.md) | `startingAt(.small)` emits `sm:` | Land only after websites spec 015 gutter migration; its websites adoption must be single-cause — byte-sensitive upstream changes (including renderer-text-fidelity) are adopted first in their own isolated updates or land upstream afterward |

Deferred here: custom `Color` values and a render-before-write hook. They are
optional conveniences, not requirements of the accepted website specs. SVG
icon-role API design is also deferred because changing the default semantics
of every Slipstream SVG is a fork-level product decision, not a bug fix.
