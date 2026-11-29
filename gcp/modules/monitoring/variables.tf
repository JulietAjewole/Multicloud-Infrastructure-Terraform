variable "name_prefix" {
  description = "Name prefix for monitoring resources."
  type        = string
}

variable "project_id" {
  description = "Google Cloud project ID."
  type        = string
}

variable "region" {
  description = "GCP region for the log bucket."
  type        = string
}

variable "alarm_email" {
  description = "Optional email address for alert notifications."
  type        = string
  default     = ""
}
