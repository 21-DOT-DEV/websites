---
feature: 015
title: Behavior-preserving DesignSystem consolidation
phase: 4 · DesignSystem Foundation & Refactoring
status: Planned
updated: 2026-12-06
adrs: [0002, 0007]
---

# Behavior-preserving DesignSystem consolidation

## Goal

Maintainers replace duplicated layout, card, typography, and placeholder-icon
implementations with reusable DesignSystem abstractions while generated
output remains visually and byte-level equivalent except for two explicitly
approved visual changes, itemized under [Constitutional deviation](#constitutional-deviation)
below. This is a behavior-preserving migration carrying two small approved
visual decisions, so it has no `spec.md`; the deviation is justified and
approved there. Ordered review slices live in [tasks.md](tasks.md).

## Constitutional deviation

Constitution Principle II requires a `spec.md` for every feature. The
maintainer approves a documented deviation for this feature, justified as
follows: the work is a refactoring migration whose acceptance evidence is
byte- and screenshot-equivalence of generated output, not new user-facing
behavior; the constitution requires specs to describe behavior rather than
implementation, and the honest behavioral content here is exactly the two
visual changes below, which carry their acceptance criteria and success
measures inline.

**Approved visual change 1 — section-intro wide-screen narrowing.**
`SectionIntro` (the shared heading block opening each page section) is a
direct top-level page child whose own gutter chain stops at two steps: it
emits `px-4 px-6` with no large-breakpoint step, so intro content is padded
24px at every width. The nine other gutter chains in the codebase carry all
three steps and produce 24px below large, 32px from large — the two-step
chain is an incomplete copy, not a design decision. Migrating `SectionIntro`
into the unified layout abstraction gives it the standard third step.

- Exact expected delta: at viewport widths of 1024px and above, intro text
  gains 8px of inset per side (16px narrower content measure). Below
  1024px there is no visual change at all.
- Success measure: the layout-slice screenshot matrix shows movement
  confined to the five `SectionIntro` columns at 1024px and 1440px and
  nowhere else; the landing PR records measured before/after widths as
  evidence.

**Approved visual change 2 — compact-screen gutter adoption.**
One token change inside the layout abstraction, landed as a standalone
final slice: horizontal margins move from 24px to 16px below the small
breakpoint, matching the original authored `px-4` → `sm:px-6` → `lg:px-8`
intent and prevailing compact-screen design-system practice (15-16px
margins).

- Exact expected delta: at viewport widths below the small breakpoint,
  every migrated section's side margins shrink from 24px to 16px. At and
  above the small breakpoint there is no visual change at all.
- Success measure: the slice's screenshot matrix shows movement only below
  the small breakpoint and nowhere else.

**Documented permitted byte differences (non-visual).** Removal of the
dead unprefixed `px-4` class inside migrated gutter chains; removal of the
empty `id=""` attribute on the four sections whose `SectionIntro` renders
one today; canonical class-name reordering inside migrated class
attributes. These change bytes without changing rendering and are permitted
when itemized in the landing PR.

**Preserved outliers.** `CodeHeroSection`'s 80px vertical padding is
preserved exactly: the abstraction takes vertical padding as a parameter.
The four measured vertical-padding values (64px, 128px, 48px, 80px) are
treated as intentional hierarchy during this migration; the singular 80px
is flagged in the slice-1 PR follow-up notes for a later design review
rather than silently standardized or silently enshrined.

## Approach

1. Gutter end-state (owner-approved): 16px below the small breakpoint,
   24px from small up to large, and 32px from large. Current output is 24px
   everywhere below large because Slipstream's missing `sm:` prefix makes
   the 16px base dead. The migration therefore preserves the observed 24px
   exactly; the move to 16px is approved visual change 2, a separate
   explicit visual slice after upstream adoption, never a side effect of
   refactoring or of the upstream fix.
2. Audit every `startingAt: .small` consumer in `Sources/` first: today
   there are ten padding gutter chains plus one non-gutter consumer,
   `flexDirection(.x, condition:)` in `NotFoundContent.swift`. Introduce
   `PageSection`/`contentColumn` encoding the observed gutter without any
   `.startingAt(.small)` condition — unconditional 24px horizontal padding
   plus 32px from large — and migrate `SectionIntro` first (the one place
   pixels move, per approved visual change 1), then nested components, then
   page files. For `NotFoundContent`: remove the condition from the
   row-direction declaration while **retaining** the existing unconditional
   column-direction declaration — the broken serialization emits both
   `flex-col` and an unprefixed `flex-row`, and `flex-col` wins at every
   width because it is declared later in the stylesheet, so unconditional
   `flex-row` plus unconditional `flex-col` preserves the observed
   column-at-all-widths rendering byte-exactly. Restoring the authored
   row-from-small-up intent is a separate owner-approved visual change
   outside this migration. After migration, no `.small` consumer in any
   `startingAt` or `within` spelling remains anywhere in `Sources/` —
   verify with
   `grep -rnE 'startingAt[:(] ?\.small|within[:(] ?\.small' Sources/`. This
   invariant is what makes the later pin update output-neutral. Remove the obsolete `MaxWidth`
   token only after all uses are gone.
3. Once the layout migration is deployed and the maintainer confirms, adopt
   the upstream `sm:` fix in an isolated dependency-pin update. Because the
   migrated abstraction no longer relies on the broken chain, the pin
   update must produce byte-stable output and no screenshot movement; any
   visual diff is a regression to investigate, not an accepted change.
   Because Slipstream is pinned by branch, the update is single-cause only
   if the pin diff contains no other output-changing upstream work: every
   byte-sensitive upstream change must already be adopted downstream in its
   own isolated update, or land upstream only after this one — the
   responsive-small-breakpoint handoff records this precondition. Being
   output-neutral, this slice may overlap slices 3-5 — it cannot
   invalidate their comparisons. Within slices 3-5, the diagram's parallel
   branches mean their additive consumer-free halves only: migration halves
   are byte-affecting (canonical class reordering) and strictly serialized —
   one migration in flight, baseline captured after the previous lands.
4. Only after slices 3-5 are complete, land approved visual change 2 as
   the final isolated slice: one token change inside the layout
   abstraction, with the full screenshot matrix proving that only the
   approved compact-margin movement occurred. No two output-affecting
   slices may ever be in flight concurrently.
5. Introduce the card modifier/type and migrate the six hand-built cards.
   Acceptance is generated output identical after canonical class ordering.
6. Introduce text styles and migrate only size/weight pairs already covered
   by the twelve-name scale. Stop for design review if the remaining runs
   require more than three new styles.
7. Introduce the parameterized wordmark icon and delete the eight duplicate
   placeholder files only after `grep -r` confirms no consumers. Acceptance
   is byte-identical SVG output.
8. Each slice is independently revertible and must prove its own output
   equivalence; no slice rides on an unrelated visual change. Every
   byte-comparison baseline is captured at the start of its slice, never
   mid-flight.

## Slice ordering

```mermaid
graph TD
    S1[Slice 1 — layout migration<br/>carries approved change 1] --> GATE{deployed +<br/>maintainer confirms}
    GATE --> S2A[Slice 2a — upstream pin adoption<br/>T011/T012 · output-neutral]
    S2A --> S2B[Slice 2b — compact-gutter flip<br/>T013 · approved change 2 · LAST]
    S1 --> S3[Slice 3 — cards]
    S1 --> S4[Slice 4 — text styles]
    S1 --> S5[Slice 5 — wordmark]
    S3 --> S2B
    S4 --> S2B
    S5 --> S2B
```

Within slices 3-5, only the additive consumer-free halves may run in
parallel with each other and with slice 2a; the migration halves are
byte-affecting and strictly serialized — one migration in flight at a
time, each capturing its baseline after the previous migration lands.
Slice 2b is output-affecting and therefore serialized strictly last.
Within any slice, the comparison baseline is captured when the slice
starts.

## Verification

- `nocorrect swift build`
- `nocorrect swift test --filter DesignSystemTests`
- `nocorrect swift test --filter IntegrationTests`
- `nocorrect swift run 21-dev`
- `swift package --disable-sandbox tailwindcss --input Resources/21-dev/static/style.input.css --output Websites/21-dev/static/style.css --config Resources/21-dev/tailwind.config.cjs`
- Byte comparison for every file in `Websites/21-dev` before/after each
  slice, against a baseline captured at that slice's start; for card
  migration, compare after sorting class names inside class attributes. In
  the layout slice, the only permitted byte differences are the documented
  non-visual ones itemized under Constitutional deviation. Any other byte
  difference fails the slice.
- Screenshot matrix at 320, 375, 768, 1024, and 1440px in light and dark for
  layout migration, covering every generated page including the three 404
  pages. The only approved movement is visual change 1 as itemized above.
  The same matrix runs again after the upstream pin update (expecting no
  movement) and after the explicit compact-gutter slice (expecting only
  approved change 2's movement below the small breakpoint).
- `grep -r "RawHTML(" Sources/DesignSystem/` audit after migration.

## Test summary

Adds layout class/id/background/CSS-preservation tests, card style/radius/
wrapper tests, text-style scale tests, wordmark geometry/escaping/role tests,
and generated-output equivalence checks for each migration slice. Planned
delta: approximately +20 tests.

## Tasks

- [ ] Owner: implementation agent — complete the ordered slices in
  [tasks.md](tasks.md). Exit: every slice's verification evidence is linked
  from its checkbox in the landing PR.
- [ ] Owner: maintainer — only after layout migration is deployed, confirm
  the upstream `sm:` handoff for implementation. The fix is approved in
  principle; this gate verifies the ordering preconditions. Exit: decision
  linked in `Development/Handoffs/slipstream/responsive-small-breakpoint.md`.

## Stop rules and rollback

Stop any slice whose output differs outside its documented exception. Do not
fix upstream `sm:` before layout migration. Do not use implementation
convenience to combine slices with visual redesign. Rollback is per slice;
completed abstractions may remain only when unused code carries tests and
does not alter output.
