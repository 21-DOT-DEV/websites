# Tasks — 015 · Behavior-preserving DesignSystem consolidation

Ordered work for [the plan](./plan.md). This migration ships as separate
review slices; no slice depends on incomplete feature specs. Slice ordering
and parallelism rules are diagrammed in the plan; the invariant everywhere
is: comparison baselines are captured when a slice starts, and no two
output-affecting slices are ever in flight concurrently. Because migration
halves are byte-affecting even when visually neutral (canonical class
reordering), the migration half of every slice is strictly serialized —
only one migration is ever in flight, and each captures its baseline after
the previous migration lands. The additive, consumer-free half of each
slice emits no output and may overlap any other work freely. Approved
visual changes 1 and 2 are itemized in the plan's Constitutional deviation
section.

## Slice 1 — section layout migration preserving 24px

- [ ] T001 Audit every `.small`-breakpoint consumer in either `startingAt`
  or `within` spelling —
  `grep -rnE 'startingAt[:(] ?\.small|within[:(] ?\.small' Sources/` — and record
  the inventory in the landing PR: today ten padding gutter chains plus
  the `flexDirection` in `NotFoundContent.swift` · `Sources/`
- [ ] T002 Add section/column abstraction encoding the observed 24px/32px
  gutter **without any `.small`-breakpoint condition in either spelling** —
  unconditional
  24px below large, 32px from large — with vertical padding as a parameter
  so every section keeps its current value exactly (64px, 128px, 48px, and
  `CodeHeroSection`'s 80px one-off, which the PR follow-up notes flag for
  later design review) — with tests, without migrating consumers ·
  `Sources/DesignSystem/Layouts/`
- [ ] T003 Migrate `SectionIntro` first — the one place pixels move.
  `SectionIntro` is a direct top-level page child whose chain stops at two
  steps (24px at all widths, no large-breakpoint step); the unified
  abstraction adds the standard third step, so its five columns become
  16px narrower at 1024px and above — approved visual change 1. Record
  measured before/after widths in the PR and confirm movement is confined
  to those five columns at those widths ·
  `Sources/DesignSystem/Components/SectionIntro.swift`
- [ ] T004 Migrate nested components, then the four page files. In
  `NotFoundContent`, remove the condition from the row-direction
  declaration while **retaining** the existing unconditional
  column-direction declaration — dropping the column class would change
  rendering; keeping both preserves the observed column-at-all-widths
  output byte-exactly. Remove `MaxWidth` only after `grep -rn 'MaxWidth' Sources/ Tests/` returns nothing — if consumers remain, the deletion defers to a later slice ·
  `Sources/DesignSystem/`, `Sources/21-dev/Pages/`

**Checkpoint:** screenshot matrix over every generated page, including the
three 404 pages, shows no movement beyond approved change 1; byte
comparison against the slice-start baseline is clean apart from the
documented non-visual differences (dead `px-4` removal, empty `id=""`
removal, canonical class reordering);
`grep -rnE 'startingAt[:(] ?\.small|within[:(] ?\.small' Sources/` returns nothing; and the
upstream `sm:` fix remains unapplied.

## Slice 3 — card consolidation

- [ ] T005 [P] Add card styles/modifier/type and tests without consumers ·
  `Sources/DesignSystem/Components/Card.swift`
- [ ] T006 Migrate the six hand-built cards ·
  `Sources/DesignSystem/Components/`, `Sources/21-dev/Pages/`

**Checkpoint:** generated output is identical after canonical class
ordering, against a baseline captured at this slice's start.

## Slice 4 — text-style consolidation

- [ ] T007 [P] Add text styles and tests without consumers ·
  `Sources/DesignSystem/Foundations/TextStyle.swift`
- [ ] T008 Migrate only pairs covered by the existing scale; list unresolved
  pairs explicitly · `Sources/DesignSystem/`, `Sources/21-dev/`

**Checkpoint:** migrated generated output is byte-identical against a
baseline captured at this slice's start; no more than
three new styles are proposed without a design review.

## Slice 5 — wordmark consolidation

- [ ] T009 [P] Add parameterized wordmark icon and tests ·
  `Sources/DesignSystem/Icons/WordmarkIcon.swift`
- [ ] T010 Replace consumers, grep all references, then delete duplicate
  placeholder icon files · `Sources/DesignSystem/Icons/`,
  `Sources/21-dev/Pages/Packages/P256K.swift`

**Checkpoint:** generated output is byte-identical and no deleted type name
remains in `Sources/` or `Tests/`.

## Slice 2 — upstream `sm:` adoption and explicit compact gutter

This slice is placed after slices 3-5 because its second half depends on
them. Slice 2a (T011/T012) depends only on the slice 1 checkpoint plus the
maintainer-confirmation gate; being output-neutral, it may start earlier and
overlap slices 3-5 despite its position here. Slice 2b (T013) is
output-affecting and strictly serialized: it starts only after slices 3, 4,
and 5 are complete.

- [ ] T011 Land the upstream `sm:` fix with exact class-generation tests,
  then adopt it in an isolated websites dependency-pin update ·
  `Development/Handoffs/slipstream/responsive-small-breakpoint.md`,
  `Package.resolved`
- [ ] T012 Prove the pin update is output-neutral: byte comparison of every
  generated file and the full screenshot matrix — including all three 404
  pages — show no movement, and no `.small` consumer in either `startingAt` or
  `within` spelling remains in
  `Sources/` — verified with `grep -rnE 'startingAt[:(] ?\.small|within[:(] ?\.small' Sources/` · `Websites/21-dev/`
- [ ] T013 Change the layout abstraction's gutter chain to
  `px-4 sm:px-6 lg:px-8` as a standalone final visual slice — approved
  visual change 2 ·
  `Sources/DesignSystem/Layouts/`

**Checkpoint:** byte output is identical after the pin update; after T013
the screenshot matrix shows only the approved compact-margin movement —
24px to 16px below the small breakpoint — and nothing else.
