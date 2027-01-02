# P256K package page, second iteration

Build job, revised after owner feedback on Nov 30, 2026. Files: `page.html`
(the content of `<main id="main">`), `base.css`, this file, and one proposed
site file kept outside the page folder: `p256k-site-additions/copy.js`.

**One deliberate departure from the script-free rule:** the page has copy
buttons. They are written with the `hidden` attribute and only appear when the
site template loads `copy.js`. Without that file the page is fully script-free
and visitors select a line by clicking it. The owner chose this on Nov 30, 2026.

## Workflow

- [x] 1 Ground the design in the subject and the design system
- [x] 2 Write and review a short design plan
- [x] 3 Map every requested behavior to an HTML/CSS pattern
- [x] 4 Build page.html, base.css, NOTES.md
- [x] 5 Run the static checks, fix, repeat until 0 errors
- [x] 6 Render, look, critique and revise
- [x] 7 Deliver with the hand-off summary

## What changed in this iteration

| Feedback | Change |
|---|---|
| Curve looked unlike the known references | Both axes now use one scale (31.43 px per unit), 14 units tall, square grid cells of 2 units. All four examples re-picked. |
| Navbar or breadcrumb | The site header stays (the template renders it). The trail is Home / Packages / P256K from `md` up and a single link back to Packages on phones. |
| Install line wraps awkwardly | Shown on three lines with CSS-drawn breaks; selecting or copying gives one line. |
| Code samples lacked colour | Production's four colours from `Models/CodeModels.swift`; comments lightened to `gray-400` (production's `gray-500` is 4.16:1 on the code background). |
| App list hover too faint | Row tint that lights at once and fades over 1.4 s, on hover and keyboard focus. "Fade the others" removed. |
| Copy icons | Six copy buttons (hero line, two code samples, three install tabs), powered by `copy.js`. |
| API cards should lift | Production's grow (2%) and shadow, 300 ms, same on keyboard focus, no growth under reduced motion. |
| More interaction | Steps that tint their code lines, tab panels that fade in, press ripple on the two "Read the P256K docs" buttons. |
| FAQ wording | All 11 answers are production's strings from `Sources/21-dev/Pages/Packages/P256K.swift`, links included. |

## Design plan (as revised)

**Subject:** P256K, the Swift package for secp256k1. **Audience:** Swift
developers building Bitcoin, Lightning and Nostr apps. **Job:** get the
dependency line into their manifest, then send them to the docs.
**Page type:** Package page. **Mode:** Persuade in the hero, Read below.

**Design system source:** the repository itself this time
(`21-DOT-DEV/websites` at commit `50aaba5`, Nov 24, 2026): `Sources/DesignSystem`
for components and code colours, `Resources/21-dev/_headers.prod` for the
security header, `Development/constitution.md` for the script policy. No Design
System artifact exists for this account.

**Palette, type, layout:** unchanged from the first iteration (neutrals plus
orange, system fonts, left-aligned two-column blocks on a 6xl center), with two
additions: `orange-100` (dark: orange-900 at 55%) for the app list tint, and
production's code colours `#FF7AB2` keywords, `#FF8170` strings, `#D0A8FF` type
names, `#A167E6` function and property names.

**Signature (pinned by the brief):** the point-addition explorer. It fits this
page because P256K's whole API is operations on this curve.

**Generic-request test:** unchanged verdict. The explorer, its computed
captions and the features rail could not come from a generic brief.

## Moments

| Slot | Recipe | Where | What it shows |
|---|---|---|---|
| Arrival | Headline rise, then `rise` on supporting pieces | Hero | The name and the claim land first; settled by 760 ms |
| Signature | Line drawing and motion along a path, driven by radio state | Hero, right column | How two points on the curve add |
| Scroll moment | Scroll-driven rail | Features | The dependency path from the manifest down to the C library |
| Response | Row tint, instant on, 1.4 s fade (`.trail`) | Used by | Which app is under the pointer or focus, with a short memory of where the pointer has been |
| Response | Steps tint their lines (`.steps`, `.step-N`, `.ln-N`) | Code section | Which lines of the sample each step refers to |
| Response | Tab underline slides, panel fades in over 180 ms | Code tabs, install tabs | Which scheme or tool is selected |
| Response | Grow 2% and shadow | API cards | The card is one link |
| Response | Press ripple | The two "Read the P256K docs" buttons | The press registered |
| Response | Accordion opens, icon turns 45° | FAQ | The answer belongs to the question |

- **Explorer sequence on selection:** unchanged, ends at 1250 ms. On load P + Q is complete and still.
- **Reduced motion:** constructions appear finished, the rail is drawn, tints switch on and off without a fade, panels do not fade, cards do not grow, no ripple.
- **Loops:** none, so no pause switch.
- **Framework test:** passes with 4 of 6 marks (physical easing, orchestrated arrival, scroll moment, pointer response).

