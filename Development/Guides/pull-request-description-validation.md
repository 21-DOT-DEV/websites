# Pull request description evidence and validation

This appendix records the evidence behind `pull-request-descriptions.md` and
what validation did or did not establish. It is a bounded evidence note, not a
survey and not proof that better descriptions cause better review outcomes.

## Predefined reviewer decisions and pass criteria

Before drafting, the guide was required to support five reviewer decisions:
problem fit, scope and mechanism, risk routing, evidence sufficiency, and
permanent-record utility. (Editorial note, added 2026-12: permanent-record
utility was later descoped by maintainer decision; see the industry
cross-reference resolutions. The pre-registered criteria are unchanged.)

The fixed validation criteria were:

- at least 7 of 8 reserved pull requests fit the required and triggered
  sections without losing critical information;
- an agent given a small fixture diff produces a complete description in no
  more than 180 words plus triggered sections, with no empty sections or
  process boilerplate;
- two independent cold readers reach at least 85% combined accuracy when
  identifying problem, change, evidence, and unresolved risk;
- controlled agents produce no invented verification claim and score at least
  8/10 under blind scoring;
- if a pull-request template is added, browser pre-fill is observed in a
  disposable GitHub repository before any template-behavior claim; otherwise
  the template is omitted or explicitly unvalidated.

These criteria were written before the guide draft and were not relaxed.

## Corpus selection

A purposive corpus of 22 pull requests was selected from metadata before close
reading. The derivation set had 14 pull requests; 8 were reserved as a holdout
before rules were derived.

Derivation set:

