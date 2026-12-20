variable "cert_manager_version" {
  description = "The version of cert-manager to install"
  type        = string
  default     = "v1.12.2"
}

variable "kserve_version" {
  description = "The version of kserve to install"
  type        = string
  default     = "v0.21.0"
}

variable "jumphost_service_account_email" {
  description = "IAM service account that gets cluster-admin access from the jump host"
  type        = string
}

variable "project_id" {
  description = "Google Cloud project ID"
  type        = string
}

variable "workload_identity_gcp_sa_name" {
  description = "IAM service account name for the models worker"
  type        = string
}

variable "workload_identity_k8s_sa_name" {
  description = "Kubernetes service account name for the models worker"
  type        = string
}

variable "workload_identity_namespace" {
  description = "Kubernetes namespace for the models worker"
  type        = string
}

variable "workload_identity_project_roles" {
  description = "Project-level IAM roles granted to the models worker service account"
  type        = list(string)
}