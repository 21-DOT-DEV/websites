# Pull request description examples

These examples are illustrative patterns, not reports of real verification.
Replace every command, result, link, and risk statement with evidence from the
actual change.

## Small fix: good minimum

```markdown
## Problem

The footer documentation link used `/documentation`, which redirected before
reaching the canonical trailing-slash URL. The extra redirect made canonical
and link-check output harder to reason about.

## Change

The footer now links directly to `/documentation/`. No routing behavior or
other navigation links change.

## Evidence

- `swift test --filter SiteFooterTests`: passed.
- `swift run 21-dev`, then inspected generated HTML: the footer `href` is
  `/documentation/`.

Not verified: production behavior after Cloudflare deploy.
```

This is about 70 words. Small changes do not need conditional sections.

## Framing `Problem` by change type

The three sections never change shape, but the framing of `Problem` adapts to
what kind of change it is:

| Change type | `Problem` sounds like |
|---|---|
| Bug fix | What was broken: the observable wrong behavior and when it happened |
| New capability | What was missing: what did not exist or could not be done, and what it cost |
| Dependency update | What was broken or exposed: the advisory, the outdated contract, the missing fix |
| Refactor | What was impossible or fragile: the cost of the old shape, stated as an outcome |

Even pure improvement work has a problem framing: name the observable
deficiency, never the mechanism built. “Add `InternalLinkChecker`” is never a
problem statement, whatever the change type.

## Small feature: what was missing

```markdown
## Problem

Generated pages had no machine-readable listing, so external tools could not
discover which URLs a site serves. Checking whether a page existed meant
fetching and parsing HTML pages one at a time.

## Change

The generator now emits a `sitemap.xml` per site listing every generated page
with its last modification date. No page content, routing, or redirect
behavior changes.

## Evidence

- `swift test --filter SitemapTests`: passed.
- `swift run 21-dev`, then inspected generated output: `sitemap.xml` lists
  all 14 generated pages.

Not verified: production discovery behavior after deploy.
```

The same three sections carry a capability addition: the missing capability
is the problem, stated as what could not be done before.

## Higher-risk change: triggered sections

```markdown
## Problem

`security.txt` was absent from both production hosts, so security reporters
had no stable RFC 9116 contact or policy location.

## Change

Both sites now serve host-specific `security.txt` files at the canonical
well-known path. Legacy `/security.txt` requests redirect there. The files are
unsigned because no independently verifiable 21.dev OpenPGP key is published.

## Evidence

- `swift test --filter SecurityTxtTests`: passed.
- [CI header-validation run](<run-url>): all four `headers validate` jobs
  passed.
- Generated output contains `well-known/security.txt` for `21-dev`.

Not verified: production status codes, cache headers, redirects, and external
RFC 9116 validation after deploy.

## Security impact

The contact now includes the repository's private vulnerability-reporting
endpoint. That endpoint is unavailable unless the repository setting is
enabled; the email contact remains available either way.

## Operations

After deploy, verify both canonical URLs return `200`, `text/plain`, and
`Cache-Control: no-store`, then submit both URLs to the external validator.
```

The security and operations sections appear because the triggers apply. They
would be boilerplate on a typo fix.

## Counterexample: implementation-only

```markdown
Updated the footer component and tests. Fixed the canonical link.
```

Missing: the observable problem, the exact behavior change, and any command or
result. “Fixed” is a claim, not evidence.

## Counterexample: evidence without provenance

```markdown
## Problem

Links could break.

## Change

Added a checker.

## Evidence

All tests pass. CI is green. Performance is fast.
```

Missing: which tests, which command, what result, which CI job, what workload,
and what “fast” means. This gives confidence words without reviewable evidence.

## Counterexample: checklist and boilerplate

```markdown
## Summary

- [x] I tested this
- [ ] CI green
- [ ] Deploy after merge

Generated with an AI tool.
```

The boxes describe process state rather than reviewer decisions, and they can
go stale as checks complete during review. Replace them with evidence and,
when truly required, an `Operations` section written as prose.

## Counterexample: dense completeness

```markdown
The checker parses every generated HTML file, resolves `href`, `src`, and
`srcset` against files, directory indexes, clean URLs, and redirect semantics
including splats, placeholders, status-dependent exemptions, first-match order,
and canonicalization, while skipping external URLs, fragments, and non-HTTP
schemes, then runs in both workflows immediately before artifacts are created.
```

This may be accurate, but one sentence carries too many independent facts.
Split behavior, scope, and verification into short bullets. Move durable
reference semantics to documentation and link them.