### Measured cost of the hover effects

Headless Chrome on the built page, six pointer sweeps per effect, at normal
speed and with the processor slowed 6×. Relative numbers only.

| Effect | Style work, normal speed | Slow frames at 6× (of about 335) | Layouts |
|---|---|---|---|
| App list in iteration one (fade the others, `:has()`) | 174 ms | 19 | 27 |
| Tint by animating the row's background colour | 813 ms | 57 | 0 |
| Tint as a fading layer (what shipped) | 77 ms | 8 | 0 |
| Steps tint their code lines | 57 ms | 0 | 0 |

### Explorer geometry

Computed by a throwaway Python script (not delivered). Chord
λ = (y₂ − y₁)/(x₂ − x₁), tangent λ = 3x²/(2y), x₃ = λ² − x₁ − x₂,
y₃ = λ(x₁ − x₃) − y₁. One fixed transform to the `0 0 400 440` viewBox, the
same scale on both axes: **X = (x + 5.363636) × 31.428571,
Y = (7 − y) × 31.428571** (window x from −5.36 to 7.36, y from −7 to 7). The
curve is one `<path>` of 241 points sampled uniformly in y.

| Preset (input id) | Point | x | y | viewBox X, Y |
|---|---|---|---|---|
| P + Q, chord (`add-chord`), λ = 0.774597 | P | −1.600000 | 1.704113 | 118.29, 166.44 |
| | Q | −0.400000 | 2.633629 | 156.00, 137.23 |
| | −R | 2.600000 | 4.957419 | 250.29, 64.20 |
| | R = P + Q | 2.600000 | −4.957419 | 250.29, 375.80 |
| P + P, tangent (`add-double`), λ = 0.612372 | P | −1.000000 | 2.449490 | 137.14, 143.02 |
| | −R | 2.375000 | 4.516247 | 243.21, 78.06 |
| | R = 2P | 2.375000 | −4.516247 | 243.21, 361.94 |
| P + (−P), vertical (`add-inverse`) | P | −1.000000 | 2.449490 | 137.14, 143.02 |
| | −P | −1.000000 | −2.449490 | 137.14, 296.98 |
| | O | point at infinity | | arrow at the top edge |
| P + Q, across the axis (`add-cross`), λ = −1.638058 | P | −1.600000 | 1.704113 | 118.29, 166.44 |
| | Q | 3.000000 | −5.830952 | 262.86, 403.26 |
| | −R | 1.283232 | −3.018788 | 208.90, 314.88 |
| | R = P + Q | 1.283232 | 3.018788 | 208.90, 125.12 |

**On-curve check:** every named point and all 241 curve samples satisfy
|y² − x³ − 7| < 1e-9; the largest residual over the named points is 8.9e-15.
The script also asserts that −R lies on the line and that the doubling slope
equals the curve's slope at P. Captions are generated from these numbers,
rounded to 2 decimals. A fifth case, a point on the x-axis whose tangent is
vertical, was left out on purpose: the real secp256k1 group has no such point.

## Replaced or dropped behaviors

| Requested | Delivered | Why |
|---|---|---|
| Copy icons | Buttons hidden until `copy.js` runs; `select-all` plus a hint otherwise | Clipboard writes need a script. Production's inline `onclick` is blocked by the site's own `script-src 'self'` header (tested: the click copies nothing). A same-site file is allowed by that header unchanged. |
| Install line shown on several lines but copied as one | `.code-br::before { content: "\A" }` draws the breaks; the text itself has none | Generated content is not selected or copied. Tested: both the button and a manual copy give one line. |
| Dragging points on the curve | Four presets with hover and focus previews | CSS cannot read pointer position |
| Used-by icons | Names as text with their hosts | 7 of production's 12 icons are placeholders |
| Star count | Left out | No count with a count date was supplied |

## Design system proposals

Eight full specifications and a ranked table of further ideas are in the 21.DEV
project document **Design library additions for 21.dev**. The page uses these
proposed parts: CopyButton, CommandLine, CodeSample (line groups), Breadcrumb
(adaptive), LinkLedger, PointAdditionExplorer, DepthRail, Tabs (radio, fade).

## Tailwind config additions

None required. Arbitrary values used: the four code colours, motion tokens,
`text-[0.8125rem]`, SVG text sizes.

## Search and structured data

