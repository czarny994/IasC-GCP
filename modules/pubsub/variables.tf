variable "pubsub_name" {
  description = "Pub/Sub topic name for Cloud Run"
  type        = string
}

variable "subscription_name" {
  description = "Pub/Sub subscription consumed by the models worker"
  type        = string
}

variable "project_id" {
  description = "Google Cloud project ID where the Pub/Sub topic will be created"
  type        = string
}