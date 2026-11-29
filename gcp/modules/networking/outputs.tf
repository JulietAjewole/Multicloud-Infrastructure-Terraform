output "network_id" {
  description = "VPC network resource ID."
  value       = google_compute_network.main.id
}

output "network_name" {
  description = "VPC network name."
  value       = google_compute_network.main.name
}

output "public_subnet_id" {
  description = "Public subnet resource ID."
  value       = google_compute_subnetwork.public.id
}

output "private_subnet_id" {
  description = "Private subnet resource ID."
  value       = google_compute_subnetwork.private.id
}

output "private_subnet_cidr" {
  description = "Private subnet CIDR range."
  value       = google_compute_subnetwork.private.ip_cidr_range
}
