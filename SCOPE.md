# SCOPE — terraform-github-repository-environment

> Deployment environment composite — protection rules, deployment policies, and environment secrets/variables.

## In-scope resources

| Resource | Role |
|---|---|
| `github_repository_environment.this` | The deployment environment (reviewers, wait_timer, deployment branch policy toggle) |
| `github_repository_environment_deployment_policy.policies` | for_each branch/tag deployment branch policies — the module's **deployment-branch-policy collection** (modern resource; supersedes the deprecated `github_repository_deployment_branch_policy`) |
| `github_actions_environment_secret.secrets` | for_each map of environment secrets (sensitive) |
| `github_actions_environment_variable.variables` | for_each map of environment variables |

## Out-of-scope resources (consumed by reference, never created here)

- github_repository (consumed by name from terraform-github-repository)
- github_actions_secret / github_actions_variable (repo scope — owned by terraform-github-actions-repository)
- github_repository_deployment_branch_policy — **deprecated** standalone resource; intentionally NOT managed. It targets the same API object as `github_repository_environment_deployment_policy.policies` above (which supersedes it), so managing both would double-manage the same policy. Migrate any usage into this module's `deployment_policies`.

## Consumes

| Input | Type | Source module |
|---|---|---|
| `repository` | string (repo name) | terraform-github-repository (`id` output) |
| `reviewers[].teams` | list(number) | terraform-github-team (`id`) |
| `reviewers[].users` | list(number) | user ids (caller-supplied) |

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Environment id (`repository:environment`) | Audit / reporting |
| `environment` | Environment name (echoed) | Composition convenience, workflow `environment:` keys |
| `repository` | Owning repository name (passthrough) | Composition convenience |
| `repository_id` | Numeric id of the owning repository | Audit / cross-reference |
| `deployment_policy_ids` | Map of policy handle -> composite resource id (`repository:environment:policy_id`) | Audit |
| `deployment_branch_policy_ids` | Map of policy handle -> bare numeric `policy_id` (modern deployment-branch-policy collection) | Audit |
| `secret_ids` | Map of secret name -> secret id | Audit |
| `secret_names` | Set of environment secret names | Audit / drift detection |
| `variable_ids` | Map of variable name -> variable id | Audit |
| `variable_names` | Map of variable name -> value | Downstream workflow config |

## Required token scopes / GitHub App permissions

**Classic PAT scopes**
- `repo` + `workflow` — repository administration and workflow/environment management

**Fine-grained PAT / GitHub App permissions**
- Environments: read/write
- Secrets: read/write
- Variables: read/write
- Administration: read/write
- Metadata: read

> ⚠️ Auth and the target org (`owner` / `GITHUB_OWNER`) are **provider** concerns — never module variables.

## GitHub Prerequisites

- Plan: environment **protection rules** (required reviewers, wait timer, branch policies) require a **private** repo on **GitHub Pro/Team/Enterprise**, or any **public** repo. On Free, private-repo environments exist but without protection rules.
- Actions must be enabled for the repo.
- `deployment_branch_policy` must declare `protected_branches`/`custom_branch_policies` consistently with the `_deployment_policy` children.

## Provider gotchas

- `id` is the composite string **`repository:environment`** (e.g. `payments-api:production`) — not a numeric or node id. `repository_id` gives the numeric repo id.
- Changing `environment` (the name) or `repository` is **ForceNew** — recreates the environment and every secret/variable/policy scoped to it.
- `custom_branch_policies` and `protected_branches` are mutually exclusive within `deployment_branch_policy`; the `deployment_policies` children only take effect when `custom_branch_policies = true`.
- **Two resources, one API object.** `github_repository_environment_deployment_policy` (used here — args `repository`/`environment`/`branch_pattern`|`tag_pattern`, branches **and** tags) and the **deprecated** `github_repository_deployment_branch_policy` (args `repository`/`environment_name`/`name`, branch-only) both manage an environment's deployment branch policies via the same REST endpoint. The deprecated resource's doc says to use the former instead; this module does so exclusively, and never both on the same environment. The modern resource's import id is `repository:environment:policy_id` (e.g. `myrepo:myenv:123456`) and it exports `policy_id` + `repository_id` (its bare `policy_id` is emitted as `deployment_branch_policy_ids`).
- Environment secrets surface as `value` (plaintext, provider-encrypted, enters state) / `value_encrypted` (+ required `key_id`); the module requires **exactly one** per secret and prefers the pre-encrypted path. `var.secrets` is `sensitive`, so `main.tf` iterates `nonsensitive(keys(...))` to satisfy Terraform's for_each-over-sensitive restriction.
- `github_actions_environment_secret` / `_variable` are **authoritative per-name** — a name dropped from the map is deleted on next apply; unmanaged names are untouched.
- Reviewer `teams`/`users` take **numeric ids**, not slugs/usernames (max 6 each).
- GitHub REST API is eventually consistent and enforces **secondary rate limits** — bulk `for_each` over many environments × secrets can intermittently 403/422; re-run usually converges.
- No tags, no timeouts.

## Design decisions

- `this` is `github_repository_environment`; deployment policies, secrets, and variables are role-named for_each collections scoped to the environment.
