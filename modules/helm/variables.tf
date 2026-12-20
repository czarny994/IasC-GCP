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