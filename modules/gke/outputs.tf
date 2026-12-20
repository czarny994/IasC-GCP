output "gke_node_sa_email" {
  description = "Email of the IAM service account configured for GKE nodes"
  value       = var.gke_service_account_email
}