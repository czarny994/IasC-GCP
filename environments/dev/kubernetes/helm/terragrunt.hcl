locals {
  root = read_terragrunt_config(find_in_parent_folders("root.hcl"))
}

include "root" {
  path = find_in_parent_folders("root.hcl")
}

dependency "gke" {
  config_path  = "../../gke"
  skip_outputs = true
}

dependency "sa" {
  config_path = "../../sa"
}

generate "helm_provider" {
  path      = "helm_provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
data "google_client_config" "default" {}

data "google_container_cluster" "target" {
  name     = "${local.root.locals.gke_cluster}"
  location = "${local.root.locals.region}-a"
  project  = "${local.root.locals.project_id}"
}

provider "helm" {
  kubernetes = {
    host                   = "https://$${data.google_container_cluster.target.endpoint}"
    token                  = data.google_client_config.default.access_token
    cluster_ca_certificate = base64decode(data.google_container_cluster.target.master_auth[0].cluster_ca_certificate)
    proxy_url              = "socks5://127.0.0.1:1080"
  }
}

provider "kubernetes" {
  host                   = "https://$${data.google_container_cluster.target.endpoint}"
  token                  = data.google_client_config.default.access_token
  cluster_ca_certificate = base64decode(data.google_container_cluster.target.master_auth[0].cluster_ca_certificate)
  proxy_url              = "socks5://127.0.0.1:1080"
}
  
EOF
}

terraform {
  source = "../../../../modules/helm"
}

inputs = {
  cert_manager_version            = local.root.locals.cert_manager_version
  kserve_version                  = local.root.locals.kserve_version
  jumphost_service_account_email  = dependency.sa.outputs.jumphost_service_account_email
  project_id                      = local.root.locals.project_id
  workload_identity_gcp_sa_name  = local.root.locals.workload_identity_gcp_sa_name
  workload_identity_k8s_sa_name  = local.root.locals.workload_identity_k8s_sa_name
  workload_identity_namespace    = local.root.locals.workload_identity_namespace
  workload_identity_project_roles = local.root.locals.workload_identity_project_roles
}