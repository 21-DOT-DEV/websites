# Pull request descriptions

This guide is the canonical format for pull request bodies in this repository.
The body has one job: help a reviewer decide whether the change is safe to
merge.

Write for a cold reader. That reader has the diff and the checks, but not the
author's session, terminal scrollback, or intent.

## Required minimum

Every pull request has three sections:

```markdown
## Problem

## Change

## Evidence
```

### Problem

Say what was broken, missing, or impossible. Prefer the observable outcome over
the implementation location. Link the motivating issue, advisory, spec, or
prior pull request when one exists.

Good: “Generated documentation could contain broken internal links because no
check compared links with the files about to deploy.”

Weak: “Add `InternalLinkChecker`.” That names a mechanism, not a problem.

### Change

Say what behavior or contract now differs. Explain the chosen approach only
when the diff does not make the important tradeoff obvious. When a plausible
alternative exists that a reviewer would wonder about, name it and say why it
lost in one sentence. State scope limits that affect review, such as
“report-only”, “no network access”, or “does not migrate existing links”.

Describe behavior as the diff implements it, not as commit messages, code
comments, or upstream text describe it; those sources can be imprecise or
wrong. Do not narrate every file. The diff already does that.

### Evidence

List the verification that supports the change. Each item needs a command or
artifact and its result. Prefer linked CI runs, uploaded artifacts, preview
URLs, measurements with environment and baseline, or exact local commands a
reviewer can rerun. Do not infer that a test ran merely because a test file is
in the diff.

End the section with `Not verified:` when a meaningful gap remains. Name the
missing environment, input, production data, visual check, credential, or
post-deploy verification. Omit that sentence only when there is no meaningful
gap.

Do not write “CI green” as evidence by itself. GitHub already shows the checks;
use the body to explain which risk those checks do or do not cover.

## Conditional sections

Add a section only when its trigger is true. Never keep an empty or generic
section.

| Section | Add only when | Must answer |
|---|---|---|
| `## Security impact` | The change fixes a vulnerability or alters credentials, secrets, permissions, authentication, cryptographic behavior, security headers, security contact/reporting behavior, redirect target trust, dependency exposure, or handling of untrusted requests | What is the exposure boundary before and after? What scan/test proves it? What post-deploy or advisory-state verification remains? |
| `## Compatibility` | Public URLs, generated output contracts, APIs, schemas, package/version requirements, or consumer-visible behavior change in a way that requires consumer action or changes a documented contract | Who or what is affected? What must consumers do? What deliberately remains compatible? |
| `## Visual evidence` | Rendered layout, typography, color, navigation, or responsive behavior changes | Which viewport/browser/theme was checked? Include a screenshot or recording when text cannot demonstrate the result. |
| `## Operations` | A required action exists outside the diff, before or after merge | Who does what, in which environment, and what observable state proves completion? Use prose, not checkboxes. |

Performance claims do not get a ritual section. Any performance claim belongs
in `Evidence` with workload, baseline, environment, units, and result.

A pointer for the reviewer is allowed when it carries real information: a
focus request when uncertainty is real (“Please focus on the redirect-order
semantics”), or a suggested reading order when a large diff does not make the
order obvious. Do not add either as a ritual on every pull request.

## Style and length

Concise means easy to parse, not compressed.

- Use one idea per sentence and one verified fact per bullet.
- Use plain outcome language before identifiers; gloss non-obvious identifiers.
- Cut information before compressing it into long sentences.
- Keep durable interface reference material in repository docs and link it. The
  body should carry the decision points, not a pasted manual.
- For a small, single-concern change, the three required sections should
  normally fit in 80–150 words and must use no more than 180 words unless a
  trigger applies. This is a repository-specific authoring-cost budget, not an
  empirical law.
- Larger or higher-risk changes may need more detail. If the body passes about
  600 words, check whether reference material, raw logs, or file inventory can
  move to a linked artifact.

## Evidence discipline

Every test, measurement, deployment, scan, and factual verification claim must
be traceable to one of these sources:

1. the diff itself;
2. an exact command and result stated in the body;
3. CI output or a linked run;
4. a linked preview, artifact, dashboard, advisory, or external validation.

When only the second source is available, say it plainly as a local result. Do
not upgrade it into implied independent verification. When evidence is absent,
say so under `Not verified:` rather than filling the gap with confidence words.

## Exclude these habits

- Empty sections, unchecked process boxes, and mutable “before merge”
  checklists.
- Generic diligence claims such as “tested locally” or “all tests pass” with
  no command or result.
- AI-authorship sections or tool/session narratives. This repository's
  maintainer reviews and authors every commit, so no attribution question
  arises here; external repositories' own disclosure rules govern
  contributions there.
- Dependabot release-note dumps without a maintainer-written risk summary.
- Raw terminal output. Summarize the result and link or omit the transcript.
- File-by-file inventories and commit-by-commit repetition.
- Claims that description quality caused faster review or higher merge rates.
  The literature reports mostly observational associations.

## Final self-check

Before opening or updating the pull request, an author should be able to answer
yes to all four questions:

1. Can a cold reader state the problem without reading the diff?
2. Can they tell what behavior or contract changed?
3. Can they trace every verification claim to a command, CI result, diff, or
   artifact?
4. Can they see what remains unverified or operationally unresolved?

See `pull-request-description-examples.md` for short examples and
counterexamples. Evidence and validation limits are recorded in
`pull-request-description-validation.md`.
