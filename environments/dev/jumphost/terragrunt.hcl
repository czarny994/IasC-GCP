locals {
  root = read_terragrunt_config(find_in_parent_folders("root.hcl"))
}

include "root" {
  path = find_in_parent_folders("root.hcl")
}

dependency "vpc" {
  config_path  = "../vpc"
  skip_outputs = true
}

dependency "sa" {
  config_path = "../sa"
}

terraform {
  source = "../../../modules/compute"
}

inputs = {
  project               = local.root.locals.project_id
  instance_name         = "rocky-jump-host"
  zone                  = "us-central1-a"
  network               = local.root.locals.vpc
  subnetwork            = local.root.locals.vpc_subnet_name
  network_tags          = local.root.locals.network_tags
  service_account_email = dependency.sa.outputs.jumphost_service_account_email
}