variable "aws_region" {
  description = "AWS region where resources will be created"
  type        = string
  default     = "eu-north-1"
}

variable "availability_zone_ids" {
  description = "Stable Availability Zone IDs used for subnet placement; update these IDs when changing regions."
  type        = list(string)
  default     = ["eun1-az1", "eun1-az2"]

  validation {
    condition     = length(var.availability_zone_ids) >= 2 && length(distinct(var.availability_zone_ids)) == length(var.availability_zone_ids)
    error_message = "Provide at least two distinct Availability Zone IDs."
  }
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "production"
}

variable "project_name" {
  description = "Project name used for resource naming and tags"
  type        = string
  default     = "production-multicloud"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]

  validation {
    condition     = length(var.public_subnet_cidrs) > 0
    error_message = "At least one public subnet CIDR must be provided."
  }
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets"
  type        = list(string)

  default = [
    "10.0.11.0/24",
    "10.0.12.0/24"
  ]

  validation {
    condition     = length(var.private_subnet_cidrs) >= 2
    error_message = "At least two private subnet CIDRs in distinct Availability Zones are required for RDS."
  }
}

variable "web_ingress_cidrs" {
  description = "Explicit IPv4 CIDR ranges permitted to reach the public application load balancer; intentionally required to avoid unrestricted ingress."
  type        = list(string)

  validation {
    condition     = length(var.web_ingress_cidrs) > 0 && alltrue([for cidr in var.web_ingress_cidrs : can(cidrnetmask(cidr))])
    error_message = "Provide one or more valid IPv4 CIDR ranges for load balancer ingress."
  }
}

variable "active_app_color" {
  description = "Application target group receiving public ALB traffic; use green only after its targets are healthy."
  type        = string
  default     = "blue"

  validation {
    condition     = contains(["blue", "green"], var.active_app_color)
    error_message = "active_app_color must be either blue or green."
  }
}

variable "app_port" {
  description = "TCP port used by the application tier."
  type        = number
  default     = 8080

  validation {
    condition     = var.app_port >= 1 && var.app_port <= 65535
    error_message = "The application port must be between 1 and 65535."
  }
}

variable "database_port" {
  description = "TCP port used by the PostgreSQL database tier."
  type        = number
  default     = 5432

  validation {
    condition     = var.database_port >= 1 && var.database_port <= 65535
    error_message = "The database port must be between 1 and 65535."
  }
}

variable "database_instance_class" {
  description = "RDS instance class for the PostgreSQL database."
  type        = string
  default     = "db.t3.micro"
}

variable "database_multi_az" {
  description = "Whether to deploy the RDS database with a standby in another Availability Zone."
  type        = bool
  default     = false
}

variable "database_alarm_email" {
  description = "Optional email address for database CloudWatch alarm notifications."
  type        = string
  default     = ""
}

variable "ec2_instance_type" {
  description = "Instance type for the private application host."
  type        = string
  default     = "t3.micro"
}

variable "ec2_root_volume_size" {
  description = "Size in GiB of the encrypted application host root volume."
  type        = number
  default     = 20

  validation {
    condition     = var.ec2_root_volume_size >= 8
    error_message = "The root volume size must be at least 8 GiB."
  }
}
