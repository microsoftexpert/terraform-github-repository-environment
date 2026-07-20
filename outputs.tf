###############################################################################
# Keystone — the deployment environment
###############################################################################

output "id" {
 description = "Environment id in the form `repository:environment`."
 value = github_repository_environment.this.id
}

output "environment" {
 description = "Environment name (echoed for composition convenience)."
 value = github_repository_environment.this.environment
}

output "repository" {
 description = "Repository name that owns the environment (passthrough)."
 value = github_repository_environment.this.repository
}

output "repository_id" {
 description = "Numeric id of the owning repository."
 value = github_repository_environment.this.repository_id
}

###############################################################################
# Child collections — ids keyed the same way the input maps are keyed
###############################################################################

output "deployment_policy_ids" {
 description = "Map of deployment policy handle -> composite Terraform resource id (`repository:environment:policy_id`)."
 value = { for k, p in github_repository_environment_deployment_policy.policies: k => p.id }
}

output "deployment_branch_policy_ids" {
 description = "Map of deployment policy handle -> numeric policy_id from the modern github_repository_environment_deployment_policy collection (see deployment_policy_ids for the composite resource id). Keyed identically to var.deployment_policies."
 value = { for k, p in github_repository_environment_deployment_policy.policies: k => p.policy_id }
}

output "secret_ids" {
 description = "Map of secret name -> environment secret id."
 value = { for k, s in github_actions_environment_secret.secrets: k => s.id }
}

output "secret_names" {
 description = "Set of environment secret names managed by this module."
 value = toset([for s in github_actions_environment_secret.secrets: s.secret_name])
}

output "variable_ids" {
 description = "Map of variable name -> environment variable id."
 value = { for k, v in github_actions_environment_variable.variables: k => v.id }
}

output "variable_names" {
 description = "Map of environment variable name -> value."
 value = { for k, v in github_actions_environment_variable.variables: v.variable_name => v.value }
}
