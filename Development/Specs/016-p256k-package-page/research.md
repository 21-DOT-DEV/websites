# Research — 016 · P256K package page conversion

Evidence and approved direction for [the plan](./plan.md); requirements in
[spec.md](./spec.md).

## Evidence used

The prototype in `Development/One Shots/P256K/` was reviewed at 360, 640,
768, and 1280px by its author. It reports contrast passes, one-line copy
behavior in Chromium, script-off fallback, reduced-motion behavior, and a
curve geometry check with residuals below 1e-9. Those are useful design
measurements but not production proof: the run was Chromium-centered, no
screen reader was used, and axe-core was not run for this prototype
iteration.

The prototype's `page.html` itself contains a duplicate `id="installation"`,
so it must not be copied as-is. `copy.js` proposes `static/copy.js`, but the
generator currently excludes `static`; production implementation must use a
copied directory such as `assets/` or change the pipeline deliberately.

The design-library proof separately verifies copy buttons under the
production CSP, exact copy/status behavior, keyboard scrolling in code
panels, reduced-motion suppression, breadcrumb/structured-data equality, and
browser layout behavior. That evidence also is Chromium-only.

## Approved decisions

- **Text baseline:** verified package and production facts are authoritative.
  Prototype wording may be used selectively when it improves clarity without
  adding unsupported claims. Instructions and examples must be executed or
  otherwise verified before publication.
- **Breadcrumbs:** a concise visible trail ships wherever breadcrumb
  structured data exists. Narrow and wide presentations use the same entries,
  order, destinations, and meaning.
- **Narrow viewports:** both 320px and 375px are required regression widths;
  320px is the accessibility floor and 375px is a known-failure device-width
  sample.
- **Copy enhancement:** exactly one small shared same-site deferred copy
  script is approved under the existing CSP. It must remain small, load only
  where needed, avoid inline handlers and dependencies, and leave no visible
  dead control when unsupported.
- **Content architecture and timing:** reusable facts live in one typed
  source while explanatory prose remains in page composition. Implementation
  proceeds in follow-up pull requests after these specifications merge;
  upstream Slipstream handoffs are complementary, not blocking.
- **Facts-reviewed date:** the freshness date is a typed source-controlled
  human-verification claim, never wall-clock build time or repository commit
  time. It changes only when facts, platforms, instructions, or examples are
  verified or changed; if the maintainer does not want that review
  discipline, the line is omitted rather than automated.
- **Claims policy:** objective claims must be concrete, verifiable, and
  scoped. Vague evaluative phrases such as "actively maintained",
  "extensively tested", "comprehensive test coverage", "seamless
  integration", "heavily reviewed", or "widely used" are omitted unless the
  owner approves both the claim and its documented evidence.
- **App-evidence policy:** the apps/organizations section is omitted at
  initial publication unless entries are supported by a documented evidence
  ledger before content freeze. Factual use requires first-party evidence
  and precise publicly-documented-use language; endorsement framing,
  testimonials, and non-placeholder logos additionally require written
  owner approval. Placeholder icons are not shipped.

## Remaining publication decisions and evidence gaps

- Spec 010 owns the cross-site tab policy: external links open in the
  current tab by default, and any documented exception carries a visible
  and audible warning. This page must apply that policy to its external
  links.
- The twelve textual app entries still need evidence review against the
  ledger standard above; no star count was supplied and several production
  icons are placeholders.
- Individual security, performance, popularity, production-readiness, or
  social-proof claims require owner review against the claims policy before
  public release, but that editorial gate does not block structural
  implementation.

## Alternatives considered

- **Copy the prototype directly.** Rejected: it bypasses the Swift/Slipstream
  generation model, carries at least one invalid duplicate id, and would
  freeze hard-coded facts/dates.
- **Wait for all design-system specs.** Rejected: spec independence is a
  constitutional requirement. Shared implementations may be used when
  available, but output behavior defines this conversion.
- **No copy buttons at all.** Viable if the owner withdraws the exception;
  static selection remains required either way.
