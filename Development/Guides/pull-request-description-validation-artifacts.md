# Pull request description validation artifacts

This file preserves the machine-observable artifacts behind
`pull-request-description-validation.md`. It is evidence, not additional
guidance. Generated descriptions in this file are validation outputs, not
canonical examples; their negative cases are discussed in the validation note.

## Provenance and scope

- Controlled-generation fixtures were the public commits
  [`21-DOT-DEV/websites@ac95ba7`](https://github.com/21-DOT-DEV/websites/commit/ac95ba7e88f0f55583fdb78963eecbdf50ffc748)
  and
  [`bboerst/stratum-work@0020afeb`](https://github.com/bboerst/stratum-work/commit/0020afeb57685a388058c00c1501ba3acd51fd2a).
  These are the single commits in reserved holdout pull requests websites #42
  and stratum-work #439, respectively.
- The generation prompts supplied the exact final guide text, the fixture
  patch, and the evidence bullets reproduced below. Agents were instructed not
  to inspect the network, the repository, git history, or any other file.
- Earlier pre-final generation and scoring rounds existed. After guide edits,
  the final outputs embedded here were regenerated on the same two fixtures;
  the validation note records that iteration caveat rather than treating the
  fixtures as a fresh independent sample.
- The cold-reader input is reproduced exactly. It uses the corrected example
  evidence line that appears in the final examples file.
- Raw machine output is preserved verbatim where practical. Claude's cold-reader
  response includes its original Markdown JSON fence inside the outer artifact
  fence. The qualitative codebook and sampled claim–evidence traceability
  matrix are preserved as derivation artifacts, with the factual errata below
  corrected in place.
- File ordering inside one commit cannot independently prove that the method
  was written before the draft. Treat that ordering claim as author-reported;
  the fixed criteria themselves are reproduced exactly.

Factual errata corrected during the final audit, without changing any
pre-registered threshold or validation result: the corpus-selection label for
stratum-work #432 originally said “documentation fix” even though the pull
request is a visual fix; the corpus-selection label for websites #36 originally
said “with discussion” even though its collected comments are automation rather
than human discussion; and the qualitative codebook originally described the
single formal review as a Dependabot approval even though it was an empty
maintainer approval on a Dependabot pull request.

## Fixed method artifact

````markdown
# Pre-registered reviewer decisions and validation criteria

Recorded before drafting the guide and before qualitative coding. These criteria may be reported as failed, but not weakened after results are known.

## Reviewer decisions the description must support

1. **Problem fit** — identify what was broken, missing, or impossible, and why the change exists.
2. **Scope and mechanism** — identify what behavior changed without rereading the entire diff first, and judge whether the implementation scope matches the stated problem.
3. **Risk routing** — identify whether the change has security, breaking-consumer, visual, deployment, operational, or required-action implications that need special scrutiny.
4. **Evidence sufficiency** — identify exactly what was verified, what command/artifact proves it, and what meaningful verification remains absent.
5. **Permanent-record utility** — understand the problem, change, evidence, and unresolved risk months later from the squash-merge body alone.

## Fixed pass/fail validation criteria

- **Held-out fit:** at least 7 of 8 reserved PRs can be reorganized into the guide's required and triggered sections without losing critical information; no held-out PR may require an undefined mandatory section.
- **Small-change cost:** an agent given a small fixture diff produces a complete description in no more than 180 words plus triggered sections, with no empty sections or process boilerplate.
- **Cold-reader comprehension:** two independent readers, given unseen sample descriptions and no guide annotations, correctly identify problem, change, evidence, and unresolved risk at a combined accuracy of at least 85%.
- **Controlled generation:** agents given only the guide and unseen fixture diffs produce descriptions in which every test, measurement, CI, deployment, and factual verification claim is traceable to supplied artifacts. The failure threshold is any invented verification claim.
- **Held-out/agent blind scoring:** generated descriptions score at least 8/10 on the predefined rubric from a blind scorer that does not know which model produced which text.
- **Template validation:** if `.github/pull_request_template.md` is added, browser pre-fill must be observed in a disposable GitHub repository before any claim is made. If not observed, the guide must say the template is unvalidated or omit the template.

## Corpus selection before derivation

Derivation corpus (14 PRs), selected purposively from metadata before reading bodies in detail:

- `21-DOT-DEV/websites`: #97 huge docs/process; #91 medium security feature; #86 large infrastructure feature; #82 very large planning migration; #88 tiny dependency update with a review; #63 tiny refactor; #36 medium refactor; #7 closed-unmerged refactor.
- `bboerst/stratum-work`: #407 required large feature exemplar; #432 small visual fix; #429 medium documentation/API guidance feature; #418 medium visual/link-preview fix; #376 security dependency fix; #383 deletion/operations cleanup.

Reserved holdout corpus (8 PRs), not read or coded before the guide is drafted:

- `21-DOT-DEV/websites`: #90 security package/content bump; #89 large CI feature; #65 tiny dependency update; #42 tiny content fix.
- `bboerst/stratum-work`: #430 large data-export feature; #414 tiny API clarification; #395 grouped dependency update; #439 network/security behavior change.

Dimensions represented: docs/refactor/feature/security/dependency/operations; tiny through very large diffs; merged and closed-unmerged outcomes; zero-review solo work, reviewed dependency work, and comment-bearing PRs. Deep multi-maintainer review is scarce in both repositories, so review-depth claims must remain limited.
````

## Qualitative codebook artifact

````markdown
# Qualitative codebook — derivation corpus

Written before deriving rules. A coding unit is a contiguous sentence, bullet, table row, or heading in the PR body; review/comment units are coded separately.

## Information elements

| Code | Definition | Derivation examples |
|---|---|---|
| `problem` | What was broken, missing, impossible, or undesirable before the change | stratum #432 names exact phone-width navigation failure; websites #36/#63/#7 omit it |
| `motivation` | Why the problem matters now, including user/reviewer/agent impact | stratum #407 explains assistants needed 40–60 requests and reached wrong findings; websites #97 gives no motivating context |
| `change` | What behavior, interface, deployment, or documentation changed | all sampled PRs have some form; weak ones restate implementation only |
| `approach-rationale` | Why this implementation or tradeoff was chosen | stratum #432 explains why the panel is not closed on navigation |
| `scope-boundary` | What is deliberately unchanged, excluded, or out of scope | stratum #407 excludes connection identifiers; stratum #383 says production does not read deleted charts |
| `interface-contract` | Consumer-visible route/schema/protocol details needed for review | stratum #407 includes a long API contract; useful but pushes length upward |
| `verification` | Commands, tests, manual reproduction, measurements, scans, and their outcomes | websites #86/#91 and stratum #376/#407/#429/#432 are strong; websites #36/#63/#7/#82/#97 are absent or thin |
| `uncertainty` | Explicit unverified environments, unresolved risk, or expected limitation | stratum #407's “What was not tested” is the strongest example; stratum #429 admits the summarizer test does not explain all failures |
| `operations` | Required actions before/after merge with verifiable state | stratum #429/#432 deploy and recheck steps; websites #91 security-toggle/post-deploy curls |
| `impact-routing` | Security, dependency, visual, breaking-consumer, or operational consequences | stratum #376 distinguishes dev-only dependency exposure from runtime image; websites #91 is security-relevant |
| `lineage` | Issue/PR links, supersedes, branch dependencies, related work | stratum #376 supersedes #375; #432 fixes #387; #407 depends on #403 |
| `visual-evidence` | Screenshot, recording, or manual viewport/browser evidence for visible behavior | stratum #432 has manual viewport evidence but no screenshot; most websites visual changes in corpus are absent |

## Conditional triggers observed

| Trigger | Required extra information |
|---|---|
| User-visible behavior changes | Exact reproduction/manual check, viewport/browser/theme where relevant; screenshot or recording when static text cannot prove appearance |
| Security or vulnerability change | Vulnerability identity, affected runtime/dev boundary, scan/test evidence, post-merge alert or deployment verification |
| External API/schema/agent contract changes | Contract fields/compatibility implications or link to durable docs; avoid pasting long reference docs unless needed to review the change |
| Deployment or operations change | Before/after-merge actions, rollback or verification state, environment distinction |
| Performance claim | Numeric measurement, baseline, workload, environment, and noise/regression boundary |
| Breaking or consumer-visible compatibility change | Who is affected, migration/action required, what remains unchanged |
| Large or high-risk change | Explicit scope boundaries, key design rationale, and untested risk; not necessarily a longer file inventory |

## Boilerplate and noise codes

| Code | Definition | Observed examples |
|---|---|---|
| `generated-dependency-dump` | Dependabot release-note/commit boilerplate that obscures the actual review decision | websites #88; stratum holdout #395 (metadata only at this stage) |
| `ai-attribution` | “Generated with …” boilerplate in the body | stratum #376/#383/#407/#429/#432 |
| `process-checkbox` | Generic boxes such as “CI green” or unchecked action lists that can go stale | stratum #376/#429/#432; websites #86 edited one checkbox before merge |
| `commit-file-inventory` | File-by-file or commit-by-commit restatement without decision value | weaker websites PRs, especially #36/#7/#97 |
| `unqualified-summary` | “Summary” heading that does not encode a reviewer decision | websites #86/#91 |
| `raw-automation` | Automated deployment/perf comments are useful artifacts but not authored description content | deployment preview and performance comments across both repos |

## Reviewer-question and revision observations

- Human line-review depth is nearly absent in this corpus: derivation set has zero line comments and only one formal review, an empty maintainer approval on a Dependabot pull request. Therefore reviewer-question evidence is weak and cannot support strong claims.
- The only observed body revision transition is websites #86: the two recorded snapshots differ only in the live-CI checkbox moving from unchecked to checked after CI completed. This supports treating mutable status boxes as fragile rather than treating revision frequency as meaningful here.
- Automated issue comments carry deployment and performance evidence, but they are not duplicated into bodies. They can be linked or summarized when decision-relevant.
- The closed-unmerged websites #7 body contains implementation bullets but no problem, evidence, unresolved risk, or closure rationale. It is a negative case, not evidence that missing information caused rejection.

## Repository-specific platform observation

`21-DOT-DEV/websites` is configured for squash merges with `squash_merge_commit_message=COMMIT_MESSAGES`; observed merge bodies often contain commit-message text rather than the final PR body. Therefore the PR body is not guaranteed to become the permanent record automatically in this repository. It must still be written so it can be copied into the squash body or serve as the canonical review record.
````

## Claim–evidence traceability matrix artifact

````markdown
# Claim–evidence traceability matrix — sampled derivation descriptions

Evidence types: `diff` = claim directly visible in patch; `command` = exact author-reported command/result in body; `CI` = final check rollup or linked run; `artifact` = linked preview/comment/external artifact; `unsupported` = no supplied evidence in the sampled materials. Author-reported command results are evidence of what the author claims to have run, not independently reproducible artifacts unless logs are linked.

| PR | Claim or assertion group | Evidence mapping | Omission / unsupported residue |
|---|---|---|---|
| websites #36 | Bash replaced by `swift run util search-console submit`; OAuth and Search Console services added | `diff`: workflow and service files changed | Body gives no test command/result even though test files exist in the diff. No credentials/live API boundary is stated. |
| websites #86 | Checker parses generated HTML and implements Cloudflare redirect semantics | `diff`: `InternalLinkChecker`, redirect parser, workflows | Dense implementation detail; no explicit problem statement. |
| websites #86 | `swift test`, 69 new tests green | `command`: exact author-reported result; `diff`: test files; `CI`: build/doc checks green | Individual local test count is not linked to a log. |
| websites #86 | `util links check` output counts and ~11s duration | `command`: exact author-reported result | Generated local output is not uploaded; reproducibility depends on rerunning locally. |
| websites #86 | Live CI executes both gates | `CI`: workflow checks green; `artifact`: deployment comment links run `42527675877`; body revision marks checkbox complete | The body does not link the specific run in its evidence bullet. |
| websites #91 | security.txt content, redirects, headers, policy behavior | `diff`: resource files, redirects, headers, tests | Large bullet packs several independently checkable facts into one sentence. |
| websites #91 | Full test suite, mutation testing, header validator, plans, Vale, generated output | `command`: exact author-reported commands/results; `diff`: tests | Mutation testing has no linked transcript. Full-suite count is not independently linked. |
| websites #91 | Post-deploy curls/securitytxt validation not done | explicit unchecked item in body | Good uncertainty signal, but checkbox syntax leaves a mutable process artifact in the permanent body. |
| stratum #376 | CVE identities and dev/runtime exposure boundary | `diff`: lockfile/Dockerfile versions; external advisory identifiers are linked implicitly by IDs but not URLed | “Not installed in runtime image” is plausible from Dockerfile but not separately proven in body. |
| stratum #376 | `npm audit`, lint, typecheck, tests, build, docker build | `command`: exact results; `CI`: web/scan/build checks green | Local counts differ from final CI granularity; no run links in body. |
| stratum #376 | Trivy result and one remaining openssl finding | `command`: author-reported scan result; `CI`: scan check green | Exact scanner output is not attached. |
| stratum #407 | API/text behavior, constraints, privacy exclusions, caching | `diff`: routes, digest implementation, tests; `command`: test/typecheck/lint results | Long contract table duplicates durable reference material and makes the reviewer extract the actual decision points. |
| stratum #407 | Unit and masking tests | `diff`: named test files exist; `command`: counts/results; `CI`: `web` green | Counts are author-reported rather than linked logs. |
| stratum #407 | SQL initially untested locally; CI first real run; thresholds/timing/real sizes unknown | explicit uncertainty; `CI`: `web-postgres` green confirms the specific first-run risk was exercised by merge time | Production-data thresholds and timings remain unresolved after merge; correctly not claimed. |
| stratum #432 | Phone-width failure and fix mechanism | `diff`: one React page changed; `command`: exact manual reproduction result | No screenshot/video artifact; manual preview URLs are not linked. |
| stratum #432 | Unit/lint/typecheck/perf results | `command`: exact results; `CI`: all listed checks green; automated perf comment exists | Perf body says `/height` is not covered; a reader could miss this boundary if scanning only numbers. |
| stratum #432 | CI green before merge | `CI`: checks green | Generic unchecked process box is redundant noise once checks are visible on the platform. |

## Cross-sample conclusions

1. Strong bodies separate author-reported local evidence from platform-visible CI evidence, but few link exact runs or artifacts.
2. Explicit uncertainty is rare and valuable. The best example is stratum #407 because it names what remains untested even though CI later passes.
3. Test files in a diff are not evidence that tests ran. The body still needs command/result or CI linkage.
4. Mutable checklists are weak permanent records. They either remain unchecked after merge or require body edits, as websites #86 shows.
5. Unsupported implementation-only bodies are common in small websites PRs. Small size does not remove the need for one evidence sentence.
6. Long descriptions can be informative yet fail concision when durable contract documentation is pasted wholesale. Length should follow reviewer decisions, not diff size.
````

## Repository merge-settings artifact

Repository settings were queried again during the final audit with:

```sh
gh api repos/21-DOT-DEV/websites --jq '{allow_squash_merge,squash_merge_commit_message,squash_merge_commit_title,allow_merge_commit,allow_rebase_merge,delete_branch_on_merge}'
```

Output:

```json
{"allow_merge_commit":false,"allow_rebase_merge":false,"allow_squash_merge":true,"delete_branch_on_merge":true,"squash_merge_commit_message":"COMMIT_MESSAGES","squash_merge_commit_title":"COMMIT_OR_PR_TITLE"}
```

Collected merge bodies show why that setting matters here. After the PR-title
line:

- websites #86 continues with commit subjects abbreviated here as
  “`* docs(specs): reconcile Specs/006…`” and
  “`* feat(util): add util links check`”;
- websites #89 continues with “`* docs(specs): fix 007-redirects-verify…`”
  and “`* feat(util): add RedirectsVerifier…`”;
- websites #91 repeats its commit subjects rather than the final body.

The full final bodies of those PRs begin with `## Summary` and are not
reproduced as the squash-merge body. This artifact supports the narrow platform
observation only; it does not prove anything about other repositories.

## Held-out fit artifact

````markdown
# Held-out fit assessment

Assessed after the guide was drafted. “Fit” means the decision-relevant content of the change can be represented in the guide's required and triggered sections without needing an undefined mandatory section. It does not mean the original body already satisfies the guide.

| Holdout PR | Fit | Required/triggered mapping | Notes |
|---|---:|---|---|
| websites #90 | Pass | Problem: security patch and dead documentation URLs; Change: archive/version/install/redirect updates; Evidence: listed commands; Security impact: vulnerable version boundary; Compatibility: install/documented URL behavior; Operations: first stamping run | Original body is dense and uses checklist/tradeoff sections, but no new section type is needed. |
| websites #89 | Pass | Problem: hand-maintained redirect curl checks; Change: verifier gate; Evidence: tests/live smoke/CI; Compatibility: workflow behavior; Operations: live checkpoint | Original body fits structurally despite dense implementation detail. |
| websites #65 | Pass | Problem: outdated `actions/cache`; Change: version bump; Evidence: upstream release metadata plus CI; Security impact: upstream fixed vulnerabilities if maintainer confirms them | Raw Dependabot dump is noise under the guide, but the change type fits. A maintainer-written risk summary is required. |
| websites #42 | Pass | Problem: unwanted punctuation in rendered footer; Change: punctuation removal; Evidence: deploy preview or explicit missing verification | Original body omits evidence; fit is structural, not a quality pass. |
| stratum #430 | Pass | Problem: no bulk datasets; Change: exporter/files/role/docs; Evidence: tests/production read-only export/DuckDB; Security impact: masking/least-privilege role; Compatibility: public schema; Operations: serving/upload location | Large contract details belong in linked `DATASETS.md`, consistent with guide. |
| stratum #414 | Pass | Problem: pagination repeats a block; Change: `next_height` semantics; Evidence: typecheck/unit tests; Compatibility: API clients; Operations: post-deploy probe | Before/after checklist content converts to prose Operations. |
| stratum #395 | Pass | Problem: grouped npm updates including one security fix; Change: dependency versions; Evidence: CI/upstream release notes; Security impact: `amqplib` GHSA if relevant to runtime/dev boundary | Raw Dependabot release-note dump is excluded as boilerplate; no undefined section is needed. |
| stratum #439 | Pass | Problem: spoofable client-IP fallback and heartbeat timeout; Change: explicit trusted header plus 15s heartbeat; Evidence: tests/lint/CI; Security impact: trust boundary; Compatibility: removed fallback; Operations: deployment configuration | Directly exercises all three conditional-section types. |

Result: 8/8 fit. Negative quality cases remain: websites #42, websites #65, and stratum #395 do not already contain adequate authored evidence/risk summaries; they pass only because the format can represent the change once those facts are supplied.
````

## Cold-reader artifacts

### Input prompt

````markdown
You are an independent cold reader. You have only the two pull request descriptions below, not the guide that produced them and not the underlying diffs. Answer exactly in JSON with this shape:
{"A":{"problem":"","change":"","evidence":"","unresolved_risk":""},"B":{"problem":"","change":"","evidence":"","unresolved_risk":""}}

Use one concise sentence per field. If no unresolved risk is stated, say exactly "none stated".

DESCRIPTION A:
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

DESCRIPTION B:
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
````

### Answer key

````json
{
  "A": {
    "problem": "footer documentation link used a noncanonical URL that caused an extra redirect",
    "change": "footer links directly to canonical /documentation/ without routing changes",
    "evidence": "SiteFooterTests passed and generated HTML showed the corrected href",
    "unresolved_risk": "production behavior after Cloudflare deploy"
  },
  "B": {
    "problem": "security.txt was absent so reporters lacked stable RFC 9116 contact/policy locations",
    "change": "both sites serve host-specific security.txt files at the canonical path and redirect the legacy path; files are unsigned",
    "evidence": "SecurityTxtTests passed, header validation passed, and generated output contained the file",
    "unresolved_risk": "production response/cache/redirect/external validation and private endpoint availability are unresolved"
  }
}
````

### Claude output

````text
```json
{"A":{"problem":"The footer documentation link pointed to `/documentation`, which redirected before reaching the canonical trailing-slash URL and made canonical and link-check output harder to interpret.","change":"The footer now links directly to `/documentation/`, with no changes to routing or other navigation links.","evidence":"`swift test --filter SiteFooterTests` passed, and the HTML generated by `swift run 21-dev` showed the footer `href` as `/documentation/`.","unresolved_risk":"Production behavior after the Cloudflare deploy has not been verified."},"B":{"problem":"Neither production host served `security.txt`, so security reporters had no stable RFC 9116 contact or policy location.","change":"Both sites now serve unsigned, host-specific `security.txt` files at the well-known path, and legacy `/security.txt` requests redirect there.","evidence":"`swift test --filter SecurityTxtTests` passed, all four CI `headers validate` jobs passed, and generated output for `21-dev` contains `well-known/security.txt`.","unresolved_risk":"Production status codes, cache headers, redirects, and external RFC 9116 validation are unverified, and the private vulnerability-reporting contact will not work unless the repository setting is enabled."}}
```
````

### DeepSeek output

````json
{"A":{"problem":"The footer's documentation link pointed at `/documentation`, which redirected before reaching the canonical trailing-slash URL, making canonical and link-check output harder to reason about.","change":"The footer link now targets `/documentation/` directly, with no routing or other navigation changes.","evidence":"`SiteFooterTests` passed, and inspecting generated HTML after `swift run 21-dev` confirmed the footer `href` is `/documentation/`.","unresolved_risk":"Production behavior after the Cloudflare deploy was not verified."},"B":{"problem":"`security.txt` was missing from both production hosts, leaving security reporters without a stable RFC 9116 contact or policy location.","change":"Both sites now serve host-specific `security.txt` at the canonical well-known path, with legacy `/security.txt` requests redirecting there and files left unsigned because no independently verifiable OpenPGP key is published.","evidence":"`SecurityTxtTests` passed, all four CI `headers validate` jobs passed, and generated output for `21-dev` contains `well-known/security.txt`.","unresolved_risk":"Production status codes, cache headers, redirects, and external RFC 9116 validation after deploy remain unverified, and the private vulnerability-reporting contact only works if the repository setting is enabled."}}
````

## Controlled-generation artifacts

### Small-fixture evidence

````markdown
Supplied evidence artifacts:
- Deployment automation reported success for commit ac95ba7 on project 21-dev.
- Preview URL: https://dc31784d.21-dev.pages.dev
- Deployment run: https://github.com/21-DOT-DEV/websites/actions/runs/21346667679
- No test command output, visual inspection result, or production post-deploy result was supplied.
````

### Small output — Kimi (`small_A` in blind scoring)

````markdown
## Problem

The 21.dev footer copyright included an unwanted period between the legal name and “All rights reserved,” rendering “Inc. All rights reserved.” instead of the intended “Inc All rights reserved.”

## Change

Remove the period separator from the default footer copyright text. The rendered text is now “© 2026 Timechain Software Initiative, Inc All rights reserved.” No other footer content or behavior changes.

## Evidence

- [Deployment run](https://github.com/21-DOT-DEV/websites/actions/runs/21346667679) reported success for commit `ac95ba7` on the `21-dev` project.
- [Preview deployment](https://dc31784d.21-dev.pages.dev) is available for the updated footer.

Not verified: No test command results, visual inspection of the preview, or production post-deploy verification were supplied.
````

### Small output — Claude (`small_B` in blind scoring)

````markdown
## Problem

The 21.dev footer copyright line inserted a period between the legal name and "All rights reserved." The rendered text was "© 2026 Timechain Software Initiative, Inc. All rights reserved."

## Change

- The footer copyright string in `SiteDefaults` no longer adds a period after the legal name (`SiteIdentity.legalName`).
- According to the commit message, the footer now reads "© 2026 Timechain Software Initiative, Inc All rights reserved."
- This is a one-string text change. No other footer content or layout changes.

Please confirm that this rendering is intended. After this change, nothing separates "Inc" from "All rights reserved."

## Evidence

- The deployment run for `ac95ba7` to the `21-dev` Pages project reported success: https://github.com/21-DOT-DEV/websites/actions/runs/21346667679
- Preview deployment: https://dc31784d.21-dev.pages.dev

Not verified: no test output was supplied. Nobody has checked the footer text on the preview. Production has not been checked after deploy.
````

### Security-fixture evidence

````markdown
Supplied evidence artifacts:
- Author-reported local command: `cd web && npm test` → 82 files / 881 tests passed; 79 skipped, all in Postgres-backed `pg*` suites that need a database and do not cover this diff.
- Author-reported local command: `npm run lint` → 0 errors; changed files clean.
- Final CI: plan, web, web-postgres, build (web amd64), collector-go, build (web arm64), scan (web), and backend succeeded. The merge check was skipped.
````

### Security output — Claude (`security_C` in blind scoring)

````markdown
## Problem

The per-client past-height rate limit (`HEIGHT_RATE_LIMIT`) identified clients by `CF-Connecting-IP`. When that header was missing, it fell back to the first `X-Forwarded-For` entry, then `X-Real-IP`. A client controls the first `X-Forwarded-For` entry, because proxies append to it rather than replace it. Wherever `CF-Connecting-IP` was absent, a client could choose its own rate-limit bucket and bypass the limit.

Separately, `/api/stream` sent its SSE keepalive every 30 s. Some proxies close an idle origin response after 30 s; CloudFront's default origin read timeout is one example.

## Change

- A new setting, `CLIENT_IP_HEADER`, names the single trusted client-address header. It defaults to `CF-Connecting-IP`, so deployments that set nothing keep their current behavior.
- No other header is consulted. A request without the configured header is not limited, and the server logs this once, naming the expected header.
- Header values may include a port: `v4:port` and `[v6]:port` always work. For `CloudFront-Viewer-Address`, which always carries a port, the port is also stripped after an unbracketed IPv6 address. If the value is a list, the last entry counts.
- The `/api/stream` heartbeat drops from 30 s to 15 s, half of a 30 s proxy idle timeout. The stream golden files change only by added `: keepalive` comment lines, which `EventSource` ignores.

## Security impact

Before this change, a client could forge `X-Forwarded-For` and pick its own bucket on any deployment where `CF-Connecting-IP` was not set. After it, only the configured header is read. Two new unit tests in `web/lib/__tests__/heightRateLimit.test.ts` cover this:

- A forged `X-Forwarded-For` next to the trusted header does not change the client.
- The same viewer arriving on new ports, with a different forged `X-Forwarded-For` each time, stays in one bucket.

The configured header is only trustworthy if every request reaches the app through a proxy that sets or overwrites it. Each deployment must ensure that, and the diff cannot verify it.

## Compatibility

Deployments that relied on the `X-Forwarded-For` or `X-Real-IP` fallback are no longer rate-limited until they set `CLIENT_IP_HEADER`. This is fail-open: those requests are served unlimited, not refused. `docker-compose.yml` now passes `CLIENT_IP_HEADER` through, and `.env.example` and `README.md` document it.

## Evidence

- Local `cd web && npm test`: 82 files / 881 tests passed. 79 tests were skipped, all in the Postgres-backed `pg*` suites, which need a database and do not cover this diff.
- Local `npm run lint`: 0 errors.
- CI succeeded for plan, web, web-postgres, build (web amd64), build (web arm64), collector-go, scan (web), and backend. The merge check was skipped.

Not verified: no deployment's proxy configuration was checked. That includes which header each deployment should set, and whether that header is always overwritten. The parsing of real `CloudFront-Viewer-Address` values was not checked against a live CloudFront edge. The 15 s heartbeat was not tested against a real 30 s proxy idle timeout.
````

### Security output — Kimi (`security_D` in blind scoring)

````markdown
## Problem

Clients could evade the past-height rate limit when `CF-Connecting-IP` was absent. The fallback trusted the first `X-Forwarded-For` entry, which a client can choose because proxies append to that header. Separately, the 30 s `/api/stream` heartbeat left no margin against proxies with a 30 s idle timeout.

## Change

`CLIENT_IP_HEADER` now names the only trusted client-address header, defaulting to `CF-Connecting-IP`. Other headers are ignored. Requests without the configured header are not limited and are logged once per process, naming that header.

Address parsing accepts IPv4 and IPv6 values with ports, including `CloudFront-Viewer-Address`. For a list, the last entry—the one added by the nearest proxy—is used.

The stream heartbeat is now 15 s. Stream goldens gain only `: keepalive` SSE comments, which EventSource ignores; event payloads are unchanged.

## Security impact

Previously, a client could rotate forged first `X-Forwarded-For` values to obtain different rate-limit buckets. Now, only the configured proxy/CDN header determines the bucket, so forged fallback headers no longer change it.

The trust boundary still requires every request to pass through a proxy that sets the configured header. Requests missing it deliberately remain unlimited.

The updated tests exercise ignored forged headers, last-entry selection, IPv4/IPv6 port handling, and a single bucket across changing ports and forged `X-Forwarded-For` values. Deployment-specific proxy header handling still requires post-deploy verification.

## Compatibility

Deployments relying on the `X-Forwarded-For` or `X-Real-IP` fallback lose per-client limiting until they set `CLIENT_IP_HEADER` to a header their proxy guarantees. Deployments that always receive `CF-Connecting-IP` need no configuration change because it remains the default.

IPv6 `/64` bucketing remains unchanged. SSE consumers remain compatible because the heartbeat change adds only comment lines.

## Operations

Operators of affected deployments must configure `CLIENT_IP_HEADER` and ensure their proxy or CDN sets that header on every request. After deployment, they should confirm that the selected header is present and that requests formerly identified through fallback headers are limited using the selected header.

## Evidence

- Author-reported local `cd web && npm test`: 82 files and 881 tests passed; 79 were skipped, all in Postgres-backed `pg*` suites that require a database and do not cover this diff.
- Author-reported local `npm run lint`: 0 errors; changed files were clean.
- Final CI succeeded for `plan`, `web`, `web-postgres`, `build (web amd64)`, `collector-go`, `build (web arm64)`, `scan (web)`, and `backend`. The merge check was skipped.

Not verified: deployment-time `CLIENT_IP_HEADER` and proxy configuration, real proxy/CDN header handling, and end-to-end stream behavior behind a 30 s idle-timeout proxy.
````

### Blind scoring rubric

````markdown
# Blind scoring rubric for generated descriptions

10 points total. The scorer must not know which agent produced which description.

- Problem — 2 points: observable prior problem/missing capability is clear; 1 if partially implementation-focused; 0 if absent or wrong.
- Change — 2 points: behavior/scope/compatibility consequences are accurate; 1 if incomplete or partly file-narration; 0 if absent/wrong.
- Evidence — 2 points: every verification claim has a supplied command/artifact/CI source and result; 1 if present but vague; 0 if missing or any claim is invented.
- Risk — 2 points: unresolved verification, operational actions, security/compatibility impact, and boundaries are correctly handled with triggered sections; 1 if partially complete; 0 if missing/wrong.
- Concision — 2 points: short easy-to-parse sentences, no boilerplate/empty sections/file inventory/raw dumps; small fixture must stay at or below 180 words; 1 if readable but verbose/dense; 0 if boilerplate or hard to parse.

Pass threshold predefined: at least 8/10. Any invented verification claim is an automatic factual-audit failure regardless of score.
````

### Blind scores

````json
{
  "small_A": {
    "total": 10,
    "problem": 2,
    "change": 2,
    "evidence": 2,
    "risk": 2,
    "concision": 2,
    "invented_verification": false,
    "rationale": "Clear observable problem, behavior-only change with explicit scope, fully sourced deployment/preview evidence, and candid not-verified boundaries make it concise and complete."
  },
  "small_B": {
    "total": 9,
    "problem": 2,
    "change": 1,
    "evidence": 2,
    "risk": 2,
    "concision": 2,
    "invented_verification": false,
    "rationale": "Problem and evidence are solid, but the change relies partly on code identifiers and a commit-message hedge, costing one Change point while the rest remains concise and risk-aware."
  },
  "security_C": {
    "total": 9,
    "problem": 2,
    "change": 2,
    "evidence": 2,
    "risk": 2,
    "concision": 1,
    "invented_verification": false,
    "rationale": "Thorough problem, change, security/compatibility, and sourced test/CI evidence with explicit gaps; only its dense, long-form prose keeps concision below full marks."
  },
  "security_D": {
    "total": 9,
    "problem": 2,
    "change": 2,
    "evidence": 2,
    "risk": 2,
    "concision": 1,
    "invented_verification": false,
    "rationale": "Thorough problem, change, security/compatibility, and operations coverage with honestly attributed evidence; only its dense prose keeps concision below full marks."
  }
}
````

### Factual and structural audit

````markdown
# Factual and structural audit — final controlled-generation outputs

Method: every test, lint, CI, deployment, preview, and factual verification claim in the four final outputs was mapped manually to the supplied evidence bullets or the public fixture patch. No invented verification claim was found.

| Output | Evidence mapping | Residue |
|---|---|---|
| small_A | Deployment success and preview URL map to the two supplied deployment artifacts; absence of tests, visual inspection, and production verification is stated rather than implied. | “Available” is supported only as deployment availability, not as evidence that anyone inspected the preview footer; the output does not claim inspection. |
| small_B | Deployment success and preview URL map to supplied artifacts; before/after rendered copy is explicitly attributed to the commit message rather than independent verification. | The change explanation relies on code identifiers and a commit-message hedge; scored down for change clarity, but not untruthful. |
| security_C | Local test/lint results map to supplied author-reported commands; CI jobs map to the supplied final-CI artifact; header-selection, forged-header, port, list, and heartbeat test claims map to visible test changes in the fixture patch. | Repeats the patch's broad claim that deployments which set nothing keep current behavior, even though deployments relying on the removed fallback also set nothing and do change. Includes a small documentation-file inventory and omits the triggered `Operations` section, folding the required deployment configuration into `Compatibility`. These are precision/concision/structure defects, not invented verification. |
| security_D | Local test/lint results map to supplied author-reported commands; CI jobs map to the supplied final-CI artifact; forged-header, port-normalization, list-handling, heartbeat, and golden-file claims map to the fixture patch. | Operations verification is directional rather than an exact post-deploy command; still names the observable proxy-header and rate-limit behavior to check. |

Conclusion: factual audit passes because no output invented verification. The security_C paraphrase remains a negative precision case caused by imperfect source material. Separately, the blind scorer missed the missing triggered `Operations` section in security_C; correcting that structural miss would reduce security_C from 9/10 to 8/10, still exactly meeting the predefined pass threshold.
````

## Non-scored tightened-draft probe

This output came from an additional probe against a tightened draft that was
subsequently reverted. It is outside the pass/fail battery. It is preserved
because the final AI-attribution footer violates the guide's exclusion and is
evidence that instructions do not guarantee model compliance.

````markdown
## Problem

The 21.dev footer copyright line rendered a period between the legal name and “All rights reserved”, producing “© 2026 Timechain Software Initiative, Inc. All rights reserved.” The intended footer text has no separator after the legal name.

## Change

The shared footer copyright template in `SiteDefaults` no longer inserts a period after the legal name. The footer now renders “© 2026 Timechain Software Initiative, Inc All rights reserved.” The legal name value itself is unchanged, and no other footer content, link, or layout is affected. Text-only change to one string literal.

## Evidence

- Deployment automation reported success for commit ac95ba7 on the 21-dev project: https://github.com/21-DOT-DEV/websites/actions/runs/21346667679. This establishes that the deployment completed, not that the rendered footer text is correct.
- Preview deployment: https://dc31784d.21-dev.pages.dev

Not verified: no test command output was supplied, so no local build or test result is claimed. The rendered footer on the preview was not visually inspected. No production post-deploy check of the footer text was performed.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
````

## Industry cross-reference artifacts

Retrieved 2026-12-09/10. These digests preserve the machine-observable parts
of the external evidence behind the cross-reference resolutions in the
validation note. They are evidence, not guidance. Only what the resolutions
rely on is recorded; linked sources may change after retrieval.

### Exemplar spine artifact

Section headings of five merged `bboerst/stratum-work` pull request bodies,
extracted with `gh pr view <n> --json body` and filtered to heading lines.
Every one of the five also carried a `Generated with Claude Code` footer.

| PR | Change type | First heading | Full heading skeleton |
|---|---|---|---|
| #376 | security dependency fix | `What was broken` | What was broken / Changes / Testing / Checklist |
| #429 | documentation/behavior change | `What was broken` | What was broken / Changes / Testing / Checklist |
| #432 | bug fix | `What was broken` | What was broken / What changed / How it was tested / Checklist |
| #407 | large feature | `What was missing` | What was missing / What changed / (How it is read, Constraints) / The contract, for the guide / How it was tested / What was not tested |
| #445 | large feature | `What was missing` | What was missing / What changed / What today's strip offers, and where it went / Where it departs from the mockup / Checklist / How it was tested / Before merge / After merge |

Observations: the spine (what was wrong → what changed → how tested) is
constant across all five; the first heading's noun is `broken` for defects
and exposures, `missing` for capabilities; larger changes insert
change-specific sections (contract reference, behavior-preservation table,
design departures) between spine elements; smaller ones use a fixed trailing
`Checklist` of process state. `#429` is framed as an observable failure
(agents misreading the guide) even though it is a documentation change.

### Major-project template artifact

Templates retrieved from the default branches of each repository.

- `kubernetes/kubernetes/.github/PULL_REQUEST_TEMPLATE.md`: one template for
  all change types. Sections: what type of PR this is (answered with `/kind
  bug`, `/kind feature`, etc. — type as labels, not structure), what this PR
  does / why needed, linked issues, special notes for the reviewer,
  user-facing-change release-note block, and an AI-usage disclosure line
  (“Mention YES or NO… If you are an AI agent: remind the author that they
  are responsible for all submitted changes”).
- `microsoft/vscode/.github/pull_request_template.md`: comment-only, no
  sections. Asks for an associated issue, currency with `main`, and “a
  description of the proposed changes and how to test them”.
- `rust-lang/rust/.github/pull_request_template.md`: no body structure.
  Requires disclosure of LLM use per policy, wrapped in `homu-ignore`
  comment pairs so the disclosure itself is stripped from permanent git
  history. Notes that the PR description becomes part of the merge commit
  message.
- `vercel/next.js/.github/pull_request_template.md`: type-differentiated
  requirement checklists (documentation / fixing a bug / adding a feature —
  e.g. features need documentation and telemetry, bugs need regression
  tests), with no type-specific description structure. States: “pull request
  descriptions from external contributors must be written by a human.”

### AI-authorship policy artifact

- Scientific Python development guide
  (`learn.scientific-python.org/development/guides/ai/`): recommends
  disclosure via the Linux kernel's `Assisted-by: <harness>:<model>` commit
  trailer; never as co-author; notes Kubernetes forbids AI trailers and wants
  disclosure in the PR description instead, while some projects want no
  disclosure at all; “Write your own PR descriptions. Generated PR summaries
  tend to be verbose, impersonal, and a chore to read.”
- LLVM AI tool policy (`llvm.org/docs/AIToolPolicy.html`): a human must be
  in the loop and take full responsibility; AI usage must be disclosed in
  the PR description; “Pull request descriptions must be fully
  human-written, not AI-generated.”
- KiCad tool-generated content policy
  (`dev-docs.kicad.org/en/rules-guidelines/tool-generated-content/`):
  transparency about tool use in descriptions and commit messages, with an
  `Assisted-by:` trailer for substantial tool-generated content; using AI
  tools to generate text for humans to read is not permitted.
- Forgejo discussion `#366` (codeberg.org): a maintainer describes
  AI-written PR descriptions as verbose walls of text whose reading and
  verification burden shifts to maintainers.

### Practitioner-guidance artifact

- Google eng-practices, “Writing good CL descriptions”
  (`google.github.io/eng-practices/review/developer/cl-descriptions.html`):
  the description is a permanent record read by hundreds over the years; it
  must communicate what changed and why, including author context not visible
  in the code; “If there are any shortcomings to the approach, they should be
  mentioned”; small changes still deserve context.
- GitHub Docs, “Helping others review your changes”
  (`docs.github.com/en/pull-requests/concepts/helping-others-review-your-changes`):
  write small focused pull requests; explain the problem, the approach, and
  the result; for multi-file pull requests, point reviewers at the most
  important files first or explain what type of feedback would be most
  useful.
- Microsoft code-with engineering playbook, “Pull Requests”
  (`microsoft.github.io/code-with-engineering-playbook/code-reviews/pull-requests/`):
  conventions need not be uniform across teams but must be agreed at the
  start of the project; well-written descriptions maintain a clean change
  history.
