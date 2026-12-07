# Handoff — `startingAt(.small)` emits the `sm:` responsive prefix

Target repository: `21-DOT-DEV/slipstream`. Pinned evidence revision:
`752bf91d83ad8113beb52c5a387d3da17329e7ee`.

## Minimal reproduction

Apply a modifier with `condition: .startingAt(.small)`. In pinned
`TailwindCSS/Condition.swift`, the prefix is appended only when the starting
breakpoint is present and not `.small`, so no `sm:` prefix is emitted. A
chain intended to mean 16px base then 24px from small therefore serializes as
`px-4 px-6`; the unprefixed `px-6` wins at every width.

## Desired HTML contract

`Condition(startingAt: .small)` serializes responsive modifiers with the
`sm:` prefix, matching Tailwind's breakpoint semantics and the condition's
name.

## Upstream test oracle

Exact class-generation tests for `.small` through the largest breakpoint,
including combinations with interaction states. `startingAt(.small)` must
emit `sm:`, while unconditional modifiers emit no responsive prefix. The
oracle must also cover `within` conditions: `Condition(within:)` stores its
lower bound in the same `startingAtBreakpoint` property this fix touches,
so `.within(.small ..< .large)` changes output too — today it renders
`max-lg:`-only variants such as `max-lg:px-6`, and after the fix it renders
the lower bound as well, e.g. `sm:max-lg:px-6`, which behaves differently
below 640px. No `within` consumer exists in websites `Sources/` today, so
this is an upstream-accuracy requirement, not a downstream migration one.

## Downstream effects and mandatory ordering

This is a one-line upstream fix but visually changes the existing websites
output: ten gutter chains currently render 24px on phones and would become
16px, and one non-gutter consumer — `flexDirection(.x, condition:)` in
`NotFoundContent.swift`, rendering on all three 404 pages — would gain an
`sm:` prefix, changing behavior from small widths up rather than below them:
today the broken serialization emits both `flex-col` and an unprefixed
`flex-row`, and `flex-col` wins at every width because it is declared later
in the stylesheet. The owner-approved
downstream resolution is staged:

1. websites spec 015 migrates the ten copied chains into a layout
   abstraction that encodes the observed 24px output without any
   `.startingAt(.small)` condition, converts the `NotFoundContent` direction
   modifier to unconditional `flexDirection(.x)` (byte-identical under the
   broken serialization), and proves the screenshot matrix — after which no
   `.startingAt(.small)` consumer remains in `Sources/`;
2. this upstream fix lands and is adopted in an isolated websites
   dependency-pin update that must be byte- and screenshot-neutral, because
   no consumer relies on the broken chain any longer. Because websites pins
   the upstream branch rather than a release, byte-neutrality is only
   meaningful if the pin diff contains no other output-changing upstream
   work: every byte-sensitive upstream change (including the
   renderer-text-fidelity handoff) must either already be adopted downstream
   in its own isolated update, or land upstream only after this adoption
   completes. The adopting PR reviews the pin diff against this
   precondition;
3. only then does a separate explicit websites slice change the gutter
   chain to `px-4 sm:px-6 lg:px-8`, moving compact screens to the approved
   16px end-state as a deliberate, reviewable visual change.

The upstream fix itself is approved in principle; the ordering constraint
above is mandatory so that neither the refactor nor the pin update smuggles
a visual change into production.

## Explicitly not changing

- No condition-combination algebra, visual gutter decision, or websites
  layout abstraction. The `within` lower-bound serialization described in
  the test oracle is a consequence of the same one-line fix, not separate
  scope.
- No silent downstream adoption. The ordering constraint is part of the
  handoff.
