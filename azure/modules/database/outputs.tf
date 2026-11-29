output "database_fqdn" {
  value = azurerm_postgresql_flexible_server.main.fqdn
}

output "database_id" {
  value = azurerm_postgresql_flexible_server.main.id
}

output "database_name" {
  value = azurerm_postgresql_flexible_server_database.app.name
}
