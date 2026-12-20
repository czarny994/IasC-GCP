output "gke_subscription_name" {
  description = "Fully qualified Pub/Sub subscription name for the GKE consumer"
  value       = google_pubsub_subscription.gke-subscription.name
}
