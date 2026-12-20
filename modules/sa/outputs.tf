output "service_account_email" {
  value = google_service_account.githubaction.email
}

output "jumphost_service_account_email" {
  value = google_service_account.jumphost.email
}

output "workload_identity_provider" {
  value = "projects/${data.google_project.current.number}/locations/global/workloadIdentityPools/${google_iam_workload_identity_pool.github.workload_identity_pool_id}/providers/${google_iam_workload_identity_pool_provider.github.workload_identity_pool_provider_id}"
}

output "gke_service_account_email" {
  description = "Email of the service account assigned to GKE nodes"
  value       = google_service_account.gke.email
}
