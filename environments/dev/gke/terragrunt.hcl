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
dependency "jumphost" {
  config_path  = "../jumphost"
  skip_outputs = true
}
dependency "sa" {
  config_path  = "../sa"
}

terraform {
  source = "../../../modules/gke"
}

inputs = {
  project_id               = local.root.locals.project_id
  region                   = local.root.locals.region
  network                  = local.root.locals.vpc
  subnetwork               = local.root.locals.vpc_subnet_name
  cluster_name             = local.root.locals.gke_cluster
  ip_range_pods            = local.root.locals.ip_range_pods
  ip_range_services        = local.root.locals.ip_range_services
  gke_service_account_email = dependency.sa.outputs.gke_service_account_email
}