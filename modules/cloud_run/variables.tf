variable "github_token_secret_version" {
  description = "Full Secret Manager version resource name for the Cloud Build-authorized GitHub token"
  type        = string
}

variable "github_app_installation_id" {
  description = "GitHub App installation ID used by the Cloud Build connection"
  type        = number
}

variable "github_repo_name" {
  description = "Repository name registered with the Cloud Build connection"
  type        = string
}

variable "github_repo_uri" {
  description = "GitHub repository URI"
  type        = string
}

variable "artifact_registry_repository_id" {
  description = "Artifact Registry repository ID for Cloud Build images"
  type        = string
}

variable "image_tag" {
  description = "Docker image tag"
  type        = string
}

variable "deploy_cloud_run" {
  description = "Whether to deploy Cloud Run after the image has been built"
  type        = bool
  default     = false
}

variable "classifier_url" {
  description = "Classifier service endpoint passed to the Cloud Run container"
  type        = string
}

variable "project_id" {
  description = "Google Cloud project ID"
  type        = string
}

variable "region" {
  description = "Google Cloud region"
  type        = string
  default     = "us-central1"
}

variable "vpc" {
  description = "Name of the VPC network"
  type        = string
}
variable "vpc_subnet_name" {
  description = "IP range name for pods"
  type        = string
}

variable "pubsub_topic_id" {
  description = "ID of the Pub/Sub topic"
  type        = string
  default     = "requirements-coverage-jobs"
}