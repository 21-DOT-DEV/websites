# Spec — 013 · Deterministic content facts and structured-data consistency

Feature 013 · Status lives in [plan.md](./plan.md)

## Summary

Build output no longer depends on the maintainer's time zone or language for
day-precision blog dates. Package release facts are edited once. FAQ and
breadcrumb information have one authoritative model feeding every visible,
structured-data, and AI-facing representation, so visitors and crawlers do
not receive divergent answers.

## User journey

A maintainer releases P256K by editing one facts value. Every install line,
platform sentence, and AI-facing text derived from current facts changes
consistently. A maintainer building in Los Angeles, UTC, Kiritimati, or a
German locale gets byte-identical output. A visitor who sees a breadcrumb or
FAQ answer sees the same ordered content represented in structured data.

**Independent test:** generate output under the required environments and
compare bytes; parse generated HTML/JSON-LD/llms text. No other feature spec
must land first.

## Prioritized scenarios

1. **P1 deterministic builds:** identical input produces identical output in
   supported time zones and locales.
2. **P1 release accuracy:** one version edit updates every derived install
   instruction.
3. **P2 crawler consistency:** visible FAQ/breadcrumb content and structured
   data agree exactly.
4. **P2 maintenance safety:** malformed versions and invalid breadcrumb
   paths fail before publication.

## Acceptance scenarios

1. **Given** the same input built in UTC, Los Angeles, and Kiritimati,
   **when** outputs are compared, **then** every file is byte-identical —
   covers FR-001, FR-006.
2. **Given** version `0.25.1` in the facts value, **when** install text is
   rendered, **then** SPM and CocoaPods lines contain that version and no
   independent literal exists in site source — covers FR-002.
3. **Given** an FAQ answer containing a site-relative link, **when**
   `llms-full.txt` is generated, **then** the same answer appears as Markdown
   with an absolute URL — covers FR-003.
4. **Given** a page trail, **when** visible trail and JSON-LD are parsed,
   **then** names and order match and positions begin at 1 — covers FR-004,
   FR-005.
5. **Given** a breadcrumb path of `//example.com/`, a version that is not
   three numeric components, or a blog date that is not an exact valid
   `YYYY-MM-DD` value, **when** generation runs, **then** it fails —
   covers FR-001, FR-002, FR-004.

## Functional requirements

- **FR-001** Day-precision dates parse only exact valid Gregorian
  `YYYY-MM-DD` values, render ISO and long English forms by integer
  arithmetic, and never consult the machine timezone/locale. Malformed,
  impossible, whitespace-padded, or non-zero-padded input fails generation
  with the source file and offending literal in the error; no malformed
  date is normalized or passed through.
- **FR-002** One typed package-facts value holds name, package identity,
  repository URL, release version, minimum Swift, platforms, license name,
  and license URL. Release versions must be three dot-separated numbers;
  derived SPM/CocoaPods lines and platform prose come from that value.
  Explanatory prose remains in page composition rather than being forced into
  the facts model. This value is the single typed facts source spec 016
  relies on; the fields spec 016 requires beyond this list (the
  facts-reviewed date of FR-009 and the documentation links of FR-015) are
  added to this same model as part of spec 016's implementation, not in a
  parallel structure. Sequencing is explicit: if spec 016 lands first, its
  page-local typed source is the interim form of this same model, and
  whichever spec lands second performs the consolidation — the prohibition
  is on two coexisting long-term structures, not on interim ordering.
- **FR-003** FAQ answers for `llms-full.txt` derive from the same FAQ model
  as visible content and JSON-LD. Links serialize as Markdown; fragment and
  site-relative links become absolute when the page URL is known. Limits of
  flattening and Markdown escaping are documented and tested.
- **FR-004** One concise breadcrumb-trail value feeds visible markup and
  `BreadcrumbList` JSON-LD. A page emitting breadcrumb structured data must
  expose the same entries visibly. Ancestor paths must be site-relative,
  start with exactly one slash, contain no spaces, and never be
  protocol-relative. Escaping matches each render context: in HTML markup,
  names and destinations are HTML-escaped; inside the `application/ld+json`
  script they are JSON string values Unicode-escaped per industry practice
  (`<` as `\u003c`, `>` as `\u003e`, `&` as `\u0026`, plus the two Unicode line separators), never HTML entities —
  script contents are raw text, so entity text would corrupt the JSON and
  break equality with the visible entries. A post title or path containing
  quotes, angle brackets, or control characters cannot break markup, break
  out of the script element, or inject attributes.
- **FR-005** Visible breadcrumb trails use a named navigation landmark and
  ordered list. The current page may be omitted from both representations;
  when present, it is text marked `aria-current="page"`. Separators are
  hidden from assistive technology. Responsive presentation may compress
  layout, but it must expose the same entries in the same order and with the
  same meaning on narrow and wide screens.
- **FR-006** Output for supported build environments is byte-identical.
  Arabic-locale numeric formatting is explicitly excluded until the upstream
  Slipstream fix lands; the exclusion is visible in verification notes.
- **FR-007** No fact is fetched from the network at build time.

## Measurable outcomes

- **SC-001** UTC, America/Los_Angeles, Pacific/Kiritimati, and German-locale
  outputs are byte-identical for every generated file.
- **SC-002** No independent current-version literal exists in
  `Sources/21-dev` outside the typed facts value's own definition of its
  components.
- **SC-003** Parsed FAQ visible text and JSON-LD answer text match for every
  FAQ included in structured data; `llms-full.txt` contains no independently
  retyped answer.
- **SC-004** For every page emitting breadcrumb JSON-LD, a visible trail
  exists and its names, destinations, and order match the JSON-LD entries.

## Edge cases

- Invalid input fails generation rather than passing through: impossible
  dates such as Feb 30, years outside 1...9999, missing leading zeros, and
  surrounding whitespace are rejected rather than normalized.
- Zero, one, two, or many platforms produce grammatical platform prose.
- FAQ answers containing lists or code blocks cannot be flattened losslessly;
  such content requires an explicit model extension rather than silent loss.
- A trail too short to describe a meaningful ancestor path emits neither a
  visible breadcrumb landmark nor `BreadcrumbList` JSON-LD.
- Duplicate or middle unlinked breadcrumb levels never create multiple
  current entries.
- A breadcrumb name or post title containing quotes, angle brackets, or
  ampersands is HTML-escaped in markup and JSON-Unicode-escaped in JSON-LD,
  never HTML-escaped inside the script; a hostile-input fixture proves both
  the markup cannot break and the structured data stays byte-equal to the
  visible text after parsing.

## Non-goals

- Full timestamp/time-of-day support for posts.
- Network-derived release facts.
- Arabic-locale determinism inside this repository; that is upstream.
- The visual redesign of breadcrumbs or the P256K page.
- Search or AI-answer ranking/citation improvement claims.

## Independent verification

Run the environment, byte-comparison, parsing, and generation commands in
[plan.md](./plan.md). Acceptance is generated-output behavior, not the names
of the model types chosen by the implementation.
