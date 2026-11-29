variable "project_id" {
  description = "Google Cloud project ID. Replace with a real ID before deployment."
  type        = string
  default     = "replace-with-your-gcp-project-id"
}

variable "region" {
  description = "GCP region."
  type        = string
  default     = "europe-west1"
}

variable "zone" {
  description = "GCP zone."
  type        = string
  default     = "europe-west1-b"
}

variable "environment" {
  description = "Deployment environment."
  type        = string
  default     = "production"
}

variable "name_prefix" {
  description = "Name prefix for GCP resources."
  type        = string
  default     = "production-multicloud"
}

variable "project_name" {
  description = "Name of the infrastructure project."
  type        = string
  default     = "production-multicloud"
}

variable "public_subnet_cidr" {
  description = "CIDR for public/proxy resources."
  type        = string
  default     = "10.2.1.0/24"
}

variable "private_subnet_cidr" {
  description = "CIDR for private application resources."
  type        = string
  default     = "10.2.11.0/24"
}

variable "database_network_cidr" {
  description = "Private service range used for Cloud SQL."
  type        = string
  default     = "10.2.20.0/24"
}

variable "machine_type" {
  description = "Compute Engine machine type."
  type        = string
  default     = "e2-micro"
}

variable "database_tier" {
  description = "Cloud SQL machine tier."
  type        = string
  default     = "db-f1-micro"
}

variable "database_admin_username" {
  description = "Cloud SQL administrator username."
  type        = string
  default     = "dbadmin"
}

variable "alarm_email" {
  description = "Optional email address for monitoring notifications."
  type        = string
  default     = ""
}
