variable "project_id" {
  description = "Google Cloud project ID."
  type        = string
}

variable "name_prefix" {
  description = "Name prefix for compute and load-balancing resources."
  type        = string
}

variable "region" {
  description = "GCP region for the managed instance group."
  type        = string
}

variable "machine_type" {
  description = "Compute Engine machine type."
  type        = string
}

variable "private_subnet_id" {
  description = "Subnetwork resource ID for private application instances."
  type        = string
}

variable "target_size" {
  description = "Initial managed instance group size."
  type        = number
  default     = 2
}

variable "min_replicas" {
  description = "Minimum managed instance group size."
  type        = number
  default     = 2
}

variable "max_replicas" {
  description = "Maximum managed instance group size."
  type        = number
  default     = 4
}
