output "resource_group_name" {
  description = "Azure resource group name."
  value       = azurerm_resource_group.main.name
}

output "vnet_id" {
  description = "Azure VNet resource ID."
  value       = module.networking.vnet_id
}

output "load_balancer_public_ip" {
  description = "Public IP address of the application load balancer."
  value       = module.compute.load_balancer_public_ip
}

output "database_fqdn" {
  description = "Private DNS FQDN of PostgreSQL Flexible Server."
  value       = module.database.database_fqdn
}

output "database_name" {
  description = "Application database name."
  value       = module.database.database_name
}
