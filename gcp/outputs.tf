output "network_id" {
  description = "GCP VPC resource ID."
  value       = module.networking.network_id
}

output "private_subnet_id" {
  description = "Private application subnet resource ID."
  value       = module.networking.private_subnet_id
}

output "database_private_ip" {
  description = "Private Cloud SQL IP address."
  value       = module.database.private_ip
}

output "database_name" {
  description = "Application database name."
  value       = module.database.database_name
}

output "load_balancer_ip" {
  description = "Public IP address of the external HTTP load balancer."
  value       = module.compute.load_balancer_ip
}

output "managed_instance_group" {
  description = "Regional managed instance group name."
  value       = module.compute.managed_instance_group_name
}
