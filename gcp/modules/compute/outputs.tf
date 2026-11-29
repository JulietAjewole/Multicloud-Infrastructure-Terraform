output "load_balancer_ip" {
  description = "Public IP address of the external HTTP load balancer."
  value       = google_compute_global_address.lb.address
}

output "managed_instance_group_name" {
  description = "Regional managed instance group name."
  value       = google_compute_region_instance_group_manager.app.name
}
