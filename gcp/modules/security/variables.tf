variable "name_prefix" {
  description = "Name prefix for firewall rules."
  type        = string
}

variable "network_name" {
  description = "VPC network name."
  type        = string
}

variable "public_subnet_cidr" {
  description = "Public subnet CIDR."
  type        = string
}

variable "private_subnet_cidr" {
  description = "Private subnet CIDR."
  type        = string
}

variable "app_network_tag" {
  description = "Network tag identifying application instances."
  type        = string
  default     = "app"
}
