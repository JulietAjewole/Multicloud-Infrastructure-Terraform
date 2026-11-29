variable "subscription_id" {
  description = "Azure subscription ID used for deployment."
  type        = string
  default     = null
  nullable    = true
}

variable "location" {
  description = "Azure region."
  type        = string
  default     = "northeurope"
}

variable "environment" {
  description = "Deployment environment."
  type        = string
  default     = "production"
}

variable "project_name" {
  description = "Project name used for resource naming."
  type        = string
  default     = "production-multicloud"
}

variable "vnet_cidr" {
  description = "Address space for the Azure VNet."
  type        = string
  default     = "10.1.0.0/16"
}

variable "public_subnet_cidr" {
  description = "Address range for public load-balancer resources."
  type        = string
  default     = "10.1.1.0/24"
}

variable "private_subnet_cidr" {
  description = "Address range for application and database resources."
  type        = string
  default     = "10.1.11.0/24"
}

variable "database_subnet_cidr" {
  description = "Delegated subnet range for PostgreSQL Flexible Server."
  type        = string
  default     = "10.1.12.0/24"
}

variable "vm_size" {
  description = "Azure virtual machine size."
  type        = string
  default     = "Standard_B1s"
}

variable "database_sku" {
  description = "PostgreSQL Flexible Server SKU."
  type        = string
  default     = "B_Standard_B1ms"
}

variable "database_admin_username" {
  description = "PostgreSQL administrator username."
  type        = string
  default     = "dbadmin"
}

variable "alarm_email" {
  description = "Optional email for Azure monitor action group notifications."
  type        = string
  default     = ""
}
