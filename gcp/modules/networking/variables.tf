variable "name_prefix" {
  description = "Name prefix for networking resources."
  type        = string
}

variable "region" {
  description = "GCP region."
  type        = string
}

variable "public_subnet_cidr" {
  description = "CIDR range for the public subnet."
  type        = string
}

variable "private_subnet_cidr" {
  description = "CIDR range for the private subnet."
  type        = string
}
