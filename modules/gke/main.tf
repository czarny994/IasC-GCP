module "kubernetes-engine" {
  source  = "terraform-google-modules/kubernetes-engine/google//modules/private-cluster"
  version = "47.0.0"

  project_id = var.project_id
  name       = var.cluster_name
  region     = var.region
  network    = var.network
  subnetwork = var.subnetwork

  ip_range_pods     = var.ip_range_pods
  ip_range_services = var.ip_range_services

  deletion_protection = false

  regional = false
  zones    = ["${var.region}-a"]

  enable_private_endpoint = true
  enable_private_nodes    = true
  master_ipv4_cidr_block  = "172.16.0.0/28"
  identity_namespace      = "${var.project_id}.svc.id.goog"

  remove_default_node_pool = true
  initial_node_count       = 1

  monitoring_enable_managed_prometheus = false

  node_pools = [
    {
      service_account = var.gke_service_account_email
      name            = "inference-pool"
      machine_type    = "e2-standard-2"
      node_locations  = "${var.region}-a"
      spot            = true
      min_count       = 1
      max_count       = 1
      local_ssd_count = 0
      disk_size_gb    = 70
      disk_type       = "pd-standard"
      auto_repair     = true
      auto_upgrade    = true
    },
  ]
}
