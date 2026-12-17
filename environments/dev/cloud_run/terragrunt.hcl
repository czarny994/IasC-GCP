locals {
  root = read_terragrunt_config(find_in_parent_folders("root.hcl"))
}

include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../../modules/cloud_run"
}

dependency "vpc" {
  config_path  = "../vpc"
  skip_outputs = true
}

inputs = {
  github_token_secret_version     = local.root.locals.github_token_secret_version
  github_app_installation_id      = local.root.locals.github_app_installation_id
  github_repo_name                = local.root.locals.github_repo_name
  github_repo_uri                 = local.root.locals.github_repo_uri
  artifact_registry_repository_id = local.root.locals.artifact_registry_repository_id
  image_tag                       = local.root.locals.image_tag
  deploy_cloud_run                = local.root.locals.deploy_cloud_run
  classifier_url                  = local.root.locals.classifier_url
  project_id                      = local.root.locals.project_id
  region                          = local.root.locals.region
  vpc                             = local.root.locals.vpc
  vpc_subnet_name                 = local.root.locals.vpc_subnet_name
  pubsub_topic_id                 = local.root.locals.pubsub_topic_id
}
