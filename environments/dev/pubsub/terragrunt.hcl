locals {
  root = read_terragrunt_config(find_in_parent_folders("root.hcl"))
}

include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../../modules/pubsub"
}

inputs = {
  project_id        = local.root.locals.project_id
  pubsub_name       = local.root.locals.pubsub_topic_id
  subscription_name = local.root.locals.pubsub_subscription_id
}