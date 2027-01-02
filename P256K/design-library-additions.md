**Compile status: everything below compiled.** Each Swift interface block in this document is copied from a file that built under Swift 6.3 (Xcode 26.4.0, `swiftlang-6.3.0.123.5`) and passed `swift test` (1,367 tests in 156 suites, up from 1,196 in 135). Interface blocks show signatures with bodies removed; `{ get }` marks a computed property. Usage examples are shortened from the proof pages.

# Design library additions for 21.dev

Written Dec 1, 2026, against commit `50aaba5` of `github.com/21-DOT-DEV/websites` (the tip of `main` that day). All twenty additions were built and tested. Eighteen were also migrated into the site and checked on the generated pages. Items 4 and 12 were compiled and unit-tested but not migrated into the existing parts. Each specification states its own status.

## What this is

A proposal for what to add to the design library, the folder `Sources/DesignSystem` that holds the reusable page parts for the 21.dev website. It gives full specifications for the twenty additions that ranked highest, a ranked table of further ideas, and a report on each of the library's seven folders, including what to remove or merge.

The site is not written in HTML. It is a Swift program that writes HTML files when it runs. It uses Slipstream, a Swift library for describing HTML, and Tailwind, a tool that turns short class names such as `px-6` into CSS. Several ideas below depend on that arrangement.

### How to read the evidence

Every claim carries one of three labels.

- **Measured**: I ran something and counted the result. The command is in the appendix. **Tree-verified** is a kind of measurement: I read the roles, names and states that Chromium computes for assistive technology.
- **Read**: I read it in a source file and cite the file and line. Line numbers are those at commit `50aaba5`, before any change.
- **Inferred**: my judgment. Effort estimates and benefit scores are always inferred.

Two names recur. **WCAG** is the W3C's Web Content Accessibility Guidelines, version 2.2; its success criteria are numbered (such as 2.1.1) and graded A (the minimum), AA or AAA. **axe** is axe-core, an open-source scanner that tests a rendered page against those criteria and names each test as a rule, such as `link-name`.

### What I could not do

- **Listen with a screen reader.** I could not run VoiceOver. Screen reader claims are tree-verified only. Nobody has listened to these parts.
- **Test in Safari or Firefox.** Browser results are from headless Chromium only.
- **Measure real visitors.** Costs are lab numbers: bytes, and timings in headless Chromium on one machine.
- **Read every line of Slipstream myself.** Slipstream has 329 Swift files. Two reader agents read 311 of them in full (every source file) at the pinned revision `752bf91` and returned inventories; the 18 documentation files were not read. I read in full only the files a proposal depends on.
- **Measure any effect on search results.** Item 16 and row 21 change what crawlers are given. Whether that helps is inferred.
- **Build under every language.** I built under three time zones and in German. The second review also built in Arabic, which showed a fault outside this library (item 10).

## At a glance

| Rank | Addition | Folder | What it fixes | Status |
|---|---|---|---|---|
| 1 | Accessibility modifiers | `Utilities/` (new) | Icon links have no name on all 8 pages | Built, tested, browser-verified |
| 2 | `NavigationMenu` | `Components/` | The phone menu cannot be opened from the keyboard | Built, tested, browser-verified |
| 3 | `IconRole` | `Icons/` | None of the 63 icons says whether it is decoration or content | Built, tested, browser-verified |
| 4 | `PageSection` | `Layouts/` | One column layout is hand-written in 10 places, with a dead value in each | Built, unit-tested, not migrated |
| 5 | `InlineText` | `Foundations/` | Six links inside sentences are marked by colour alone; three show a stray space | Built, tested, migrated, browser-verified |
| 6 | `PageShell` | `Layouts/` | No page has a main landmark or a skip link | Built, tested, browser-verified |
| 7 | `PageAudit` | `Audit/` (new) | Nothing stops these defects coming back; 9 tests currently assert them | Built, tested, switched on in the site build |
| 8 | `ClassAudit` | `Audit/` | Four class names on the site have no CSS rule and nothing reports them | Built, tested, run on the generated site |
| 9 | Motion values and a reduced-motion rule | `Tokens/` | 157 animated elements ignore the visitor's reduced-motion setting | Built, tested, migrated, browser-verified |
| 10 | `CalendarDate` | `Models/` | A post's published date depends on the build machine's time zone and language | Built, tested, migrated, compared across zones |
| 11 | `ContrastAudit` | `Audit/` | Nothing checks text contrast until a browser scan | Built, tested, run on the generated site |
| 12 | `ColorToken`, `Surface`, `ForegroundRole` | `Tokens/` | 162 colour literals; text fails contrast on 7 of 8 pages | Built, unit-tested, 40 pairs browser-verified, not migrated |
| 13 | `CopyButton` | `Components/` | All 5 copy buttons are dead on the live site | Built, tested, browser-verified |
| 14 | `TextStyle` | `Foundations/` | Text style is written inline 50 times in 26 combinations | Built, tested, 22 of 50 migrated with identical output |
| 15 | `ExternalLink` | `Components/` | 65 links open a new tab with no `rel` and no warning | Built, tested, migrated, tree-verified |
| 16 | `BreadcrumbTrail` | `Models/` | 4 pages publish breadcrumb data and show no trail | Built, tested, migrated, browser-verified |
| 17 | `Card` | `Components/` | Six cards are built by hand in six files | Built, tested, migrated, output unchanged |
| 18 | `PackageFacts` | `Models/` | The package version is typed four times in two files | Built, tested, migrated, output unchanged |
| 19 | `WordmarkIcon` | `Icons/` | Eight icon files are identical but for one word | Built, tested, migrated, output unchanged |
| 20 | `CodeBlock` | `Components/` | On a phone, code lines are cut off and the copy button is off-screen | Built, tested, migrated, browser-verified |

The table shows the site before and after everything except the unmigrated items 4 and 12 was applied in a proof copy (**measured**). The first six rows are failing elements counted by axe and summed over the 64 combinations:

| Check (8 pages × 4 widths × light and dark = 64 combinations) | Before | After |
|---|---|---|
| Links with no accessible name | 304 | 0 |
| Buttons with no accessible name | 16 | 0 |
| Pages with no main landmark | 64 | 0 |
| Content outside any landmark | 680 | 0 |
| Heading level skipped | 24 | 0 |
| Text below 4.5:1 contrast | 294 | 286 (no colour changed; item 12 is not migrated) |
| Copy buttons that work under the production security header | 0 of 5 | 5 of 5 |
| Links inside sentences that are underlined | 0 of 6 | 6 of 6 |
| New-tab links with no `rel` | 65 | 0 of 73 |
| Animated elements that ignore the reduced-motion setting | 157 | 0 |
| Pages wider than a 320px screen | 2 | 0 |
| Class names with no CSS rule | 4 | 0 |
| Output files that differ between three time zones, or under a German locale | 2 | 0 |
| Code that cannot be reached at 320px, of 340px | 68px | 0 |
| Tests | 1,196 pass | 1,367 pass |

The contrast count fell by 8 because item 5 turned two elements of one failing sentence into one. No failing colour was changed. The time-zone row holds for the zones and the one language I tried; an Arabic locale still changes every page, through Slipstream and not through this library (item 10).

The cost was 505 bytes of compressed HTML per page on average, 568 bytes of compressed CSS, and one 530-byte script on one page.

## The audit

All counts are **measured** at commit `50aaba5` unless marked otherwise.

### Size and use

The library has 82 Swift files and 5,362 lines. The site that uses it, `Sources/21-dev`, has 14 files and 1,931 lines and produces 8 HTML pages.

| Folder | Files | Public declarations | With no test that names them |
|---|---|---|---|
| `Components/` (page parts) | 27 | 36 | 19 |
| `Foundations/` (text elements) | 9 | 11 | 6 |
| `Icons/` (SVG drawings) | 28 | 28 | 24 |
| `Layouts/` (page skeletons) | 1 | 1 | 0 |
| `Models/` (data passed to parts) | 14 | 20 | 10 |
| `Models/Schema/` (search-engine data bridges) | 1 | 0 (one extension) | 0 |
| `Tokens/` (named values) | 2 | 3 | 3 |

Sixty-two of 99 public declarations are never named in a test.

### Named values