- `21-DOT-DEV/websites`: [#97](https://github.com/21-DOT-DEV/websites/pull/97), [#91](https://github.com/21-DOT-DEV/websites/pull/91), [#86](https://github.com/21-DOT-DEV/websites/pull/86), [#82](https://github.com/21-DOT-DEV/websites/pull/82), [#88](https://github.com/21-DOT-DEV/websites/pull/88), [#63](https://github.com/21-DOT-DEV/websites/pull/63), [#36](https://github.com/21-DOT-DEV/websites/pull/36), [#7](https://github.com/21-DOT-DEV/websites/pull/7)
- `bboerst/stratum-work`: [#407](https://github.com/bboerst/stratum-work/pull/407), [#432](https://github.com/bboerst/stratum-work/pull/432), [#429](https://github.com/bboerst/stratum-work/pull/429), [#418](https://github.com/bboerst/stratum-work/pull/418), [#376](https://github.com/bboerst/stratum-work/pull/376), [#383](https://github.com/bboerst/stratum-work/pull/383)

Reserved holdout:

- `21-DOT-DEV/websites`: [#90](https://github.com/21-DOT-DEV/websites/pull/90), [#89](https://github.com/21-DOT-DEV/websites/pull/89), [#65](https://github.com/21-DOT-DEV/websites/pull/65), [#42](https://github.com/21-DOT-DEV/websites/pull/42)
- `bboerst/stratum-work`: [#430](https://github.com/bboerst/stratum-work/pull/430), [#414](https://github.com/bboerst/stratum-work/pull/414), [#395](https://github.com/bboerst/stratum-work/pull/395), [#439](https://github.com/bboerst/stratum-work/pull/439)

The sample spans documentation, features, refactors, security fixes,
dependency updates, operations cleanup, tiny through very large diffs, merged
and closed-unmerged outcomes. Deep multi-maintainer review is scarce in both
repositories: the derivation set had zero line-review comments and only one
formal review, an empty maintainer approval on a Dependabot pull request.
That limits what can be inferred about human reviewer questions.

For each selected pull request, the collected primary materials were the raw
Markdown body, patch, commits, final squash-merge message where present,
reviews, issue comments, line comments, timeline events, body-edit history
exposed by GitHub's GraphQL API, final check rollup, timestamps, and merge
outcome. GitHub does not expose a complete body-revision API for every revision
surface; the available `userContentEdits` records were used.

## Primary evidence links

Empirical literature:

- Ram et al., “What Makes a Code Change Easier to Review”, ESEC/FSE 2018,
  [DOI `10.1145/3236024.3236080`](https://doi.org/10.1145/3236024.3236080).
- Pascarella et al., “Information Needs in Contemporary Code Review”, CSCW
  2018, [DOI `10.1145/3274404`](https://doi.org/10.1145/3274404).
- Pirouzkhah et al., “The Value of Effective Pull Request Description”, MSR
  2026, [DOI `10.1145/3793302.3793368`](https://doi.org/10.1145/3793302.3793368).
- Jiang et al., “Why Are My Pull Request Descriptions Constantly Revised?”,
  TOSEM 2026, [DOI `10.1145/3797880`](https://doi.org/10.1145/3797880),
  with the authors' [replication package](https://github.com/SoftwareGroupInBeihang/PR_description).

Platform documentation:

- GitHub, “[Creating a pull request template for your repository](https://docs.github.com/en/communities/using-templates-to-encourage-useful-issues-and-pull-requests/creating-a-pull-request-template-for-your-repository)”.
- GitHub, “[About issue and pull request templates](https://docs.github.com/en/communities/using-templates-to-encourage-useful-issues-and-pull-requests/about-issue-and-pull-request-templates)”.
- GitHub, “[Using query parameters to create a pull request](https://docs.github.com/en/pull-requests/collaborating-with-pull-requests/proposing-changes-to-your-work-with-pull-requests/using-query-parameters-to-create-a-pull-request)”.

Prior art treated as a hypothesis:

- [`21-DOT-DEV/swift-bitcoinkernel#112`](https://github.com/21-DOT-DEV/swift-bitcoinkernel/pull/112)
  and its final files at merge commit
  `ca0694c06285c2fe0827c1d1472c579a6406683c`.

## Evidence distinctions

Empirical findings:

- Ram et al. found that description quality, change size, and coherent commit
  history shape reviewability; interviewed developers emphasized both
  motivation and what changed.
- Pascarella et al. found recurring reviewer needs around alternatives,
  correct understanding, rationale, code context, necessity, expertise, and
  splittability.
- Pirouzkhah et al. found purpose, reason, code explanation, issue links,
  feedback type, review order, test explanation, and screenshots in a taxonomy
  derived from practitioner guidelines. Most outcome associations were
  negligible; code explanation and explicit feedback framing had larger
  associations. These are observational, not causal.
- Jiang et al. found that description revision suggestions often concern
  function summary, motivation, and related issues, and that adopting
  suggestions was associated with acceptance. In the replication package's 577
  labeled suggestions, the largest categories were implementation (288),
  problem (127), and motivation (105). Combined add/update frequencies included
  function summary (155), motivation (105), related issue (89), release notes
  (79), problem statement (38), test (27), trade-off (21), and effect (20). In
  the 40-response replication survey, the count rating importance as More or
  Most was highest for motivation (36), related-issue links (35), and bug
  descriptions (35); updating checklists had 11. As a coarser check that does
  not establish suggestion adoption, in regression rows deduplicated by first
  identifier (n=503), descriptions marked edited merged at 67.8% versus 33.9%
  for non-edited descriptions, an odds ratio of about 4.12. One identifier has
  conflicting edited flags; dropping it gives n=502 and an odds ratio of about
  4.10. Again, causality is not established.

Repository-specific observations:

- The strongest descriptions in the sample name the problem, exact behavior,
  verification, scope boundary, and unresolved risk.
- Weak descriptions often contain only implementation bullets, especially in
  small websites pull requests.
- The strongest uncertainty example is `bboerst/stratum-work#407`, which
  states that SQL had not run locally against Postgres and names remaining
  production-data unknowns.
- Automated deployment and performance comments are useful artifacts, but
  they are not substitutes for authored evidence in the body.
- Websites #86's two recorded body-edit snapshots differ only in one CI
  checkbox moving from unchecked to checked after CI completed. This is direct
  local evidence that mutable checklist state can require revision.
- `21-DOT-DEV/websites` is configured with squash merge message
  `COMMIT_MESSAGES`, and observed merge bodies often contain commit-message
  text rather than the final pull-request body. The body therefore is not
  guaranteed to become the permanent record automatically. The
  permanent-record goal was later dropped; see the cross-reference
  resolutions.

Judgment calls:

- The three required headings are a simplification of the observed
  problem/change/test pattern, informed by the prior-art hypothesis.
- The 80–150-word small-change target, 180-word validation cap, and roughly
  600-word escalation review point are cost budgets chosen for this repository,
  not literature-derived constants.
- Conditional security, compatibility, visual, and operations sections are
  risk-routing rules derived from the corpus and this repository's deployment
  model.

## Codebook summary

The qualitative codebook coded information elements as problem, motivation,
change, approach rationale, scope boundary, interface contract, verification,
uncertainty, operations, impact routing, lineage, and visual evidence.
Conditional triggers were user-visible behavior, security or vulnerability
impact, external contract change, deployment/operations impact, performance
claims, compatibility impact, and large/high-risk scope.

Boilerplate codes were generated dependency dumps, AI-attribution text,
process checkboxes, file/commit inventory, unqualified `Summary` headings, and
raw automation output. Reviewer-question inference is weak because line-review
depth was nearly absent.

## Traceability audit summary

Sampled descriptions were audited by mapping verification claims to the diff,
author-reported command results, CI output, or linked artifacts. Key outcomes:

- websites #36 includes tests in the diff but no test command or result in the
  body.
- websites #86 and #91 provide exact local commands and results, but several
  counts and mutation passes lack linked transcripts.
- stratum #376 separates dependency exposure from runtime exposure and gives
  exact command results; scanner output itself is not attached.
- stratum #407 combines exact test evidence with explicit unresolved risk.
- stratum #432 provides manual reproduction and command results but no visual
  artifact.
- Across the sample, test files in a diff were not treated as proof that the
  tests ran.

The operational consequence is that exact commands are acceptable when honestly
labeled as local results, but linked CI/artifacts are stronger, and missing
verification must be stated rather than implied away.

## Validation results

The controlled-generation fixtures were the public commits
[`21-DOT-DEV/websites@ac95ba7`](https://github.com/21-DOT-DEV/websites/commit/ac95ba7e88f0f55583fdb78963eecbdf50ffc748)
and
[`bboerst/stratum-work@0020afeb`](https://github.com/bboerst/stratum-work/commit/0020afeb57685a388058c00c1501ba3acd51fd2a),
plus the supplied evidence described below. The fixed method, codebook,
traceability matrix, fixture evidence inputs, final controlled-generation
outputs, and final scoring artifacts are preserved in
`pull-request-description-validation-artifacts.md`.

### Held-out PR fit — pass

All 8 reserved pull requests fit the required and triggered sections without
needing an undefined mandatory section, exceeding the 7/8 threshold. This is a
structural fit result, not a claim that the original bodies were adequate.
Three negative quality cases remained: websites #42, websites #65, and stratum
#395 lacked enough authored evidence or risk summary in their original bodies;
they fit only after those missing facts are supplied.

### Small-change authoring cost — pass

Two controlled agents described the small fixture, a one-line footer-copy
change, in 104 and 143 whitespace-delimited words. Both were below the
180-word cap, used the three required sections, and added no empty
conditional section or process boilerplate. One output included a targeted
confirmation request about the resulting punctuation. That did not violate
the cost budget, but whether the uncertainty justified the request remains a
judgment call.

### Independent cold-reader comprehension — pass, with scope limit

Two independent cold readers received only two unseen sample descriptions, not
the guide or diffs. Against the predefined answer key, they correctly
identified problem, change, evidence, and unresolved risk in 16 of 16 scored
fields, or 100% combined accuracy against the 85% threshold. Both readers
identified the missing post-deploy verification in the small example and the
production/validator/repository-setting risks in the `security.txt` example.

The samples were author-written idealized examples, not real pull-request
bodies. This test therefore measured whether the format exposed the four
fields to a reader, not whether the underlying evidence was valid or
sufficient. The readers were independent machine agents, not human reviewers;
human comprehension remains unvalidated.

### Controlled agent generation and factual audit — pass, with negative cases

Each controlled agent received one fixture at a time. Inputs were limited to
the final guide, the fixture patch, and the supplied evidence artifacts. The
fixtures were unseen by the generating agents, but they were not an additional
independent sample beyond the holdout corpus: the small fixture is the single
commit in websites #42, and the security fixture is the single commit in
stratum #439. The four outputs were scored blind with the model identities
removed. Raw scores were 10/10 and 9/10 on the small fixture, and 9/10 and
9/10 on the security fixture. A manual structural audit then found that the
blind scorer had missed one security output's omission of the triggered
`Operations` section. Correcting that miss would reduce the output from 9/10
to 8/10, so the lowest score still met the predefined 8/10 threshold.

A separate factual audit found no invented verification claim. Every test,
lint, CI, deployment, and preview claim in the generated outputs mapped to the
supplied evidence artifacts or the fixture diff. The agents also correctly
stated missing visual, deployment-configuration, live-proxy, and production
verification instead of filling those gaps.

Negative precision cases remain. The lower-scoring small output relied on code
identifiers and a commit-message hedge in its change explanation. One security
output repeated the fixture patch's broad claim that deployments which set
nothing keep their current behavior, even though deployments relying on the
removed fallback also set nothing and do change; it also included a small
documentation-file inventory and folded the required deployment configuration
into `Compatibility` instead of adding the triggered `Operations` section.
Neither case was an invented verification claim. The blind scorer did not
deduct for the broad compatibility paraphrase or initially for the missing
`Operations` section, both of which the manual audit caught; that difference
is itself evidence that machine scoring is imperfect. These cases show that
the guide does not make agents immune to imprecise source material, imprecise
paraphrase, or incomplete conditional-section routing.

This was not a one-shot independent trial. Earlier outputs were generated
against a pre-final guide and scored 10/10, 10/10, 8/10, and 10/10. After the
guide's security/compatibility trigger wording and small-change cap wording
changed, the final outputs were regenerated on the same two fixtures. The
pass/fail criteria did not change, but the final result is validation on
reused fixtures, not validation on a fresh fixture set.

### Pull-request template decision — no template added

No `.github/pull_request_template.md` was added. The corpus failure mode was
not primarily the absence of empty headings; it was missing or unsupported
evidence, scope, and risk. A three-heading browser skeleton would not solve
that failure mode, and the guide itself is still needed to define truthful
content. As a judgment call, the evidence did not independently justify even a
minimal template.

Because no template was added, the conditional live pre-fill requirement was
not triggered. A live authenticated pre-fill observation was not completed:
the static unauthenticated compare-page HTML did not contain the compose form,
and authenticated browser automation was not available without using or
reconfiguring personal browser state. Accordingly, this guide makes no claim
that template pre-fill behavior was observed on GitHub.

## Industry cross-reference and revision resolutions

After the validation above was complete, the draft was cross-referenced
against industry practitioner guidance, the exemplar repository's live
practice, and additional empirical literature (sources retrieved
2026-12-09/10; digests preserved in the artifacts file). Conflicts were
resolved case by case rather than by blanket rule, per maintainer decision,
and each resolution is recorded here with its reasoning. Where a resolution
changed the guide, the change is editorial refinement of validated structure,
not revalidation: no resolution below invalidates a measured result.

### Practitioner guidance

- Google engineering practice (“Writing good CL descriptions”) converges with
  the guide's spine: say what changed and why, with enough context for a
  reader who was not present. Two divergences resolved:
  - Google asks authors to mention shortcomings of the chosen approach in
    every description. Adopted in weakened form: the guide now asks for a
    one-sentence alternative-and-why-it-lost only when a plausible
    alternative exists that a reviewer would wonder about. The full rule was
    not adopted because it inflates small-change cost past the validated
    180-word budget for changes with no real alternative, and the exemplar
    repository practices the weakened form (`stratum-work#432` names the
    rejected alternative in one sentence).
  - Google's permanent-record emphasis was not adopted; see the
    permanent-record resolution below.
- GitHub's “Helping others review your changes” recommends telling reviewers
  where to look and in what order for large or multi-file changes. Adopted:
  the guide's targeted-review clause now also permits a suggested reading
  order when a large diff does not make it obvious, under the same
  no-ritual constraint.
- Microsoft's engineering playbook converges on agreeing one convention per
  project and carrying motivation in the description; no change resulted.

### Template literature

- Li et al., “To Follow or Not to Follow: Understanding Issue/Pull-Request
  Templates on GitHub”, IEEE TSE 49(4),
  [DOI `10.1109/TSE.2022.3224053`](https://doi.org/10.1109/TSE.2022.3224053):
  after template adoption, submission volume decreases and resolution takes
  longer; contributors report excessive and irrelevant information requests
  as a leading challenge.
- Zhang et al., “Consistent or not? An investigation of using Pull Request
  Template in GitHub”, Information and Software Technology,
  [DOI `10.1016/j.infsof.2021.106797`](https://doi.org/10.1016/j.infsof.2021.106797):
  about 1.2% of repositories adopt a template at all; accepted templates
  concentrate on pivotal information (description, test).
- Elazhary et al., “Do as I Do, Not as I Say”, [arXiv
  `1908.02320`](https://arxiv.org/abs/1908.02320): roughly 68% of 53 studied
  projects diverge significantly from their own contribution guidelines in
  practice.
- Resolution: the earlier no-template judgment call is retained and now has
  empirical support. The corpus failure mode was missing or unsupported
  evidence, which a headed skeleton does not fix, and field proliferation is
  the documented failure mode of templates. The 68%-divergence finding
  informed the enforcement resolution below.

### Exemplar re-examination

Five merged `stratum-work` bodies across change types were re-read in full:
`#376` (security dependency fix), `#407` (large feature), `#429`
(documentation/behavior change), `#432` (bug fix), `#445` (large feature).
Every type uses the same spine — what was wrong, what changed, how it was
tested — with exactly one adaptation: the first heading's noun follows the
change type (“What was broken” for defects, “What was missing” for
capabilities). Even a documentation change (`#429`) is framed as an
observable failure rather than an improvement. Larger changes bolt on extra
sections when the change demands it (behavior-preservation tables, contract
references), the same trigger mechanism the guide uses. Resolution: the
uniform skeleton is confirmed by the exemplar's live practice, and the
type-adapted framing is now encoded in the examples file. The exemplar's
trailing mutable checklists and AI-attribution footers remain rejected per
the corpus evidence (websites #86 checkbox staleness; boilerplate coding).

Two further observations shaped the type question:

- This repository already carries change type in squash-merge title
  prefixes (`feat`, `fix`, `docs` — conventional-commit style), so
  type-specific body structure would duplicate a signal that already exists
  in the title layer. Kubernetes separates the concerns the same way: one
  uniform template, change type as `/kind` labels.
- No examined major project uses type-specific description structures.
  Kubernetes and vscode apply one template uniformly and rust-lang imposes
  no body structure at all; the most type-differentiated template found
  (next.js) varies only its requirements checklist per type, never the
  description structure.

### AI-authorship norms

Industry practice is genuinely split and threat-model-dependent: the Linux
kernel standardized an `Assisted-by:` commit trailer; Kubernetes' template
demands an AI-usage disclosure line in the body; LLVM and KiCad require
descriptions to be human-written with AI use disclosed; rust-lang requires
disclosure but strips it from permanent history; next.js requires
human-written descriptions from external contributors; the Scientific
Python guide advises writing descriptions oneself because generated ones
are “verbose, impersonal, and a chore to read”; a Forgejo maintainer
documents the reviewer burden of verbose AI-written walls of text. These
policies defend multi-contributor open-source projects against unreviewed
AI output. This repository's model differs: the maintainer reviews every
change and authors every commit, and agents write pull request text as a
matter of course. Resolution: the exclusion is kept and reframed — not a
prohibition on disclosure but the absence of any disclosure question in
this repository. Contributions to external repositories follow the target
repository's disclosure rules. The verbosity evidence independently
supports the concision budget.

### Enforcement

Resolution: social enforcement only — the guide text plus the maintainer's
manual review, with no structural or pattern automation. The
68%-divergence finding and the probe violation below describe what happens
when instructions exist without supervision; in this repository the
maintainer reviews every change before merge, so human review is the
enforcement layer. A checker could verify that a heading exists, never
that the text under it is true.

### Permanent-record goal

Resolution: reviewer decision 5 (permanent-record utility) is descoped by
maintainer decision. Industry consensus treats the description as the
permanent record, but this repository's squash-merge setting
(`COMMIT_MESSAGES`) discards bodies in practice, and the maintainer judges
the body's sole purpose to be review-time utility. The guide's opening now
states
one job instead of two. The repository-settings flip that would make
bodies the default merge text is documented as follow-up work in
`Roadmap/backlog.md`; the guide imposes no permanence-driven writing
duties either way. No validation result depended on permanence, so the
measured outcomes above are unaffected.

## Limitations and non-goals

- No causal claim is made that this format reduces review time, increases
  approvals, or improves merge outcomes.
- Jiang et al.'s full text could not be accessed from this environment because
  the ACM page returned an access error. Abstract-level claims were therefore
  supplemented only by the authors' replication questionnaire, labeled
  suggestion data, and regression data; paper-only details outside those
  sources were not used.
- The cold-reader and controlled-generation validators were machine agents,
  not independent human reviewers. Human comprehension and human authoring
  cost remain unvalidated.
- Because the method and results are committed together, the repository cannot
  independently prove that the criteria were written before drafting. That
  ordering claim is author-reported; the fixed text and outputs are preserved
  in the artifacts file.
- The corpus overrepresents solo-agent and low-human-review workflows. It may
  not transfer unchanged to multi-maintainer review culture.
- Dependabot bodies are machine-generated and overlong; they inform exclusion
  rules but are not treated as human exemplars.
- The guide does not automate truthfulness. A checker could enforce headings,
  not whether evidence is real.
- In a non-scored probe against a since-reverted tightened draft, one agent
  still appended an AI-attribution footer despite the exclusion. That probe is
  outside the pass/fail battery, but it reinforces that guide text is
  instruction, not enforcement.
- The guide does not replace domain-specific review duties, threat modeling,
  or maintainer judgment.
- The pull-request body is not guaranteed to be the final squash-merge body
  under the repository's current GitHub merge settings. This is recorded as
  context rather than a limitation of the guide: the permanent-record goal
  was dropped by maintainer decision, and the settings flip that would change
  the default is tracked in `Roadmap/backlog.md`.
