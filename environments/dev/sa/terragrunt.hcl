locals {
  root = read_terragrunt_config(find_in_parent_folders("root.hcl"))
}

include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../../modules/sa"
}

inputs = {
  project_id                    = local.root.locals.project_id
  githubaction                  = local.root.locals.github_action_sa_name
  github_repository             = local.root.locals.github_repository
  workload_identity_pool_id     = local.root.locals.workload_identity_pool_id
  workload_identity_provider_id = local.root.locals.workload_identity_provider_id
  workload_identity_issuer_uri  = local.root.locals.workload_identity_issuer_uri
  roles                         = local.root.locals.github_action_project_roles
  gke_service_account_id        = local.root.locals.gke_service_account_id
}