# Spec — 011 · Accessible code samples and copy progression

Feature 011 · Status lives in [plan.md](./plan.md)

## Summary

Code samples are complete and valid in static HTML. On narrow screens they
scroll inside their panel rather than clipping or widening the page. Keyboard
users can reach the scroll region and copy control. When JavaScript and the
Clipboard API are available, an enhancement copies the exact sample and
announces success or failure without weakening the production CSP. Without
that enhancement no dead control appears.

## User journey

A developer visiting the P256K page reads a sample. On a phone, long lines
remain reachable by horizontal scrolling inside the panel; the page itself
does not widen. Keyboard users tab to the Copy control, then into the
scrollable code where arrow keys pan long lines. If clipboard access works,
a status message says Copied; if refused, the message explains manual
selection. With JavaScript disabled there is no Copy button, but the sample
is still visible and selectable.

**Independent test:** generate the current P256K page and run the black-box
browser matrix. This spec does not require the redesigned page in spec 016
or any design-system migration beyond the code/copy implementation itself.

## Prioritized user scenarios

1. **P1 no-JS static access:** all code text is present and selectable with
   JavaScript disabled.
2. **P1 exact clipboard copy:** activating Copy places the exact sample on
   the clipboard, including line breaks, indentation, repeated spaces, and
   Unicode, with no trailing newline added by the control.
3. **P1 keyboard/phone access:** at 320px and 375px all content can be
   reached without horizontal page overflow; keyboard focus is visible.
4. **P2 assistive status:** screen-reader users receive a status update
   without focus moving.
5. **P2 failure recovery:** clipboard refusal produces a useful failure
   message and leaves manual selection available.

## Acceptance scenarios

1. **Given** JavaScript disabled, **when** the page loads, **then** no copy
   button is visible or focusable and every sample remains readable — covers
   FR-001, FR-002.
2. **Given** the production CSP, **when** a visible Copy button is activated,
   **then** no inline-handler violation occurs and the clipboard contains
   the exact expected text — covers FR-002, FR-003.
3. **Given** a 12-line sample containing indentation and repeated spaces,
   **when** copied, **then** clipboard text is byte-identical to the sample
   source except that Windows line endings normalize to `\n` — covers FR-006.
4. **Given** a 340px-wide sample at a 320px viewport, **when** keyboard
   focus enters the scroll region and Right is pressed repeatedly, **then**
   the end becomes visible and the Copy control stays fully inside the
   viewport — covers FR-004, FR-005.
5. **Given** clipboard permission denied, **when** Copy is activated,
   **then** the status region reports failure without moving focus — covers
   FR-002.
6. **Given** a code sample in which a keyword spelling appears inside a
   longer identifier, **when** highlighting runs, **then** the identifier is
   never split, hostile sample text is escaped, and the extracted plain text
   is byte-identical to the unhighlighted source — covers FR-007.
7. **Given** a page with no copy controls, **when** it renders, **then** no
   copy script is requested; a page with copy controls requests it at most
   once — covers FR-008.

## Functional requirements

- **FR-001** Static HTML must contain the complete readable sample. Copy
  controls are emitted with the `hidden` attribute, never visible by
  default, and are removed from keyboard access whenever the enhancement is
  unavailable.
- **FR-002** Each copy control is a `<button type="button">` with a clear
  accessible name, no inline event handler, and a persistent empty
  `role="status"` region. Success and failure text is announced through that
  region and may clear after a short interval because it reports a completed
  action.
- **FR-003** Clipboard behavior is implemented only in one shared same-origin
  deferred script permitted by the existing Content-Security-Policy recorded
  in `Resources/21-dev/_headers.prod` (today: `script-src 'self' https://static.cloudflareinsights.com`;
  the file is authoritative if they differ). No
  CSP, third-party origin, inline script, framework, or runtime dependency is
  added.
- **FR-004** Wide code samples scroll horizontally inside their panel; the
  one-line install command wraps instead, per FR-006. Each scrolling region
  is keyboard focusable, named as a region for the sample, and shows a
  high-contrast focus ring on the dark panel.
- **FR-005** The copy control remains visible and inside the viewport at
  both 320px and 375px; it does not scroll away with long code or push the
  page wider.
- **FR-006** Rendered `<pre><code>` contains no `<p>`, `<br>`, or `<div>`;
  visible text and copy payload preserve the authored sample exactly,
  including leading indentation, repeated spaces, tabs, blank lines, and
  real line breaks. The one-line install command may display with CSS-drawn
  visual breaks only if selection/copy remains one physical line. The copy
  payload is the plain text of the sample's `<code>` element — what a
  browser's `textContent` returns, with no trailing newline added by the
  control.
- **FR-007** Syntax highlighting matches whole words rather than substrings
  — boundary checks apply only where the highlight's own edge is an
  identifier character, so a punctuation-edged needle (`.utf8`, `"str"`)
  may sit against word characters while `let` never matches inside
  `wallet` — escapes all hostile text, reconstructs the source losslessly,
  and does not change the extracted plain text.
- **FR-008** Pages without copy controls load no copy script; pages with
  controls load at most one copy of it.

## Measurable outcomes

- **SC-001** Under the production CSP, browser test copies all visible
  samples successfully with zero console errors and zero inline handlers in
  the DOM.
- **SC-002** At 320px and 375px document width equals viewport width; the
  copy control is fully inside the viewport; six Right-arrow presses or fewer
  reach the horizontal end of the reference sample at 320px.
- **SC-003** JavaScript-disabled snapshot shows zero visible/focusable copy
  buttons while every sample's text is present.
- **SC-004** The copy script is no more than 2KB raw and 1KB compressed,
  executes in under 5ms in a lab browser, and is absent from pages without
  copy controls.

## Edge cases

- Clipboard API missing or insecure context: controls stay hidden.
- Permission denied or write failure: failure status is shown.
- Copy payload containing quotes, backticks, `${`, angle brackets, newlines,
  or a trailing newline remains safely encoded and exact.
- A second activation before the status clears replaces the text so it is
  announced again.
- Hidden tab panels may contain hidden copy controls; only the selected
  panel's controls are exposed.
- Empty or missing source elements leave the button hidden.

## Non-goals

- Clipboard write fallback through deprecated `document.execCommand`.
- A visible copy affordance when JavaScript is disabled.
- Syntax highlighting migration to a third-party highlighter.
- The redesigned explorer/page composition in spec 016.
- Automated screen-reader certification; a real assistive-technology pass is
  required before completion but no speech output is prescribed here.

## Independent verification

Use the commands and browser matrix in [plan.md](./plan.md). Acceptance is
measured on generated HTML and browser behavior, independent of whether the
implementation uses `RawHTML` under a justified ADR 0002 exception or a
future upstream whitespace-preserving renderer.
