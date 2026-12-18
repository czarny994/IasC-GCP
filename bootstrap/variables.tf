variable "project" {
  description = "GCP project ID"
  type        = string
}
variable "region" {
  description = "GCP region"
  default     = "us-central1"
  type        = string
}
variable "zone" {
  description = "GCP zone"
  default     = "us-central1-a"
  type        = string
}
