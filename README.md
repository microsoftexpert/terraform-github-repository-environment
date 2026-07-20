# 🐙 GitHub **Repository Environment** Terraform Module

> **Provisions a GitHub Actions deployment environment with its protection rules, custom deployment branch/tag policies, and environment-scoped secrets & variables — behind one secure-by-default boundary.** Required reviewers, wait timers, separation-of-duties enforcement, and pre-encrypted secrets all wired from sibling modules. Built for integrations/github **v6.x**.

![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12-7B42BC) ![GitHub provider](https://img.shields.io/badge/GitHub%20provider-6.x-24292F) ![module](https://img.shields.io/badge/module-v1.0.0-1F6FEB) ![type](https://img.shields.io/badge/type-composite-8957E5) ![resources](https://img.shields.io/badge/resources-4-2E7D32)

---

## 🧩 Overview

This composite module owns everything that defines a single **deployment environment** on a repository:

- 🌐 **The environment itself** — `wait_timer`, required reviewers (teams + users), and the deployment branch-policy toggle.
- 🛡️ **Protection rules** — separation of duties (`prevent_self_review`) and the admin-bypass switch, both **hardened by default**.
- 🌿 **Custom deployment policies** — a `for_each` map of branch **or** tag patterns that gate which refs may deploy.
- 🔐 **Environment secrets** — a `for_each` map of Actions secrets, marked `sensitive`, with a **pre-encrypted** path so plaintext never enters state.
- 🔣 **Environment variables** — a `for_each` map of non-secret Actions variables.

> 💡 **Why it matters:** A deployment environment is the last gate before code reaches production. Bundling reviewers, branch policies, and secrets into one module means the gate is configured **consistently and securely every time** — no half-protected environment with secrets but no reviewers.

---

## ❤️ Support this project

If these Terraform modules have been helpful to you or your organization, I'd appreciate your support in any of the following ways:

- ⭐ **Star this repository** to help others discover this Terraform module.
- 🤝 **Connect with me on LinkedIn:** [linkedin.com/in/microsoftexpert](https://www.linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

Whether it's a star, a professional connection, or a coffee, every gesture helps keep these modules actively maintained and continually improving. Thank you for being part of the community!

---

## 🗺️ Where this fits in the family

```mermaid
flowchart LR
 repo["terraform-github-repository<br/>(keystone — emits id = repo name)"]
 team["terraform-github-team<br/>(emits team id)"]
 env["terraform-github-repository-environment<br/>(THIS module)"]
 ruleset["terraform-github-repository-ruleset"]
 actionsrepo["terraform-github-actions-repository"]

 repo -->|repository = id| env
 team -->|reviewers.teams = id| env
 repo -->|repository = id| ruleset
 repo -->|repository = id| actionsrepo

 style env fill:#8957E5,color:#fff
 style repo fill:#24292F,color:#fff
```

This module **consumes** the repository name from `terraform-github-repository` and numeric team ids from `terraform-github-team`, and **emits** the environment name/id plus secret & variable name maps for audit and downstream workflow config. See the [Cross-Module Contract](#-cross-module-contract).

---

## 🧬 What this module builds

```mermaid
flowchart TD
 this["github_repository_environment.this<br/>(reviewers · wait_timer · branch policy toggle)"]
 pol["github_repository_environment_deployment_policy.policies<br/>deployment-branch-policy collection (for_each — branch/tag)<br/>modern · supersedes deprecated github_repository_deployment_branch_policy"]
 sec["github_actions_environment_secret.secrets<br/>(for_each — sensitive)"]
 var["github_actions_environment_variable.variables<br/>(for_each)"]

 this --> pol
 this --> sec
 this --> var

 style this fill:#8957E5,color:#fff
 style pol fill:#2E7D32,color:#fff
```

**Resource inventory:**

- **`github_repository_environment.this`** — the primary resource: the deployment environment, its reviewers, wait timer, admin-bypass / self-review toggles, and the deployment-branch-policy mode switch.
- **`github_repository_environment_deployment_policy.policies`** — the module's **deployment-branch-policy collection**: a `for_each` map of custom branch **or** tag patterns, only meaningful when `deployment_branch_policy.custom_branch_policies = true`. This is the provider's **modern, recommended** resource and **supersedes** the deprecated standalone `github_repository_deployment_branch_policy` (branch-only) — see [Architecture Notes](#-architecture-notes). Its policy ids are emitted via `deployment_branch_policy_ids`.
- **`github_actions_environment_secret.secrets`** — `for_each` map of environment-scoped Actions secrets (sensitive).
- **`github_actions_environment_variable.variables`** — `for_each` map of environment-scoped Actions variables.

---

## ✅ Provider / Versions

| Requirement | Version |
|---|---|
| Terraform | `>= 1.12.0` |
| `integrations/github` | `~> 6.0` (current 6.12.1) |

> ⚠️ Use **`integrations/github`**, never the deprecated `hashicorp/github`. Migrate old state with `terraform state replace-provider registry.terraform.io/hashicorp/github registry.terraform.io/integrations/github`.

> ℹ️ **v6 schema note:** the environment secret resource exposes both `plaintext_value` and `encrypted_value` provider attributes. This module surfaces them as `value` / `value_encrypted` (+ `key_id`) and **requires exactly one per secret** — prefer `value_encrypted` so plaintext is never written to state.

---

## 📁 Module Structure

```
terraform-github-repository-environment/
├── providers.tf # terraform block + integrations/github ~> 6.0
├── variables.tf # environment, repository, protection rules, child collections
├── main.tf # github_repository_environment.this + 3 for_each child collections
├── outputs.tf # id, environment, repository, *_ids / *_names maps
├── SCOPE.md # design contract: in/out-of-scope, consumes/emits, token scopes
└── README.md # this file
```

---

## ⚙️ Quick Start

```hcl
module "repository" {
  source     = "git::https://github.com/microsoftexpert/terraform-github-repository?ref=v1.0.0"
  name       = "payments-api"
  visibility = "private"
}

module "production_environment" {
  source      = "git::https://github.com/microsoftexpert/terraform-github-repository-environment?ref=v1.0.0"
  repository  = module.repository.id # id == repo name
  environment = "production"
}
```

---

## 🔌 Cross-Module Contract

### Consumes

| Input | Type | Source |
|---|---|---|
| `repository` | `string` (repo name) | `terraform-github-repository` (`id` output) |
| `reviewers.teams[]` | `list(number)` | `terraform-github-team` (`id` output — numeric team id) |
| `reviewers.users[]` | `list(number)` | user ids (caller-supplied) |

### Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Environment id (`repository:environment`) | Audit / reporting |
| `environment` | Environment name (echoed) | Composition convenience, workflow `environment:` keys |
| `repository` | Owning repository name (passthrough) | Composition convenience |
| `repository_id` | Numeric id of the owning repository | Audit / cross-reference |
| `deployment_policy_ids` | Map of policy handle → policy id | Audit |
| `secret_ids` | Map of secret name → secret id | Audit |
| `secret_names` | Set of managed secret names | Audit / drift detection |
| `variable_ids` | Map of variable name → variable id | Audit |
| `variable_names` | Map of variable name → value | Downstream workflow config |

> Sourced from this repo's [`SCOPE.md`](./SCOPE.md).

---

## 📚 Example Library

<details>
<summary><b>1️⃣ Minimal — bare environment</b></summary>

```hcl
module "staging" {
  source      = "git::https://github.com/microsoftexpert/terraform-github-repository-environment?ref=v1.0.0"
  repository  = "payments-api"
  environment = "staging"
}
```

The secure defaults still apply: `prevent_self_review = true`, `can_admins_bypass = false`.
</details>

<details>
<summary><b>2️⃣ Repository wired from <code>terraform-github-repository</code></b></summary>

```hcl
module "repository" {
  source     = "git::https://github.com/microsoftexpert/terraform-github-repository?ref=v1.0.0"
  name       = "payments-api"
  visibility = "private"
}

module "production" {
  source      = "git::https://github.com/microsoftexpert/terraform-github-repository-environment?ref=v1.0.0"
  repository  = module.repository.id
  environment = "production"
}
```

> 💡 `terraform-github-repository.id` **is** the repository name — exactly what this module's `repository` input expects.
</details>

<details>
<summary><b>3️⃣ Wait timer</b></summary>

```hcl
module "production" {
  source      = "git::.../terraform-github-repository-environment?ref=v1.0.0"
  repository  = module.repository.id
  environment = "production"
  wait_timer  = 30 # delay every deploy by 30 minutes (0–43200)
}
```
</details>

<details>
<summary><b>4️⃣ Required reviewers (teams + users)</b></summary>

```hcl
module "production" {
  source      = "git::.../terraform-github-repository-environment?ref=v1.0.0"
  repository  = module.repository.id
  environment = "production"

  reviewers = {
    teams = [module.platform_team.id] # numeric team id — NOT the slug
    users = [12345678]                # numeric user id — NOT the username
  }
}
```

> ⚠️ Reviewer ids are **numeric** team ids and user ids, max 6 of each. Wire team ids from `terraform-github-team.id`.
</details>

<details>
<summary><b>5️⃣ Protected-branches deployment policy (secure default)</b></summary>

```hcl
module "production" {
  source      = "git::.../terraform-github-repository-environment?ref=v1.0.0"
  repository  = module.repository.id
  environment = "production"

  deployment_branch_policy = {
    protected_branches     = true # only protected branches may deploy
    custom_branch_policies = false
  }
}
```

> 🔒 `protected_branches` and `custom_branch_policies` are **mutually exclusive** — exactly one must be `true`.
</details>

<details>
<summary><b>6️⃣ Custom branch/tag deployment policies</b></summary>

```hcl
module "production" {
  source      = "git::.../terraform-github-repository-environment?ref=v1.0.0"
  repository  = module.repository.id
  environment = "production"

  deployment_branch_policy = {
    protected_branches     = false
    custom_branch_policies = true # required to enable the policies map below
  }

  deployment_policies = {
    releases = { branch_pattern = "release/*" }
    tags     = { tag_pattern = "v*" }
  }
}
```

> ⚠️ Each `deployment_policies` entry must set **exactly one** of `branch_pattern` or `tag_pattern`, and the map only takes effect when `custom_branch_policies = true`.
</details>

<details>
<summary><b>7️⃣ Environment variables</b></summary>

```hcl
module "production" {
  source      = "git::.../terraform-github-repository-environment?ref=v1.0.0"
  repository  = module.repository.id
  environment = "production"

  variables = {
    AWS_REGION  = { value = "us-east-1" }
    LOG_LEVEL   = { value = "info" }
    DEPLOY_TIER = { value = "prod" }
  }
}
```
</details>

<details>
<summary><b>8️⃣ Environment secrets — plaintext path (provider-encrypted)</b></summary>

```hcl
module "production" {
  source      = "git::.../terraform-github-repository-environment?ref=v1.0.0"
  repository  = module.repository.id
  environment = "production"

  secrets = {
    API_TOKEN = { value = var.api_token } # provider encrypts; value still passes through state
  }
}
```

> ⚠️ With the plaintext `value` path the secret **enters Terraform state**. Prefer the pre-encrypted path (next example) for regulated data.
</details>

<details>
<summary><b>9️⃣ Environment secrets — pre-encrypted path (preferred 🔒)</b></summary>

```hcl
data "github_actions_public_key" "repo" {
  repository = module.repository.id
}

module "production" {
  source      = "git::.../terraform-github-repository-environment?ref=v1.0.0"
  repository  = module.repository.id
  environment = "production"

  secrets = {
    API_TOKEN = {
      value_encrypted = var.api_token_encrypted # sealed-box ciphertext
      key_id          = data.github_actions_public_key.repo.key_id
    }
  }
}
```

> 🔒 With `value_encrypted` + `key_id`, **plaintext never enters state**. `key_id` is required whenever `value_encrypted` is set.
</details>

<details>
<summary><b>🔟 Secure / hardened variant — the full gate</b></summary>

```hcl
module "production" {
  source      = "git::.../terraform-github-repository-environment?ref=v1.0.0"
  repository  = module.repository.id
  environment = "production"

  wait_timer          = 15
  can_admins_bypass   = false # admins held to the protections too (default)
  prevent_self_review = true  # separation of duties (default)

  reviewers = {
    teams = [module.platform_team.id, module.security_team.id]
  }

  deployment_branch_policy = {
    protected_branches     = true
    custom_branch_policies = false
  }

  secrets = {
    DEPLOY_KEY = {
      value_encrypted = var.deploy_key_encrypted
      key_id          = data.github_actions_public_key.repo.key_id
    }
  }

  variables = {
    DEPLOY_TIER = { value = "prod" }
  }
}
```

> 🔒 This is the recommended production posture: wait timer + multi-team review + separation of duties + protected-branches-only deploy + pre-encrypted secrets.
</details>

<details>
<summary><b>1️⃣1️⃣ <code>for_each</code> at scale — many environments from a map</b></summary>

```hcl
locals {
  environments = {
    dev     = { wait_timer = 0, reviewers = null }
    staging = { wait_timer = 5, reviewers = null }
    prod    = { wait_timer = 30, reviewers = { teams = [module.platform_team.id] } }
  }
}

module "environments" {
  source   = "git::.../terraform-github-repository-environment?ref=v1.0.0"
  for_each = local.environments

  repository  = module.repository.id
  environment = each.key
  wait_timer  = each.value.wait_timer
  reviewers   = each.value.reviewers
}
```

> ⚠️ Bulk `for_each` across many environments × secrets can trip **secondary rate limits** on the GitHub REST API — see [Troubleshooting](#-troubleshooting).
</details>

<details>
<summary><b>1️⃣2️⃣ Reviewers wired from <code>terraform-github-team</code></b></summary>

```hcl
module "platform_team" {
  source = "git::https://github.com/microsoftexpert/terraform-github-team?ref=v1.0.0"
  name   = "platform"
}

module "production" {
  source      = "git::.../terraform-github-repository-environment?ref=v1.0.0"
  repository  = module.repository.id
  environment = "production"

  reviewers = {
    teams = [module.platform_team.id] # numeric team id from the team module
  }
}
```
</details>

<details>
<summary><b>1️⃣3️⃣ Custom policies + secrets + variables combined</b></summary>

```hcl
module "production" {
  source      = "git::.../terraform-github-repository-environment?ref=v1.0.0"
  repository  = module.repository.id
  environment = "production"

  deployment_branch_policy = {
    protected_branches     = false
    custom_branch_policies = true
  }
  deployment_policies = {
    release = { branch_pattern = "release/*" }
    hotfix  = { branch_pattern = "hotfix/*" }
    tags    = { tag_pattern = "v*.*.*" }
  }

  secrets = {
    REGISTRY_TOKEN = {
      value_encrypted = var.registry_token_encrypted
      key_id          = data.github_actions_public_key.repo.key_id
    }
  }
  variables = {
    REGISTRY_URL = { value = "ghcr.io/casey" }
  }
}
```
</details>

<details>
<summary><b>1️⃣4️⃣ Deployment branch/tag policies — reading <code>deployment_branch_policy_ids</code></b></summary>

```hcl
module "production" {
  source      = "git::.../terraform-github-repository-environment?ref=v1.0.0"
  repository  = module.repository.id
  environment = "production"

  # Enable custom policies, then define the branch/tag collection.
  deployment_branch_policy = {
    protected_branches     = false
    custom_branch_policies = true # REQUIRED for the deployment_policies map
  }

  deployment_policies = {
    release = { branch_pattern = "release/*" } # branch policy
    hotfix  = { branch_pattern = "hotfix/*" }  # branch policy
    semver  = { tag_pattern = "v*.*.*" }       # tag policy (modern resource only)
  }
}

# Bare numeric policy ids, keyed by the same handles as deployment_policies
output "branch_policy_ids" {
  value = module.production.deployment_branch_policy_ids
  # => { release = 12345678, hotfix = 12345679, semver = 12345680 }
}
```

> 💡 `deployment_policies` is the module's deployment-branch-policy collection, backed by the **modern** `github_repository_environment_deployment_policy` — the recommended replacement for the deprecated `github_repository_deployment_branch_policy`, and the **only** one of the two that supports **tag** patterns.
> ℹ️ `deployment_branch_policy_ids` emits the bare numeric `policy_id`; `deployment_policy_ids` emits the composite `repository:environment:policy_id` resource id. Both are keyed by the `deployment_policies` handle.
</details>

<details>
<summary><b>1️⃣5️⃣ Migrating from the deprecated <code>github_repository_deployment_branch_policy</code></b></summary>

If you previously managed deployment branch policies with the **deprecated** standalone
resource, move them into this module's `deployment_policies` and drop the old resource — do
**not** keep both (they manage the same API object and will fight on every apply).

```hcl
# BEFORE (deprecated — branch patterns only, no tags):
# resource "github_repository_deployment_branch_policy" "release" {
# repository = "payments-api"
# environment_name = "production"
# name = "release/*"
# }

# AFTER (this module — branch and tag patterns):
module "production" {
  source      = "git::.../terraform-github-repository-environment?ref=v1.0.0"
  repository  = "payments-api"
  environment = "production"

  deployment_branch_policy = {
    protected_branches     = false
    custom_branch_policies = true
  }
  deployment_policies = {
    release = { branch_pattern = "release/*" }
  }
}
```

The underlying GitHub policy is the **same object**, so swap it in state rather than
destroy/recreate (which would 422 as "already exists"):

```bash
# 1) Drop the deprecated resource from state (does NOT delete the GitHub policy)
terraform state rm github_repository_deployment_branch_policy.release

# 2) Import the existing policy into the module's collection, keyed by its handle.
# Import id = repository:environment:policy_id
terraform import 'module.production.github_repository_environment_deployment_policy.policies["release"]' payments-api:production:12345678
```

> ⚠️ If you `apply` without the `state rm` + `import` swap, Terraform sees two resources
> competing for the same environment policy and the apply will conflict.
</details>

<details>
<summary><b>🏗️ End-to-end composition (full suite, outputs → inputs)</b></summary>

```hcl
# 1 · Keystone repository
module "repository" {
  source               = "git::https://github.com/microsoftexpert/terraform-github-repository?ref=v1.0.0"
  name                 = "payments-api"
  visibility           = "private"
  vulnerability_alerts = true
}

# 2 · Reviewing teams
module "platform_team" {
  source = "git::https://github.com/microsoftexpert/terraform-github-team?ref=v1.0.0"
  name   = "platform"
}

module "security_team" {
  source = "git::https://github.com/microsoftexpert/terraform-github-team?ref=v1.0.0"
  name   = "security"
}

# 3 · Repo public key for sealed-box secret encryption
data "github_actions_public_key" "repo" {
  repository = module.repository.id
}

# 4 · The deployment environment, wired entirely from sibling outputs
module "production" {
  source      = "git::https://github.com/microsoftexpert/terraform-github-repository-environment?ref=v1.0.0"
  repository  = module.repository.id # ← repository.id
  environment = "production"

  wait_timer          = 30
  prevent_self_review = true
  can_admins_bypass   = false

  reviewers = {
    teams = [module.platform_team.id, module.security_team.id] # ← team.id
  }

  deployment_branch_policy = {
    protected_branches     = true
    custom_branch_policies = false
  }

  secrets = {
    DEPLOY_KEY = {
      value_encrypted = var.deploy_key_encrypted
      key_id          = data.github_actions_public_key.repo.key_id
    }
  }

  variables = {
    DEPLOY_TIER = { value = "prod" }
    AWS_REGION  = { value = "us-east-1" }
  }
}

output "environment_id" {
  value = module.production.id
}
```

> 🏗️ This is the canonical wiring: `repository.id` → `repository`, `team.id` → `reviewers.teams`, repo public key → secret encryption. Every cross-module edge in the [family DAG](#️-where-this-fits-in-the-family) is exercised.
</details>

---

## 📥 Inputs

**Identifying + parent reference**
- `environment` *(string, required)* — environment name. **ForceNew.**
- `repository` *(string, required)* — owning repository name. **ForceNew.** Wire from `terraform-github-repository.id`.

**Protection rules**
- `wait_timer` *(number, default `null`)* — deploy delay in minutes, `0`–`43200`.
- `can_admins_bypass` *(bool, default `false`)* — secure default; provider default is `true`.
- `prevent_self_review` *(bool, default `true`)* — secure default; provider default is `false`.
- `reviewers` *(object, default `null`)* — `{ teams = list(number), users = list(number) }`, max 6 each.
- `deployment_branch_policy` *(object, default `null`)* — `{ protected_branches, custom_branch_policies }`, mutually exclusive.

**Child collections**
- `deployment_policies` *(map(object), default `{}`)* — the **deployment-branch-policy collection** (branch **or** tag patterns), backed by the modern `github_repository_environment_deployment_policy`; needs `custom_branch_policies = true`. The deprecated `github_repository_deployment_branch_policy` is intentionally **not** used — see [Architecture Notes](#-architecture-notes).
- `secrets` *(map(object), default `{}`, **sensitive**)* — environment secrets.
- `variables` *(map(object), default `{}`)* — environment variables.

<details>
<summary><b>Full <code>object</code> schemas for nested map inputs</b></summary>

```hcl
reviewers = object({
  teams = optional(list(number), []) # team ids who may review (max 6)
  users = optional(list(number), []) # user ids who may review (max 6)
})

deployment_branch_policy = object({
  protected_branches     = optional(bool, true)  # only protected branches deploy
  custom_branch_policies = optional(bool, false) # only refs matching deployment_policies
})

deployment_policies = map(object({
  branch_pattern = optional(string) # e.g. "release/*" (mutually exclusive with tag_pattern)
  tag_pattern    = optional(string) # e.g. "v*" (mutually exclusive with branch_pattern)
}))

secrets = map(object({
  value           = optional(string) # plaintext, provider-encrypted (enters state)
  value_encrypted = optional(string) # pre-encrypted with the repo public key (preferred)
  key_id          = optional(string) # public key id (required when value_encrypted is set)
}))

variables = map(object({
  value = string # the variable value (NOT secret)
}))
```
</details>


---

## 🧾 Outputs

| Output | Description |
|---|---|
| `id` | Environment id, form `repository:environment`. |
| `environment` | Environment name (echoed). |
| `repository` | Owning repository name (passthrough). |
| `repository_id` | Numeric id of the owning repository. |
| `deployment_policy_ids` | Map of policy handle → composite resource id (`repository:environment:policy_id`). |
| `deployment_branch_policy_ids` | Map of policy handle → bare numeric `policy_id` (modern deployment-branch-policy collection). |
| `secret_ids` | Map of secret name → secret id. |
| `secret_names` | Set of managed secret names. |
| `variable_ids` | Map of variable name → variable id. |
| `variable_names` | Map of variable name → value. |

> ℹ️ No secret **values** are emitted. `secret_names` / `secret_ids` expose names and ids only — never the encrypted or plaintext payload.

---

## 🧠 Architecture Notes

- **Deployment branch policy — which resource to use (most important).** The provider exposes **two** resources for an environment's deployment branch policies, and they manage the **same** GitHub API object: the **deprecated** `github_repository_deployment_branch_policy` (args `repository`, `environment_name`, `name` — **branch patterns only**) and `github_repository_environment_deployment_policy` (args `repository`, `environment`, `branch_pattern` **or** `tag_pattern` — **branches *and* tags**). The deprecated resource's own provider doc says *"please use the `github_repository_environment_deployment_policy` resource instead."* **This module uses the modern resource exclusively** — the `deployment_policies` collection — and intentionally **does not** include the deprecated one: managing both would double-manage the same policies and cause perpetual drift / `422` conflicts. **Recommendation:** define all deployment branch/tag policies through this module's `deployment_policies`. If you currently manage policies with the deprecated `github_repository_deployment_branch_policy`, migrate them into `deployment_policies` and remove the deprecated resource (see [Example 15](#-example-library) and [Troubleshooting](#-troubleshooting)).
- **`id` semantics.** `github_repository_environment.id` is the composite string **`repository:environment`** (e.g. `payments-api:production`), not a numeric id or node id — the GitHub environment API has no separate node id surfaced by the provider. `repository_id` gives the numeric repo id when you need a cross-reference.
- **ForceNew fields.** Changing either `environment` (name) or `repository` **recreates** the environment — and with it every secret, variable, and deployment policy scoped to it. Treat both as immutable; rename via a new module instance and a migration, not an in-place edit.
- **Reviewers vs. rulesets.** Environment **required reviewers** gate *deployments* (the Actions deployment-protection layer). Branch **rulesets** (`terraform-github-repository-ruleset`) gate *merges into branches*. They are complementary — an environment protects the deploy step, a ruleset protects the branch. Neither replaces the other.
- **Deployment branch policy is a two-step contract.** The `deployment_branch_policy` toggle on `this` only *enables* a mode; the `github_repository_environment_deployment_policy` children only take effect when `custom_branch_policies = true`. Setting `protected_branches = true` and supplying `deployment_policies` is a misconfiguration the provider will reject at apply.
- **Authoritative vs. additive.** `github_actions_environment_secret` / `_variable` are **per-name** resources — this module is authoritative only for the names it manages. Secrets/variables created out-of-band on the same environment are left untouched (no drift on unmanaged names), but a name you *stop* managing is **deleted** on the next apply.
- **Sensitive secret handling.** `var.secrets` is `sensitive = true`. Terraform forbids `for_each` over a sensitive value, so `main.tf` iterates `local.secret_names = nonsensitive(toset(keys(var.secrets)))` and looks the secret object back up inside the resource body — the keys (names) are non-secret, the values stay sealed. Prefer `value_encrypted` + `key_id` so plaintext never reaches state.
- **Eventual consistency / secondary rate limits.** The GitHub REST API is eventually consistent and enforces undocumented **secondary rate limits** on bursts of writes. Bulk `for_each` over many environments × secrets can intermittently 403/422 mid-apply; a re-run usually converges. See [Troubleshooting](#-troubleshooting).
- **No tags, no timeouts.** GitHub has neither a resource-tagging concept nor a `timeouts` block on these resources — there is intentionally no `tags`/`timeouts` tail.

---

## 🧱 Design Principles

- 🔒 **Hardened by default.** `prevent_self_review = true` (separation of duties) and `can_admins_bypass = false` — the opposite of the provider's own defaults, on purpose.
- 🌿 **Protected branches by default.** When a branch policy is set, the secure default is `protected_branches = true`.
- 🔐 **Plaintext-out-of-state.** The pre-encrypted secret path is the documented, preferred path; secret values never appear in outputs.
- 🪪 **Least privilege.** Reviewers are explicit numeric ids; no wildcard reviewer concept exists.
- 🧩 **One secure gate, fully assembled.** Reviewers, branch policy, secrets, and variables are configured together so an environment is never half-protected.

---

## 🚀 Runbook

```bash
terraform init -backend=false
terraform validate
terraform fmt -check
terraform plan
terraform apply
terraform output
```

> ⚠️ Always pin the module source to a tag — `?ref=v1.0.0` — **never a branch**. A moving branch ref makes applies non-reproducible.

---

## 🧪 Testing

The offline proof gate (no live org needed):

```bash
terraform fmt -check # zero formatting differences
terraform validate # zero errors
tflint # core rules — no dedicated GitHub ruleset exists
```

`plan`/`apply` require a configured `integrations/github` provider (PAT / GitHub App) with the [token scopes below](#-cross-module-contract) and the target `owner`/`GITHUB_OWNER` set.

---

## 💬 Example Output

```text
id = "payments-api:production"
environment = "production"
repository = "payments-api"
repository_id = 845172930
deployment_policy_ids = {
 "release" = "payments-api:production:1234567"
 "tags" = "payments-api:production:1234568"
}
secret_ids = { "DEPLOY_KEY" = "payments-api:production:DEPLOY_KEY" }
secret_names = ["DEPLOY_KEY"]
variable_ids = { "DEPLOY_TIER" = "payments-api:production:DEPLOY_TIER" }
variable_names = {
 "AWS_REGION" = "us-east-1"
 "DEPLOY_TIER" = "prod"
}
```

---

## 🔍 Troubleshooting

| Symptom | Cause | Resolution |
|---|---|---|
| `403 Resource not accessible by integration` | Token missing `repo` + `workflow` (classic) or Environments/Secrets write (fine-grained) | Grant the scopes in the Cross-Module Contract; GitHub App needs **Environments: write**. |
| `422... protected_branches and custom_branch_policies are mutually exclusive` | Both set true, or `deployment_policies` supplied with `protected_branches = true` | Set exactly one mode; only supply `deployment_policies` when `custom_branch_policies = true`. |
| `key_id is required when value_encrypted is set` | Pre-encrypted secret without its key id | Pass `key_id` from `data.github_actions_public_key.<repo>.key_id`. |
| Intermittent `403 secondary rate limit` on bulk apply | Too many writes too fast across many environments × secrets | Re-run `apply` (idempotent); reduce `-parallelism`; stagger large fleets. |
| Environment recreated unexpectedly on plan | `environment` or `repository` changed — both **ForceNew** | Confirm the name/repo are stable; rename via migration, not in-place edit. |
| Protection rules silently absent | Free plan on a **private** repo | Protection rules need Pro/Team/Enterprise on private repos, or any public repo — see Prerequisites. |
| Reviewer not recognized | Slug/username passed instead of numeric id | Reviewers take **numeric** team/user ids; wire team ids from `terraform-github-team.id`. |
| Perpetual diff / `422` on deployment branch policies | The deprecated `github_repository_deployment_branch_policy` and this module's `deployment_policies` both manage the same environment policy | Use only one. Migrate to `deployment_policies`, then `terraform state rm` + `import` the deprecated resource (see Example 15). |
| `404` creating a deployment policy | `deployment_branch_policy.custom_branch_policies` is not `true` on the environment | Set `custom_branch_policies = true` before supplying `deployment_policies`; the two are coupled. |

---

## 🔗 Related Docs

- `terraform-github-repository` — keystone module emitting `repository = id`
- `terraform-github-team` — emits the numeric `id` used for `reviewers.teams`
- `integrations/github` provider reference — repository environment, environment secret, environment variable, the **`github_repository_environment_deployment_policy`** resource (modern) vs the **deprecated** `github_repository_deployment_branch_policy`, plus the read-only `github_repository_environment_deployment_policies` data source
- GitHub Actions documentation — deployment environments and protection rules