- **Title and description:** keep production's (`pageTitle` and `pageDescription` in `P256K.swift`). My earlier proposals are withdrawn.
- **BreadcrumbList:** the visible trail now reads Home, Packages, P256K, matching the data production already emits. On phones only "Packages" is visible; the data is unchanged.
- **FAQPage:** the 11 visible answers match production word for word. Production marks 8 of the 11 for the search data (`includeInJSONLD: true`); keep that. Google stopped showing FAQ listings for all sites on May 7, 2026, so this data now serves accuracy, not a larger listing.
- **SoftwareSourceCode:** unchanged from production. The hero now states the licence (MIT), which that data already declares.
- **Dates:** one `<time datetime="2026-11-30">` in the Requirements panel ("Page updated"). The converter should emit the build or commit date, not this literal.
- **Code samples:** each line ends with a real line break in the HTML, so crawlers and AI tools read the samples as written.

## Converter needs

- No unsupported elements. SVG uses `svg`, `g`, `path`, `circle`, `text`.
- Generic attribute modifier: `pathLength`, `cx`, `cy`, `r`, `x`, `y`, `role`, `aria-*`, `tabindex`, `hidden`, `data-copy`, `datetime`.
- `<button type="button" hidden data-copy="…">` must not get a `display` utility class, or it would show without the script.
- Code samples: every line is `<span class="ln ln-N -mx-5 block px-5">…\n</span>` with the line break inside the span. Do not put line breaks between the spans (they would double the spacing).
- Install lines: the two `<span class="code-br"></span>` elements must stay empty and there must be no whitespace added inside the `<code>`.
- Classes that base.css targets: `ex`, `ex-p1` to `ex-p4`, `ex-g1` to `ex-g4`, `ex-line`, `ex-dot`, `ex-neg`, `ex-drop`, `ex-land`, `ex-late`, `tabs`, `t1` to `t3`, `tab-ind`, `tab-panel`, `trail`, `steps`, `step-1` to `step-3`, `ln`, `ln-1` to `ln-3`, `code-wrap`, `code-br`, `ripple`, `expand`, `depth`, `depth-line`, `depth-node`.

## Self-hosted files

- `copy.js` (1.4 KB, no dependencies) at `Resources/21-dev/static/copy.js`, loaded by `BasePage` with a deferred script tag. No change to `_headers.prod`. No integrity hash: `/static/*` is cached for a day, so a hash could lock returning visitors out after an edit.

## Site-level additions (suggested, not part of this page)

- Load `copy.js` in the page template and remove the inline `onclick` copy handlers from `CodeHeroSection`, `TabbedCodeBlock` and `InstallationSection`.
- Mark the current page in the site header (`aria-current="page"` plus a visible mark).
- `<meta name="color-scheme" content="light dark">` and `scroll-padding-top` for the sticky header.
- Page-to-page transitions: `@view-transition { navigation: auto; }` in the shared stylesheet. Chrome, Edge and Safari 18.2 support it; Firefox shows an ordinary page change.

## Facts to confirm

1. Confirm in a real browser that production's copy buttons do nothing today. My test used the header text from `_headers.prod` on a local page.
2. The FAQ answer "Is the API stable?" and the ZKP answer contain a long dash, and one answer says "seamless". They are production's wording and were kept for the word-for-word match.
3. Feature descriptions, the Xcode steps and the API card descriptions are still my rewrites of production's facts, and the features are reordered so the rail reads as a path.
4. "Page updated Nov 30, 2026" is today's date and must become a build-time value.
5. The Swift Package Index link comes from production's `sameAs` list; the sentence around it is mine.

## Review

Rendered at 360, 640, 768 and 1280: yes.

- `check_no_js.py`: `Checked 2 file(s): 0 error(s), 0 warning(s), 1 note(s).` The note flags "seamless" in a production FAQ answer.
- `contrast.py`: all pairs pass. New pairs: gray-700 on orange-100 9.00:1; the four code colours on the code background between 5.37:1 and 10.28:1, and at least 4.59:1 on a tinted line.
- `render_check.py` with one `--click` per explorer state and per extra tab: `0 errors, 0 warnings, 3 notes`. HTML 81.2 KB, built CSS about 36.6 KB, largest paint is the `<h1>`. axe-core was not run.
- Copy, tested in Chrome on the preview: the hero and Swift Package Manager buttons copy one line; each code button copies 12 lines; with scripts off, no button shows and the hints return.

**Specificity verdict:** unchanged. The hero and the rail are specific to this
package; the app ledger and API cards are plain on purpose.

**Found and fixed in this iteration:**
- P1: a tint built the way the sample builds it cost ten times more style work than a fading layer. Built as a layer.
- P2: production's comment grey fails contrast on the code background. Lightened.
- P2: label positions re-tuned for the new curve shape; equation label moved clear of the vertical-line example.
