# Spec — 014 · Color tokens and contrast remediation

Feature 014 · Status lives in [plan.md](./plan.md) · Evidence in
[research.md](./research.md)

## Summary

Colour use becomes semantic: components name a foreground role on a surface
rather than hard-coding palette literals. Bitcoin orange is the identity
accent, while a readable blue carries ordinary links and primary interaction.
Every legal pairing is enumerated and meets WCAG AA in light and dark values.
Migration removes measured text contrast failures without accidentally
enabling unfinished dark mode.

## User journey

A visitor reading text in either system scheme receives sufficient contrast.
A maintainer adding a component chooses a named text/action role, surface,
or Bitcoin-brand identity token and cannot select an unreviewed text pairing
by convention. CI/test evidence proves the table; rendered-output scans verify
actual use.

**Independent test:** enumerate all token pairs and scan generated pages in
a browser. The audit gate in spec 012 is useful but not required.

## Prioritized scenarios

1. **P1 readable text:** all normal text reaches at least 4.5:1 and large
   text at least 3:1 in light scheme.
2. **P1 no broken half-dark mode:** removing isolated dark classes does not
   leave unreadable dark-scheme content.
3. **P2 dark-mode readiness:** every token has a conformant dark value while
   emission remains off until phase 6.
4. **P2 maintainer safety:** new components use roles/surfaces rather than
   new colour literals.

## Acceptance scenarios

1. **Given** every pairing in the permitted-pairing table, **when** light
   and dark contrast is computed, **then** each normal-text ratio is at
   least 4.5:1 — covers FR-003.
2. **Given** dark-mode emission disabled, **when** HTML renders, **then**
   no `dark:` class is emitted by the token API — covers FR-006.
3. **Given** the migrated generated site, **when** browser contrast scans
   run in light and dark, **then** no scanner-reported failure remains
   outside documented owner-approved exceptions — covers FR-005.
4. **Given** text declared for one surface but placed on another, **when**
   rendered output is checked, **then** the mismatch is detected by tests or
   documented audit coverage — covers FR-005.

## Functional requirements

- **FR-001** Define named surfaces and semantic color roles as Swift values
  with explicit RGB values. The model must cover page, subtle, inverse,
  brand, and action surfaces, or semantic equivalents. Text foreground roles
  distinguish ordinary primary/body text, muted text, and interactive
  text/action color. The Bitcoin-brand identity accent is a separate brand
  token, not a role for ordinary normal text. The model includes an explicit
  permitted-pairing table — the artifact defining which surface-plus-role
  combinations are legal at all — committed alongside the tokens.
- **FR-002** Bitcoin orange is reserved for identity moments such as icons,
  illustrations, badges, controlled highlights, decorative accents, and large
  filled areas that use dark text. A single readable blue is the semantic
  color for inline links, focus, active states, and primary actions. Bright
  orange is not used as the foreground of normal-sized text on light surfaces
  or as a fill behind white text. Gradient text at normal text sizes is
  replaced with a conformant solid role. Large meaningful text may use a
  gradient only when every evaluated color along the rendered text, including
  interpolated colors between stops, meets the applicable threshold;
  otherwise it uses the solid role. Decorative gradients may remain where
  they do not convey ordinary text. Exact light/dark values start from the
  ratified candidate matrix in [research.md](./research.md) and are final
  only when the measured pair matrix and browser verification prove them.
- **FR-003** Every pairing in the permitted-pairing table has light and
  dark values meeting WCAG AA: at least 4.5:1 for normal text and 3:1 for
  large text. Pairings outside the table are outside the system and must
  not be used: the interactive foreground role never pairs with brand or
  action fills (blue on orange measures at best 1.84:1; blue on blue is
  1.00:1), action fills pair only with inverse text, and brand fills carry
  text only in the controlled large/dark-text cases FR-002 permits. A
  pairing absent from the table enters it only through the same measured
  evidence path as the originals — computed ratio, both schemes, recorded
  in the pair matrix — never by ad-hoc use. Hover/focus state rows are
  defined before migrating any component needing them.
- **FR-004** Migration removes hard-coded text/background colour literals in
  favor of roles and surfaces one folder at a time, and removes the isolated
  `CardGrid` dark classes before or as the first migration slice.
- **FR-005** Actual generated output is verified, not merely the pair table.
  Surface misuse detectable in rendered HTML must fail tests/audit once the
  migration slice introducing it is complete.
- **FR-006** Dark values exist in the model but dark-class emission remains
  disabled until the separate dark-mode feature enables it. No global visual
  dark mode ships in this feature.
- **FR-007** Code-panel and border/focus colours not representable in the
  first token pass remain documented exceptions; they do not weaken the
  text-pair guarantee.

## Measurable outcomes

- **SC-001** 100% of enumerated normal-text pairs measure at least 4.5:1 in
  both schemes; lowest reported ratio is recorded.
- **SC-002** Browser scans of every generated page at 320/375/768/1024/1440
  in light and dark report zero unapproved color-contrast violations
  after migration — any survivor is a documented owner-approved exception
  under SC-004.
  Because FR-006 disables dark-class emission, the dark scan re-measures
  light output — its purpose is proving no half-dark breakage; dark token
  values themselves are verified only through the pair table until phase 6.
- **SC-003** No `dark:` utility classes are emitted from token APIs while
  the phase-6 switch is off.
- **SC-004** The nine measured light-scheme failing pairs and one dark-only
  pair from the evidence baseline (the ninth light case is the gradient,
  which axe flags for manual review rather than auto-failing but which the
  static audit measures at 1.92:1) are eliminated or individually documented
  as owner-approved exceptions with rationale.
- **SC-005** Rendered-output inspection finds the selected blue interactive
  role on links, focus, active states, and primary actions. Normal-sized
  text does not use the selected bright Bitcoin-orange identity token as its
  foreground on light surfaces, and fills using that token do not carry
  white text.

- **SC-006** Source audit after migration: zero hard-coded text/background
  colour literals remain in `Sources/` outside the token definitions and
  the documented FR-007 exceptions — verified with a palette-literal grep
  recorded in the landing PR.

## Edge cases

- Gradient text is judged at the weakest evaluated rendered color,
  including interpolation between stops, unless replaced by a solid role.
- Large-text thresholds apply only when rendered font size/weight meets the
  WCAG definition.
- Semi-transparent colours, images, and opacity are outside static token
  guarantees and require browser verification.
- Focus-ring colour must differ sufficiently from the surface it surrounds;
  a separate on-dark ring value is required.
- A part may declare the wrong surface; type alone cannot prove placement,
  so rendered-output verification is mandatory.

## Non-goals

- Full dark-mode implementation or user preference persistence.
- Complete spacing/typography token system (spec 015 covers only output-
  preserving consolidation already evidenced).
- Browser theme redesign or new brand identity.
- Runtime CSS-variable theming.

## Independent verification

Run [plan.md](./plan.md)'s build/test/generate commands, pair enumeration,
and browser matrix. Acceptance is rendered contrast and emitted classes,
not the exact Swift API shape.
