variable "name_prefix" {
  description = "Name prefix for database resources."
  type        = string
}

variable "project_id" {
  description = "Google Cloud project ID."
  type        = string
}

variable "region" {
  description = "GCP region for Cloud SQL."
  type        = string
}

variable "database_tier" {
  description = "Cloud SQL machine tier."
  type        = string
}

variable "database_admin_username" {
  description = "Cloud SQL administrator username."
  type        = string
}

variable "network_id" {
  description = "VPC network resource ID for private service access."
  type        = string
}

variable "database_network_cidr" {
  description = "Private service access address range."
  type        = string
}
