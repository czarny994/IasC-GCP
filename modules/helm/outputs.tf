output "models_worker_gcp_service_account_email" {
  description = "IAM service account email for the models worker"
  value       = module.my-app-workload-identity.gcp_service_account_email
}

output "models_worker_kubernetes_service_account" {
  description = "Kubernetes service account used by the models worker"
  value       = module.my-app-workload-identity.k8s_service_account_name
}

output "models_worker_kubernetes_namespace" {
  description = "Namespace containing the models worker service account"
  value       = module.my-app-workload-identity.k8s_service_account_namespace
}
