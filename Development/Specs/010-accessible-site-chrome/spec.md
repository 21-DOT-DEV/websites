# Spec — 010 · Accessible site chrome and interaction baseline

Feature 010 · Status lives in [plan.md](./plan.md)

## Summary

Across every generated 21.dev page, a visitor can orient themselves, bypass
repeated chrome, operate navigation by keyboard or pointer, perceive links
and focus without relying on colour, understand which page is current, and
have reduced-motion preferences respected. Decorative icons do not pollute
the accessibility tree; meaningful controls have exactly one useful name.

## User journey

A keyboard or assistive-technology visitor opens any page. The first Tab
stop is a visible skip link. Enter moves focus to the main content clear of
the sticky header. On a phone, the next navigation control is a named Menu
disclosure that opens without JavaScript and never covers the focused
content. Links and icons announce meaningful names once. A visitor using
reduced motion receives instant rather than animated state changes.

**Independent test:** generate the site, inspect and operate every generated page
in the required browser matrix. No other specification needs to land first.

## Prioritized user scenarios

1. **P1 keyboard/mobile navigation:** at 320px a visitor reaches Menu with
   Tab, opens it with Enter or Space, tabs through the same link order as
   desktop, and no focus stop is fully covered.
2. **P1 bypass and orientation:** a visitor uses the skip link and landmark
   navigation; exactly one main landmark exists and the current page is
   programmatically exposed.
3. **P1 non-visual names:** screen-reader users hear meaningful names for
   navigation, social, sponsor, and app links rather than empty or duplicated
   names.
4. **P2 reduced motion:** visitors with reduced-motion enabled receive no
   animated transitions or motion-driven state changes.
5. **P2 link perception:** visitors can identify inline links without
   relying on colour contrast against surrounding text.
6. **P3 predictable tab behavior:** ordinary external links open in the
   current tab so visitors keep control of their browsing context, while
   any rare justified new-tab exception warns sighted users and assistive
   technology alike and carries safer `rel` behavior.

## Acceptance scenarios

1. **Given** any generated page at 320px, **when** Tab reaches Menu and the
   visitor presses Enter, **then** the disclosure exposes expanded state and
   the next Tab stops are the navigation links in order — covers FR-002.
2. **Given** the open mobile menu, **when** focus moves forward and backward
   through the page, **then** no focused element is fully obscured by the
   header or panel — covers FR-004.
3. **Given** any page, **when** the first Tab is pressed, **then** the skip
   link becomes visible; Enter moves focus to `<main>` with the page heading
   clear of the sticky header — covers FR-006.
4. **Given** reduced-motion emulation, **when** measured across generated
   pages, **then** no element or pseudo-element has a transition or animation
   duration over 0.01ms — covers FR-008.
5. **Given** sentence links on the P256K page, **when** rendered, **then**
   every link is underlined and no whitespace appears before punctuation —
   covers FR-009.
6. **Given** a link with `target="_blank"`, **when** rendered, **then** it
   carries `rel` containing `noopener` and exposes the same new-tab warning
   to sighted users and assistive technology — covers FR-010.
7. **Given** an ordinary external link with no documented workflow
   justification, **when** rendered, **then** it has no `target` attribute
   and opens in the current tab — covers FR-010.
8. **Given** any generated page, **when** logo, header, and footer links
   render, **then** exactly those matching the current path carry
   `aria-current="page"` plus a non-colour visual indication, and a
   trailing-slash variant of the current path resolves deterministically —
   covers FR-003.
9. **Given** any generated page containing SVG icons, **when** the
   accessibility tree is inspected, **then** every SVG is either hidden and
   unfocusable or exposed as one labelled image, and icon-only links have
   names — covers FR-001, FR-005.
10. **Given** any generated page, **when** the heading outline is computed,
    **then** no level is skipped, every section title appears as a heading,
    and no element carries an empty `id` — covers FR-007.

## Functional requirements

- **FR-001** Shared structured APIs or modifiers must emit correct
  `aria-label`, `aria-labelledby`, `aria-hidden`, `aria-current`, `role`,
  visually-hidden, and focus-visible-ring markup. `accessibilityLabel` must
  never write `alt` on a non-image. Quotes and hostile input are escaped.
- **FR-002** Mobile navigation must be a named keyboard-operable disclosure
  using no JavaScript. Closed, its links are absent from the accessibility
  tree; open, it exposes expanded state and the same ordered links as wide
  navigation.
- **FR-003** Exactly the logo, header navigation, and footer links whose
  destination equals the current path carry `aria-current="page"` plus a
  non-colour visual indication. Matching is exact — trailing-slash variants
  normalize deterministically, prefixes never match, and links in page
  content are never marked. Duplicate destinations may both match.
- **FR-004** The mobile panel renders inside the header in document flow and
  is never taller than the viewport — excess links scroll inside the panel.
  The header remains pinned while the panel is open, except on viewports
  under ~480px tall where pinning would cover the screen; the scroll offset
  grows to match the open header. No focused element may be fully obscured
  in the required matrix.
