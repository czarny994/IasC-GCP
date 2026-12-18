variable "instance_name" {
  description = "Name of the virtual machine"
  type        = string
}

variable "project" {
  description = "Project ID"
  type        = string
}

variable "service_account_email" {
  description = "Service account email attached to the jump host"
  type        = string
}

variable "zone" {
  description = "Deployment zone (must be in us-central1, us-east1, or us-west1 for Always Free)"
  type        = string
  default     = "us-central1-a"
}

variable "network" {
  description = "VPC network to which the virtual machine will be attached"
  type        = string
  default     = "paop-vpc"
}

variable "subnetwork" {
  description = "VPC subnet to which the virtual machine will be attached"
  type        = string
  default     = "paop-subnet"
}

variable "network_tags" {
  description = "Network tags for the virtual machine"
  type        = list(string)
  default     = ["jumphost"]
}

variable "bootdisk_size" {
  description = "Boot disk size"
  type        = number
  default     = 30
}

variable "bootdisk_type" {
  description = "Boot disk type"
  type        = string
  default     = "pd-standard"
}

variable "vm_type" {
  description = "Virtual machine type"
  type        = string
  default     = "e2-micro"

}
