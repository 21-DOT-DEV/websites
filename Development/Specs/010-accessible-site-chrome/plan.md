---
feature: 010
title: Accessible site chrome and interaction baseline
phase: 5 · Content & Accessibility
status: In Progress
updated: 2026-12-29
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
   Keep the open panel in document flow inside the header below 768px,
   capped to the viewport with internal scrolling, and grow the scroll
   offset while open (FR-002, FR-003, FR-004).
3. Give every SVG a decorative or informative role. Name icon-only links at
   the link, using hidden visible-text equivalents where SVG text would
   otherwise duplicate or mismatch the label (FR-005).
4. Introduce `SiteChrome(currentPath:)` in `Sources/21-dev/Shared/`: skip
   link, header, exactly one `<main id="main-content" tabindex="-1">`, and
   footer, in that order. `currentPath` is a required optional — 404 pages
   pass `nil` deliberately. `SiteDefaults.header`/`footer` become functions
   taking the path so the statics cannot be used without it; `<footer>`
   lands inside `SiteFooter`. `BasePage` stays unchanged. Repair footer
   heading order (four titles to H2) and `SectionIntro` headings/empty ids
   (FR-006, FR-007).
5. Apply the reduced-motion rule in the base stylesheet as a catch-all over
   transitions, animations, and pseudo-elements, leaving call sites
   untouched so motion is unchanged when the setting is off (FR-008).
6. Implement sentence-level inline links via `Typography.Sentence` and a
   scheme-allowlisted `Typography.Link`, and remove every automatic
   `target="_blank"`: there are no approved exceptions at launch. The first
   real exception must add the `noopener` plus visible-and-audible warning
   component, with tests, in the same change (FR-009, FR-010).
7. Repair the measured mobile overflow sources and keyboard-focus style
   on tabs as part of the same operability increment (FR-011).

## Boundaries

- The three copy-button implementations (`TabbedCodeBlock`,
  `InstallationSection`, `CodeHeroSection`) are removed, not labelled: the
  production CSP (`script-src 'self' https://static.cloudflareinsights.com`)
  blocks their inline `onclick` handlers, so they are dead controls today.
  Spec 011 restores working copy controls; `CopyIcon`, scripts, status
  messages, and the code-block rendering stay for it.
- Spec 015 owns gutters, cards, text styles, and `MaxWidth`; this spec makes
  only the accessibility-required markup changes in shared files (headings,
  empty ids, landmarks) and adds no `.startingAt(.small)` consumers.
- Landing order is 010 → 011 → 016; spec 016 has no dependency on this spec.
  The roadmap's 013-before-010 ordering is unaffected — the specs are
  independent.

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
inline-link scheme validation and escaping, and a generated-output sweep
covering landmarks, skip-link order, `aria-current` placement, zero
`target="_blank"`, heading order, and sentence-link whitespace. Planned
delta: approximately +20 tests.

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
