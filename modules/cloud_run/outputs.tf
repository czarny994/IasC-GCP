output "service_url" {
  description = "URL of the deployed Cloud Run service"
  value       = try(google_cloud_run_v2_service.cloud_run_service[0].uri, null)
}
