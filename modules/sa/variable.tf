variable "githubaction" {
  default     = "githubaction"
  type        = string
  description = "Service Account for Github Action"
}

variable "jumphost_service_account_id" {
  default     = "jumphost-sa"
  type        = string
  description = "Service Account for Jumphost"
}

variable "project_id" {
  type = string
}

variable "roles" {
  type    = set(string)
  default = []
}

variable "workload_identity_pool_id" {
  type    = string
  default = "github-actions"
}

variable "workload_identity_provider_id" {
  type    = string
  default = "github"
}

variable "workload_identity_issuer_uri" {
  type = string
}

variable "github_repository" {
  type = string
}

variable "gke_service_account_id" {
  type        = string
  description = "Account ID of the service account assigned to GKE nodes"
}