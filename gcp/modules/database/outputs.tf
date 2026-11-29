output "private_ip" {
  description = "Private IP address of Cloud SQL."
  value       = google_sql_database_instance.postgres.private_ip_address
}

output "database_name" {
  description = "Application database name."
  value       = google_sql_database.app.name
}

output "instance_name" {
  description = "Cloud SQL instance name."
  value       = google_sql_database_instance.postgres.name
}
