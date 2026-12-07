---
feature: 010
title: Accessible site chrome and interaction baseline
phase: 5 · Content & Accessibility
status: Planned
updated: 2026-12-06
adrs: [0002, 0007]
---

# Accessible site chrome and interaction baseline

## Goal

Every generated 21.dev page exposes operable navigation, correct landmark
structure, accessible names for icon-only controls, a skip link, visible
focus, per-page current state, non-colour link cues, predictable
current-tab-by-default link behavior, and reduced-motion respect.
Requirements: [spec.md](spec.md).

## Approach

1. Add structured accessibility utilities as an interim DesignSystem layer:
   ARIA attributes, visually hidden text, and light/dark focus rings. Prefer
   upstream Slipstream APIs when the corresponding handoff lands; do not fork
   behavior between the two.
2. Replace the checkbox menu with a script-free `<details>`/`<summary>`
   navigation menu fed by one ordered link list. Pass the current path
   explicitly unless upstream style collection makes the environment safe.
   Keep the open panel in document flow below 768px and make the header
   non-sticky while open there (FR-002, FR-003, FR-004).
3. Give every SVG a decorative or informative role. Name icon-only links at
   the link, using hidden visible-text equivalents where SVG text would
   otherwise duplicate or mismatch the label (FR-005).
4. Introduce the shell in `BasePage`: skip link, exactly one `<main>`, and a
   real footer landmark; repair footer heading order and `SectionIntro`
   headings/empty ids (FR-006, FR-007).
5. Apply the reduced-motion rule through the base page and migrate transition
   call sites to named durations without changing motion when the setting is
   off (FR-008).
6. Implement sentence-level inline links and the owner-approved new-tab
   contract: ordinary external links lose their automatic `target="_blank"`
   and open in the current tab, because externality alone is not a
   user-workflow justification. `rel` containing `noopener` remains
   mandatory on any surviving approved exception, and every exception
   carries the same visible-and-audible advance warning; a visually hidden
   hint alone is not the site policy (FR-009, FR-010).
7. Repair the three measured mobile overflow sources and keyboard-focus style
   on tabs as part of the same operability increment (FR-011).

## Verification

- `nocorrect swift build`
- `nocorrect swift test --filter DesignSystemTests`
- `nocorrect swift test --filter IntegrationTests`
- `nocorrect swift run 21-dev`
- `swift package --disable-sandbox tailwindcss --input Resources/21-dev/static/style.input.css --output Websites/21-dev/static/style.css --config Resources/21-dev/tailwind.config.cjs`
- Browser matrix at 320, 375, 768, 1024, and 1440px in light and dark:
  keyboard-open the menu, walk focus forward/backward, verify no horizontal
  overflow and no fully obscured focus stop. Treat 320px as the accessibility
  floor and 375px as a required known-failure regression width.
- axe-core or equivalent browser scan of every generated page at the
  matrix widths in light and dark, menu open and closed: zero `link-name`,
  `button-name`, `landmark-one-main`, `region`, and `heading-order`
  violations (SC-001).
- Reduced-motion emulation: computed transition and animation durations are
  no greater than 0.01ms.
- Interactive target measurement at 320 and 375px: every tap target measures
  at least 24×24 CSS px (SC-005).
- Generated-output audit: `aria-current` appears only on current-path links
  and each `target="_blank"` traces to a call-site justification comment
  (SC-006).
- Chromium accessibility-tree spot check plus a real VoiceOver pass before
  completion; tree output alone is insufficient.

## Test summary

Adds structural rendering tests for accessibility attributes, navigation
state matching, icon roles, shell order/landmarks, reduced-motion CSS,
inline-link parsing and escaping, external-link `rel`/hint behavior, and
integration coverage on real generated output. Planned delta: approximately
+20 tests.

## Tasks

- [ ] Owner: implementation agent — land FR-001 through FR-012 with tests.
  Exit: all Verification commands pass and the browser matrix is recorded in
  the PR.
- [ ] Owner: maintainer — perform or delegate a VoiceOver pass on Safari.
  Exit: menu, skip link, breadcrumbs/navigation landmarks, icon links, and
  inline links are understandable; defects become blocking follow-up tasks.

## Stop rules and rollback

Stop if upstream Slipstream semantic APIs land first; use them rather than
maintaining duplicate modifiers. Stop if the menu requires JavaScript; the
no-script `<details>` behavior is the contract. Rollback must restore the
prior markup without retaining dead classes or inline handlers.
