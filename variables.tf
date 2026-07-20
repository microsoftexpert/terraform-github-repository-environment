###############################################################################
# Identifying name + parent reference
###############################################################################

variable "environment" {
 description = <<-EOT
 Name of the deployment environment (e.g. "production", "staging").
 # FORCENEW — changing the name recreates the environment and every secret,
 # variable, and deployment policy scoped to it.
 EOT
 type = string

 validation {
 condition = length(trimspace(var.environment)) > 0
 error_message = "environment must be a non-empty string."
 }
}

variable "repository" {
 description = <<-EOT
 Name of the repository that owns this environment. Wire from
 modaz_github_repository (`id` output, which is the repo name).
 # FORCENEW — changing the repository recreates the environment.
 EOT
 type = string

 validation {
 condition = length(trimspace(var.repository)) > 0
 error_message = "repository must be a non-empty string (the repository name)."
 }
}

###############################################################################
# Optional environment configuration (protection rules)
###############################################################################

variable "wait_timer" {
 description = <<-EOT
 Amount of time (in minutes) to delay a job after it is initially triggered.
 Range 0-43200 (30 days). Null leaves no wait timer configured.
 EOT
 type = number
 default = null

 validation {
 condition = var.wait_timer == null || (var.wait_timer >= 0 && var.wait_timer <= 43200)
 error_message = "wait_timer must be between 0 and 43200 minutes (30 days)."
 }
}

variable "can_admins_bypass" {
 description = <<-EOT
 Whether repository admins may bypass the environment protection rules.
 Secure default is `false` (admins are also held to the protections); the
 provider's own default is `true`. Set true only with a documented reason.
 EOT
 type = bool
 default = false
}

variable "prevent_self_review" {
 description = <<-EOT
 Whether the user who created (triggered) a deployment job is prevented from
 approving it. Secure default is `true` (separation of duties); the provider's
 own default is `false`.
 EOT
 type = bool
 default = true
}

variable "reviewers" {
 description = <<-EOT
 Optional required reviewers for deployments to this environment. Null means
 no required reviewers. Reviewer ids are NUMERIC (team ids and user ids), not
 slugs/usernames; up to 6 of each. Wire team ids from modaz_github_team (`id`).
 {
 teams = optional(list(number), []) # team ids who may review (max 6)
 users = optional(list(number), []) # user ids who may review (max 6)
 }
 EOT
 type = object({
 teams = optional(list(number), [])
 users = optional(list(number), [])
 })
 default = null

 validation {
 condition = var.reviewers == null || (length(var.reviewers.teams) <= 6 && length(var.reviewers.users) <= 6)
 error_message = "reviewers.teams and reviewers.users may each contain at most 6 ids."
 }
}

variable "deployment_branch_policy" {
 description = <<-EOT
 Optional deployment branch policy toggle. Null means any branch may deploy.
 `protected_branches` and `custom_branch_policies` are MUTUALLY EXCLUSIVE —
 exactly one must be true. Set custom_branch_policies = true to use the
 `deployment_policies` collection below (named branch/tag patterns).
 {
 protected_branches = optional(bool, true) # only protected branches deploy (secure default)
 custom_branch_policies = optional(bool, false) # only branches/tags matching deployment_policies
 }
 EOT
 type = object({
 protected_branches = optional(bool, true)
 custom_branch_policies = optional(bool, false)
 })
 default = null

 validation {
 condition = var.deployment_branch_policy == null || (var.deployment_branch_policy.protected_branches != var.deployment_branch_policy.custom_branch_policies)
 error_message = "deployment_branch_policy requires exactly one of protected_branches or custom_branch_policies to be true (they are mutually exclusive)."
 }
}

###############################################################################
# Child collections (for_each map(object), keyed by stable strings)
###############################################################################

variable "deployment_policies" {
 description = <<-EOT
 Custom deployment branch/tag policies — THIS is the module's deployment-branch-policy
 collection, keyed by a stable handle. Backed by the modern
 github_repository_environment_deployment_policy resource, which is the provider's
 recommended replacement for the DEPRECATED github_repository_deployment_branch_policy
 (branch-only, no tag support). Migrate any deprecated-resource usage to this map; do not
 manage the same environment's policies with both. Each entry must set EXACTLY ONE of
 branch_pattern or tag_pattern. Requires deployment_branch_policy.custom_branch_policies =
 true on the environment.
 map(object({
 branch_pattern = optional(string) # e.g. "release/*" (mutually exclusive with tag_pattern)
 tag_pattern = optional(string) # e.g. "v*" (mutually exclusive with branch_pattern)
 }))
 EOT
 type = map(object({
 branch_pattern = optional(string)
 tag_pattern = optional(string)
 }))
 default = {}

 validation {
 condition = alltrue([for k, p in var.deployment_policies: (p.branch_pattern != null) != (p.tag_pattern != null)])
 error_message = "each deployment_policies entry must set exactly one of branch_pattern or tag_pattern."
 }
}

variable "secrets" {
 description = <<-EOT
 Environment Actions secrets, keyed by secret name. Each entry must set
 EXACTLY ONE of `value` (plaintext, encrypted by the provider) or
 `value_encrypted` (pre-encrypted with the repo public key); when
 `value_encrypted` is set, `key_id` is REQUIRED. Prefer the pre-encrypted path
 so plaintext never enters state. (Supersedes the deprecated
 plaintext_value/encrypted_value fields removed in this module.)
 map(object({
 value = optional(string) # plaintext to be encrypted by the provider
 value_encrypted = optional(string) # value pre-encrypted with the GitHub public key (preferred)
 key_id = optional(string) # id of the public key used for value_encrypted (required with it)
 }))
 EOT
 type = map(object({
 value = optional(string)
 value_encrypted = optional(string)
 key_id = optional(string)
 }))
 default = {}
 sensitive = true

 validation {
 condition = alltrue([
 for k, s in var.secrets: ((s.value != null) != (s.value_encrypted != null)) && (s.value_encrypted == null || s.key_id != null)
 ])
 error_message = "each secrets entry must set exactly one of value or value_encrypted, and key_id is required when value_encrypted is set."
 }
}

variable "variables" {
 description = <<-EOT
 Environment Actions variables, keyed by variable name. Values are NOT secret;
 use `secrets` for sensitive data.
 map(object({
 value = string # the variable value
 }))
 EOT
 type = map(object({
 value = string
 }))
 default = {}
}