- **Colour.** There are 103 typed colour literals such as `.palette(.gray, darkness: 700)` (Slipstream's way to write Tailwind's `gray-700`), using 17 distinct colours. A further 59 colour class names sit inside strings, 44 of them distinct. That is 162 literals and no named colour. Gray accounts for 96 and orange for 24.
- **Hex colours.** There are 97, of which 88 are inside icon drawings. The 9 outside icons are the code panel background `#1c1e28` (twice), the active tab colour `#ea580c` (twice), four syntax colours, and the browser theme colour `#ffffff` in the site's settings.
- **Spacing.** There are 151 typed spacing values using 13 distinct sizes (0, 4, 8, 12, 16, 20, 24, 32, 48, 64, 80, 128 and auto), plus 38 spacing classes in strings.
- **Durations.** Transitions use three durations (150, 200 and 300 ms) written four different ways. No rule responds to the reduced-motion setting: with it switched on, 157 of 1,132 elements across the 8 pages still carry a transition (63 of 594 on the P256K page). Eleven of them rotate and three grow; the rest fade a colour.
- **Raw class strings.** `ClassModifier` (Slipstream's escape hatch for writing Tailwind class names as a plain string) is called 78 times in the library and twice in the site. It carries 277 class names, 164 distinct. Eight strings are repeated verbatim; one is a 16-class icon tile copied between `CardGrid.swift:40` and `FeaturesGrid.swift:30` (two card grids).
- **The existing tokens.** `MaxWidth` (an enum of five column widths) returns class strings and is used 5 times, while 7 other places use Slipstream's typed `frame(maxWidth:)` and 3 write the class by hand. `CardStyle` (three card looks) is implemented in one file. `ButtonStyle` (two button looks) returns a class string.

### Text styles

Font size is set 62 times and font weight 37 times. Looking at each run of size, weight and colour applied together, there are 50 such runs and 26 distinct combinations. The commonest is 36px bold `gray-900`, written 7 times in 4 files.

### Layouts

- **One column pattern, ten copies.** The chain "16px side padding, 24px from the small breakpoint, 32px from the large breakpoint, a maximum width, centred" appears 10 times: 6 in the library and 4 in page files. Nine have all three steps; `SectionIntro.swift:103` (the titled-section part) stops at two.
- **Its first value is dead.** Slipstream writes no prefix for its `small` breakpoint (**read**: `TailwindCSS/Condition.swift:83`), so the output is `px-4 px-6` and the 24px value always wins. At 320px wide the padding is 24px, not the 16px the code comments describe.
- **No page has a main landmark.** All 8 pages have zero `<main>` elements and zero `<footer>` elements. The footer part is a `<div>`.
- **Every page repeats its skeleton.** Each of the 8 page files calls `BasePage` (the one layout, which writes `<html>`, `<head>` and `<body>`) with the same four or five site-wide arguments and then places the header and footer by hand.

### Parts

- **Icon links have no name.** `accessibilityLabel(_:)` (a Slipstream modifier) writes an `alt` attribute (**read**: `W3C/Attributes/View+accessibilityLabel.swift:12`). On a link that is invalid and names nothing. Three footer links on every page, and 14 more on the P256K page, have no accessible name by axe's count. Chromium computes a name for seven of the 14 from the word drawn inside the icon.
- **The phone menu cannot be opened from the keyboard.** Below 768px the menu is a checkbox with `display: none` (**read**: `SiteHeader.swift:168`). At 320px the Tab key goes from the logo straight to the page content.
- **The current-page mark is a dead class.** `SiteHeader.swift:202` (the header part) always marks the first link as current, and marks it with a CSS class named `aria-current-page` that has no rule.
- **Copy buttons are dead on the live site.** Three files build the button with an inline `onclick` script. The site's security header forbids inline scripts. On Dec 1, 2026 the live page served 5 such buttons and that header. In the browser, under the same header, clicking left the clipboard unchanged.
- **Tabs show no focus.** The focused control is a 1×1 pixel radio button and its label has no focus style.
- **Section titles are not headings.** `SectionIntro.swift:82` (the titled-section part) renders the title as a paragraph. Five section titles on the P256K page are absent from the heading outline.
- **Raw HTML strings.** There are 8 uses of `RawHTML` (Slipstream's way to emit an unescaped string): `Breadcrumb.swift:51`, `CodeHeroSection.swift:479` and six in `BasePage.swift:124-149`. Seven insert caller-supplied values without escaping them; only `BasePage.swift:149` escapes. The ones that carry free text are `Breadcrumb.swift:64`, `CodeHeroSection.swift:466`, and `BasePage.swift:129` and `:132`.
- **Unused parts.** `Breadcrumb` (a trail of links) is used by no page, although 4 pages publish breadcrumb data for search engines. Four icons are used nowhere.
- **Links inside sentences rely on colour.** Six on the P256K page are not underlined and differ from the text around them by 2.70:1 or less. Three are followed by a stray space before the full stop.
- **New-tab links carry no `rel`.** 65 across the 8 pages.
- **Six cards are built by hand** in six files, with two corner sizes, three fills and five paddings.
- **Eight icon files are one file.** They draw a name as text and differ only in the name: 328 lines.

### What the generated pages show

- **Text contrast** fails on 7 of 8 pages, with eight distinct failing colour pairs by axe's count. A ninth, five labels drawn as gradient text, is worse than any of them at 1.92:1; axe marks it for review and does not count it (item 11). The worst are `slate-400` on white at 2.56:1 and white on the orange primary button at 2.80:1. The requirement is 4.5:1.
- **Dark mode is half on.** One part, `CardGrid`, carries `dark:` classes. With the system in dark mode, 12 of 594 elements change colour and the rest of the page stays light. Three paragraphs end up at 1.43:1.
- **Narrow screens overflow.** At 320px the P256K page is 355px wide and the blog list is 327px wide. On the P256K page twelve elements run past the edge, in the sponsor row and the logo grid. On the blog list it is the row of tags.
- **Code is cut off on a phone.** At 320px the code inside the first panel is 340px wide and the panel shows 272px of it, with no way to scroll. The panel does not widen the page; it hides the rest.
- **The output depends on the machine that builds it.** The blog post's published timestamp changes with the machine's time zone, and the visible date on two pages changes with its language.
- **Class names are a fifth of the HTML.** Class attributes are 33,768 of 152,742 bytes (22%).
- **Four class names have no CSS rule**: `aria-current-page`, `fill-opacity-100`, `fill-orange` and `shadow-3xl`.

### What the change history shows

The repository has 91 commits, from Jul 26, 2024 to Nov 24, 2026. Thirty-seven touch a Swift file in the library or the site.

| Most-changed files | Commits |
|---|---|
| `Sources/21-dev/Pages/Packages/P256K.swift` (the product page) | 21 |
| `Sources/21-dev/SiteGenerator.swift` (the program's entry point) | 17 |
| `Sources/21-dev/Pages/Blog/BlogListingPage.swift` | 13 |
| `Sources/DesignSystem/Layouts/BasePage.swift` | 12 |
| `Sources/21-dev/Pages/Blog/BlogPostPage.swift` | 12 |

- **`BasePage` changes with every page.** It changed in the same commit as the blog list, blog post and P256K pages 8 times each. Three commits each touched 8 page files to add one `<head>` feature.
- **The foundations do not change.** `Tokens/`, `Foundations/` and `Icons/` were last touched on Jan 25, 2026 by a copyright-header commit. Commits touching each folder: `Components/` 13, `Layouts/` 12, `Models/` 10, `Icons/` 4, `Models/Schema/` 4, `Foundations/` 2, `Tokens/` 2.
- **The tests assert the defects.** When I fixed the unnamed links and the dead class, 9 existing tests in 4 suites failed. They check for `alt="GitHub"` on a link, for the class `aria-current-page`, and for the old menu's CSS.

### What Slipstream allows

These limits shape every proposal. All are **read** from the pinned source unless marked.

- **No accessibility attributes.** There is no typed `aria-*` or `role`. The generic route is `AttributeModifier` (a modifier that sets any attribute by name).
- **No conditional raw classes.** `ClassModifier` takes no condition. The typed modifiers can write a focus-visible outline's width and colour, but not its offset, and they cannot express grids, gradients or `sr-only`. (An earlier version of this line said they could not write a focus-visible outline at all. They can; I checked when writing the section on Slipstream changes.)
- **No custom colours.** `Color` accepts only Tailwind's fixed palette.
- **`Button(action:)` writes an inline `onclick`**, and no button can be given `type="button"` through the typed interface.
- **Component CSS is dropped in at least three places** (**measured**). A part can contribute CSS to the site stylesheet through `StyleModifier` (a Slipstream protocol). That CSS is lost when the part sits under `.environment(...)`, inside a `Link` or inside a `Button`. It survives inside Slipstream's `DocumentMain` (`<main>`), `Section`, `Details`, `Header`, `Footer` and `Navigation` elements and inside generic wrapper parts.
- **A class containing `&` never gets CSS** (**measured**). Slipstream writes `&` in a class attribute as `&amp;`, and Tailwind scans the HTML text, so a class such as `[&::-webkit-details-marker]:hidden` produces no rule. **Inferred:** the same applies to the eight classes beginning `[&_` in `Callout.swift:67` (the note-box part), which no page renders today.
- **Numbers are formatted in the build machine's language** (**read**, and **measured** by the second reviewer). `W3C/Elements/DocumentMetadata/Viewport.swift:126` and `TailwindCSS/Size.swift:23` use a `NumberFormatter` with no locale. Built in Arabic, every page's viewport tag carries an Arabic digit.

## How the twenty were chosen

Score = reach × benefit × confidence ÷ effort.

- **Reach**: how many of the 8 generated pages the item changes, checks, or now draws through new code with the same result. An item that affects only a generated text file would count as one. **Measured** for the eighteen migrated items. For items 4 and 12 it is **inferred** from where the pattern occurs: the footer carries the gutter chain and typed colours on all 8 pages.
- **Benefit** (**inferred**, by this rule): 8 removes a measured failure of a WCAG Level A criterion or restores a function that is broken on the live site; 5 removes a measured Level AA failure or unblocks a roadmap phase; 3 stops a class of defect recurring or removes 10 or more measured duplicates; 2 is consistency only; 1 is cosmetic or unproven. Where the worst failure exists on fewer pages than the item reaches, I scored both readings and kept the higher.
- **Confidence**: 1.0 built, tested and exercised on the generated site here; 0.8 the problem is measured here but the fix is not migrated, or not built; 0.5 the problem is only read, or the benefit cannot be measured here.
- **Effort**: days for a maintainer including review (**inferred**). For the nine built items that came from the previous version's table (8, 9, 14 to 18, 20 and row 21) the estimates are the ones made before they were built, so that building them could not flatter their score.

Three rules sit beside the score. The twenty are additions: each adds at least one public type or function, and repairs to existing parts are listed under their folder. Ties go to the higher benefit, then to the lower effort, then to the order of the folders from the bottom up. And nothing is ranked that was not at least compiled, except in the further-ideas table.

| Rank | Addition | Reach | Benefit | Confidence | Effort | Score |
|---|---|---|---|---|---|---|
| 1 | Accessibility modifiers | 8 | 8 | 1.0 | 0.5 | 128 |
| 2 | `NavigationMenu` | 8 | 8 | 1.0 | 1 | 64 |
| 3 | `IconRole` | 8 | 3 | 1.0 | 1 | 24 |
| 4 | `PageSection` | 8 | 3 | 0.8 | 1 | 19.2 |
| 5 | `InlineText` | 1 | 8 | 1.0 | 0.5 | 16 |
| 6 | `PageShell` | 8 | 3 | 1.0 | 1.5 | 16 |
| 7 | `PageAudit` | 8 | 3 | 1.0 | 1.5 | 16 |
| 8 | `ClassAudit` | 8 | 2 | 1.0 | 1 | 16 |
| 9 | Motion values and rule | 8 | 1 | 1.0 | 0.5 | 16 |
| 10 | `CalendarDate` | 2 | 3 | 1.0 | 0.5 | 12 |
| 11 | `ContrastAudit` | 8 | 3 | 1.0 | 2 | 12 |
| 12 | `ColorToken` | 8 | 5 | 0.8 | 3 | 10.7 |
| 13 | `CopyButton` | 1 | 8 | 1.0 | 1 | 8 |
| 14 | `TextStyle` | 8 | 3 | 1.0 | 3 | 8 |
| 15 | `ExternalLink` | 8 | 1 | 0.5 | 0.5 | 8 |
| 16 | `BreadcrumbTrail` | 4 | 3 | 0.5 | 1 | 6 |
| 17 | `Card` | 4 | 2 | 1.0 | 1.5 | 5.3 |
| 18 | `PackageFacts` | 1 | 2 | 1.0 | 0.5 | 4 |
| 19 | `WordmarkIcon` | 1 | 2 | 1.0 | 0.5 | 4 |
| 20 | `CodeBlock` | 1 | 5 | 1.0 | 2 | 2.5 |

**Five items share a score of 16.** They are separated only by the tie rule, so their order among themselves means little. The same is true of the three at 8.

**Rank is not importance.** Item 9 outranks item 12 because it is cheap and touches every page, not because reduced motion matters more than contrast. Item 12 is the only one that removes the last failing scanner rule, and item 11, which also outranks it, only guards what item 12 fixes. Read the benefit column before the rank.

**The line at twenty is thin.** Item 20 scores 2.5 and row 21 scores 2. The gap rests on two judgment calls: `CodeBlock` gets a 5 for a measured Level AA fault, and the FAQ feed gets a 2 because it removes eight retyped answers and no measured defect. Items 18 and 19 are scored 2 on the same reading. A reader who would give the feed a 3 for preventing drift should give item 18 a 3 as well, and would then swap 20 and 21. Treat the two as interchangeable.

**Item 3's score was corrected in the first review.** Its Level A failure, 14 unnamed logo links, is on one page; on the other seven it hides decorative images. The two readings are 1 × 8 = 8 and 8 × 3 = 24. I first scored it 8 × 8 = 64.

**Scores that moved since the previous version.**

- `TextStyle` rose from 6.4 to 8 because 22 call sites were migrated, which lifts its confidence from 0.8 to 1.0.
- The dead-class rule rose from 12.8 to 16 for the same reason, and so did the motion values. Their benefits are unchanged.
- `PackageFacts` fell from 6.4 to 4: its reach is one page, not two.
- `BreadcrumbTrail` stays at 6. It is built and on four pages, but its benefit is to navigation and search, which I cannot measure here, so its confidence stays 0.5. `ExternalLink` stays at 8 on the same reasoning.
- `Card` rose from 4.3 to 5.3 and `CodeBlock` from 2 to 2.5, both on confidence.
- The FAQ feed fell from 2.4 to 2. Its benefit was 3 and is now 2, so that it is scored by the same reading as items 18 and 19. That drop is what puts it at 21 and `CodeBlock` at 20; the second review asked for the three to be scored by one rule.

**The list assumes Slipstream as it is today.** Several items work around something Slipstream does or lacks. "If Slipstream changes first", near the end, says which items shrink or leave the twenty if the fork is changed instead.

**Build order differs from rank.** Build bottom-up, and switch each audit on only after the items it checks:

1. Named values and utilities: 1 (modifiers), 12 (colour), 9 (motion).
2. Data: 10 (dates), 18 (package facts), row 21 (FAQ feed), and the model and bridge of 16 (breadcrumb trail).
3. Text: 14 (text styles), 5 (inline text).
4. Layouts: 4 (section), 6 (shell). Item 16's visible trail goes on the pages after this step, because it sits in item 4's column.
5. Icons: 3 (roles), 19 (wordmark).
6. Parts: 15 (external link), 2 (menu), 17 (card), 13 (copy button), 20 (code view).
7. Audits: 7 (structure), 8 (classes), 11 (contrast, as a gate only after item 12).

## 1. Accessibility modifiers

**Status:** compiled, 7 tests, used by items 2, 3, 5, 6, 13, 15, 16 and 20, browser-verified. New file `Sources/DesignSystem/Utilities/View+Accessibility.swift` (77 lines).

### Problem

- **Measured.** Links with no accessible name: 3 on every page, 17 on the P256K page (axe rule `link-name`, 304 failing elements over 64 combinations). The audit found 32 `alt` attributes on elements that cannot take one.
- **Read.** Slipstream has no `aria-*` or `role` modifier. Its `accessibilityLabel(_:)` writes `alt`. The library calls it on links at `SocialLinkView.swift:25` (the icon link part) and `SiteFooter.swift:156` (the footer).
- **Read.** The library sets `aria-label` exactly once, at `Breadcrumb.swift:53`, through the long form `.modifier(AttributeModifier("aria-label", value: "Breadcrumb"))`.
- **Read.** The only focus style is `focus:ring-2` inside the string returned by `ButtonStyle` in `StyleTokens.swift:21` (the button token). It shows on mouse clicks as well as keyboard focus.

The folder `Utilities/` does not exist. The project rulebook names it at `Development/constitution.md:139`: "MUST use shared utilities from `Sources/DesignSystem/Utilities/`".

### Interface

```swift
public enum AriaCurrent: String, Sendable {
    case page, step, location, date, time
}

public enum FocusRing: Sendable {
    case standard
    case onDark
    public var classNames: Set<String> { get }
}

extension View {
    public func ariaLabel(_ label: String) -> some View
    public func ariaLabelledBy(_ id: String) -> some View
    public func ariaHidden() -> some View
    @ViewBuilder public func ariaCurrent(_ value: AriaCurrent?) -> some View
    public func visuallyHidden() -> some View
    public func visuallyHiddenUntilFocused() -> some View
    public func focusRing(_ ring: FocusRing = .standard) -> some View
}
```

`ariaCurrent(nil)` writes nothing. `visuallyHidden()` adds Tailwind's `sr-only` class, which hides text from sight but not from screen readers.

### States

These are attributes and classes, so they have no states of their own. `focusRing()` draws only in the `:focus-visible` state, which browsers apply to keyboard focus and not to mouse clicks.

### Keyboard and screen reader behaviour

- **4.1.2 Name, Role, Value (A)** and **2.4.4 Link Purpose (A).** `ariaLabel` gives an icon-only link or button its name. Tree-verified: the footer link reads as `link "GitHub"` where it was an unnamed link. With item 15 applied it reads `link "GitHub (opens in a new tab)"`.
- **2.4.7 Focus Visible (AA).** `focusRing()` draws a 2px solid outline, offset 2px. Measured on every element that uses it.
- **1.4.11 Non-text Contrast (AA).** The ring colour is `blue-600` (`#2563eb`). Its contrast against each surface in use today: white 5.17, `gray-50` 4.95, `orange-50` 4.87, `gray-100` 4.70, `gray-900` 3.43, the code panel `#1c1e28` 3.21. All pass the 3:1 minimum.
- **Two limits of that colour.** It fails on `gray-800` at 2.84, which item 12 proposes as a dark-mode surface, so dark mode needs a second ring value; `blue-400` gives 5.77 there and 6.98 on `gray-900`. That value now exists as `FocusRing.onDark`. It was added for the code panel (item 20), where it measures 6.53:1 against 3.21:1 for the standard ring. And it has the same luminance as `orange-700` (1.00:1), item 12's button fill. The 2px offset keeps the ring on the surrounding surface, not on the fill.
- **2.5.3 Label in Name (A).** Do not put `ariaLabel` on an element that also shows text. The proof found this the hard way: labelling a link whose icon draws the same word made axe report a mismatch on 7 icon links. The fix was hidden text (`visuallyHidden()`) instead of a label.

### Named values

`blue-600` for the ring and `blue-400` on dark panels, 2px width, 2px offset. When item 12 lands the ring colours become tokens.

### Tests

`Tests/DesignSystemTests/Utilities/AccessibilityModifierTests.swift` renders through `TestUtils.renderHTML` (the shared helper that turns a part into an HTML string). It covers: the attribute is `aria-label` and never `alt`; quotes in a label are escaped; `ariaCurrent` writes each value and nothing for `nil`; the ring uses only `focus-visible:` classes; the modifiers survive inside a full `BasePage`. Changing `ariaLabel` to write `alt` made 12 assertions fail.

### Migration

1. Add the file. Nothing breaks.
2. Replace `accessibilityLabel` with `ariaLabel` in `SocialLinkView.swift:25`. (Item 15 later moves this label into `ExternalLink`'s `name` parameter.) This breaks 4 tests in `SocialLinkViewTests.swift` and 2 assertions in `SiteFooterTests.swift`, all of which assert `alt="…"` on a link. Change them to assert `aria-label`.
3. Remove `accessibilityLabel("Contact Us")` at `SiteFooter.swift:156`. Breaks 1 assertion. See "Removals" under `Components/` for the email link.
4. Keep `accessibilityLabel` on `Image` at `SiteFooter.swift:191`, where `alt` is correct.

### Stop rule

Do not build this if Slipstream gains typed ARIA modifiers first; use those. Check with `grep -rn '"aria-' .build/checkouts/slipstream/Sources`, which returns nothing today. The fork is the project's own, so adding them upstream is the better home and this file is the interim.

## 2. NavigationMenu

**Status:** compiled, 12 tests, wired into `SiteHeader` and all 8 pages, browser-verified at 4 widths in light, dark and reduced motion. New file `Sources/DesignSystem/Components/NavigationMenu.swift` (167 lines).

### Problem

- **Measured.** At 320px the Tab key never reaches the menu button. The sequence is logo, then the first link in the page body. The three header links cannot be reached without a pointer.
- **Read.** The button is a checkbox hidden with `display: none` (`SiteHeader.swift:167-168`), and its label is the character "☰" with no name (`SiteHeader.swift:169`).
- **Read.** `SiteHeader.swift:202` marks whichever link comes first as current, on every page. `SiteHeader.swift:270` writes that mark as a class, `aria-current-page`. **Measured:** no CSS rule matches it and no page carries a real `aria-current` attribute.
- **Read.** The header's menu needs its own CSS, delivered through `StyleModifier`, using the `:has()` selector (`SiteHeader.swift:74`).

### Interface

```swift
public struct NavigationMenu: View, StyleModifier {
    public enum Collapse: Sendable {
        case never
        case belowMedium
    }

    public init(
        links: [NavigationLink],
        currentPath: String? = nil,
        label: String = "Main",
        menuLabel: String = "Menu",
        collapse: Collapse = .belowMedium
    )

    public static func isCurrent(_ href: String, currentPath: String?) -> Bool
    public var style: String { get }
    public var componentName: String { get }
}
```

`NavigationLink` is the library's existing model for a title, a destination and an external flag. `SiteHeader` gains one parameter, `currentPath: String? = nil`, and passes it through.

It renders a `<nav aria-label="Main">` holding two things: a `<ul>` of links shown from 768px, and below that width a `<details>` element whose `<summary>` is the menu button and whose content is the same links. `<details>` is the browser's built-in show-and-hide element. There is no script. `style` contributes one CSS rule, which hides the triangle Safari draws on a `<summary>`.

**Behaviour worth knowing.**

- An empty `links` array renders nothing: no landmark and no button.
- `isCurrent` compares paths after dropping one trailing slash. A path with a query string, a fragment or `index.html` does not match. A blog post marks no link, because no link points at it.
- Two links with the same destination are both marked current.
- The external Docs link is written twice, so each page gains one more new-tab link with no `rel` (65 rises to 73 across the site; see item 15).

### States

| State | What changes |
|---|---|
| Wide (768px and up) | Link row visible, disclosure not rendered (`display: none`) |
| Narrow, closed | 44×44px button visible, links not rendered |
| Narrow, open | The links appear below the button as part of the header, each 224×44px. The header grows from 117px to 266px and the page moves down by the same amount. The header stops being sticky and scrolls away with the page |
| Link, hover | Text `orange-700` (5.18:1 on white) |
| Link, keyboard focus | 2px `blue-600` outline |
| Link, current page | `aria-current="page"`, text `gray-900`, weight 600, underlined |
| Reduced motion | No difference; the only transition is a colour fade |

### Keyboard and screen reader behaviour

- **2.1.1 Keyboard (A).** Measured at 320px: Tab reaches the button; Enter or Space opens it; Tab then visits Blog, P256K, Docs; Space on the button closes it.
- **4.1.2 Name, Role, Value (A).** Tree-verified: Chromium exposes the button as a disclosure named "Menu" with `expanded=false`, then `expanded=true` after activation. Closed, the links are absent from the tree.
- **1.4.1 Use of Color (A).** The current link is marked by weight and underline as well as colour.
- **2.4.7 Focus Visible (AA).** Outline measured as `solid 2px rgb(37, 99, 235)` on the button and on each link.
- **2.4.11 Focus Not Obscured (Minimum) (AA).** Measured at 320×568, tabbing forward and back through the P256K page: 0 of 109 focus stops are fully covered by the header with the menu closed, and 0 of 101 with it open. It took three changes to get there. Two were found in the first review: the page root gets `scroll-pt-32` (a scroll offset of 8rem) in `BasePage.swift`, and `SiteHeader` gets `max-md:has-[details[open]]:static` so the header is not sticky while the menu is open. Before those the reviewer measured 2 of 24 covered when closed and 13 of 24 when open. The third was found when item 16 put breadcrumb links at the top of the page. The open panel was drawn over the page and covered them: 7 of 101. The panel is now ordinary content inside the header, so opening it pushes the page down and it cannot cover anything. Measured on five pages: the open panel never overlaps `<main>`. The second reviewer repeated the walk on all 8 pages at 320, 375 and 767px and found no covered stop.
- **2.5.8 Target Size (Minimum) (AA).** Button 44×44, panel links 224×44 at 320px.
- **1.4.3 Contrast (Minimum) (AA).** Link text 10.31:1, current 17.74:1, hover 5.18:1.
- **3.2.3 Consistent Navigation (AA).** One list feeds both layouts, so the order cannot differ.
- **Not done: nothing closes the panel except the button.** Escape, a click outside and moving focus away all leave it open. `<details>` has no such behaviour and adding it needs a script. WCAG does not require it.

### Named values

`gray-700`, `gray-900`, `orange-700`, white, `gray-200` border, the focus ring from item 1, 44px target, 768px breakpoint, 8rem scroll offset.

### Tests

`NavigationMenuTests.swift`: one named `<nav>`, two lists, one `<details>`, no `<input>`, `<label>`, `onclick`, `<script>` or `&amp;`; `isCurrent` over 7 path pairs and three non-matching forms; exactly the current link is marked; titles are escaped; an empty list renders nothing; inside `SiteHeader` inside `BasePage` no inline handler appears. Making `isCurrent` always return true failed 7 assertions; swapping `<details>` for a `<div>` failed 1.

### Migration

1. Add `NavigationMenu.swift`.
2. In `SiteHeader.swift`, delete the three private views `SiteHeaderMobileToggle`, `HeaderNavigationLinks` and `HeaderNavigationLink`, delete the header's own `StyleModifier` CSS, add `currentPath`, and add the `max-md:has-[details[open]]:static` class. The `max-md:` part limits it to widths below 768px. Without it, a menu opened on a narrow window and left open stopped the header being sticky after the window was widened; the second review found that, and it is fixed and re-measured. Put the logo and the menu in the same grid cell, so the open panel can run the full width under the logo row while the logo stays clickable.
3. Add `scroll-pt-32` to the `<html>` element in `BasePage.swift:190`.
4. In `Sources/21-dev/Shared/SiteDefaults.swift` (the site's shared settings) turn `static let header` into `static func header(currentPath:)`. Five page files pass their path; the three 404 pages pass none.
5. The file in `proof.patch` is the final one and also uses items 9, 14 and 15. The version that needs only item 1 is in `steps/0001`.
6. Three tests break: `SiteHeaderTests` "first navigation link is automatically marked as active" and two in `CSSCollectionTests.swift` that look for the old menu's CSS by name. Rewrite the first to pass a path and update the other two.

**Why a parameter and not the environment.** Slipstream has an environment for passing values down the tree, which would avoid touching the page files. **Measured:** anything placed under `.environment(...)` loses its component CSS, so tabs and accordions on that page would break.

### Cost

No script. At 320px the header is 117px tall where it was 109px, because the button is 44px. HTML grows because the links are written twice with long class lists. In an intermediate build holding only items 1 to 3, an ordinary page gained 186 bytes compressed (2,268 raw) and the stylesheet 62 bytes; that build is not in the patch, so only the final totals in the appendix can be reproduced. Toggling the menu completed within two frames (33 ms, the floor of the method) in 30 runs; that timing is from before the panel became part of the page flow and was not repeated. Closed, the logo, the button and the wide links sit at the same pixel positions at 320, 768, 1024 and 1440px as they did before that change (**measured**).

**What a sighted visitor sees differently at wide widths.** The hover colour of a link is `orange-700` where it was `orange-500`. Nothing else: the second review found that this part had dropped the wider spacing the old links had from 1024px, which moved all three by up to 71px. The spacing is restored, and at 1440px the links now measure within 1px of the reviewer's figures for the unmodified site.

### Stop rule

Do not build the disclosure half if the owner accepts links that are always visible; three short links do not need a menu. I did not verify that layout properly. I simulated it by injecting CSS, not by rendering `collapse: .never`, and the reviewer found that `.never` as built puts Blog and P256K on the logo row and Docs alone beneath. `SiteHeader` also has no parameter to select it. Treat `.never` as unfinished. Build the disclosure when there are more links than fit beside the logo at 320px.

**Not verified in Safari.** The marker rule exists for Safari and I could not run Safari.

**Possible only with a build-time generator.** Each page is rendered once, with its path known, so the current-page mark is plain HTML. A design system that ships components to a browser application has to read the router's state while the page runs.

## 3. IconRole

**Status:** compiled, 6 tests, adopted by every icon, browser-verified. New file `Sources/DesignSystem/Icons/IconRole.swift` (32 lines); 28 icon files changed mechanically. Item 19 later merged eight of them into one, so 21 icons carry it in the final patch.

### Problem

- **Measured.** The 8 pages contain 63 `<svg>` elements. None has `aria-hidden`, `role` or a name. Chromium exposes each as an unnamed image.
- **Measured.** On the P256K page, 14 links contain only such an icon: 2 sponsor logos and 12 organisation logos. axe counts all 14 as unnamed. Chromium is more forgiving with seven of them: it takes a name from the word drawn inside the icon, doubled by its shadow copy, such as "Bitchat Bitchat".
- **Read.** No icon file sets any accessibility attribute. `GeyserLogo.swift:31` and `OpenSatsLogo.swift:32` (the two sponsor logos) wrap their drawing in a link that has no text.

### Interface

```swift
public enum IconRole: Sendable, Equatable {
    case decorative
    case informative(label: String)
}

extension View {
    @ViewBuilder public func icon(_ role: IconRole = .decorative) -> some View
}

// Every icon, for example:
public struct GitHubIcon: View {
    public init(_ role: IconRole = .decorative)
}
```

`.decorative` writes `aria-hidden="true"` and `focusable="false"` on the `<svg>`. `.informative(label:)` writes `role="img"` and `aria-label`. The default is decorative, so `GitHubIcon()` at an existing call site becomes hidden without edits.

### States

None. An icon is static.

### Keyboard and screen reader behaviour

- **1.1.1 Non-text Content (A).** Decorative icons leave the accessibility tree. Measured: 63 of 63 icons hidden after the change, 0 before.
- **2.4.4 Link Purpose (A)** and **4.1.2 (A).** A link that holds only an icon takes its name from the link, not the icon. `SocialLinkView` uses `ariaLabel`; the two sponsor logos name their own link "Geyser" and "OpenSats"; `IconGallery` (the logo grid) adds visually hidden text. With item 15 applied, the first two get that name through `ExternalLink` and it ends with the new-tab hint.
- **2.5.3 Label in Name (A).** Eight placeholder icons draw the organisation's name as SVG text. For those, `IconGallery` uses hidden text and not `aria-label`; see item 1.
- Icons take no focus. `focusable="false"` stops old browsers adding them to the Tab order.

### Named values

None.

### Tests

`IconRoleTests.swift` renders every icon (26 when it was written, 20 after item 19) and checks each has exactly one `aria-hidden="true"` on the root `<svg>`, that paths inside are untouched, that existing classes survive, and that the logo links and the two consumer parts are named. Removing `aria-hidden` from the decorative case failed 30 assertions, measured with 26 icons.

### Migration

1. Add `IconRole.swift`.
2. In each of 26 icon files, rename `body` to a private `glyph`, add the `role` property and initialiser, and add a `body` that returns `glyph.icon(role)`. A script did this in the proof.
3. Edit the two logo files by hand.
4. In `IconGallery.swift`, add `Span(item.title).visuallyHidden()` inside the link.
5. No existing test breaks. `CopyIconTests.swift` still passes.

### Stop rule

Do not build this if the icons move to image files referenced with `<img>`, where `alt` does the same job. Nothing in the roadmap proposes that.

## 4. PageSection

**Status:** compiled, 6 tests. Not migrated into the 10 call sites. One piece of it is in use and browser-tested: the `contentColumn(_:)` modifier carries item 16's breadcrumb trail on four pages. New file `Sources/DesignSystem/Layouts/PageSection.swift` (108 lines).

### Problem

- **Measured.** The gutter chain appears 10 times: `AboutSection.swift:81`, `BlogContent.swift:36`, `CodeHeroSection.swift:362`, `FeaturedPackageCard.swift:75`, `SectionIntro.swift:103`, `SiteFooter.swift:205`, and in the site at `BlogListingPage.swift:100`, `BlogPostPage.swift:142`, `P256K.swift:457` and `PackagesListingPage.swift:151`.
- **Measured.** Its 16px base never applies. Elements carrying both `px-4` and `px-6` compute to 24px at 320px.
- **Measured.** Column width is written three ways (5, 7 and 3 uses), and vertical padding on bands takes four values (64px 7 times, 128px twice, 48px twice, 80px once).
- **Measured.** Four sections on the P256K page carry an empty `id=""`, because `SectionIntro.swift:107` writes `.id(sectionId ?? "")`.
- **Read.** Two comments, at `AboutSection.swift:84` and `FeaturedPackageCard.swift:78`, say Slipstream has no max-width API. It has one, and `SiteHeader.swift:116` uses it.

### Interface

```swift
public enum ContentWidth: Sendable, CaseIterable {
    case reading    // 48rem
    case standard   // 56rem
    case wide       // 72rem
}

public enum SectionSpacing: Int, Sendable, CaseIterable {
    case compact = 48
    case regular = 64
    case spacious = 128
}

public struct PageSection<Content: View>: View {
    public init(
        width: ContentWidth = .standard,
        spacing: SectionSpacing = .regular,
        background: Slipstream.Color? = nil,
        id: String? = nil,
        @ViewBuilder content: () -> Content
    )
}

extension View {
    @ViewBuilder public func contentColumn(_ width: ContentWidth = .standard) -> some View
}
```

`contentColumn` is the column on its own: the gutters, a maximum width, centred. `PageSection` uses it, and so can anything that needs the column without a band around it.

It renders `<section class="py-16"><div class="px-6 lg:px-8 mx-auto max-w-4xl">…</div></section>`. The gutters are 24px and then 32px from 1024px. That is what the nine three-step chains actually produced, so those nine do not move. The tenth does: `SectionIntro` has no 32px step, so its five columns on the P256K page become 16px narrower from 1024px up. No `id` attribute is written for `nil` or an empty string.

### States

None. The gutter changes once, at 1024px.

### Keyboard and screen reader behaviour

A `<section>` with no name is not a landmark, so this adds nothing to a screen reader's landmark list. The fix to empty `id` attributes removes four invalid attributes; in-page links such as `#installation` keep working (**1.3.1 Info and Relationships (A)** is unaffected).

### Named values

Widths 48, 56 and 72rem. Vertical spacing 48, 64 and 128px. Gutters 24 and 32px. When item 12 lands, `background` takes a `Surface`.

### Tests

`PageSectionTests.swift`: default classes; one `max-w-*` class per width; one padding class per spacing; `id` written only when present; background on the band, not the column; a part with its own CSS still renders inside it within `BasePage`.

### Migration

Order matters because parts nest.

1. `SectionIntro.swift` first. It covers 5 sections and is the one place where pixels move (16px, from 1024px up). The empty `id` was fixed separately in the proof, as a one-line repair, so the audit gate could be switched on.
2. `AboutSection`, `FeaturedPackageCard`, `BlogContent`, `CodeHeroSection`, `SiteFooter`.
3. The four page files.
4. Then delete the `MaxWidth` token and its five `cssClass` uses; see `Tokens/`.

What breaks: tests that assert `px-4` (it disappears from the output), and the one 80px section (`CodeHeroSection.swift:366`), which must choose 64 or 128. `MarkdownRenderer.swift:23` (the blog's Markdown converter) wraps its output in `BlogContent`, and both blog pages wrap it again, so blog text has two nested columns today; decide which one stays.

### Stop rule

Do not build this if a screenshot comparison at 320, 768, 1024 and 1440px shows anything moving other than the five `SectionIntro` columns at 1024px and 1440px. The intent is "no other visual change"; a further difference means the old chain was doing something this does not. I did not run that comparison. If the 16px change is unwanted, give `PageSection` a fixed-gutter option before migrating `SectionIntro`.

## 5. InlineText

**Status:** compiled, 13 tests, used for all six links on the P256K page (the product page), browser-verified. New file `Sources/DesignSystem/Foundations/InlineText.swift` (147 lines).

### Problem

- **Measured** in the browser on the unmodified site. Six links sit inside sentences on the P256K page. None is underlined. Their colour, `orange-500`, is 2.70:1 against the `gray-600` text around five of them and 1.09:1 against the `slate-400` text around the sixth. A link that differs from its sentence only by colour needs 3:1 against that text or a second cue (WCAG failure F73). axe did not report it; I measured the computed styles directly.
- **Measured.** Three of the six are followed by a space before the full stop. The page reads "GitHub repository ." The live page has the same three (`curl`, Dec 1, 2026).
- **Read.** Each sentence is built from separate pieces: `Span("…")`, `Link("…")`, `Span(".")`, at `P256K.swift:233-238`, `:262-267`, `:270-281` and `:360-365` (the product page). Slipstream writes each piece on its own line, and a browser shows a line break between inline elements as a space.
- **Read.** Each call site sets the colour by hand and none sets an underline. The blog's links, which go through `Typography.Link` (the Markdown link part), are underlined; **measured**, 1 of 1.

### Interface

```swift
public struct InlineText: View {
    public enum Part: Sendable, Equatable {
        case text(String)
        case link(text: String, destination: String)
    }

    public let parts: [Part]
    public init(_ markdown: String, linkColor: Slipstream.Color? = nil)
    public init(parts: [Part], linkColor: Slipstream.Color? = nil)
    public var plainText: String { get }
    public static func parse(_ markdown: String) -> [Part]
}
```

Used like this:

```swift
InlineText("To get started, [Install via SPM](#installation). Read the [documentation site](https://docs.21.dev/).")
```

It renders one `<span>` holding the text and the links with nothing between them, so no space can appear. Only `[text](address)` is understood; `\[` writes a literal bracket. With no `linkColor` a link keeps the colour of the sentence around it and is marked by its underline alone.

**What counts as a link.** The text must not be blank. The address must have no spaces and must be a place on the page (`#id`), a path on the site (`/blog/`), or an `http`, `https` or `mailto` address. Anything else stays as the text the author typed, including `javascript:` addresses and a Markdown title such as `[a](#x "title")`. One known gap: an address that itself contains `)` is cut at that character.

### States

| State | What changes |
|---|---|
| Link, at rest | Underlined; the sentence's colour, or `linkColor` if given |
| Link, hover | Nothing. A hover colour is left to item 12 |
| Link, keyboard focus | 2px `blue-600` outline from item 1 |

### Keyboard and screen reader behaviour

- **1.4.1 Use of Color (A).** Measured after migration: 6 of 6 underlined, 0 of 6 relying on colour alone.
- **2.4.4 Link Purpose (A).** The link's name is its visible text.
- **2.4.7 Focus Visible (AA).** Each link takes the focus ring.
- **1.4.3 Contrast (Minimum) (AA).** With the default, a link has exactly the contrast of its sentence. In the proof the six keep `orange-500` so that this item changes one thing; they stay at 2.80:1 on white until item 12.
- **2.5.8 Target Size (Minimum) (AA).** Links inside a sentence are exempt.

### Named values

The underline and the focus ring. No colour of its own.

### Tests

`InlineTextTests.swift`: text and links are split correctly; eight malformed inputs and eight unacceptable addresses stay plain text; six kinds of address are accepted; 20,000 unmatched brackets parse in under a second; no space appears before punctuation, with a companion test showing the old way does produce one; links are underlined, focusable and uncoloured by default; hostile text and addresses are escaped and pass `PageAudit`; an FAQ answer built this way gives clean text to the search data. Removing the underline failed 1 assertion.

### Migration

1. Add the file. Nothing breaks.
2. Replace the four sentences in `P256K.swift` (six links). In the proof each passes `linkColor: .palette(.orange, darkness: 500)` to keep the colour.
3. No test breaks. The search-engine text of the FAQ answers is unchanged.

What changes on the page: six underlines appear and three stray spaces go. The axe contrast count falls by 8, because one failing sentence that was two elements is now one.

### Stop rule

Do not build this if these sentences move into Markdown files. `Typography.Link` already underlines, and the stray space is then a one-line fix to the renderer in the Slipstream fork. Build it while sentences with links are written in Swift.

## 6. PageShell

**Status:** compiled, 4 tests, all 8 pages migrated, browser-verified. New file `Sources/DesignSystem/Layouts/PageShell.swift` (69 lines).

### Problem

- **Measured.** No page has a `<main>` element (axe rule `landmark-one-main`, 8 of 8 pages). Up to 41 elements per page sit outside any landmark (axe rule `region`, 680 over 64 combinations). No page has a `<footer>` element or a skip link.
- **Read.** `BasePage.swift:186-188` renders `Body { AnyView(bodyContent) }`, so the layout puts the caller's content straight into `<body>`. `SiteFooter.swift:103` (the footer) opens with a `Div`.
- **Measured.** `BasePage.swift` changed in the same commit as the blog list page in 8 of its 12 commits. Commits `6f48b64`, `6974f12` and `d3a852b` each edited 8 page files to add one head feature.
- **Read.** Each of the 8 page files repeats the same four arguments: `favicon:` (the icon settings), `llmsTxtURL:` (the address of `llms.txt`, a plain-text site summary for AI crawlers), `SiteDefaults.header` and `SiteDefaults.footer` (the shared header and footer).

### Interface

```swift
public struct PageShell<Header: View, Main: View, Footer: View>: View {
    public init(
        mainID: String = "main",
        skipLinkText: String = "Skip to main content",
        @ViewBuilder header: () -> Header,
        @ViewBuilder main: () -> Main,
        @ViewBuilder footer: () -> Footer
    )
}
```

Used inside `BasePage`:

```swift
BasePage(title: pageTitle, description: pageDescription) {
    PageShell {
        SiteDefaults.header(currentPath: "/packages/")
    } main: {
        packagesSection
    } footer: {
        SiteDefaults.footer
    }
}
```

It renders, in order: a link to `#main`, the header as given, `<main id="main" tabindex="-1">`, and `<footer>` around the footer content. `<main>` carries a scroll margin of 8rem so the skip link does not leave it under a sticky header.

### States

| State | What changes |
|---|---|
| Skip link, at rest | 1×1px, clipped (`sr-only`) |
| Skip link, focused | 184×40px at the top left, white background, `gray-900` text (17.74:1), 2px outline |
| `<main>`, focused by the skip link | No outline; it is not an interactive element |

### Keyboard and screen reader behaviour

- **2.4.1 Bypass Blocks (A).** Measured at 320px: the first Tab shows "Skip to main content"; Enter moves focus to `<main>`; the next Tab lands on the first link inside it. After Enter the page heading is clear of the sticky header on the four page and width combinations tested (0px covered). Before the scroll margin was added in review, the heading was fully covered on two of them.
- **1.3.1 Info and Relationships (A).** Tree-verified: the page exposes `banner`, `main` and `contentinfo` landmarks, where it exposed only `banner`.
- **2.4.3 Focus Order (A).** The skip link is the first focusable element in the document.
- **2.4.7 Focus Visible (AA).** The focused skip link has a `solid 2px` outline.
- `tabindex="-1"` on `<main>` is there for browsers that do not move focus to a link's target on their own. Not verified in Safari.

### Named values

White, `gray-900`, the focus ring from item 1, layer 60 (above the sticky header at 50).

### Tests

`PageShellTests.swift`: the body order is skip link, header, main, footer; exactly one `<main>`; the skip link targets the main `id`; a shell page has zero findings from `PageAudit` (item 7). That last test failed on first run: the footer's column headings were `<h3>` directly after the page's `<h1>`.

### Migration

1. Add `PageShell.swift`.
2. In `SiteFooter.swift:110-164`, change the four column headings from `H3` to `H2`. Without this, any page whose content has only an `<h1>` skips a level. This is the cause of axe's `heading-order` on the three 404 pages.
3. Wrap each of the 8 page bodies. A script did this in the proof; the edit is three lines per file.
4. Then add one function to `SiteDefaults.swift` that takes a title, description, path and content and fills in the favicon, share image, the link to `llms.txt` (a plain-text site summary for AI crawlers), header and footer. This is site code, not library code. It is what stops the next head feature touching 8 files.

Nothing in the existing test suite breaks. Document height at 1440px is unchanged (5,072px on the P256K page).

**Do not pass the path through `.environment`.** See item 2: it drops component CSS.

### Cost

About 121 bytes of compressed HTML per page and 161 bytes of compressed CSS, from an intermediate build that is not in the patch. No script.

### Stop rule

Do not build this as a library part if a second site never arrives. The roadmap's `docs.21.dev` is generated by a different tool (DocC), not from these Swift pages. With one site, the skip link and `<main>` could live in `BasePage` itself, as a breaking change to its `bodyContent` parameter (the closure that supplies everything inside `<body>`). The shell is worth its own type only because it keeps `BasePage` free of body markup.

## 7. PageAudit

**Status:** compiled, 8 tests, run against all 8 generated pages before and after, and switched on inside the site build, where it passes. New file `Sources/DesignSystem/Audit/PageAudit.swift` (153 lines). It has eleven rules; the eleventh, `newTabRel`, came with item 15.

### Problem

- **Measured.** Nine existing tests assert the defects this document fixes. Tests compare strings, so a wrong attribute that is consistently wrong passes.
- **Read.** `Tests/TestUtils/TestUtils.swift` (the shared test helpers) offers `assertContainsText` and `assertContainsTailwindClasses`, both substring checks. Nothing inspects structure.
- **Read.** `Tests/IntegrationTests/Site21DevTests.swift:16` says the real pages cannot be imported into a test, because the site is an executable target. The tests rebuild a placeholder page instead. **No test renders a real page.**
- **Read.** The build workflow `.github/workflows/build-slipstream.yml` runs tests, generates the site and checks links. It has no accessibility step. The rulebook says "MUST provide alt text for all images (build fails if missing)" (`Development/constitution.md:112`); nothing enforces it.
- **Read.** Roadmap phase 5 plans axe-core in CI and lists it "Later".

### Interface

```swift
public enum PageAudit {
    public enum Rule: String, Sendable, CaseIterable {
        case oneMainLandmark, oneH1, headingOrder, linkName, buttonName, imageAlt
        case iconSemantics, altOnNonImage, inlineEventHandler, uniqueIDs, newTabRel
        public var criterion: String { get }
    }

    public struct Finding: Sendable, Equatable, CustomStringConvertible {
        public let rule: Rule
        public let detail: String
    }

    public static let pageOnlyRules: Set<Rule>

    public static func findings(
        inHTML html: String,
        rules: Set<Rule> = Set(Rule.allCases)
    ) throws -> [Finding]
}
```

It parses the HTML string with SwiftSoup (the HTML parser the project already depends on) and returns one `Finding` per problem. `pageOnlyRules` holds the two rules that make no sense for a part rendered alone.

### States

None. It is a function.

### What each rule serves

Five rules map to a WCAG criterion. Three are common practice that supports one; axe files its matching rules under "best practice" too. Three serve something else: valid HTML, the security header, and old browsers.

| Rule | Serves | Baseline findings, 8 pages | After |
|---|---|---|---|
| `linkName` | 2.4.4 Link Purpose (A) | 31 on 8 pages | 0 |
| `buttonName` | 4.1.2 Name, Role, Value (A) | 5 on 1 | 0 |
| `altOnNonImage` | 4.1.2 (A) | 32 on 8 | 0 |
| `iconSemantics` | 1.1.1 Non-text Content (A) | 63 on 8 | 0 |
| `imageAlt` | 1.1.1 (A) | 0 | 0 |
| `oneMainLandmark` | best practice; supports 1.3.1 and 2.4.1 | 8 on 8 | 0 |
| `headingOrder` | best practice; supports 1.3.1 | 3 on 3 | 0 |
| `oneH1` | best practice; supports 1.3.1 | 0 | 0 |
| `uniqueIDs` | valid HTML; broken references | 1 on 1 (four empty ids) | 0 |
| `inlineEventHandler` | none; the security header | 5 on 1 | 0 |
| `newTabRel` | none; protects visitors on old browsers (item 15) | 65 on 8 | 0 |

On these 8 pages it agrees with axe except in one place: it counts SVG text as a link's name and axe does not, so it reports 31 unnamed links where axe reports 38. That is a statement about these pages, not a general one. The counts in the table can be reproduced with `swift run 21-dev audit <folder>` (item 8).

### What it cannot see

It reads markup, not rendered pages. It knows `aria-hidden`, the `hidden` attribute and Tailwind's `hidden` class, but not `display: none` from any other class or stylesheet. It does not compute colour, size, focus order or reading order. Its name computation is a simplification of the real algorithm. The reviewer found thirteen inputs it judged wrongly, such as a label that points at a missing element, an empty `<summary>`, and any attribute beginning with `on`. Twelve are fixed and are now test fixtures. The thirteenth, text hidden by an inline `display: none`, is not. Others will exist.

### Named values

None.

### Tests

`PageAuditTests.swift` has one minimal HTML fixture per rule and checks that exactly that rule fires; a clean page fires none; four ways of naming a link pass and two wrong ways fail; seven fixtures that look named but are not must be reported; seven valid fixtures must not be; a part audited alone skips the page-only rules.

### Migration

1. Add `PageAudit.swift` and its tests.
2. Add one test per part: render, audit with the part-level rules, expect no findings. Start with the parts that have no test at all (19 in `Components/`).
3. In `Sources/21-dev/SiteGenerator.swift`, render and audit every page before anything is written, and exit with an error if any finding remains. The proof does this in 13 lines and the build prints "PageAudit passed on 8 pages". **Measured:** with one rule made to fail, the program printed 73 findings, exited with status 1 and wrote no file. (The first version audited after writing and crashed; the second review caught that.) Switch it on only after items 1, 2, 3, 6, 13 and 15 and the `SectionIntro` id repair, or the build fails at once: the unchanged site has 213 findings, 148 of them from the first ten rules. Item 15 is on that list only for the eleventh rule. To switch the gate on before item 15, pass `rules:` a set without `newTabRel`.
4. Rewrite the seven assertions that expect `alt` on a link (4 in `SocialLinkViewTests.swift`, 3 in `SiteFooterTests.swift`).

### Stop rule

Do not build this if phase 5's axe-core step is scheduled within the same quarter and will block merges. axe covers more: this audit cannot see colour, layout or focus. Build it if axe stays "Later", because it needs no browser, no Node.js and no new dependency, and it runs in the 0.3 seconds the test suite already takes. It does not replace axe.

**Possible only with a build-time generator.** The package that defines the parts is also the program that writes every page, so one function can fail a part's unit test and stop the site build. A typical design system ships parts to applications it never builds. It can check its own examples; it cannot refuse to produce someone else's page.

## 8. ClassAudit

**Status:** compiled, 8 tests, run on the generated site before and after, where it now finds nothing. New files `Sources/DesignSystem/Audit/ClassAudit.swift` (146 lines) and `Sources/21-dev/SiteAudit.swift` (93 lines, the command that runs it).

### Problem

- **Measured.** Four class names on the unmodified site have no CSS rule, so they do nothing:

| Class | Where | What it was meant to do |
|---|---|---|
| `aria-current-page` | `SiteHeader.swift:270`, all 8 pages | Mark the current page. It should have been an attribute (item 2) |
| `shadow-3xl` | `TabbedCodeBlock.swift:65` (the tabbed code view), `CodeHeroSection.swift:118` (the P256K page's top section) | A shadow. Tailwind stops at `shadow-2xl` |
| `fill-orange` | `GeyserLogo.swift:53` (a sponsor's logo) | **Inferred:** colour the logo orange. It never has |
| `fill-opacity-100` | `OpenSatsLogo.swift:67` and `:71` (the other sponsor's logo) | Nothing; the default is already opaque |

- **Measured.** A class containing `&` never gets a rule, because Slipstream writes it as `&amp;` and Tailwind reads the raw text. The first proof of item 2 shipped one.
- **Read.** Tailwind writes a rule for each class name it recognises in the HTML and says nothing about the rest. No step in `.github/workflows/build-slipstream.yml` (the build workflow) compares the two.

### Interface

```swift
public enum ClassAudit {
    public static let markerClasses: Set<String>
    public static func classNames(inHTML html: String) throws -> Set<String>
    public static func classNames(inCSS css: String) -> Set<String>
    public static func unstyledClasses(
        inHTML pages: [String],
        css: String,
        allowing: Set<String> = markerClasses
    ) throws -> [String]
}
```

`unstyledClasses` returns, sorted, every class used in the pages that no selector in the stylesheet names exactly. `markerClasses` holds `group` and `peer`, which Tailwind uses as hooks and never styles. An allowed name ending in `*` allows a prefix, such as `js-*`.

It needs the compiled stylesheet, and the generator runs before Tailwind. So the site program gains a second mode that checks pages already on disk:

```text
swift run 21-dev audit [folder] [--verbose] [--contrast]
```

It runs `PageAudit` (item 7), `ClassAudit` and `ContrastAudit` (item 11) over every HTML file in the folder, prints a count per rule, and exits with an error if anything is found. It also exits with an error if the folder holds no pages or no compiled stylesheet, so a CI step with a wrong path, or one placed before Tailwind, cannot pass by checking nothing. The second review found that it could; **measured** after the fix, both cases exit 1.

### States

None. It is a function.

### Keyboard and screen reader behaviour

None of its own. One of the four dead classes was standing in for the `aria-current` attribute, which is how a screen reader is told which link is the current page. The audit catches that kind of mistake whatever the class was for.

### Named values

None.

### Tests

`ClassAuditTests.swift`: class names are read out of selectors with CSS escapes undone (`.md\:flex`, `.\32xl\:px-8`, `.bg-\[\#1c1e28\]`); comments, strings and declaration values are ignored; a class is styled only if a rule names it exactly, so `px` is not excused by `px-6`; the four dead classes are reported; a class mangled by `&amp;` is reported; markers and allowed prefixes are not. Loosening the match to a prefix failed 1 assertion.

### Migration

1. Add both files.
2. Remove the dead classes, or the audit fails: two in the logo files; `aria-current-page`, which goes with item 2; and `shadow-3xl`, which goes with item 20 or can be deleted by hand in the two files above.
3. Add one step to the build workflow after the Tailwind step: `swift run 21-dev audit`.

Nothing in the test suite breaks. **Measured:** the audit of all 8 pages, with all three checks, takes 0.6 seconds.

### What it cannot see

A class added by a script while the page runs. A class that has a rule which can never match. A rule that no page uses; Tailwind already leaves those out. And it reads plain CSS only: a class styled solely inside native CSS nesting, `@scope` or `@starting-style` would be reported as unstyled. Tailwind 3 emits none of those.

### Stop rule

Do not build this if the stylesheet stops being compiled from the HTML. With hand-written CSS and many hook classes the allow-list would outgrow the findings.

**Possible only with a build-time generator.** The program that writes the HTML can read the stylesheet compiled from it, in the same repository, before anything is published. A typical design system publishes parts; the CSS is compiled later, in each application, where the library cannot look.

## 9. Motion values and a reduced-motion rule

**Status:** compiled, 8 tests, every transition in the library migrated, browser-verified with the setting on and off. New file `Sources/DesignSystem/Tokens/MotionTokens.swift` (66 lines).

### Problem

- **Measured.** On the unmodified site 157 of 1,132 elements across the 8 pages carry a transition. With the system's "reduce motion" setting on, the count is still 157. The stylesheet has no rule for that setting.
- **Measured.** What those 157 animate: 138 fade a colour; 11 rotate (the arrow on each FAQ row); 8 animate every property, of which 3 are cards that grow by 2% under the pointer. The previous version of this document said all of it was colour fades.
- **Measured.** Three durations are written four ways: 10 calls to Slipstream's `transition(.colors)`, which gives Tailwind's default of 150 ms; 5 class strings that write `transition-colors` or `transition-all` by hand; 4 duration classes (`duration-200` twice, `duration-300` twice); and one raw `0.3s` in the CSS of `Accordion.swift:25` (the FAQ rows).
- **No Level A or AA criterion fails.** The one that speaks to this is 2.3.3 Animation from Interactions, which is AAA. That is why the benefit is scored 1.

### Interface

```swift
public enum MotionDuration: Int, Sendable, CaseIterable {
    case fast = 150
    case base = 200
    case slow = 300
    public var milliseconds: Int { get }
    public var className: String? { get }
    public var css: String { get }
}

public enum Motion {
    public static let reducedMotionCSS: String
}

extension View {
    @ViewBuilder public func motion(
        _ transition: Transition = .colors,
        _ duration: MotionDuration = .fast
    ) -> some View
}

// In Layouts/BasePage.swift:
public struct BasePage: View, StyleModifier {
    public var style: String { get }          // Motion.reducedMotionCSS
    public var componentName: String { get }  // "Motion"
}
```

`Transition` is Slipstream's own list of what can animate (colours, transform, shadow, all). `motion(.colors, .base)` writes `transition-colors duration-200`; `.fast` writes no duration class because 150 ms is Tailwind's default. `StyleModifier` is the Slipstream protocol through which a part contributes CSS to the site stylesheet.

`reducedMotionCSS` is one rule. Under `prefers-reduced-motion: reduce` it sets every transition and animation, including those on `::before` and `::after`, to 0.01 ms. It shortens and does not remove, so a script waiting for the end of a transition still hears it.

### States

| State | What changes |
|---|---|
| Setting off | Nothing. The same 181 elements animate with the same properties and durations as before this item (the count had risen from 157 because items 2 and 13 added controls) |
| Setting on | Every state change is instant |

### Keyboard and screen reader behaviour

- **2.3.3 Animation from Interactions (AAA).** Measured with the setting on: 0 of 1,321 elements on the 8 pages still animate, down from 181.
- Nothing here affects focus, names or roles.

### Named values

150, 200 and 300 ms. One media query.

### Tests

`MotionTokenTests.swift`: the three durations; `.fast` writes no class and the others write exactly one; the property can be changed; the rule shortens and does not remove, and covers pseudo-elements; `BasePage` contributes it; the accordion's own CSS uses the token. Changing the rule's duration to 150 ms failed 1 assertion.

### Migration

1. Add the file and the two members on `BasePage`. The rule then appears in the stylesheet of every page with no change to any CSS file.
2. Replace every `transition(.colors)` call, hand-written transition class, duration class and the raw `0.3s`. After item 13 that is ten files: `Accordion`, `CopyButton`, `SiteFooter`, `CTAButton`, `BlogPostFooter`, `NavigationMenu`, `SocialLinkView`, `Tabs`, `CardGrid` and the packages page.

Nothing in the test suite breaks. **Measured:** with the setting off, the count of animated elements and its breakdown by property and duration are identical before and after.

### Stop rule

Do not build the tokens if all you want is the measured benefit. The single rule on `BasePage` gives all of it. The tokens only give three numbers a name.

**Possible only with a build-time generator.** A layout type contributes a site-wide CSS rule by conforming to a protocol, and the generator collects it. A typical design system has to tell each application to paste the rule into its global stylesheet.

## 10. CalendarDate

**Status:** compiled, 8 tests, used by the blog's dates, and the whole site rebuilt under three time zones and a second language with identical output. New file `Sources/DesignSystem/Models/CalendarDate.swift` (72 lines).

### Problem

- **Measured.** A post dated `2025-10-15` is published with a different timestamp depending on where the site is built. The `article:published_time` tag (read by social networks and crawlers) is `2025-10-15T00:00:00Z` built in UTC, `2025-10-15T07:00:00Z` in Los Angeles and `2025-10-14T10:00:00Z` in Kiritimati. Anywhere east of UTC it names the day before.
- **Measured.** Built on a machine set to German, the visible date on the blog list and the post reads "15. Oktober 2025".
- **Measured.** Four of the 14 existing tests in `BlogMetadataTests.swift` fail when run with `TZ=Pacific/Kiritimati` on the unmodified repository. **Inferred:** they pass in CI because the CI machine is set to UTC.
- **Read.** `BlogMetadata.swift:33`, `:40`, `:46` and `:67` (the model for a post's front matter, the block of settings at the top of its Markdown file) each create a `DateFormatter` with no time zone and no locale, so it takes both from the machine.
- **Read.** The project rulebook, `Development/constitution.md:58`, says the build "MUST generate deterministic builds (same input → same output)", and line 65 says CI "validates build determinism". No workflow has such a step.

### Interface

```swift
public struct CalendarDate: Sendable, Hashable, Comparable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init?(year: Int, month: Int, day: Int)
    public init?(_ string: String)
    public var iso8601: String { get }          // 2025-10-15
    public var iso8601Midnight: String { get }  // 2025-10-15T00:00:00Z
    public var longEnglish: String { get }      // October 15, 2025
}

// Added to BlogMetadata:
public var calendarDate: CalendarDate? { get }
```

A day with no time and no zone. It parses `YYYY-MM-DD` exactly and prints with integer arithmetic and a fixed list of English month names. It never asks the machine anything. A date that does not exist, such as Feb 30, is `nil`.

### States

None. It is a value.

### Keyboard and screen reader behaviour

None. The visible text and the machine-readable tag now agree on every machine.

### Named values

The twelve month names.

### Tests

`CalendarDateTests.swift`: parse and print three ways; seventeen malformed or impossible strings are rejected; years outside 1 to 9999 are rejected; the Gregorian leap-year rule over four century years; ordering; a post's three date strings are exact, not prefixes; an unparseable date passes through as before. Two mutations (a wrong month index and a wrong leap-year rule) failed 4 and 1 assertions.

### Migration

1. Add the file.
2. In `BlogMetadata.swift`, have `parsedDate`, `displayDate` and `iso8601Date` go through it. Their names and types do not change.
3. Optional, and not library code: a CI step that builds the site a second time with a different time zone and a different language, for example `TZ=Pacific/Kiritimati` and `-AppleLocale ar_SA`, and fails if any file differs. That is the check the rulebook already claims. It will fail until the fault below is fixed.

No test breaks. **Measured:** built in UTC, all 14 output files are byte-identical to before. Built in Los Angeles, in Kiritimati and in German, every file is identical to the UTC build. The four tests that failed east of UTC pass there.

**It is stricter than what it replaces.** The old formatter accepted `2025-1-5`, `25-10-15` and a date with spaces around it. `CalendarDate` does not. Such a date is now written to the page exactly as typed and sorts as the oldest post. No post has one. Stopping the build on a bad date would be more in keeping with items 16 and 18; I left the pass-through because that is what the old code did with dates it could not read.

### What it does not fix

The second review built the site in Arabic. All 8 pages changed, before and after this item: the viewport tag reads `initial-scale=١`, with an Arabic digit, which is also not a valid value. **Read:** Slipstream formats that number with a `NumberFormatter` that has no locale (`W3C/Elements/DocumentMetadata/Viewport.swift:126`), and `TailwindCSS/Size.swift:23` has the same pattern. The fix belongs in the fork, the project's own copy of Slipstream. Until then the site's output still depends on the build machine's language, for languages that write digits differently.

### Stop rule

Do not build this if posts need a time of day. Then the front matter should hold a full timestamp with its offset, and the formatters should be given an explicit zone and locale.

**Possible only with a build-time generator.** The site is a pure function of the repository, so "same input, same output" can be tested by building twice under different settings and comparing bytes; migration step 3 is that check. An application that renders dates in each visitor's browser has no single output to compare.

## 11. ContrastAudit

**Status:** compiled, 19 tests, run on the generated site before and after. With no browser it finds the eight failing colour pairs the browser scanner reports, and a ninth the scanner only marks for review. Reported, not yet a gate. New files `Sources/DesignSystem/Audit/ContrastAudit.swift` (291 lines) and `Sources/DesignSystem/Audit/TailwindPalette.swift` (64 lines, a generated table).

### Problem

- **Measured.** Text contrast is the one scanner rule still failing after everything else here: 294 failing elements before, 286 after. It fails on 7 of 8 pages.
- **Read.** Nothing looks at colour before a browser does. `PageAudit` (item 7) reads structure. The roadmap lists "a11y audit + axe CI" under "Later" (`Development/Roadmap/README.md:58`).
- **Read.** Every colour in the library is a Tailwind class: 103 typed literals and 59 class names in strings (the audit). Tailwind's palette is a fixed table of 244 colours. So the colour of a piece of text, and of what is behind it, can be worked out from the HTML alone.

### Interface

```swift
public enum ContrastAudit {
    public enum Scheme: String, Sendable, CaseIterable {
        case light, dark
    }

    public struct RGB: Sendable, Hashable {
        public let red: Int, green: Int, blue: Int
        public init(red: Int, green: Int, blue: Int)
        public init(hex: UInt32)
        public static let white: RGB
        public static let black: RGB
        public var relativeLuminance: Double { get }
        public func contrast(against other: RGB) -> Double
    }

    public struct Finding: Sendable, Equatable, CustomStringConvertible {
        public let text: String
        public let background: String
        public let ratio: Double
        public let required: Double
        public let count: Int
        public let sample: String
        public var description: String { get }
    }

    public static func color(ofClass className: String, property: String) -> RGB?

    public static func findings(
        inHTML html: String,
        scheme: Scheme = .light,
        pageBackground: RGB = .white,
        pageText: RGB = .black
    ) throws -> [Finding]
}
```

For every element that holds text it finds the nearest element, going outward, with a `text-…` colour class, and the nearest with a `bg-…` colour class. It looks both up in the palette, computes the WCAG ratio and compares it with 4.5:1, or 3:1 for large text. Each failing pair is reported once with a count. In the dark scheme a `dark:` class replaces the plain class on the same element. A gradient is judged at every one of its stops, and the worst decides. Gradient text (transparent text that shows a gradient through it) is judged by its own stops against whatever is behind the element.

### What it found, against the browser

**Measured** on the unmodified site.

| Text on background | Ratio | Static audit, elements on 8 pages | axe at 1440px, elements on 8 pages |
|---|---|---|---|
| `slate-400` on the page | 2.56 | 9 | 9 |
| `orange-500` on `gray-50` | 2.68 | 8 | 3 |
| `orange-500` on the page | 2.80 | 1 | 1 |
| white on `orange-500` | 2.80 | 4 | 4 |
| `orange-600` on `gray-50` | 3.41 | 7 | 7 |
| `gray-500` on `#1c1e28` | 3.43 | 6 | 3 |
| `orange-600` on white | 3.56 | 2 | 4 |
| `#A167E6` on `#1c1e28` | 4.42 | 12 | 6 |
| These eight, light scheme | | 49 | 37 |
| Gradient text (orange, yellow, red) on the page | 1.92 at its worst stop | 5 | 0; 5 marked "needs review" |
| Dark scheme only: default text on `gray-800` | 1.43 | 3 | 3 |

The first eight pairs and the dark-only pair are the same in both columns. The counts differ for two reasons, both expected.

- **It sees what the browser skips.** It counts text in the hidden tab and in closed FAQ rows, which axe does not test. That is why it reports more.
- **It misses colour set by a stylesheet rule.** The active tab's `orange-600` comes from the CSS of `Tabs` (the tab part), not from a class, so it reports 2 where axe reports 4.

Two of its ratios differ from the table in item 12 by 0.01 (3.41 and 3.56 against 3.40 and 3.55). axe truncates; this rounds.

**The gradient row was found by the second review.** The five small labels above the section titles on the P256K page ("INTEGRATION" and four others) are 12px gradient text on white. Against white the three stops measure 2.26, 1.92 and 3.76, so the yellow middle is worse than anything else on the site. axe cannot compute a ratio for a gradient and files the five as "needs review", not as failures. The first version of this audit missed them too, by treating the gradient as a background. It now reports them. So the site has nine failing pairs in the light scheme, not eight, and item 12's table has no role for this text yet.

### What it cannot see

- Colour from a stylesheet rule, a `style` attribute or an image.
- Hover, focus and other state classes. It reads the resting state.
- A colour it cannot resolve: an opacity suffix such as `bg-white/10`, an `opacity-…` class on the element or an ancestor, or a colour written as `rgb(…)`. It skips the element and does not guess.
- Whether text is actually on screen. It knows `hidden`, `invisible`, `sr-only`, `<svg>` and disabled controls, nothing more.
- Font size beyond Tailwind's `text-…` classes at the smallest breakpoint.
- Where along a gradient a piece of text sits. It assumes the worst stop.

### States

None. It is a function.

### Keyboard and screen reader behaviour

- **1.4.3 Contrast (Minimum) (AA).** It is a guard for this criterion. It removes no failure by itself; item 12 does that.

### Named values

Tailwind 3.4.17's palette, generated into `TailwindPalette.swift` from the `tailwindcss` package. Regenerate it when the Tailwind version in `Package.swift` changes.

### Tests

`ContrastAuditTests.swift`: the contrast formula against reference values and against item 12's own arithmetic on every pairing; each of the eight live failures as a one-line fixture; inheritance from an ancestor; large text; gradients judged against both stops; gradient text and middle stops; `dark:` classes; hidden, faded, invisible and disabled text skipped; unresolvable colours skipped and never replaced by an inherited one; grouping and order; a part built on item 12's tokens passes and `FeaturesGrid` (the feature list part) is caught. One more test closes a gap that item 12 leaves open: text coloured for one surface and placed on another, `gray-600` on `gray-900` at 2.35:1, is reported. Two mutations (accepting 3:1 for all text; not looking at ancestors) failed 22 and 3 assertions.

### Migration

1. Add the two files. The audit mode of item 8 already prints its findings for both schemes.
2. Add `#expect(try ContrastAudit.findings(inHTML: html).isEmpty)` to the test of each part as its colours are fixed.
3. After item 12 is migrated, pass `--contrast` in CI so that a finding fails the build.

Nothing breaks. It is not a gate today because the site has nine failing pairs and the fix is the owner's decision in item 12.

### Stop rule

Do not build this if colours move out of class names, for example into CSS variables switched by a theme. The markup would no longer say what colour anything is, and only a browser could tell. Do not treat it as a replacement for a browser scan in any case.

**Possible only with a build-time generator.** The generator writes every colour as a class from a fixed table and can read its own output before publishing. A typical design system ships tokens as variables whose values are decided in each application at run time. It has no page to read.

## 12. ColorToken, Surface and ForegroundRole

**Status:** compiled, 5 tests, all 40 colour pairs verified in a browser against compiled Tailwind CSS. Not migrated into any part. New file `Sources/DesignSystem/Tokens/ColorTokens.swift` (155 lines).

### Problem

- **Measured.** 162 colour literals, no named colour.
- **Measured.** Eight colour pairs fail the 4.5:1 minimum, on 7 of 8 pages:

| Text on background | Ratio | Where |
|---|---|---|
| `slate-400` on white | 2.56 | Section descriptions, `SectionIntro.swift:93`; feature text, `FeaturesGrid.swift:49` |
| `orange-500` on `gray-50` | 2.68 | "Learn more", `CardGrid.swift:74` |
| white on `orange-500` | 2.80 | The primary button, `StyleTokens.swift:20` |
| `orange-500` on white | 2.80 | Inline links, `P256K.swift:363` and 5 more |
| `orange-600` on `gray-50` | 3.40 | 404 page links, `NotFoundContent.swift:74` |
| `gray-500` on `#1c1e28` | 3.43 | Code comments, `CodeModels.swift:51` |
| `orange-600` on white | 3.55 | Active tab, `Tabs.swift:105`; "Read full post", `BlogPostFooter.swift:35` |
| `#a167e6` on `#1c1e28` | 4.42 | Code function names, `CodeModels.swift:99` |

- **Measured, in the second review.** A ninth pair is not in the table because axe does not count it. The five small labels above the section titles on the P256K page are gradient text on white (`SectionIntro.swift`, the titled-section part). At its worst stop the gradient is 1.92:1. No role in the table below covers that text; it needs a decision of its own.
- **Measured.** `CardGrid.swift:51-78` is the only part with `dark:` classes. In dark mode 12 of 594 elements change and three paragraphs drop to 1.43:1.
- **Read.** Roadmap phase 4 calls for colour tokens and says they block dark mode (phase 6).

### Interface

```swift
public struct ColorToken: Sendable, Equatable {
    public let name: String
    public let red: Int, green: Int, blue: Int
    public let color: Slipstream.Color
    public var relativeLuminance: Double { get }
    public func contrast(against other: ColorToken) -> Double
    public static let white, gray50, gray300, gray400, gray600, gray700, gray800,
        gray900, gray950, orange50, orange100, orange400, orange700, orange950: ColorToken
}

public struct SchemePair: Sendable, Equatable {
    public let light: ColorToken
    public let dark: ColorToken
}

public enum Surface: String, Sendable, CaseIterable {
    case page, subtle, accentSubtle, inverse, accentSolid
    public var background: SchemePair { get }
    public func foreground(_ role: ForegroundRole) -> SchemePair
}

public enum ForegroundRole: String, Sendable, CaseIterable {
    case primary, body, muted, accent
}

public enum ColorSchemeSupport {
    public static let emitsDarkVariants = false
}

extension View {
    @ViewBuilder public func surface(_ surface: Surface) -> some View
    @ViewBuilder public func foreground(_ role: ForegroundRole, on surface: Surface) -> some View
}
```

The `static let` line is abbreviated here; the file declares fourteen separate constants. A part is meant to name a role and the surface it sits on, `.foreground(.muted, on: .subtle)`, and never a colour.

**What this does not enforce.** The surface is stated twice, once where the background is painted and once where the text is coloured, and nothing checks that the two agree. `Div { Text("x").foreground(.muted, on: .page) }.surface(.inverse)` compiles and gives `gray-600` on `gray-900`, 2.35:1. The test proves every declared pairing; it cannot prove a part declared the right one. Slipstream's environment could carry the surface down the tree, but it drops component CSS (**measured**). Item 11 closes most of this gap from the other side. It reads the rendered markup, not the declaration, and one of its tests feeds it this exact example and expects the report.

### The values

Each cell is the text colour and its measured contrast against the surface.

| Surface (light) | primary | body | muted | accent |
|---|---|---|---|---|
| `page` white | `gray-900` 17.74 | `gray-700` 10.31 | `gray-600` 7.56 | `orange-700` 5.18 |
| `subtle` `gray-50` | `gray-900` 16.98 | `gray-700` 9.86 | `gray-600` 7.23 | `orange-700` 4.96 |
| `accentSubtle` `orange-50` | `gray-900` 16.71 | `gray-700` 9.71 | `gray-600` 7.12 | `orange-700` 4.88 |
| `inverse` `gray-900` | white 17.74 | `gray-300` 12.04 | `gray-400` 6.99 | `orange-400` 7.84 |
| `accentSolid` `orange-700` | white 5.18 | white 5.18 | `orange-100` 4.52 | white 5.18 |

| Surface (dark) | primary | body | muted | accent |
|---|---|---|---|---|
| `page` `gray-900` | white 17.74 | `gray-300` 12.04 | `gray-400` 6.99 | `orange-400` 7.84 |
| `subtle` `gray-800` | white 14.68 | `gray-300` 9.96 | `gray-400` 5.78 | `orange-400` 6.49 |
| `accentSubtle` `orange-950` | white 15.65 | `gray-300` 10.62 | `gray-400` 6.16 | `orange-400` 6.92 |
| `inverse` `gray-950` | white 20.13 | `gray-300` 13.66 | `gray-400` 7.93 | `orange-400` 8.90 |
| `accentSolid` `orange-700` | white 5.18 | white 5.18 | `orange-100` 4.52 | white 5.18 |

All 40 pairs: the value computed in Swift equals the value measured in the browser to two decimals, the lowest is 4.52, and axe reports no contrast failure.

**This changes the brand orange on buttons and links.** `orange-500` cannot carry white text or sit as text on white. The table uses `orange-700`. The other passing option for the button is to keep the `orange-500` fill and use `gray-900` text (6.33:1). That is the owner's choice.

### States

Hover and focus colours are not in this first version. The current hover values are `orange-600` and `orange-700` for links and `gray-100` and `gray-200` for fills; each needs a row in the table before migration reaches a part that uses it.

### Keyboard and screen reader behaviour

- **1.4.3 Contrast (Minimum) (AA).** Every role on every surface reaches 4.5:1 in both schemes, provided the part names the surface it actually sits on. The check on the table is a unit test.
- **1.4.1 Use of Color (A).** Not addressed here. Inline links coloured with `accent` still need an underline.

### Named values

This item is the named values. It covers text and background. Borders, the focus ring and the six code-panel colours are left for a second pass.

### Tests

`ColorTokenTests.swift` loops over `Surface.allCases` and `ForegroundRole.allCases` and expects 4.5:1 for light and for dark; checks the contrast formula against three reference values; checks that no `dark:` class is written while the switch is off; checks the accent never resolves to `orange-500` or `orange-600`.

### Migration

1. Add the file. Nothing breaks.
2. Remove the three `dark:` strings (four classes) at `CardGrid.swift:51`, `:60` and `:78`. This is a fix on its own.
3. Migrate one folder at a time: `Foundations/` (9 files), then `Components/` in order of use. Most literals keep their class name. Two passing colours have no role and need a decision first: `gray-500` (9 uses, 4.83:1 on white) would become `muted` and darken to `gray-600`, and `blue-600` (3 typed uses, 5.17:1) is the second link colour.
4. In `ButtonStyle` in `StyleTokens.swift`, replace the two colour classes with `surface(.accentSolid)` and `foreground(.primary, on: .accentSolid)`. Keep the corner radius. Replace `focus:ring-2` with `focusRing()`. The hover fill needs a state row first.
5. Pass `--contrast` to the audit of item 8, so that a failing pair stops the build from then on.
6. Phase 6 then flips `emitsDarkVariants`. No Tailwind change is needed: its default already follows the system setting, which is why the `CardGrid` classes are live today.

What breaks: every test that asserts an old colour class such as `text-gray-500` or `bg-orange-500`, and the look of every orange button and link.

### Stop rule

Do not build the role-and-surface layer if the owner will not move off `orange-500` for text and buttons. Without that, the table cannot pass and the type would encode a failing palette. In that case fix only the two non-brand failures (`slate-400` and the code comments) by hand.

**Possible only with a build-time generator.** The colours are Swift values with known red, green and blue, and the set of legal pairings is a function over two small enums. A test can enumerate every pairing and compute its contrast with no browser. Design systems that store tokens as CSS variables or JSON have no such table to enumerate; they find a bad pair only by rendering it. The limit above still applies: this proves the table, not each use of it.

## 13. CopyButton

**Status:** compiled, 4 tests, replaces all three inline-script buttons, browser-verified under the production security header. New files `Sources/DesignSystem/Components/CopyButton.swift` (86 lines) and `Resources/21-dev/assets/copy.js` (980 bytes).

### Problem

- **Measured, on the live site, Dec 1, 2026.** `https://21.dev/packages/p256k/` serves `script-src 'self' https://static.cloudflareinsights.com` and 5 buttons with `onclick="navigator.clipboard…"`. That header blocks inline handlers.
- **Measured, locally under the same header.** Chromium logs 5 policy violations on load. After a click, the clipboard still holds the test value I put there.
- **Measured.** The 5 buttons have no accessible name (axe rule `button-name`, critical).
- **Read.** The same button is built three times: `InstallationSection.swift:60-72` (the install instructions), `TabbedCodeBlock.swift:47-59` (the tabbed code view) and `CodeHeroSection.swift:100-112` (the P256K page's top section). The last two are inside a 38-line block duplicated between those files.
- **Read.** The code is interpolated into a JavaScript template string. A sample containing a backtick or `${` would break out of it.

### Interface

```swift
public struct CopyButton: View {
    public init(
        text: String,
        label: String = "Copy",
        copiedMessage: String = "Copied",
        failedMessage: String = "Copy failed. Select the text and copy it."
    )
}
```

It renders a `<button type="button" hidden>` carrying the text in a `data-copy-text` attribute, followed by an empty `<span role="status">`. The script finds each such button, removes `hidden` if the browser's Clipboard API is available, and on click writes the text and puts the message in the status element for two seconds. A Windows line ending in `text` reaches the clipboard as a plain line feed.

The script is loaded with `Script(URL(string: "/assets/copy.js"), executionMode: .defer)` on pages that use the button.

### States

| State | What the visitor gets |
|---|---|
| No JavaScript, or no Clipboard API | No button. The code is still selectable |
| Ready | 32×32px button, `gray-700` icon on `gray-100`. The icon was `gray-500` |
| Hover | Fill `gray-200` |
| Keyboard focus | 2px `blue-600` outline |
| Copied | "Copied" in a small label to the left of the button, inside the code panel, for 2 seconds |
| Refused by the browser | "Copy failed. Select the text and copy it." in the same place, wrapped to 176px, for 2 seconds |

### Keyboard and screen reader behaviour

- **2.1.1 Keyboard (A).** Measured: focus the button, press Enter, and the clipboard holds all 12 lines of the sample.
- **4.1.2 Name, Role, Value (A).** Tree-verified: `button "Copy code"`.
- **4.1.3 Status Messages (AA).** The message goes into a `role="status"` element, which screen readers announce without moving focus. The element is rendered while empty, so the live region exists before its text changes; tree-verified, both visible buttons expose a status node at rest and `status: Copied` after a copy. A second copy within two seconds clears and resets the text so it is announced again. Not listened to.
- **2.5.8 Target Size (Minimum) (AA).** 32×32px, above the 24px minimum.
- **1.4.3 Contrast (Minimum) (AA).** The message is white on its own `gray-900` fill (17.74:1). Measured at 1440px and 320px with each button scrolled into view: both messages are fully visible, unclipped and inside the viewport.
- **2.2.1 Timing Adjustable (A).** The message clears after two seconds. It reports a finished action and holds no information the visitor must act on, so the limit is not a barrier.

### Named values

`gray-100`, `gray-200`, `gray-700`, `gray-900`, white, the focus ring, a 2-second message.

### Tests

`CopyButtonTests.swift`: the button is hidden, named, has `type="button"` and no `onclick`; a status region exists and is never `display: none`; five hostile strings (quotes, a backtick template, a newline, angle brackets, an attribute break-out) stay inside the attribute and pass `PageAudit`; the three consumer parts emit `data-copy-text` and no inline handler.

### Migration

1. Add `CopyButton.swift` and `copy.js`.
2. Replace the three `Button(action:)` blocks. With item 20 applied, two of the three reach the page through `CodeBlock`.
3. Add the `Script` line. In the proof it sits in `P256K.swift`; the better home is a `scripts:` parameter on `BasePage`.
4. No header change is needed: `script-src 'self'` already allows it.

**Put the script in `Resources/21-dev/assets/`, not `static/`.** `SiteGenerator.swift:29` lists `static` among the folders it does not copy, so a script placed there never reaches the output. **Measured:** from `assets/` it is copied and served.

What breaks: nothing in the test suite. The P256K page gains its first script.

### Cost

| | Raw | Gzip | Brotli |
|---|---|---|---|
| `copy.js` | 980 B | 530 B | 397 B |
| Extra HTML on the P256K page, net of the removed inline scripts | about 1.8 KB | about 114 B | not measured |

The HTML row comes from an intermediate build that is not in the patch. Script time during page load was 0.37 ms. Click to visible message took 17.6 ms median and 18.9 ms at the 95th percentile over 30 runs; one frame of that is the deliberate clear-then-set. Seven pages load no script at all.

**A limit that is not this part's doing.** At 320px the code inside the first panel is wider than the panel, which pushed the copy button off-screen: its right edge was at 428px. Item 20 fixes that. With it applied the button's right edge is at 280px and the whole button is on screen.

### Stop rule

Do not build this if the owner prefers no script anywhere. Then delete the three buttons instead, because a button that does nothing is worse than none; the audit's `inlineEventHandler` rule would then keep them from returning. The first version of this document, dated Nov 30, 2026, records that the owner approved this one script. I read that there and did not re-confirm it.

## 14. TextStyle

**Status:** compiled, 3 tests, adopted at 22 of the 50 places that set a text style, with byte-identical output. New file `Sources/DesignSystem/Foundations/TextStyle.swift` (61 lines).

### Problem

- **Measured.** Font size is set 62 times and font weight 37 times. Grouping each run of size, weight and colour applied together gives 50 runs in 26 distinct combinations. The commonest, 36px bold `gray-900`, is written 7 times in 4 files.
- **Read.** `Foundations/` holds eight wrappers under the `Typography` namespace. They pair an HTML element with a style, and only the blog's Markdown converter uses them. No type names a text style on its own.
- **Read.** Roadmap phase 4 lists typography among the token categories to build (`Development/Roadmap/phase-4-designsystem-foundation-refactoring.md:17`).

### Interface

```swift
public enum TextStyle: String, Sendable, CaseIterable {
    case display, title1, title2, title3, heading, subheading
    case lead, bodyLarge, body, label, caption, eyebrow
}

extension View {
    @ViewBuilder public func textStyle(_ style: TextStyle) -> some View
}
```

A style is a size and a weight, and for two of them a little more. Apply one style to an element, not two: a second style adds its classes beside the first and the stylesheet's order, not the code's, decides which wins. It carries no colour; colour is item 12's job. It carries no heading level either: `H2("…").textStyle(.title1)` is legal, because how big a heading looks and where it sits in the outline are separate decisions.

### Named values

| Style | Size | Weight | Extra |
|---|---|---|---|
| `display` | 36px, 60px from 768px | bold | |
| `title1` | 36px | bold | |
| `title2` | 30px | bold | |
| `title3` | 24px | bold | |
| `heading` | 20px | semibold | |
| `subheading` | 18px | semibold | |
| `lead` | 20px | regular | |
| `bodyLarge` | 18px | regular | |
| `body` | 16px | regular | |
| `label` | 14px | medium | |
| `caption` | 14px | regular | |
| `eyebrow` | 12px | medium | upper case, wide tracking |

### States

None.

### Keyboard and screen reader behaviour

- **1.3.1 Info and Relationships (A).** Unaffected, by design: a style never changes an element.
- **1.4.4 Resize Text (AA).** Sizes are Tailwind's, which are in `rem`, so they follow the visitor's browser setting. No change.

### Tests

`TextStyleTests.swift`: each of the twelve styles writes its size and weight classes, including the breakpoint class of `display`; the list covers every case; a style does not change the element it is applied to. Changing one style's size failed 1 assertion.

### Migration

1. Add the file. Nothing breaks.
2. Replace each `fontSize` call that is followed directly by a `fontWeight` call, where a style has that pair. A 20-line script did it: 22 replacements in 11 files (8 `title1`, 3 `title2`, 3 `title3`, 2 `heading`, 4 `subheading`, 2 `label`). **Measured:** all 14 output files are byte-identical before and after.
3. Decide the rest by hand. 40 `fontSize` and 15 `fontWeight` calls remain. Five are pairs with no style: 18px medium, 16px medium (twice), 30px medium and 24px semibold. Each needs a new style or a move to the nearest one. The others set a size alone.
4. The four regular-weight styles (`lead`, `bodyLarge`, `body`, `caption`) write `font-normal` where the code today writes nothing. **Inferred:** that changes no pixel unless the element inherits a heavier weight from a parent, in which case it would become lighter. Check each site. I left them out of step 2 so that its output could be identical.

No test breaks.

### Stop rule

Stop migrating if the remaining runs need more than three new styles. A scale that needs fifteen names to describe eight pages is not a scale, and it should be redesigned before more code points at it.

## 15. ExternalLink

**Status:** compiled, 11 tests, used by all eight places that open a new tab, tree-verified. Its security benefit is small and its other benefit is advisory, which is why its confidence is 0.5. New file `Sources/DesignSystem/Components/ExternalLink.swift` (101 lines).

### Problem

- **Measured.** 65 links across the 8 pages open a new tab and carry no `rel` attribute. Item 2 writes the Docs link twice, which makes 73.
- **Read.** Slipstream's `Link(openInNewTab: true)` writes `target="_blank"` and nothing else (`W3C/Elements/TextLevelSemantics/Link.swift:52`).
- **Inferred.** Without `rel="noopener"` the opened page could once reach back and redirect the page that opened it. Current browsers behave as if `noopener` were set, so the attribute now protects only visitors on old ones.
- **Read.** Nothing tells a visitor that a link will open a new tab. WCAG covers this at AAA (3.2.5 Change on Request) and in an advisory technique (G201). It is good practice, not a failure.

### Interface

```swift
public enum NewTab {
    public static let hint = "(opens in a new tab)"
    public static let rel = "noopener"
}

public struct ExternalLink<Content: View>: View {
    public init(
        _ destination: URL?,
        newTab: Bool = true,
        name: String? = nil,
        hint: String? = NewTab.hint,
        @ViewBuilder content: @escaping @Sendable () -> Content
    )

    public init(
        _ text: String,
        destination: URL?,
        newTab: Bool = true,
        hint: String? = NewTab.hint
    ) where Content == DOMString
}
```

`DOMString` is Slipstream's type for plain text. `ExternalLink("Docs", destination: url)` renders:

```html
<a href="…" target="_blank" rel="noopener">Docs<span class="sr-only"> (opens in a new tab)</span></a>
```

The library's link models carry an `isExternal` flag. Passing it as `newTab` lets one call cover both cases; with `false` the result is an ordinary link. `name` is for a link whose content is only an icon: it becomes `aria-label`, with the hint appended. A blank `name` or `hint` is treated as none. It cannot stop a caller passing empty visible text; a link named only by the hint would pass `PageAudit`.

### States

The same as any link. It adds no style.

### Keyboard and screen reader behaviour

- **3.2.5 Change on Request (AAA), technique G201.** Tree-verified at 1440px: all 65 new-tab links that Chromium exposes have a name ending in the hint, for example `link "Docs (opens in a new tab)"` and `link "GitHub (opens in a new tab)"`. The other 8 are the copy of the Docs link in the menu layout that is hidden at that width. At 320px with the menu closed neither copy is exposed, so the figure there is 57.
- **2.5.3 Label in Name (A).** The visible text comes first and the hint after it, so a voice-control user who says "click Docs" still matches.
- **This changes names measured earlier.** Item 1 records `link "GitHub"`; with this item applied it is `link "GitHub (opens in a new tab)"`.
- Sighted visitors get no cue. A visible icon was left out because it would sit beside logos and inside cards. That is a design decision for the owner.

### Named values

The hint text and the `rel` value, both in `NewTab`.

### Tests

`ExternalLinkTests.swift`: target, `rel` and hidden hint on a text link; visible text first; an ordinary link when `newTab` is false; `aria-label` with the hint for an icon link; the hint can be changed or removed; hostile text, name and hint are escaped; `CTAButtonView` (the button-styled link) and `NavigationMenu` write `rel` exactly when external. `PageAudit` gains a rule, `newTabRel`, with its own fixtures. Removing `rel` failed 16 assertions.

### Migration

1. Add the file and the audit rule.
2. Replace `Link(…, openInNewTab:)` in eight places in seven files: `SiteFooter.swift` (twice), `CTAButton.swift`, `SocialLinkView.swift`, `NavigationMenu.swift`, `GeyserLogo.swift`, `OpenSatsLogo.swift` and the packages page.
3. Five existing tests break, four in `SocialLinkViewTests.swift` and one in `SiteFooterTests.swift`. Each asserts an exact `aria-label`, which now ends with the hint. Update them.

**Measured:** the audit rule reports 65 findings on the unmodified site, 73 after the first eight items and 0 now.

### Stop rule

Do not build this if `Link` in the fork (the project's own copy of Slipstream) is changed to write `rel` itself. That is a one-line change in a repository the project owns, and it is the better home. Then keep only the hint, or drop it: pass `hint: nil` if the owner finds the extra words noisy.

## 16. BreadcrumbTrail

**Status:** compiled, 11 new tests, on the four pages that publish breadcrumb data, browser-verified. The search-engine data is byte-identical to before. Its benefit to visitors and to search is not measurable here, which is why its confidence is 0.5. New files `Sources/DesignSystem/Models/BreadcrumbTrail.swift` (60 lines) and `Sources/DesignSystem/Models/Schema/BreadcrumbListSchema+BreadcrumbTrail.swift` (28 lines); `Components/Breadcrumb.swift` rewritten (101 lines).

### Problem

- **Measured.** Four pages publish a breadcrumb list as structured data for search engines. None shows a breadcrumb trail.
- **Read.** Each of the four types the list by hand, with positions numbered 1, 2, 3: `P256K.swift:339`, `PackagesListingPage.swift:80`, `BlogListingPage.swift:47` and `BlogPostPage.swift:93`.
- **Read.** The library has a visible `Breadcrumb` part. No page uses it. It builds its markup as a raw string and inserts each name without escaping (`Breadcrumb.swift:51-67`), and it has no list structure and no current-page mark.
- **Inferred.** Search engines ask that structured data describe what a visitor can see. Whether showing the trail changes anything in search results I cannot measure.

### Interface

```swift
public struct BreadcrumbTrail: Sendable, Equatable {
    public struct Ancestor: Sendable, Equatable {
        public let name: String
        public let path: String
        public init(name: String, path: String)
        public static func isSitePath(_ path: String) -> Bool
    }

    public let ancestors: [Ancestor]
    public let current: String
    public init(_ ancestors: [Ancestor], current: String)
    public var levels: [BreadcrumbLevel] { get }
}

extension BreadcrumbListSchema {
    public init(trail: BreadcrumbTrail, baseURL: String, id: String? = nil)
}

public struct Breadcrumb: View {
    public init(levels: [BreadcrumbLevel], label: String = "Breadcrumb")
    public init(trail: BreadcrumbTrail, label: String = "Breadcrumb")
}
```

`BreadcrumbListSchema` is the existing structured-data type in `SchemaLib` (the project's search-data library); `BreadcrumbLevel` is the existing name-and-link pair. A page states its trail once:

```swift
static let trail = BreadcrumbTrail(
    [.init(name: "Home", path: "/"), .init(name: "Packages", path: "/packages/")],
    current: "P256K"
)
// in the page's schemas:  BreadcrumbListSchema(trail: trail, baseURL: SiteIdentity.url)
// at the top of <main>:   Breadcrumb(trail: trail).contentColumn(.wide)
```

`Breadcrumb` renders `<nav aria-label="Breadcrumb">` holding an ordered list. Each ancestor is a link. The current page is text marked `aria-current="page"`. A trail with no ancestors renders nothing. A path that is not on this site stops the build: it must start with one `/`, not two, and hold no spaces. `Breadcrumb(levels:)`, the older initialiser, takes any list; only its last level is ever marked current.

### States

| State | What changes |
|---|---|
| Link, at rest | `gray-600`, underlined (7.56:1 on white, 7.23:1 on `gray-50`) |
| Link, keyboard focus | 2px `blue-600` outline |
| Current page | `gray-900`, not a link (17.74:1 on white, 16.98:1 on `gray-50`) |

### Keyboard and screen reader behaviour

- **1.3.1 Info and Relationships (A).** Tree-verified on the P256K page: `navigation "Breadcrumb"` holding a list of three items, beside `navigation "Main"`. Two navigation landmarks need different names, and they have them.
- **2.4.8 Location (AAA).** The trail is one of the listed ways to show where a page sits.
- The separators are hidden from assistive technology; the list already gives the order. No criterion requires this.
- **2.5.8 Target Size (Minimum) (AA).** Measured: the links are 38×28px and 62×28px at 320px and at 1440px.
- **1.4.1 Use of Color (A).** Links are underlined.
- **2.4.11 Focus Not Obscured (Minimum) (AA).** These links exposed a fault in item 2. With the phone menu open, its panel covered them: 7 of 101 focus stops were fully hidden. The menu was changed and the count is 0 again. See item 2.
- axe reports nothing new on the four pages.

### Named values

`gray-600`, `gray-900`, the focus ring, and the shared column of item 4.

### Tests

`BreadcrumbTrailTests.swift`: the generated data equals the hand-typed list, as JSON; a base address with or without a trailing slash gives the same result; the current page has a position and no address; the visible names equal the data's names in order; ancestors are links and exactly one element is marked current, also when a middle level has no link; seven paths are accepted or refused; a one-level trail renders no landmark; hostile names are escaped; the trail passes `PageAudit`. Shifting the positions by one failed 2 assertions.

### Migration

1. Add the two files and replace the body of `Breadcrumb`.
2. Add one public modifier to `PageSection.swift`, `contentColumn(_:)`, so the trail can sit in the shared column without being a section of its own (see item 4).
3. On each of the four pages, declare the trail, replace the hand-typed list, and place `Breadcrumb(trail:)` at the top of `<main>`.
4. Two existing tests in `BreadcrumbTests.swift` break. They assert the old markup as a literal string. Update them.

**Measured:** the four pages gain 13 or 15 lines each and lose none. The structured data is unchanged to the byte. The other ten output files are identical.

**Not right yet on one page.** On the blog post the trail starts 64px to the left of the article's text from 1024px up. The article sits in two nested columns (item 4 notes this) and the trail sits in one. It lines up once item 4 removes the inner column.

### Stop rule

Do not show the trail if the owner does not want it on the page. Keep the model and the bridge anyway: they still remove four hand-numbered lists. If no trail is ever shown, consider removing the breadcrumb data instead, since it then describes something no visitor sees.

**Possible only with a build-time generator.** One Swift value becomes both the visible trail and the search data in the same build, and a test compares the two. In most systems the trail is a component and the structured data is written by a separate tool, and nothing checks that they agree.

## 17. Card

**Status:** compiled, 6 tests, replaces six hand-built cards. The generated pages are unchanged apart from the order of class names. New file `Sources/DesignSystem/Components/Card.swift` (85 lines); two cases added to the existing `CardStyle` token.

### Problem

- **Read.** Six containers are given a fill, a border and round corners by hand, in six files:

| Where | Fill | Border | Corners | Padding |
|---|---|---|---|---|
| `CardGrid.swift:77` (the documentation cards) | `gray-50` | yes | 12px | 24px |
| `Accordion.swift:78-80` (each FAQ row) | `gray-50` | yes | 12px | by its children |
| `InstallationSection.swift:77-80` (the install snippet) | `gray-50` | yes | 8px | 16px |
| `FeaturedPackageCard.swift:86-95` (the home page card) | white | yes | 8px | 48px and 32px |
| `PackagesListingPage.swift:188` (each package) | white | yes | 8px | 24px |
| `BlogListingPage.swift:131-134` (each post) | white | shadow | 8px | 32px |

  The previous version of this document counted five.
- **Read.** `CardStyle` in `StyleTokens.swift:33` (the style tokens) is a list of three names with no behaviour. One file gives it meaning, in a private `switch`. The commonest look above, `gray-50` with a border, is not one of its cases.
- **Read.** `FeaturedPackageCard.swift:70-72` carries a comment saying Slipstream has no API for rounded corners or card borders. It has both; `Accordion.swift:79-80` uses them.

### Interface

```swift
public enum CardStyle: Sendable, CaseIterable {
    case elevated   // white fill, gray border (the default)
    case outlined   // gray border, no fill
    case filled     // light gray fill, no border
    case subtle     // light gray fill, gray border (new)
    case raised     // white fill, large shadow, no border (new)
}

public enum CardRadius: Sendable, CaseIterable {
    case large        // 8px
    case extraLarge   // 12px
}

extension View {
    @ViewBuilder public func card(
        _ style: CardStyle = .elevated,
        radius: CardRadius = .large
    ) -> some View
}

public struct Card<Content: View>: View {
    public init(
        _ style: CardStyle = .elevated,
        radius: CardRadius = .large,
        padding: Int = 24,
        @ViewBuilder content: () -> Content
    )
}
```

The modifier is the one place the look is written. It adds classes to an element that already exists, such as a `<details>` row, and adds no wrapper. `Card` is a `<div>` with padding and the modifier, for new code. No page uses it yet; all six migrations use the modifier. Its `padding` goes through Slipstream's spacing, which snaps to Tailwind's scale: 23 becomes 24px, and a negative or very large value becomes the nearest step without complaint.

### States

None of its own. Hover effects stay with the caller: two of the six lift or change border under the pointer and four do not.

### Keyboard and screen reader behaviour

A card is a `<div>` with no role and takes no focus. When a whole card is a link, the link's name still comes from the card's text. Nothing changes for assistive technology (**1.3.1**, **4.1.2** unaffected; `PageAudit` passes on the migrated parts).

### Named values

White and `gray-50` fills, a `gray-200` border, radii of 8 and 12px, one shadow. When item 12 lands the fills become surfaces.

### Tests

`CardTests.swift`: each of the five styles writes exactly its fill, border and shadow classes; the larger radius replaces the default; `Card` is one `<div>`; the modifier adds no wrapper to a `<details>`; `FeaturedPackageCard` and `Accordion` get their look from it. Dropping the border from `subtle` failed 2 assertions.

### Migration

1. Add the file and the two enum cases.
2. Replace the six. In five the modifier takes the place of a class string or a short chain; `FeaturedPackageCard` loses its private `switch`.
3. No test breaks, with one condition. `FeaturedPackageCardTests.swift:72` checks for the classes as one string in one order. The modifier writes fill, then border, then corners, to match it.

**Measured:** all 14 output files are identical once the class names inside each attribute are sorted.

### Stop rule

Do not build this if the six are about to be redesigned individually. It encodes today's looks. Build it when a seventh card is needed, or with item 12, whichever comes first.

## 18. PackageFacts

**Status:** compiled, 5 tests, used for every mention of the version and platforms. The generated pages are byte-identical. New file `Sources/DesignSystem/Models/PackageFacts.swift` (82 lines).

### Problem

- **Measured.** The package version, "0.25.1", is typed four times in two files: `P256K.swift:127`, `:131` and `:137` (the Xcode instructions, the Swift Package Manager line and the CocoaPods line) and `SiteGenerator.swift:195` (the text file for AI crawlers).
- **Read.** The list of platforms is typed three times: as data at `P256K.swift:302`, and inside sentences at `P256K.swift:250` and `SiteGenerator.swift:210`. The minimum Swift version is typed in the same two sentences.
- **Inferred.** A release means finding and editing each one. Missing one publishes an install line for the wrong version. `P256K.swift` is already the most-changed file in the repository, at 21 commits.

### Interface

```swift
public struct PackageFacts: Sendable, Equatable {
    public let name: String
    public let packageName: String
    public let repositoryURL: String
    public let version: String
    public let minimumSwift: String
    public let platforms: [String]
    public let licenseName: String
    public let licenseURL: String

    public init(
        name: String, packageName: String, repositoryURL: String, version: String,
        minimumSwift: String, platforms: [String], licenseName: String, licenseURL: String
    )

    public static func isReleaseVersion(_ string: String) -> Bool
    public var swiftPackageLine: String { get }
    public var podLine: String { get }
    public var platformList: String { get }
}
```

The site declares one value, `SiteDefaults.p256k`, in `Sources/21-dev/Shared/SiteDefaults.swift` (the site's shared settings). The three computed properties give the Swift Package Manager line, the CocoaPods line and the phrase "iOS, macOS, watchOS, tvOS, and Linux". Creating a value whose version is not three dot-separated numbers stops the build.

### States

None. It is a value.

### Keyboard and screen reader behaviour

None. The words on the page do not change.

### Named values

One version, one minimum Swift version, one list of platforms, one licence.

### Tests

`PackageFactsTests.swift`: both install lines carry the version; a new version changes every derived string and nothing else; the platform phrase for zero, one, two and five platforms; three valid and nine invalid version strings. Hard-coding the version in the CocoaPods line failed 1 assertion.

### Migration

1. Add the file and the one value in `SiteDefaults.swift`.
2. Replace six literals in `P256K.swift` and one in `SiteGenerator.swift`.

Nothing breaks. **Measured:** every HTML file and `llms-full.txt` (the full-text file for AI crawlers) is byte-identical before and after. After the change the string "0.25.1" appears once in `Sources/21-dev`.

**Not covered.** `Resources/21-dev/llms.txt` is a hand-written file, and the version history in prose ("removed in 0.24.0") is history, not a fact about the current release. Both stay as text.

### Stop rule

Do not build this if the site will only ever describe one package and a release is rare enough that four edits are no burden. Do not replace it with a version fetched from the network at build time: that would make the output depend on when the site is built (see item 10).

**Possible only with a build-time generator.** A malformed version is a failed build, not a wrong page. A design system that receives the version as a prop at run time can only render what it is given.

## 19. WordmarkIcon

**Status:** compiled, 6 tests, replaces eight icon files. The generated site is byte-identical. New file `Sources/DesignSystem/Icons/WordmarkIcon.swift` (82 lines); eight files deleted (328 lines).

### Problem

- **Measured.** Eight files in `Icons/` draw an organisation's name as text, for organisations with no logo artwork: `BitchatPlaceholderIcon.swift`, `DamusPlaceholderIcon.swift`, `OlasPlaceholderIcon.swift`, `PrimalPlaceholderIcon.swift`, `SynonymPlaceholderIcon.swift`, `NostrTVPlaceholderIcon.swift`, `GalaxoidLabsPlaceholderIcon.swift` and `GordianSeedToolPlaceholderIcon.swift`. Together they are 328 lines.
- **Measured.** A `diff` of two of them differs in the word and in how one colour constructor is spelled, and in nothing else. Six draw one line and two draw two.
- **Read.** One of the eight, `NostrTVPlaceholderIcon`, is used nowhere.
- **Read.** Each draws its word twice, a dark copy one unit behind a light one, as a shadow. Read aloud, that is "BitchatBitchat".

### Interface

```swift
public struct WordmarkIcon: View {
    public let lines: [String]
    public init(_ word: String, role: IconRole = .decorative)
    public init(lines: [String], role: IconRole = .decorative)
    public static let maximumLines: Int
    public static func baselines(lineCount: Int) -> [Int]
}
```

Used as `WordmarkIcon("Damus")` or `WordmarkIcon(lines: ["Galaxoid", "Labs"])`. `IconRole` is item 3's choice between decoration and content. It draws a 256-unit square with one to three centred lines; a fourth line is dropped. `baselines` gives the vertical position of each line and reproduces the positions the eight files used.

### States

None.

### Keyboard and screen reader behaviour

- **1.1.1 Non-text Content (A).** Decorative by default, so the doubled word is hidden and the link around it supplies the name once (item 3). With `.informative(label:)` it is exposed as one image with one name.

### Named values

Type size 56, weight 600, the system font, and three greys (`#333333`, `#f8f8f8`, `#666666`), all inside the drawing.

### Tests

`WordmarkIconTests.swift`: one line draws the dark copy at 129,141 and the light copy at 128,140; two lines keep the positions the old files used; baselines stay inside the square for one to three lines; a fourth line is dropped and no line renders an empty drawing; the name is escaped; the two roles. Moving the baseline by one unit failed 2 assertions.

### Migration

1. Add the file.
2. Replace the seven uses in `P256K.swift`.
3. Delete the eight files. Search `Sources/` and `Tests/` for their names first; the only other reference is the icon list in the test file of item 3.

No existing test breaks. **Measured:** all 14 output files are byte-identical before and after.

### Stop rule

Do not build this if real logos for these seven organisations are on the way. Then delete the placeholder files as each logo arrives and skip the merge.

## 20. CodeBlock

**Status:** compiled, 14 tests, replaces both code views on the P256K page, browser-verified at 320, 768 and 1440px. It is half a point ahead of row 21; treat the two as interchangeable. New file `Sources/DesignSystem/Components/CodeBlock.swift` (152 lines).

### Problem

All **measured** on the unmodified site unless marked.

- **Code is cut off on a phone.** At 320px the code panel is 272px wide and hides what does not fit. The code inside is 340px wide. The end of each long line cannot be seen and cannot be scrolled to. WCAG 1.4.10 Reflow (AA) says content must not be lost at this width.
- **The copy button is off-screen there.** Its right edge is at 428px on a 320px screen.
- **The markup is invalid.** Each line of code is a `<p>` inside `<pre>`: 18 of them, and 6 `<br>`. HTML allows neither a paragraph nor a block there.
- **Read.** The code view exists twice. `CodeHeroSection.swift:83-122` (the P256K page's top section) duplicates `TabbedCodeBlock.swift:29-70` (the tabbed code view): 38 lines.
- **Read.** Highlighted words are joined into a raw HTML string without escaping (`CodeHeroSection.swift:456-479`). A sample containing `<` would break the page. The match is by substring, so the keyword `let` also colours the end of `outlet`.

### Interface

```swift
public struct CodeBlock: View {
    public struct Segment: Sendable, Equatable {
        public let text: String
        public let cssClass: String
        public init(text: String, cssClass: String)
    }

    public let lines: [CodeLine]
    public let label: String
    public let copyLabel: String?
    public init(lines: [CodeLine], label: String = "Code sample", copyLabel: String? = "Copy code")
    public var plainText: String { get }
    public var markup: String { get }
    public static func segments(for line: CodeLine) -> [Segment]
}

extension CodeBlock.Segment: Hashable {}

// Added to TabbedCodeBlock:
public func makeTabs(id: String = "code-hero") -> Tabs
```

`CodeLine` is the library's existing model for a line of code and the words in it to colour. `Tabs` is the existing tab part. `CodeBlock` renders a dark panel holding `<pre><code>` and, unless `copyLabel` is `nil`, item 13's copy button. Inside `<code>` each coloured run is a `<span>` and lines are separated by a line break. `segments` splits one line into runs; a highlight that is a word matches only a whole word.

**It uses one raw string, on purpose.** The first version built the spans as Slipstream views. The second review found that the renderer collapses runs of spaces in text two levels below `<pre>`, so `"    return  x"` came out as `" return x"` while the copy button still held the real text. `markup` now writes the spans itself, escapes every character it did not write, and is handed to the page as raw HTML. The two samples on the site have no indented line, which is why the page comparison did not show it.

### States

| State | What changes |
|---|---|
| Code fits | No scroll bar. The panel looks as it did |
| Code wider than the panel | The code scrolls sideways inside the panel. The copy button stays put |
| Code, keyboard focus | 2px `blue-400` outline (6.53:1 on the panel) |
| Copy button | As item 13 |

### Keyboard and screen reader behaviour

- **1.4.10 Reflow (AA).** Measured at 320px: 192px of the 340px of code is visible and the rest scrolls. Nothing is cut off. The page is no wider than the screen.
- **2.1.1 Keyboard (A).** A scrolling area must be reachable without a pointer, so the `<pre>` takes focus. Measured: six presses of the Right arrow scroll to the end (148 of 148px), the next Tab reaches "Copy code" with its right edge at 280px, and Enter copies all 12 lines.
- **4.1.2 Name, Role, Value (A).** Tree-verified: `region "ECDSA code sample"`, focusable. Each tab's panel is named for its tab.
- **2.4.7 Focus Visible (AA).** Measured outline: `2px solid rgb(96, 165, 250)`. Item 1's `FocusRing` gained an `onDark` case for this.
- **1.3.1 Info and Relationships (A).** `<p>` and `<br>` inside `<pre>`: 0. The text inside `<code>` is the sample exactly, including indentation, double spaces and tabs.
- **Colour is unchanged.** The 36 coloured runs of each sample have the same text and the same class before and after. Two of those colours fail contrast (item 12).

### Named values

The panel colour `#1c1e28`, 12px monospace, a 16px corner radius, the dark focus ring. The four syntax colours stay in `CodeModels.swift` (the code models).

### Tests

`CodeBlockTests.swift`: the text inside `<pre>` equals the sample; no `<p>`, `<br>` or `<div>` inside it; no whitespace is added around the code and none inside it is lost; the scrolling area is focusable, named and scrolls sideways; highlights match whole words, with a test where the word first appears inside a longer one; segments always rebuild the line; three hostile samples are escaped and reach the copy button intact; an empty sample passes `PageAudit`; both consumers render through it. Two mutations failed 4 and 2 assertions. The second was missed at first and showed that no test put a keyword inside a longer word.

### Migration

1. Add the file.
2. In `TabbedCodeBlock.swift`, build each tab from `CodeBlock`. In `CodeHeroSection.swift`, delete the duplicate tab builder and the three private views that drew lines. The first file goes from 72 lines to 45 and the second from 481 to 326.
3. Remove the dead class `shadow-3xl` (item 8); it was on the old panel.

No existing test breaks. It needs items 1 and 13.

### Cost

One more Tab stop for each visible code panel. No script beyond item 13's.

### Stop rule

Do not build this if syntax colouring moves to a highlighter that writes its own markup. Then keep only the scrolling panel and the keyboard access.

## Folder by folder

Each folder lists what was found, then additions, then removals, merges and repairs. "No addition warranted" is a finding. Where the proof already made a change, it says so.

### `Tokens/` (named values; 2 files, 4 after the additions)

- **Found.** Three enums. Two return class strings; one (`CardStyle`) is a bare list of cases implemented in one part. No colour, spacing, type or motion value is named. No test names any of them.
- **Add.** Items 12 (colour) and 9 (motion).
- **No addition warranted for spacing.** The 151 typed spacing values use 13 steps of Tailwind's own scale, which Slipstream already types. Naming the steps again would add a layer and remove nothing. The spacing that deserves a name, the page gutter and the section rhythm, is in item 4.
- **Remove `MaxWidth`** from `LayoutTokens.swift` (the file that holds the layout tokens) once item 4 lands. Five uses return a class string for something Slipstream types, and three of its five cases (`sixXL`, `sevenXL`, `full`) are used nowhere.
- **Merge `ButtonStyle.cssClasses`** into item 12's `accentSolid` surface. Its `focus:ring-2` (two uses) becomes `focusRing()` from item 1.
- **Keep `CardStyle`.** The previous version said to remove it unless a `Card` part was built. Item 17 builds one, gives the enum its implementation and adds two cases.

### `Foundations/` (text elements; 9 files, 11 after)

- **Found.** Eight small wrappers under the `Typography` namespace, each pairing an HTML element with colours and sizes. Only the blog's Markdown converter uses them (11 references in one file). Six have no test. They hard-code `gray-900`, `gray-700`, `blue-600`.
- **Found.** Text style is not defined here. It is written inline 50 times across the library and the site.
- **Add.** Items 14 (text styles) and 5 (sentences with links). Row 22 would add three more elements.
- **Repair.** Links have two colours. `Typography.Link` in `Typography+Link.swift:35` (the Markdown link) and the package cards at `PackagesListingPage.swift:184` are `blue-600`; the six inline links on the P256K page are `orange-500`. Pick one. Item 5 gives the six an underline and leaves the colour alone.
- **Repair.** `MarkdownRenderer.swift` (the Markdown converter in the site) has no case for a fenced code block, an image or a table (**read**). A code block has no child nodes, so it would vanish from a post. An image would show only its alternative text. A table would keep its words and lose its grid. The one existing post has none of these. This is row 22.

### `Layouts/` (page skeletons; 1 file, 3 after)

- **Found.** One layout, `BasePage`, with 12 parameters, 2 initialisers and 6 `RawHTML` calls. It is the fourth most-changed file. It is well tested (52 references).
- **Add.** Items 4 and 6. Item 9 gives `BasePage` one conformance, through which it contributes the reduced-motion rule.
- **Repair.** `BasePage.swift:129` and `:132` write the author and each tag into a raw string without escaping. A tag containing a quote breaks the `<head>`.
- **Remove the placeholder initialiser** at `BasePage.swift:68-94` and `PlaceholderView` (a full-screen text part). Only tests call them.

### `Components/` (page parts; 27 files, 32 after)

- **Found.** 36 public declarations, 19 with no test. 60 of the 78 raw class strings live here. Four parts carry their own CSS.
- **Add.** Items 2, 13, 15, 17 and 20.
- **Repair `Tabs`.** The focused control is a 1×1px radio and its label shows nothing (fails 2.4.7 Focus Visible, AA, **measured**). Add a focus style to the label for `:has(:focus-visible)`, and a group name. Half a day on one page; it scores 8 (1 × 5 × 0.8 ÷ 0.5) and is a repair, so it is not one of the twenty.
- **Repair `SectionIntro`.** Render the title as a heading (`SectionIntro.swift:82`). One line. Five section titles join the outline.
- **Repair `SiteFooter`.** The `backgroundColor` parameter is ignored: `SiteFooter.swift:212` hard-codes the colour.
- **Repaired in the proof: three parts that made pages wider than a phone.** At 320px the P256K page was 355px wide and the blog list 327px (**measured**). One class each fixed them: the sponsor row in `CodeHeroSection.swift` now wraps; the logo grid in `IconGallery.swift` has two columns below 640px, not three; the tag row in `BlogPostHeader.swift` wraps. All 8 pages now fit at 320, 375 and 768px.
- **Merged in the proof: the code views.** `CodeHeroSection.swift:83-122` duplicated `TabbedCodeBlock.swift:29-70`. Item 20 replaces both.
- **Not repaired: the blog list's post card.** After the tag-row repair it is 293px wide in a 272px column at 320px, so it fits the screen with 3px to spare and still overflows its column (**measured**; the second review noticed). The cause is the nested column inside the card, 48px of padding, plus the longest word. It goes when item 4 removes the inner column.
- **Used in the proof: `Breadcrumb`.** No page used it. Item 16 rewrites it and puts it on four pages.
- **Remove the email reversal** in `SiteFooter.swift:45-52` and `:150`. The address is written backwards and flipped with CSS to deter scrapers, but the same link's `href` holds it in plain text. The text in the page is "ved.12@olleh" (**measured** in the Tab-order dump), and that is the text a screen reader is given. This is the owner's call; the proof left it alone.
- **Repair `Callout`.** Its eight classes that begin `[&_`, at `Callout.swift:67`, cannot produce CSS (**inferred** from the `&` finding above). No page uses the part yet. Item 8's audit will report them the first time one does.
- **Remove stale comments.** Twelve say "TODO: Missing Slipstream API". At least five describe an API that exists (max-width, hover, corner radius, border, minimum height).

### `Icons/` (SVG drawings; 28 files, 22 after)

- **Found.** 28 icons, 24 with no test, none with accessibility attributes. 67 hex colours and 29 inline `style` attributes, all inside brand artwork where they belong.
- **Add.** Items 3 and 19.
- **Merged in the proof: eight placeholder icons into one.** That is item 19. It keeps the doubled drawing, so the output is unchanged; the copy is hidden from screen readers by item 3.
- **Remove three unused icons**: `CloudIcon`, `HeartIcon` and `DamusIcon`. A fourth, `NostrTVPlaceholderIcon`, went with item 19.
- **Repaired in the proof: two dead classes** in `GeyserLogo.swift:53` and `OpenSatsLogo.swift:67` and `:71` (item 8). If the Geyser logo was meant to be orange, it needs a real fill; removing the class changes nothing on screen.
- **Move site-specific artwork out.** The library's own guide says it "stays agnostic of any single site" (`Sources/DesignSystem/AGENTS.md:10`). Six icons are logos of organisations that use P256K, two more are sponsor logos, and `SponsorLogo` in `Models/` names those two sponsors. They belong in `Sources/21-dev`.

### `Models/` (data passed to parts; 14 files, 17 after)

- **Found.** 20 public types, 10 with no test. They are plain values and mostly fine.
- **Add.** Items 10, 16 and 18, and row 21.
- **Repair random identifiers.** `UUID()` appears at `AccordionModels.swift:37`, `ContentItemModels.swift:15`, `FAQModels.swift:53` and `BlogPostHeader.swift:120`. None reaches the HTML today, but the rulebook requires identical output from identical input, and one refactor would leak them.
- **Repaired in the proof: date formatting.** That is item 10.
- **Repaired in the proof: `CodeHighlight`.** Highlighting found a substring (`CodeHeroSection.swift:456`), so `let` also matched inside a longer word, and the text was not escaped. Item 20 matches whole words and escapes.

### `Models/Schema/` (search-engine data bridges; 1 file, 2 after)

- **Found.** One 22-line extension that turns the library's FAQ items into structured data for search engines. It is the right pattern: one list of questions feeds both the visible accordion and the data.
- **Add.** Item 16's bridge, which does the same for breadcrumbs. Row 21 extends the FAQ list to a third consumer.

### New folders

- **`Utilities/`**: item 1. The rulebook already names this folder.
- **`Audit/`**: items 7, 8 and 11, and the generated palette table that item 11 reads.

## Ideas that exist only because Swift generates the site

Each is possible here because the parts, the pages and the build are one Swift program.

| Idea | Where | Why a typical design system could not |
|---|---|---|
| The build refuses to write a page that fails a structural rule | Item 7 | It ships parts to applications it does not build |
| Text contrast is checked from class names, with no browser | Item 11 | Its colours are variables whose values are set in each application at run time |
| A class with no CSS rule fails the build | Item 8 | The CSS is compiled elsewhere, after the parts are published |
| Legal colour pairings are a function, and a test proves every one | Item 12 | Tokens stored as CSS variables or JSON allow any pairing; a bad one shows only when rendered |
| The current-page mark is computed per page at build time | Item 2 | Browser-side components must read router state while the page runs |
| A layout type contributes a site-wide CSS rule by conforming to a protocol | Item 9 | It has to ask each application to paste the rule into its own stylesheet |
| "Same input, same output" is tested by building twice and comparing bytes | Item 10 | Dates are formatted in each visitor's browser; there is no single output |
| One value feeds the visible trail and the search data, and a test compares them | Item 16 | The trail is a component and the data comes from a separate tool |
| One list feeds the page, the search data and `llms-full.txt` (the text file for AI crawlers) | Row 21 | Each of those is produced by a different tool |
| A malformed version number stops the build | Item 18 | It can only render the value it is handed at run time |
| Code samples are compiled, and run, by the site's own test suite | Row 23 | Its language is not the language of the samples it displays |

## Further ideas, ranked

Scored the same way. Row 21 is built and is in the patch; rows 22 and 23 are not built.

| Rank | Idea | Evidence | R | B | C | E | Score |
|---|---|---|---|---|---|---|---|
| 21 | FAQ text feed: the page's FAQ list also writes the text file for AI crawlers | The generator retypes eight answers by hand (**read**); seven match the page and one was edited (**measured**). Built, 7 tests, in use | 1 | 2 | 1.0 | 1 | 2 |
| 22 | Markdown blocks in `Foundations/`: code block, image, table | The blog's Markdown converter has no case for them (**read**). No post uses one yet | 2 | 3 | 0.5 | 1.5 | 2 |
| 23 | `VerifiedSample`: samples compiled by the test suite | The site guide asks for "complete runnable code samples" (`Sources/21-dev/AGENTS.md:15`); nothing checks them (**read**). Needs a new dependency and rulebook review | 1 | 3 | 0.5 | 3 | 0.5 |

The `Tabs` repair under `Components/` scores 8. It is a repair to an existing part, so it is not ranked here.

### Row 21 in brief: the FAQ text feed

It is half a point behind item 20 and is in the patch, so it is described here. Two members were added to `Sources/DesignSystem/Models/FAQModels.swift` (the FAQ model; now 104 lines).

**Problem.** `SiteGenerator.swift:198-223` (the program's entry point) writes `llms-full.txt`, a text file that gives AI crawlers the site's content. It retypes eight of the P256K page's FAQ answers as string literals (**read**). Seven match the page word for word today; the eighth was edited by hand to write out an address the page shows as a link (**measured**). The same answers already feed the visible FAQ and the structured data for search engines from one list (`FAQModels.swift:29-36`). The text file is the third consumer and the only one with its own copy.

```swift
extension FAQItem {
    public func markdownAnswer(pageURL: String? = nil) -> String
}

extension Array where Element == FAQItem {
    public func markdown(pageURL: String? = nil) -> String
}
```

`FAQItem` is the library's model for one question and its answer. `markdownAnswer` renders the answer and writes each link as `[text](address)`. A link to a place on the same page (`#installation`) or to a path on the same site (`/blog/`) is made absolute using `pageURL`; with no `pageURL` it becomes plain text. `markdown` joins a list: each question in bold, its answer on the next line. The generator's 25 retyped lines become one expression over `P256KPage.faqItems`.

**Measured.** Every HTML file is unchanged and `llms-full.txt` differs in one line: the hand-written "See https://docs.21.dev/… for how" becomes "See the [Migrating to P256K](https://docs.21.dev/…) guide for how", which is the page's wording with the address kept. Dropping the address in a mutation failed 3 assertions.

**Limits.** An answer is flattened to one line, so a list or a code sample inside an answer would lose its shape. A `]` in link text or a `)` in an address is not escaped. The file carries the eight answers that are also flagged for search data, not all eleven; that filter is unchanged.

**Why it scores 2.** It removes eight retyped answers and no measured defect, which the rule calls consistency. It changes no HTML page; its reach of one is the text file.

**Stop rule.** Do not build this if the text file is meant to say something different from the page. Then the copy is deliberate, and it needs a comment saying so.

## If Slipstream changes first

Slipstream here is a fork the project owns (`21-DOT-DEV/slipstream`, pinned at `752bf91`; its last commit is dated Jan 11, 2026). Several items above exist because of something Slipstream does or lacks. Changing Slipstream first would shrink those items, and in three cases would take most of an item out of this library. This section says which, so the list stays usable either way. It was written after both reviews and has not been reviewed.

No specification becomes wrong. Each one states a problem with evidence, a behaviour, the criteria it serves and tests on the generated HTML. Those hold wherever the code ends up. What changes is how much is left to build here.

All locations are **read** at the pinned revision; sizes and effects on rank are **inferred**. I probed three of the behaviours again for this section: the missing `sm:` prefix, the `&amp;` in class names, and the typed focus outline.

| Change in Slipstream | Where | Size | Items it touches | What happens to them |
|---|---|---|---|---|
| Typed `aria-label`, `aria-current`, `aria-hidden` and `role`; `accessibilityLabel` stops writing `alt` on anything but an image | `W3C/Attributes/View+accessibilityLabel.swift:12` | Half a day | 1; and 2, 3, 13, 15, 16, 20, which call it | Most of item 1 moves upstream. What stays here is `visuallyHidden()`, `focusRing()` and the migration |
| Outline offset, and a visually-hidden helper | The fork's own guide lists outline offset as not implemented (`Documentation.docc/Guides/SlipstreamForTailwindCSSDevelopers.md:162`) | Half a day | 1 | The rest of item 1 becomes two named constants |
| `Link(openInNewTab:)` writes `rel="noopener"` | `W3C/Elements/TextLevelSemantics/Link.swift:52` | One line | 15 | The `rel` half of item 15 is done for every link at once. Only the spoken hint is left |
| An icon role on `SVG`, hidden from assistive technology unless named | The SVG element | Half a day | 3 | Item 3 could move upstream whole. That is a design decision for the fork, because it changes the default for every user of it |
| The renderer stops putting a line break between inline elements, and keeps spaces below `<pre>` | `Rendering/Render.swift:30` and `Rendering/RenderSitemap.swift:65`, which print through SwiftSoup | A day, with care | 5, 20 | The stray space goes everywhere, not only where `InlineText` is used. Item 5 keeps its underline, which is where its score comes from. Item 20 can build its spans as views again |
| A class name containing `&` reaches Tailwind unescaped | The class attribute is serialised by SwiftSoup | Half a day | 8, 2 | One kind of dead class disappears at the source. Item 2's Safari rule can be a class. The `Callout` repair comes free |
| Component CSS is collected through `Link`, `Button` and `.environment(…)` | `Fundamentals/View+styleCollection.swift`; `Link.swift` and `Button.swift` have no `style(environment:)` | A day | 2, 12 | The current path can come from the environment, so item 2 no longer touches five page files. A surface can be carried down the tree, which closes the gap item 12 admits |
| `Condition(startingAt: .small)` writes the `sm:` prefix | `TailwindCSS/Condition.swift:82-83` | One line | 4 | **This one changes the site.** The ten gutter chains would become 16px below 640px, where they are 24px today. See below |
| `ButtonType` gains a `button` case | `W3C/Elements/Forms/Button.swift:7-10` | One line | 13 | `CopyButton` drops one hand-written attribute |
| Numbers are formatted without the machine's locale | `W3C/Elements/DocumentMetadata/Viewport.swift:126`, `TailwindCSS/Size.swift:23` | Two lines | 10 | Item 10's claim becomes true in every language. This can only be fixed upstream |
| `Color` accepts a custom value | `TailwindCSS/Color.swift` | A day | 12 | The six code-panel colours can be tokens. Item 11 is unaffected; it reads class names |
| A way to inspect each rendered page before it is written | `Rendering/RenderSitemap.swift:65` | Half a day | 7 | The gate renders each page once, not twice |

### What this does to the ranking

- **Three items could leave the twenty.** Item 1, if the ARIA modifiers go upstream: the need stays at the top, but the code written here drops to a few lines. Item 3, if icon roles go upstream. Item 15, if `rel` goes upstream and the owner does not want the spoken hint.
- **What would take their places.** Row 21 first; it is built. Then rows 22 and 23, which are not.
- **Eight items get smaller and keep their place:** 2, 5, 7, 8, 10, 12, 13 and 20.
- **Item 12 could rise.** Its confidence is 0.8 because it is not migrated and cannot check that a part names the right surface. Carrying the surface through the environment removes the second reason.
- **Nine are untouched:** 4 (but see below), 6, 9, 11, 14, 16, 17, 18 and 19.

### One change that must not land by accident

The missing `sm:` prefix looks like a one-line bug fix, and it is. But ten places on the site write "16px, then 24px from the small breakpoint", and today all ten render 24px at every width because the prefix is missing. Fix the prefix and every page's side padding drops to 16px on phones. That may be what was intended. It is not what visitors see now, and `PageSection` (item 4) encodes what they see now. Decide the gutter in item 4 first, migrate the ten places, and then fix the prefix. In that order the fix changes nothing visible.

### Why the list is still the reference

- **The stop rules already point upstream.** Items 1 and 15 say: if Slipstream gains this, use that.
- **The tests are written against the HTML, not against this library's types.** "The attribute is `aria-label` and never `alt`" is as good a test for a Slipstream modifier as for item 1's. They can move with the code.
- **The three audits check the output.** `PageAudit`, `ClassAudit` and `ContrastAudit` (items 7, 8 and 11) do not care where a fix was made. They are how an upstream change gets verified on this site, and how its regressions get caught.
- **The evidence does not move.** The counts, the file and line references and the browser measurements describe the site at `50aaba5`. An upstream change removes a cause; the measurement that shows the effect is still the one to repeat.

### What I would send upstream first

1. The ARIA modifiers, `rel` on new-tab links, the `button` type and the locale-free number formatting. Small, safe, and they shrink items 1, 13 and 15 and complete item 10.
2. Style collection through `Link`, `Button` and the environment, before items 2 and 12 are migrated, so they can be migrated the simpler way.
3. The whitespace change on its own, with nothing else in the same release. It alters the bytes of every page, so every "byte-identical" comparison in this document needs a fresh baseline after it.
4. The `sm:` prefix last, after item 4.

## What I would do first

Each step names the items it needs, so the order can be followed. Where the patch's final version of a file uses a later item, the step says so.

1. Land items 1 and 13 together. The copy buttons are broken for every visitor today, and `CopyButton` uses two modifiers from item 1. About a day and a half.
2. Land items 3, 2 and 5. They remove the three Level A failures that the scanner and my own measurements found: unnamed links, a menu the keyboard cannot open, and links marked by colour alone. Take item 2's files from `steps/0001`; the final version also needs items 9, 14 and 15.
3. Land item 6 with the footer heading fix and the one-line `SectionIntro` id repair. Then switch on item 7 in the generator. It passes at this point only if its new-tab rule is left out, or if item 15 has landed (step 6).
4. Land item 8 with its three class removals: the two in the logo files and `shadow-3xl`. Then add its audit step after the Tailwind step. With those in place it passes.
5. Land the small ones that need no decision, in any order: 10, 9, 18, 19 and row 21. Each leaves the pages unchanged or changes one measured thing.
6. Take three decisions that are the owner's: whether new-tab links should announce themselves (item 15; its `rel` attribute needs no decision), whether a breadcrumb trail should be visible (item 16), and whether the five text-style pairs with no name get one (item 14).
7. Land item 20. It needs items 1 and 13.
8. Decide the orange question in item 12 before any colour migration. After item 12, make item 11 a gate.
9. Adopt items 4, 14 and 17 file by file, when a file is being changed anyway. They are refactors with no visitor-facing effect. Item 16's visible trail waits for item 4's column.

Two Level A matters are left after all of this, and both are repairs, listed under `Components/`: five section titles that are paragraphs and not headings (1.3.1), and the footer's reversed email address (1.3.2), which is the owner's call.

## What changed from the version with eight

The previous version of this document specified eight additions and listed ten more in a table. This one specifies twenty.

- **The eight are all here.** Six keep their numbers. `PageShell` and `PageAudit` move from 5 and 6 to 6 and 7; the colour tokens move from 7 to 12; `CopyButton` moves from 8 to 13.
- **Nine of the ten table rows were built.** Eight are among the twenty: items 8, 9, 14, 15, 16, 17, 18 and 20. The ninth, the FAQ text feed, is built and is row 21. The tenth, `VerifiedSample`, is not built and is row 23.
- **Four candidates are new.** Each came out of building the others: `InlineText` (item 5), `CalendarDate` (item 10), `ContrastAudit` (item 11) and `WordmarkIcon` (item 19).
- **One rule was dropped.** The previous version gave a full specification only to items with a benefit of 3 or more. Twenty do not exist above that line, so rank is now by score alone.

Building the rows showed that six statements in the previous version were wrong. Each is corrected where it appears:

- The page overflow at 320px was blamed on the code panel. **Measured:** it comes from the sponsor row, the logo grid and the blog's tag row. The code panel has a different fault: it cuts lines off.
- "The motion is colour fades." **Measured:** 11 of the 157 animated elements rotate and 3 grow on hover.
- "Five hand-built cards in 5 files." **Read again:** six in six files.
- A Markdown image or table "would vanish". **Read again:** a fenced code block would vanish; an image would keep only its alternative text; a table would keep its words and lose its grid.
- The package-facts row claimed a reach of two pages. One HTML page and one text file are involved.
- The open phone menu was measured as covering no focused element. That was true only because nothing focusable sat under it. The breadcrumb links of item 16 did, so the menu was changed (item 2).

## Proof

All of this ran in a throwaway clone at `50aaba5`. The repository's working tree gained only this document and the folder `design-library-additions-proof/` beside it.

| Step | Result |
|---|---|
| Compile, Swift 6.3 | Clean build, no errors |
| `swift test`, unmodified clone | 1,196 tests in 135 suites pass |
| `swift test`, with everything | 1,367 tests in 156 suites pass; 171 new test functions in 21 files |
| Existing tests broken by the changes | 11 tests in 5 suites. Nine asserted a defect. Two asserted the old breadcrumb markup as a literal string. All updated |
| Mutation checks, items 1 to 3 | 4 deliberate bugs; the tests caught all 4 |
| Mutation checks, the rest | 17 deliberate bugs, at least one in each new part. 16 caught at first. One was missed and showed a gap in a test, now closed; all 17 are caught |
| Site generated and CSS compiled as CI does | 8 pages; the generator's audit gate passes |
| `swift run 21-dev audit` on the result | `PageAudit` 0 findings (213 on the unmodified site); `ClassAudit` 0 (4 before); `ContrastAudit` 9 failing pairs, reported and not counted. On an empty folder, or one with no stylesheet, it exits with an error |
| The generator's gate, with one rule made to fail | 73 findings printed, exit status 1, no file written |
| axe-core 4.14.1, 64 combinations | 6 failing rules before, 1 after (contrast) |
| Contrast of proposed pairs | 40 of 40 pass in the browser; Swift and browser values agree |
| Static contrast audit against the browser | The 8 failing pairs axe reports in the light scheme, the extra pair in the dark scheme, and one pair of gradient text that axe only marks for review |
| Four widths, dark mode, reduced motion | Menu correct at 320, 768, 1024 and 1440px. With reduced motion on, 0 of 1,321 elements animate |
| Header geometry after the menu change | Closed: logo, button and links at the same pixel positions at all four widths as before that change, and within 1px of the unmodified site at 1440px. Open at 320px: no overlap with `<main>` on five pages |
| Focus covered by the header, 320×568 | 0 of 109 stops with the menu closed, 0 of 101 open |
| Horizontal overflow | 2 pages at 320px before; none at 320, 375 or 768px after |
| Output unchanged by a migration | Byte-identical for items 10, 14, 18 and 19; identical after sorting class names for item 17; additions only for item 16; one line of one text file for row 21; the same 36 coloured runs per sample for item 20 |
| Output under three time zones and in German | Every file identical after item 10; two files differed before. In Arabic all 8 pages still differ, through Slipstream (item 10) |
| Interactive cost | Menu: no script. Copy: 530 B script, 0.37 ms. Nothing else added a script |

**How the pages were served.** The baseline runs and the first proof runs of the eight used a 20-line Node.js file server that also sent the production security header. Partway through I was told to serve the site only with `docker run --rm -d -p 8080:80 -v $(pwd)/Websites/21-dev/:/usr/share/nginx/html nginx:alpine`. Everything since has used that, including the baseline measurements for the twelve newer items, which were taken by running the same command from an unmodified clone. nginx does not read the site's header file, so the browser scripts add the production security header to each HTML response themselves (`scripts/csp.mjs`).

**Things the proof changed in the design.**

- A link labelled with `aria-label` over drawn text failed axe's label rule, so `IconGallery` uses hidden text.
- The first `PageShell` test failed the audit, which exposed the footer's `<h3>` headings.
- The environment drops component CSS, so the current path is a parameter.
- A class containing `&` never reached the stylesheet, so the Safari marker rule is component CSS.
- A test of the FAQ feed showed a space before a full stop. It was on the live page too, and became item 5.
- Putting breadcrumb links at the top of the page showed that the open menu covered them. The menu's panel is now part of the page flow.
- A mutation that the code-highlighting tests did not catch showed that no test put a keyword inside a longer word. One does now.
- An existing test checks a card's classes as one string in one order, so `card()` writes them in that order.
- The second review rendered an indented line of code and found the indentation gone. `CodeBlock` now writes its own escaped markup.
- The same review pointed the audit at a folder that did not exist and got a pass. An audit of nothing is now a failure, and the generator audits before it writes.

**Where the proof is weaker than it looks.**

- "Byte-identical" was measured in UTC on one machine. Item 10 is the reason that qualifier matters.
- The per-item output comparisons for items 10, 18 and 19 were made during the work. Their steps share one commit in the patch with items 5 and 15 and row 21, so those three comparisons cannot be re-run in isolation. The comparisons for items 14, 16 and 17 can: each is its own step in `steps/`.
- The first eight items were re-scanned after the other twelve landed, but their detailed keyboard walks (`results/browser-menu-proof.txt`) are from before. The menu's later change was re-measured with a different, shorter script (`scripts/header.mjs`), and independently by the second reviewer.
- The figures for the unmodified header at wide widths are the second reviewer's. I did not re-measure them.

## First independent review (of the eight)

This section is the review of the previous version, kept as it was written, with item numbers updated. The review of this version is the next section.

A separate reviewer, which had not seen any of the drafting, read the finished document and the repository, rebuilt the proof in its own copy, and tried to break each specification. It ran its own browser scripts. It returned 15 findings: 3 it called blockers, 7 major, 5 minor.

### What held

The source counts, the HTML counts, the patch, the test totals, the 9 broken tests, the axe totals before and after, the audit totals, about 60 line references, the change-history counts, the live-site check, all 40 colour ratios and every interface signature reproduced. Injection attempts through every string parameter (quotes, script tags, backticks, emoji, a 200 KB string) stayed inside their attributes.

### Fixed in the code and re-measured

| Finding | Fix | Re-measured |
|---|---|---|
| The "Copied" label was clipped by the code panel, and the failure text ran off-screen at 320px | Label moved beside the button, inside the panel, wrapping at 176px | Unclipped and in view at 1440 and 320px |
| The status region was `display: none` while empty, so it was missing from the accessibility tree | Kept rendered at zero size | Status node present at rest |
| The skip link left the page heading under the sticky header | 8rem scroll margin on `<main>` | 0px covered on 4 page and width combinations |
| Focus could be fully covered by the header, and by the open menu panel | 8rem scroll offset on the page root; header not sticky while the menu is open | 0 of 109 and 0 of 101 stops covered |
| The proof shipped a class with no CSS rule (the Safari marker fix) | One component CSS rule instead | Rule present in the stylesheet; dead classes 4 to 3 |
| `PageAudit` passed bad markup and failed valid markup in 13 probes | 12 fixed, each now a test fixture | 1,251 tests pass |
| `PageAudit` labelled three practice rules and the id rule with WCAG numbers they do not carry | Labels corrected | |
| An empty menu rendered a working button over an empty panel | Renders nothing | Test added |
| A repeated "Copied" was not announced again | Clear, then set on the next frame | |
| Switching on the audit gate would fail on four empty `id` attributes | `SectionIntro` id repair; gate added to the generator | Gate passes on 8 pages |

### Fixed in the text

- The first-steps order could not be followed: item 13 needs item 1. Reordered.
- "Pixels do not move" was false for `SectionIntro`. Stated, and the stop rule rewritten.
- Item 3's score counted a one-page failure across eight pages. Corrected from 64 to 24; the rank did not change, and the note on how the top three were picked now says what that implies. (That note is gone from this version: all twenty are compiled, so no top three had to be picked.)
- Items 8 and 9 were in the wrong order for their tie; two sentences about the table contradicted it; the `Tabs` repair scores 8, not 6.4.
- Item 12 overstated what the type enforces, and three of its migration steps were wrong. Rewritten.
- The focus ring fails on a surface item 12 itself proposes. Stated, with a dark value.
- Component CSS is dropped in three places, not two. Six counts were wrong (hex colours outside icons, unescaped raw strings, padding values, link colours, pages that pass a path, a `grep` that did not return nothing). Corrected.
- Compile status was on line 3. Moved to line 1. Terms the reviewer found unexplained are now explained where they first appear.

### Not fixed

- **`collapse: .never` is unfinished.** It does not lay out as the stop rule first claimed and `SiteHeader` cannot select it. The stop rule now says so.
- **Nothing closes the open menu except its button.** Doing so needs a script.
- **`PageAudit` still misses text hidden by inline `display: none`**, and anything else that needs rendering.
- **The colour API does not check that the declared surface is the real one.** Since then, item 11 reports such a mismatch from the rendered markup.
- **Reach for items 4 and 12 is inferred**, because neither was migrated. Relabelled, not measured.
- **Item 7's confidence stays 1.0.** The reviewer argued for 0.8 because the generator gate was missing. The gate is now in the patch and passes, so I kept 1.0 and changed the wording of the rule from "verified in a browser" to "exercised on the generated site". Under 0.8 it would score 12.8 and keep its rank.
- **Per-item byte splits cannot be reproduced** from the patch. Only totals can. Marked where they appear. Since then the patch also ships as fifteen steps, which separates the eight from what came after but not from each other.
- **The reviewer did not re-run** the mutation counts, the timings, the dark-mode ratio or the reduced-motion count. Those rest on my runs alone.
- **Safari, Firefox and a real screen reader** remain untested by anyone.

## Second independent review (of the twenty)

A second reviewer, which had not seen any of the drafting or the first review's working, read this document and the repository and tried to break it. It concentrated on the twelve newer items, the code view, the changes to items 1, 2, 4 and 7, and the ranking.

What it did: applied `proof.patch` and the step patches in its own clone and confirmed they give the same tree; ran the tests on both the patched and the unmodified clone; regenerated the site at 8 steps and compared neighbours; built under five time zones and locales; ran 9 of my browser scripts and wrote 9 of its own; put about 250 hostile inputs through the new public functions; tried 22 mutations of its own; and checked about 90 file and line references. It was stopped once by a usage limit and resumed. It returned 22 findings: no blockers, 7 major, 15 minor.

### What held

- Every test total, patch statistic, per-file byte size and audit count reproduced. Compressed sizes differed by 2 to 4 bytes.
- The step comparisons: `TextStyle` byte-identical; `Card` identical after sorting class names; the breadcrumb pages gain lines and lose none; the structured data identical on every page; one line of `llms-full.txt`.
- The menu, on all 8 pages at 320, 375 and 767px: three Tabs reach the button, Enter opens it, Tab visits the three links, Space closes it. No focus stop is covered, open or closed. The earlier 7-of-101 figure reproduced at the step before the fix.
- Layout in 80 combinations (8 pages, 5 widths, light and dark, menu closed and open): no overflow, nothing clipped outside the scrolling code panel, nothing overlapping.
- Reduced motion: 157 before; 181 with the setting off and 0 with it on after, including pseudo-elements.
- The accessibility tree: the menu button and its state, the three page landmarks, the two named navigation landmarks, the code region, the copy button, and no link or button with an empty name.
- axe: 286 contrast hits and no other rule, also with the menu open and with every FAQ row open.
- The baseline browser figures, the time-zone and German-locale differences, and the four date tests that fail in Kiritimati.
- Every contrast ratio it recomputed, every score and tie in the ranking table as arithmetic, and the interface blocks against the source.
- Injection: hostile strings stayed escaped in every new part.
- Its own mutations: 21 of 22 caught.
- About 90 references, with one wrong count.

### Fixed in the code and re-measured

| Finding | Fix | Re-measured |
|---|---|---|
| `CodeBlock` collapsed indentation and repeated spaces, while the copy button kept the real text | It writes its own escaped markup | A new test with leading spaces, a double space and a tab; the page's coloured runs unchanged; the keyboard and width checks repeated |
| The audit mode passed on a folder with no pages, and on one with no stylesheet | Both are now failures | Exit status 1 in both cases |
| The generator audited after writing the pages and then crashed | It audits first and exits cleanly | With one rule made to fail: exit status 1, no file written |
| `ContrastAudit` missed gradient text, which is the worst pair on the site | Gradient text is judged by its stops; middle stops count | Reports 9 pairs in the light scheme and 10 in the dark |
| `ContrastAudit` replaced a colour it could not read with an inherited one; ignored `!` classes, `opacity-…`, `invisible` and disabled controls | Unreadable colours are skipped; the others are handled | 6 new tests |
| The wide header's links had lost their spacing from 1024px, moving them up to 71px | Spacing restored | Within 1px of the reviewer's figures for the unmodified site at 1440px |
| A menu opened on a narrow window stopped the header being sticky after widening | The rule applies only below 768px | Sticky at 1024px after opening at 320px |
| `Breadcrumb(levels:)` could mark two levels current; a path of `//host/` was accepted | Only the last level is current; such a path stops the build | Tests |
| `InlineText` made links of blank text, of addresses with spaces and of `javascript:`; 20,000 brackets took 3.8 s | A link needs text and a plain site, web or mail address; the scan is linear | Tests, including the timing |
| The FAQ feed left paths on the same site relative | Made absolute | Test |
| `ExternalLink` wrote an empty label for a blank name | Blank means none | Test |
| `TextStyle.bodyLarge` wrote a line-height class the size already sets | Removed | Output unchanged |
| Its one uncaught mutation: year 0 accepted as a date | Test added | |

After these fixes: 1,367 tests pass, all 17 of my mutations are caught, the 64-combination scan is unchanged (contrast only), and the focus, overflow and copy checks were repeated with the same results.

### Fixed in the text

- **The time-zone claim was too broad.** It held for three zones and German. In Arabic all 8 pages change, through a number formatter in Slipstream. The claim is narrowed wherever it appears, and the fault is described in item 10 and in the audit.
- **The first steps could not be followed.** The gate needs item 15 or a shorter rule list, and the class audit needs three removals. "What I would do first" and item 7's migration now name them, and say which version of a file each step means.
- **Three items were scored by different readings of one rule.** The reach and confidence rules are rewritten. The FAQ feed's benefit fell from 3 to 2 to match items 18 and 19, which moved it to row 21 and brought `CodeBlock` in as item 20. The ranking section says how thin that line is, and that item 11 only guards what item 12 fixes.
- **"The ten table rows were all built" was false.** Nine were.
- **"The same eight pairs as the browser" understated the site.** There are nine; axe counts eight.
- **"No colour changed" was loose.** The menu's hover colour and the copy icon's colour did change. Both are now stated.
- **"14 unnamed logo links" is axe's count.** Chromium names seven of them from drawn text. Said so.
- **"Every Level A failure" claimed too much.** Two repairs with Level A consequences remain; the first-steps section lists them. Two criterion numbers that did not fit were removed.
- **A newcomer was lost in places.** The summary of changes moved from the top to near the end. Several files and terms now have a gloss where they first appear, and five "read" claims gained a file and line.
- Smaller corrections: `CalendarDate` is stricter than the formatter it replaces; the new-tab change is in eight places in seven files; the 65-link figure is for 1440px; the limits of `ClassAudit`, `Card` and `TextStyle` that the probes found are listed in their sections.

### Not fixed

- **`InlineText` cuts an address that contains `)`.** Stated in item 5.
- **A malformed post date is passed through, not refused.** Stated in item 10.
- **The blog list's post card overflows its column by 21px at 320px.** It fits the screen by 3px. It needs item 4.
- **The breadcrumb trail is 64px left of the article on the blog post page.** It needs item 4.
- **An Arabic-locale build changes every page.** The fix is in the Slipstream fork.
- **`ContrastAudit` still cannot see colour set by a stylesheet rule,** and it assumes text on a gradient sits at the worst stop, so it can over-report.
- **`PageAudit` accepts a link whose only name is the new-tab hint.**
- **The FAQ feed flattens an answer to one line** and does not escape `]` or `)`.
- **Item 11's confidence stays 1.0.** The reviewer argued for 0.8 because it is not yet a gate, which would put it below item 12. By the stated rule it was built, tested and run on the generated site, so I kept 1.0 and added the caveat to the ranking section.
- **The fixes made after this review were not reviewed by anyone else.** I re-ran the tests, the mutations and the browser checks.
- **The reviewer did not check** Safari, Firefox or a screen reader; the live site; any timing; the 40-pair swatch; my 17 mutations; 200% zoom or text-spacing overrides; or items 1 to 3, 6, 7, 12 and 13 beyond what is said above.
- **Everything under "Not fixed" in the first review still stands,** except where a note there says otherwise.

## Evidence appendix

### What everything was run against

| Thing | Value |
|---|---|
| Repository commit | `50aaba5b4680b350fd41dc82599c561045afbbf2`, equal to `origin/main` on Dec 1, 2026 |
| Slipstream | `752bf91d83ad8113beb52c5a387d3da17329e7ee`, pinned in `Package.resolved` and equal to the tip of `develop` on Dec 1, 2026 |
| Compiler | Apple Swift 6.3 (`swiftlang-6.3.0.123.5`), from Xcode 26.4.0, selected with `DEVELOPER_DIR`. CI uses the same Xcode |
| Browser | Chromium, headless, installed by Playwright 1.65.1 |
| Web server | A Node.js file server for the baseline and first proof runs of the eight; `nginx:alpine` in Docker for everything after the first review, including every measurement for the twelve newer items and their baselines |
| Scanner | axe-core 4.14.1, tags `wcag2a wcag2aa wcag21a wcag21aa wcag22aa best-practice` |
| Tailwind | 3.4.17, through the project's SwiftPM plugin, with the project's configuration |
| Widths | 320, 768, 1024, 1440px |
| Live-site check | `curl -sI https://21.dev/packages/p256k/`, Dec 1, 2026 |

### Files beside this document

`design-library-additions-proof/` holds:

- `proof.patch`: every source, test and resource change (110 files, 5,040 lines added, 1,037 removed; 45 files new, 8 deleted, 57 changed). Apply with `git apply` at `50aaba5`.
- `steps/`: the same change as fifteen patches in order. The first is the eight additions of the previous version; the last three are the fixes from the second review. Apply with `git am`.
- `scripts/`: the audit and browser scripts named below.
- `results/`: raw output of each run. Files ending `-baseline` are from the unmodified site. `browser-menu-proof.txt` and `browser-detail-baseline.txt` are from the previous version and were not re-run.

The shell and Python helpers (`regen.sh`, `test.sh`, `steps.sh`, `mutate.py`) name the scratch folder I worked in, `/tmp/dla`. Change that path to run them elsewhere.

### Commands

```text
# Throwaway clone, build, test, generate, compile CSS (as CI does)
git clone /path/to/websites baseline && cd baseline && git checkout 50aaba5
export DEVELOPER_DIR=/Applications/Xcode-26.4.0.app/Contents/Developer
swift build && swift test --parallel
swift run 21-dev
cp Resources/21-dev/_headers.prod Websites/21-dev/_headers
swift package --disable-sandbox tailwindcss \
  --input Resources/21-dev/static/style.input.css \
  --output Websites/21-dev/static/style.css \
  --config Resources/21-dev/tailwind.config.cjs --minify

# Source counts (use, class strings, colours, sizes, spacing, durations, raw HTML, untested parts)
python3 -I scripts/audit.py /path/to/websites

# Generated HTML and CSS counts
python3 -I scripts/html_audit.py baseline/Websites/21-dev

# Change history
git log --name-only --format='' -- Sources/DesignSystem Sources/21-dev | sort | uniq -c | sort -rn
git log --name-only --format='@@%h' -- Sources/DesignSystem Sources/21-dev   # piped to a pair counter

# Browser, baseline: a small file server that sends the production security header
node scripts/serve.mjs baseline/Websites/21-dev 8801
node scripts/scan.mjs http://127.0.0.1:8801 out.json shots "/,/packages/,/packages/p256k/,/blog/,/blog/hello-world/,/404.html,/blog/404.html,/packages/404.html"
node scripts/detail.mjs http://127.0.0.1:8801     # contrast pairs, Tab walk, tabs, copy, gutters, motion

# Browser, proof, after the review: Docker serves, the scripts add the security header
cd proof && docker run --rm -d -p 8080:80 -v $(pwd)/Websites/21-dev/:/usr/share/nginx/html nginx:alpine
export CSP_HEADERS=$(pwd)/Resources/21-dev/_headers.prod
node scripts/scan.mjs http://127.0.0.1:8080 out.json shots "<the same eight paths>"
node scripts/copy.mjs http://127.0.0.1:8080       # copy button under the security header
node scripts/recheck.mjs http://127.0.0.1:8080    # status label, skip-link landing, covered focus

# Browser, proof, before the review (same file server as the baseline, on port 8802)
node scripts/nav.mjs  http://127.0.0.1:8802 http://127.0.0.1:8801   # menu: widths, keyboard, tree, cost
node scripts/nav2.mjs http://127.0.0.1:8802       # computed roles and expanded state
node scripts/swatch.mjs /tmp/dla/swatch http://127.0.0.1:8802        # 40 colour pairs, skip link

# Audit mode: structure, dead classes and contrast for any generated folder
swift run 21-dev audit baseline/Websites/21-dev --verbose
swift run 21-dev audit                       # the clone's own output

# The twelve newer items. Run the docker command from the clone being measured, then:
node scripts/motion.mjs    http://127.0.0.1:8080       # animated elements, reduced motion off and on
node scripts/inline.mjs    http://127.0.0.1:8080       # links inside sentences
node scripts/codepanel.mjs http://127.0.0.1:8080       # code panel at three widths
node scripts/codekeys.mjs  http://127.0.0.1:8080       # code block from the keyboard at 320px
node scripts/overflow.mjs  http://127.0.0.1:8080 320   # elements past the right edge
node scripts/header.mjs    http://127.0.0.1:8080       # header geometry, menu closed and open
node scripts/names.mjs     http://127.0.0.1:8080       # new-tab link names, landmarks, breadcrumb
node scripts/resize.mjs    http://127.0.0.1:8080       # open the menu at 320px, widen, check the header

# Same input, same output
for z in UTC America/Los_Angeles Pacific/Kiritimati; do TZ=$z swift run 21-dev; cp -R Websites/21-dev out-$z; done
TZ=UTC swift run 21-dev -AppleLocale de_DE -AppleLanguages '(de)'
TZ=UTC swift run 21-dev -AppleLocale ar_SA -AppleLanguages '(ar)'   # still changes all 8 pages (item 10)
TZ=Pacific/Kiritimati swift test --filter BlogMetadataTests   # fails on the unmodified repository

# Output before and after a migration; mutation checks
python3 -I scripts/htmldiff.py before/Websites/21-dev after/Websites/21-dev
sh scripts/steps.sh
python3 -I scripts/mutate.py
```

The browser scripts need `npm install playwright @axe-core/playwright axe-core` and `npx playwright install chromium`.

Two numbers came from short test files that I ran and deleted, so they are not in the patch: the stylesheet-collection probe (item 2) and the swatch page for the 40 colour pairs (item 12). Each called only public functions shown in this document. A third, the audit totals over the generated pages (item 7), was in that position in the previous version; the audit mode now prints it. The Tailwind palette table of item 11 was generated with a ten-line Node.js command from `tailwindcss@3.4.17`, which is also not in the patch.

### Counts

**Source, at `50aaba5`**

| Count | Value |
|---|---|
| Library Swift files / lines | 82 / 5,362 |
| Site Swift files / lines | 14 / 1,931 |
| Public declarations in the library | 99 |
| Public declarations never named in a test | 62 |
| `ClassModifier` calls, library / site | 78 / 2 |
| Distinct raw class strings / repeated verbatim | 58 / 8 |
| Class names inside raw strings, total / distinct | 277 / 164 |
| Typed colour literals, total / distinct | 103 / 17 |
| Colour classes inside strings, total / distinct | 59 / 44 |
| Hex colours, total / distinct / inside icons only | 97 / 37 / 67 |
| Colour literals by family | gray 96, orange 24, white 17, blue 9, green 5, yellow 4, slate 2, black 2, indigo 2, red 1 |
| Typed font sizes / weights | 62 / 37 |
| Runs of size, weight and colour / distinct combinations | 50 / 26 |
| Typed spacing values, total / distinct | 151 / 13 |
| Spacing classes inside strings | 38 |
| Gutter chain copies, library / site | 6 / 4 |
| Column width written as token string / typed / hand-written class | 5 / 7 / 3 |
| `.transition(.colors)` / duration strings / raw CSS durations | 10 / 4 / 1 |
| `RawHTML` calls | 8 |
| Inline script handlers | 3 |
| `AttributeModifier` calls outside icons | 6 |
| "TODO: Missing Slipstream API" comments | 12 |
| `UUID()` calls | 4 |

**Generated pages, before**

| Count | Value |
|---|---|
| Pages | 8 |
| HTML bytes, raw / gzip | 152,742 / 41,176 |
| `style.css` bytes, raw / gzip | 21,261 / 4,883 |
| Class-attribute bytes | 33,768 (22%) |
| Distinct class names | 251 |
| Class names with no CSS rule | 4 |
| `<main>` / `<footer>` elements | 0 / 0 |
| `<svg>` elements, hidden or named | 63, 0 |
| Inline handlers | 5 |
| Empty `id` attributes | 4 |
| `<p>` inside `<pre>` | 18 |
| New-tab links with no `rel` | 65 |

**axe-core, failing elements summed over 64 combinations**

| Rule | Level | Pages | Before | After |
|---|---|---|---|---|
| `link-name` | A (2.4.4, 4.1.2) | 8 | 304 | 0 |
| `button-name` | A (4.1.2) | 1 | 16 | 0 |
| `color-contrast` | AA (1.4.3) | 7 | 294 | 286 |
| `landmark-one-main` | best practice | 8 | 64 | 0 |
| `region` | best practice | 8 | 680 | 0 |
| `heading-order` | best practice | 3 | 24 | 0 |

**Bytes, before to after (everything in the patch)**

| File | Raw | Gzip |
|---|---|---|
| `index.html` | 12,336 → 15,838 | 3,741 → 4,139 |
| `packages/index.html` | 14,960 → 19,188 | 3,746 → 4,268 |
| `packages/p256k/index.html` | 74,411 → 83,610 | 17,453 → 18,284 |
| `blog/index.html` | 13,997 → 18,002 | 4,182 → 4,716 |
| `blog/hello-world/index.html` | 14,756 → 18,952 | 4,337 → 4,875 |
| `404.html` | 7,493 → 10,836 | 2,579 → 2,987 |
| `blog/404.html` | 7,403 → 10,745 | 2,584 → 2,988 |
| `packages/404.html` | 7,386 → 10,728 | 2,554 → 2,956 |
| All 8 pages | 152,742 → 187,899 | 41,176 → 45,213 |
| `static/style.css` | 21,261 → 23,724 | 4,883 → 5,451 |
| `assets/copy.js` (new, one page) | 980 | 530 |

Raw HTML grows by about 4.4 KB per page. Most of it is the menu's links written twice with long class lists. Compressed, that is 505 bytes per page on average. Class attributes are now 29% of the HTML, up from 22%.

The eight additions of the previous version account for most of it: with only those applied the pages totalled 179,900 bytes raw and 44,009 compressed, and the stylesheet 22,981 and 5,237. The twelve newer items and row 21 added 151 compressed bytes per page and 214 to the stylesheet. My compressed totals and the second reviewer's differ by 2 to 4 bytes.

**The twelve newer items, before and after**

"Before" is the unmodified site. In `results/browser-new-items-proof.txt` three links show a link-to-text ratio of 1; that is the script comparing a link with a neighbouring link, not a fault on the page.

| Count | Before | After |
|---|---|---|
| Links inside sentences on the P256K page: underlined / with a stray space | 0 of 6 / 3 | 6 of 6 / 0 |
| Class names with no CSS rule | 4 | 0 |
| Animated elements on 8 pages / still animated with reduced motion on | 157 / 157 | 181 / 0 |
| Output files that differ between three time zones | 1 | 0 |
| Output files that differ under a German locale | 2 | 0 |
| Existing date tests that fail with `TZ=Pacific/Kiritimati` | 4 of 14 | 0 |
| Failing colour pairs found without a browser, light / dark | 9 / 10 | 9 / 10 (item 12 not migrated) |
| Adjacent size-and-weight pairs written inline | 27 | 5 |
| New-tab links with no `rel` | 65 | 0 of 73 |
| New-tab links in the accessibility tree whose name gives a warning | 0 | 65 of 65 |
| Pages with breadcrumb data / with a visible trail | 4 / 0 | 4 / 4 |
| Hand-built cards | 6 in 6 files | 0 |
| Places the package version is typed | 4 | 1 |
| Placeholder icon files / lines | 8 / 328 | 1 / 82 |
| FAQ answers retyped in the generator | 8 | 0 |
| Pages wider than the screen at 320px | 2 | 0 |
| Code panel at 320px: visible width of 340px of code / can scroll | 272 / no | 192 / yes |
| Copy button's right edge at 320px | 428px | 280px |
| `<p>` and `<br>` inside `<pre>` | 18 and 6 | 0 and 0 |

**Tests**

| Count | Value |
|---|---|
| Before | 1,196 tests in 135 suites, all passing |
| After the eight | 1,251 tests in 144 suites, all passing |
| After everything | 1,367 tests in 156 suites, all passing |
| New test functions / files | 171 / 21 |
| Existing tests that failed until updated | 11 tests in 5 suites |
| Mutations tried on the twelve newer items and row 21 / caught | 17 / 17, one only after a test was added |
| Mutations tried by the second reviewer / caught | 22 / 21; the miss (year 0 accepted as a date) now has a test |

**Change history**

| Count | Value |
|---|---|
| Commits, first to last | 91, Jul 26, 2024 to Nov 24, 2026 |
| Commits touching a Swift file in the library or site | 37 (2 bulk commits excluded from pair counts) |
| Commits touching the library / the site / both | 22 / 33 / 18 |
| Commits touching 5 or more page files at once | 7 |
| Strongest pair | Blog list page with blog post page, 10 commits |
| `BasePage.swift` with each of three page files | 8 commits each |

### One thing I noticed and did not touch

During the work on the previous version, the first, 348-line version of this document appeared in the git index as a staged new file. I did not stage it and have left the index alone. So `git diff --cached` still shows that first version, and `git diff` shows this one against it.
