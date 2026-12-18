output "instance_name" {
  value = google_compute_instance.jump_host.name
}

output "internal_ip" {
  value = google_compute_instance.jump_host.network_interface.0.network_ip
}

output "external_ip" {
  value       = google_compute_instance.jump_host.network_interface.0.access_config.0.nat_ip
  description = "External IP address"
}