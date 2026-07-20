locals {
 # var.secrets is marked sensitive, so its keys are sensitive too. Terraform
 # forbids for_each over a sensitive value, so iterate over the (non-secret)
 # secret names and look the secret object back up inside the resource body.
 secret_names = nonsensitive(toset(keys(var.secrets)))
}

###############################################################################
# Primary resource — the deployment environment
###############################################################################

resource "github_repository_environment" "this" {
 repository = var.repository
 environment = var.environment
 wait_timer = var.wait_timer
 can_admins_bypass = var.can_admins_bypass
 prevent_self_review = var.prevent_self_review

 dynamic "reviewers" {
 for_each = var.reviewers != null ? [var.reviewers]: []
 content {
 teams = try(reviewers.value.teams, null)
 users = try(reviewers.value.users, null)
 }
 }

 dynamic "deployment_branch_policy" {
 for_each = var.deployment_branch_policy != null ? [var.deployment_branch_policy]: []
 content {
 protected_branches = deployment_branch_policy.value.protected_branches
 custom_branch_policies = deployment_branch_policy.value.custom_branch_policies
 }
 }
}

###############################################################################
# Custom deployment branch/tag policies (the deployment-branch-policy collection)
# Modern resource — the provider's recommended replacement for the DEPRECATED
# github_repository_deployment_branch_policy (branch-only). Do NOT add that resource
# alongside this one: both target the same environment deployment-branch-policy API
# objects and would double-manage them.
# Requires deployment_branch_policy.custom_branch_policies = true above.
###############################################################################

resource "github_repository_environment_deployment_policy" "policies" {
 for_each = var.deployment_policies

 repository = github_repository_environment.this.repository
 environment = github_repository_environment.this.environment
 branch_pattern = try(each.value.branch_pattern, null)
 tag_pattern = try(each.value.tag_pattern, null)
}

###############################################################################
# Environment secrets (sensitive)
###############################################################################

resource "github_actions_environment_secret" "secrets" {
 for_each = local.secret_names

 repository = github_repository_environment.this.repository
 environment = github_repository_environment.this.environment
 secret_name = each.value
 value = try(var.secrets[each.value].value, null)
 value_encrypted = try(var.secrets[each.value].value_encrypted, null)
 key_id = try(var.secrets[each.value].key_id, null)
}

###############################################################################
# Environment variables
###############################################################################

resource "github_actions_environment_variable" "variables" {
 for_each = var.variables

 repository = github_repository_environment.this.repository
 environment = github_repository_environment.this.environment
 variable_name = each.key
 value = each.value.value
}
