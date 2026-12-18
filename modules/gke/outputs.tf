output "gke_node_sa_email" {
  description = "Email address for the dedicated service account of GKE nodes"
  value       = module.kubernetes-engine.service_account
}