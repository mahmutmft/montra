# Engineering-template review

Reviewed baseline: [master at 6160073](https://github.com/mahmutmft/montra/tree/6160073a46c9e0cdba79c9f5f10d10f4e514a8e8), 2026-12-01. Only documentation/research is authorized. The findings below describe that baseline. This documentation PR adds planning documents and updates README/PROJECT_CONTEXT; settings and other template configuration changes remain proposals.

## Existing structure and conventions

The tree contains README, AGENTS, CONTRIBUTING, SECURITY, LICENSE-NOTE, `.gitignore`, `docs/PROJECT_CONTEXT.md`, `docs/SETUP_CHECKLIST.md`, CODEOWNERS, three issue forms, a PR template, Dependabot and four workflows. No application source, package/dependency manifest, database schema, migrations, application tests or deploy workflow exists.

[AGENTS.md](https://github.com/mahmutmft/montra/blob/master/AGENTS.md) requires examining context/code/CI/issues before proposing work, issue-first planning, smallest maintainable changes, documented dependency rationale, no secrets, actual validation results, issue-linked branches and PRs, and security/correctness review. It prohibits bypassing rules or treating the agent's own review as sufficient merge approval.

[CONTRIBUTING.md](https://github.com/mahmutmft/montra/blob/master/CONTRIBUTING.md) describes issue → branch → focused commits → templated PR → tests/review → merge. Branch examples are `feat/<issue>-<slug>` and `fix/<issue>-<slug>`; commit examples use `feat:`/`fix:`. It incorrectly names `main` as the starting branch; the repository uses `master`.

Issue forms cover bugs, features and engineering tasks. The proposed backlog preserves them and adds context/scope/exclusions/guidance/dependencies/test plan/acceptance criteria as required by AGENTS. No assignee is invented. Phase and `DRAFT-xx` references are not GitHub numbers.

## Verified configuration and proposed changes

| File / setting | Evidence | Proposed change after approval |
| --- | --- | --- |
| README | Generic engineering-template introduction | Montra product/developer introduction; link requirements, setup, decisions and contribution flow |
| PROJECT_CONTEXT | Product, stack, directories, setup, validation, security and constraints are TODO | Review and adopt the candidate in this bundle; preserve unselected/unavailable status rather than invent commands |
| SETUP_CHECKLIST | All boxes unchecked | Reconcile actual settings before marking anything done |
| Default branch | `master`; rechecked at same SHA | Retain `master` unless owner requests a deliberate rename; correct contribution guide |
| Branch policy | Branch reports `protected: false`; repository rulesets returned empty | Configure PR/required-check rules on `master`, with an achievable reviewer policy |
| Labels | Default GitHub labels only | Create the documented taxonomy; do not silently rename/delete existing labels |
| CODEOWNERS | `* @mahmutmft` | Already names the repository owner; confirm expected ownership rather than blindly replace it |
| SECURITY | Advises private reporting but has no contact | Add a working private reporting route; keep financial data out of public issues |
| Licensing | LICENSE-NOTE only | Owner chooses licensing; do not infer open-source permission from public visibility |
| Dependabot | Weekly GitHub Actions updates only | Add the selected application ecosystem when a real manifest exists |
| `.gitignore` | General secrets/editor ignores only | Add actual build/cache/dependency outputs when scaffolding is approved; keep `.env.example` free of secrets |
| GitHub Project / collaborators / review integration | Not verified | Inspect before configuration; configure least privilege and the documented board columns |

Required taxonomy: `type:feature`, `type:bug`, `type:chore`, `priority:high`, `priority:medium`, `priority:low`, `area:frontend`, `area:backend`, `area:docs`, `status:blocked`. Do not add undocumented labels without approval. Existing default labels need not be removed.

## CI/CD assessment

At this commit, GitHub reported successful Repository Check, hygiene, Secret Scanning, Static Code Analysis and Dependabot checks. This is observed hosted history, not a locally rerun suite.

| Workflow | Actual current coverage | Gap / next configuration |
| --- | --- | --- |
| `ci.yml` | README and AGENTS existence | Add real install/build/lint/type-check/tests after stack approval; do not report absent commands as passing |
| `repository-hygiene.yml` | Nonempty process files; narrow sensitive-filename detection | Preserve as hygiene, complement with real secret scanning; no security certification claim |
| `security.yml` | Gitleaks via `latest` container, redacted output | Pin reviewed scanner image/digest, retain full-history requirements and avoid secret output |
| `semgrep.yml` | Security/secrets rules with failure exit behavior, `latest` container | Pin reviewed version/digest; review rule relevance after code exists |
| Deployment | None | Separate staging/production, reviewed migrations and rollback; no production credentials in untrusted PR runs |

Workflow contents use `actions/checkout@v7`; evaluate/pin action references through the repository's update policy rather than changing to an assumed older version. Permissions are currently read-only contents. Keep permissions narrow and avoid exposing production secrets to PR code. Decide which checks are truly required only once they exist and have run successfully; demonstrate a failing required check blocks a test PR.

Do not require an absent application check or count scanner success as ledger/auth assurance. Financial tests later must cover double posting, concurrency, rounding, currency transfer legs, owner/grant checks, restricted balances, migration and restoration.

## Proposed adoption sequence

1. Owner approves the documentation content and selected draft issues.
2. Publish the approved documentation/setup issue, with labels only after the taxonomy exists.
3. Branch using its real number under the existing issue-linked convention; add reviewed docs and focused template text changes through a PR.
4. Separately approve/configure labels, board, branch policy, security contact and licensing. Leave unverified checklist items open.
5. After implementation authorization and stack selection, introduce actual commands, manifests, version pins, lockfiles, validation and deployment in focused PRs.

The owner subsequently authorized publication of these documents as a documentation PR while issue creation remains pending review. No issue number is fabricated. Apply the issue-first convention to future approved implementation work.