- **FR-005** Every SVG is either `aria-hidden="true"` and `focusable="false"`
  or exposed as one image with one meaningful label. Icon-only links are
  named at the link without duplicating SVG-drawn text.
- **FR-006** Each page has one skip link as its first focusable element,
  exactly one `<main>` landmark, and one footer/contentinfo landmark. The
  skip target receives focus without a misleading permanent outline and is
  not hidden beneath the sticky header.
- **FR-007** Heading order has no skipped level. Section titles are headings,
  footer column titles fit the outline, and empty `id` attributes are not
  emitted.
- **FR-008** Under `prefers-reduced-motion: reduce`, transitions and
  animations, including pseudo-elements, are shortened to no more than
  0.01ms rather than removed outright. With reduced motion off, existing
  properties and durations remain unchanged except where a requirement here
  explicitly changes interaction.
- **FR-009** Inline links in Swift-authored sentences are underlined,
  keyboard focusable, escaped, and rendered without line-break-introduced
  spaces before punctuation. Only fragment, site-path, HTTP(S), and mailto
  destinations become links; malformed input and unsafe schemes remain plain
  text.
- **FR-010** External links open in the current tab by default; being
  external is not sufficient justification for `target="_blank"`. A new tab
  requires a documented user-workflow justification at the call site, such
  as avoiding loss of unsaved visitor state. Every approved
  `target="_blank"` link carries `rel` containing `noopener` and exposes
  the same advance warning to sighted users and assistive technology:
  ordinary text links use visible words such as `(opens in new tab)`;
  dense repeated groups may use a visible group-level statement that the
  following links open in a new tab plus screen-reader text inside each
  link; icon-only controls use a visible new-tab indicator paired with
  accessible text. A visually hidden hint alone is not sufficient, an icon
  alone is not sufficient, and an empty accessible name or hint is treated
  as absent. Existing automatic external-link new-tab behavior is removed
  as part of this feature.
- **FR-011** No generated page is wider than the viewport at 320, 375, or
  768px. Tab controls expose a keyboard-focus indicator and a programmatic
  group name.
- **FR-012** Interactive target sizes are at least 24×24 CSS px; primary
  mobile navigation targets should be at least 44×44 CSS px.

## Measurable outcomes

- **SC-001** axe-core or equivalent browser scan of every generated page at 320,
  375, 768, 1024, and 1440px in light and dark reports zero `link-name`,
  `button-name`, `landmark-one-main`, `region`, and `heading-order`
  violations, with menu open and closed. Contrast findings are owned by
  spec 014.
- **SC-002** Keyboard walk at 320×568 finds 0 fully obscured focus stops
  with the menu closed and 0 with it open.
- **SC-003** Reduced-motion scan across every generated page reports 0 elements
  or pseudo-elements animating longer than 0.01ms.
- **SC-004** Horizontal overflow scan reports document width equal to the
  viewport at 320, 375, and 768px for every page.
- **SC-005** Interactive target measurement at 320 and 375px finds every
  tap target at least 24×24 CSS px.
- **SC-006** Generated-output inspection confirms `aria-current="page"`
  appears only on current-path logo, header, and footer links, and every
  `target="_blank"` occurrence in generated output traces to a documented
  justification comment at its source call site. Because generated HTML
  carries no comments, this trace is verified source-side: a grep listing
  every `target="_blank"` (or the DesignSystem new-tab API) call site, each
  paired with its justification comment, cross-checked against the
  generated-output occurrences.
- **SC-007** A maintainer-run VoiceOver/Safari pass records no blocker for
  the scenarios above; any deviation is a documented follow-up before
  completion.

## Edge cases

- An empty navigation link list renders no navigation landmark or menu.
- Paths containing queries, fragments, or `index.html` do not accidentally
  mark navigation current.
- Blog posts and 404 pages have no matching chrome link and mark nothing
  current.
- A link whose visible content is only an icon receives its name from the
  link, not repeated SVG text.
- Escape/outside-click/focus-away close behavior is not required because it
  cannot be implemented without violating the no-script constraint.
- A call site that genuinely cannot show visible words, such as a dense
  icon-only social row, either opens in the current tab or pairs a visible
  indicator with accessible text; hidden-only announcement is never the
  fallback.
- `collapse: .never` is out of scope; the proof's implementation was
  unfinished.

## Non-goals

- Colour-palette migration or contrast remediation (spec 014).
- Build-time audit gates (spec 012).
- The redesigned P256K page content/explorer (spec 016).
- JavaScript-based menu enhancements.
- Safari/Firefox support claims beyond the required implementation-time
  browser matrix; proof evidence was Chromium-only.

## Independent verification

Run the commands in [plan.md](./plan.md), then measure generated output in a
browser. Acceptance is black-box HTML/CSS/behavior: it does not depend on
whether implementation uses interim DesignSystem utilities or upstream
Slipstream APIs.
