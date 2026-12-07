# Research — 014 · Color tokens and contrast remediation

Evidence and the approved color direction for [the plan](./plan.md);
requirements in [spec.md](./spec.md).

## Evidence

The exploratory proof measured these recurring failures at commit `50aaba5`:
`slate-400` on white 2.56:1, `orange-500` on `gray-50` 2.68:1, white on
`orange-500` 2.80:1, `orange-500` on white 2.80:1, `orange-600` on
`gray-50` about 3.40:1, `gray-500` on `#1c1e28` 3.43:1, `orange-600` on
white about 3.55:1, and `#a167e6` on `#1c1e28` 4.42:1. A ninth case,
gradient eyebrow text on white, measured 1.92:1 at its worst stop but axe
marked it for review rather than counting it as a failure. Dark mode is only
half-enabled through isolated `CardGrid` classes, producing a measured
1.43:1 case.

The proof's proposed table contained 40 Surface × ForegroundRole × scheme
pairs; all measured at least 4.52:1 in Chromium, and Swift/browser values
agreed to two decimals. Those measurements are evidence, not approval of the
visual brand change.

## Approved direction

The owner approved separating identity from interaction. Bitcoin orange
remains the recognizable identity accent, while a readable blue becomes the
single semantic color for inline links, focus, active states, and primary
actions. Bright orange is appropriate for icons, illustrations, controlled
highlights, and large filled areas with dark text; it is not used as
normal-sized text on a light surface or as a fill behind white text.

Supporting measurements: white on the widely recognized Bitcoin orange
`#F7931A` measures about 2.30:1, while black on that orange measures about
9.14:1. White on the current `orange-500` measures about 2.80:1, while black
measures about 7.49:1. Darker oranges can pass on light surfaces but drift
visually toward rust and still need different dark-scheme values, so one
orange shade cannot serve every interaction role in both schemes.

Gradient text at normal text sizes is replaced with a conformant solid role
because a text gradient is only as strong as its weakest visible color. Large
meaningful text may use a gradient only when every evaluated color along the
rendered text, including interpolated colors between stops, passes the
applicable threshold. Decorative gradients may remain where they do not
convey ordinary text.

## Ratified implementation-starting matrix

Owner review ratified these standard Tailwind values as the implementation-
starting candidate matrix. They are starting values, not final approval:
implementation must still prove the complete generated-output/browser pair
matrix in both schemes and pass maintainer visual review. This matches
industry design-token practice — semantic roles mapped to per-scheme
primitives, with interaction colors lightening in dark mode — as seen in
GitHub Primer, IBM Carbon, and government design systems.

| Role | Light | Dark | Measured evidence |
|---|---|---|---|
| Interactive foreground/link | `blue-600` `#2563eb` | `blue-400` `#60a5fa` | 4.87:1 measured on `orange-50` (white: 5.17:1); 5.77:1 measured on `gray-800` dark |
| Interactive hover/active | `blue-700` `#1d4ed8` | `blue-300` `#93c5fd` | 6.31:1 measured on `orange-50` light; 8.14:1 measured on `gray-800` dark |
| Primary action fill | `blue-600` + white text | `blue-400` + `gray-900` text | 5.17:1 light; 6.98:1 dark |
| Primary action hover fill | `blue-700` + white text | `blue-300` + `gray-900` text | 6.70:1 light; 9.84:1 dark |
| Focus ring | `blue-600` | `blue-400` | exceeds the 3:1 non-text threshold on intended surfaces per scheme |
| Bitcoin identity accent | `orange-500` `#f97316` | `orange-500` `#f97316` | icons, illustration, decoration, controlled fills only |
| Text on orange identity fill | `gray-900` | `gray-900` on the same fill | 6.33:1 on `orange-500` |

Binding constraints:

- `orange-500` is never ordinary or large meaningful text on light
  surfaces: at 2.80:1 on white it fails even the 3:1 large-text threshold.
- White text never sits directly on `orange-500` (2.80:1).
- Exact Bitcoin orange `#F7931A` is deliberately not the starting value:
  it is a culturally recognized color rather than a controlled brand
  requirement, `orange-500` is close enough for identity use, and staying
  inside the standard palette avoids custom color-generation and audit
  machinery. Because tokens are semantic, a later visual-review rejection
  of `orange-500` can substitute a custom primitive without touching
  component roles.

The measured minima above are attributed to specific surfaces rather than
an undefined enumeration. The implementation's pair table must verify every
permitted Surface × ForegroundRole pair before use: `blue-600` measures
4.75:1 on `blue-50` and 4.70:1 on `gray-100` — both above the 4.5:1 normal-
text threshold, so the interactive role may be enumerated on those surfaces
without a darker substitution. What the table must forbid are the
combinations that cannot pass: the interactive role on brand or action
fills. Any additional surface is proven in the pair table rather than
assumed covered.

Non-brand repairs still proceed independently: `slate-400`, code comments,
and code function colours must not remain failing merely because they are
outside the brand decision.

## Alternatives considered

- **Fix failures one by one without tokens.** Lower immediate design cost,
  but preserves 162 literals and gives no systematic dark-mode foundation.
- **CSS variables or JSON tokens.** Rejected for this increment because the
  proof's advantage is exhaustive compile-time enumeration of Swift values;
  variables move the pairing decision to runtime and require browser-only
  verification.
- **Immediate global dark mode.** Rejected. Roadmap phase 6 owns dark mode;
  this feature only prepares conformant values and removes half-enabled
  classes.
