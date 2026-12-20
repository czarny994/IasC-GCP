resource "google_pubsub_topic" "pubsub" {
  project = var.project_id
  name    = var.pubsub_name

  labels = {
    foo = "bar"
  }

  message_retention_duration = "86600s"
}

resource "google_pubsub_subscription" "gke-subscription" {
  project = var.project_id
  name    = var.subscription_name
  topic   = google_pubsub_topic.pubsub.id
}